-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for PlayerTargetSelection: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
-- They check the menu rewrite and target picking logic only; in-game behaviour still needs TESTING.md.
local root = arg[1]
package.path = root .. "/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
local debugMode, client, statsAllowed = false, true, false
isDebugEnabled = function() return debugMode end
isClient = function() return client end
canSeePlayerStats = function() return statsAllowed end
getText = function(key, a) return a and (key .. ":" .. tostring(a)) or key end
Capability = { SeesInvisiblePlayers = "SeesInvisiblePlayers" }
CharacterTrait = { HEMOPHOBIC = "HEMOPHOBIC" }
-- Vanilla's disguised name, as the getText stub returns it; server option HideDisguisedUserName; whether the
-- local player's role can see player stats (admins see through disguises).
DISGUISED = getText("IGUI_Disguised_Player_Name")
hideNames, viewerAdmin = false, false
local handlers = {}
Events = setmetatable({}, { __index = function(t, k)
    local e = { Add = function(f) handlers[k] = f end }
    rawset(t, k, e); return e end })
local hlColor = { name = "hl" }
getCore = function() return { getWorldItemHighlightColor = function() return hlColor end } end
JoypadState = { players = {} }
-- Account names (vanilla's text) until the name-mode tests below.
SandboxVars = { PlayerTargetSelection = { NameShown = 3 } }

-- Simple iso projection: one x step = 32 px across, one floor = 96 px up.
isoToScreenX = function(_, x, y, z) return (x - y) * 32 end
isoToScreenY = function(_, x, y, z) return (x + y) * 16 - z * 96 end
local function screenOf(p) return isoToScreenX(0, p.x, p.y, p.z), isoToScreenY(0, p.x, p.y, p.z) end

local function mkPlayer(name, x, y, z)
    local p = { name = name, x = x, y = y, z = z or 0, animal = false, dead = false, invisible = false,
                asleep = false, traits = {}, role = nil, canSee = true, hl = {}, outline = {} }
    local sq = { isCanSee = function() return p.canSee end }
    p.getX = function() return p.x end
    p.getY = function() return p.y end
    p.getZ = function() return p.z end
    p.isAnimal = function() return p.animal end
    p.isDead = function() return p.dead end
    p.isInvisible = function() return p.invisible end
    p.isAsleep = function() return p.asleep end
    p.hasTrait = function(_, t) return p.traits[t] == true end
    p.getRole = function() return p.role end
    p.getCurrentSquare = function() return sq end
    -- Like the game: both calls already swap in the disguise (IsoPlayer.getUsername(Boolean, Boolean)).
    -- Only HideDisguisedUserName makes them differ: getDisplayName "" and getDisguisedDisplayName the
    -- disguised text. Viewers who can see player stats get the real name.
    local function shown()
        if p.disguised and not viewerAdmin then return hideNames and "" or DISGUISED end
        return name
    end
    p.getDisplayName = function() return shown() end
    p.getDisguisedDisplayName = function()
        local n = shown()
        if n == "" and hideNames then return DISGUISED end
        return n
    end
    p.isDisguised = function() return p.disguised == true end
    p.getUsername = function() return p.user or name end
    p.getDescriptor = function()
        if p.noDesc then return nil end
        return { getForename = function() return p.fore or "" end, getSurname = function() return p.sur or "" end }
    end
    p.setHighlighted = function(_, n, on) p.hl[n] = on end
    p.setOutlineHighlight = function(_, n, on) p.outline[n] = on end
    p.setHighlightColor = function(_, n, c) p.hlColor = c end
    p.setOutlineHighlightCol = function(_, n, c) p.outlineColor = c end
    return p
end
instanceof = function(o, cls) return cls == "IsoPlayer" and type(o) == "table" and o.getDisguisedDisplayName ~= nil end

local me = mkPlayer("me", 10, 10)
local others = {}
getSpecificPlayer = function(i) return i == 0 and me or nil end
getNumActivePlayers = function() return 1 end
getOnlinePlayers = function()
    local list = { me }
    for _, p in ipairs(others) do list[#list + 1] = p end
    return { size = function() return #list end, get = function(_, i) return list[i + 1] end }
end

local function H(name) return function() end end
ISWorldObjectContextMenu = {
    onMedicalCheck = H("medical"), onWakeOther = H("wake"), onCheckStats = H("stats"), onTrade = H("trade"),
    fetchVars = {},
    addToolTip = function() return {} end,
}
ISTradingUI = { GetUIForPlayer = function(playerObj) return nil end }

-- Minimal ISContextMenu: options list, pool, submenus.
ISContextMenu = {}
ISContextMenu.__index = ISContextMenu
function ISContextMenu.newMenu(player)
    return setmetatable({ options = {}, optionPool = {}, numOptions = 1, player = player, visible = true,
                          subs = {} }, ISContextMenu)
end
function ISContextMenu:addOption(name, target, onSelect, p1, p2, p3, p4)
    local o = { id = self.numOptions, name = name, target = target, onSelect = onSelect,
                param1 = p1, param2 = p2, param3 = p3, param4 = p4 }
    self.options[self.numOptions] = o
    self.numOptions = self.numOptions + 1
    return o
end
function ISContextMenu:onGetUpAndThen() end
function ISContextMenu:addGetUpOption(text, target, onSelect, p2, p3)
    return self:addOption(text, self, self.onGetUpAndThen, onSelect, target, p2, p3)
end
function ISContextMenu:getNew(parent)
    local m = ISContextMenu.newMenu(parent.player)
    parent.subs[#parent.subs + 1] = m
    return m
end
function ISContextMenu:addSubMenu(option, menu) option.subMenu = menu end
function ISContextMenu:calcHeight() end
function ISContextMenu:calcWidth() return 100 end
function ISContextMenu:setWidth() end
function ISContextMenu:getIsVisible() return self.visible end

-- Load ---------------------------------------------------------------------
require "PlayerTargetSelection/Core"
require "PlayerTargetSelection/Targets"
require "PlayerTargetSelection/Highlight"
require "PlayerTargetSelection/Menu"
local PTS = PlayerTargetSelection
local onFill = handlers.OnFillWorldObjectContextMenu
local onTick = handlers.OnTick

local fails = 0
local function eq(name, got, want)
    if got ~= want then
        fails = fails + 1
        print(("FAIL %s\n  got:  %s\n  want: %s"):format(name, tostring(got), tostring(want)))
    else
        print("ok   " .. name)
    end
end
local function names(menu)
    local t = {}
    for i, o in ipairs(menu.options) do t[i] = o.name end
    return table.concat(t, " | ")
end
local function idsOk(menu)
    for i, o in ipairs(menu.options) do if o.id ~= i then return false end end
    return menu.numOptions == #menu.options + 1
end

-- Build a menu the way vanilla would for one clicked player, with options around it.
local function vanillaMenu(clicked, clickX, clickY)
    local ctx = ISContextMenu.newMenu(0)
    ctx.requestX, ctx.requestY = clickX, clickY
    ctx:addOption("Walk to", nil, nil)
    if clicked then
        ISWorldObjectContextMenu.fetchVars.clickedPlayer = clicked
        local W = ISWorldObjectContextMenu
        ctx:addGetUpOption("ContextMenu_Medical_Check", {}, W.onMedicalCheck, me, clicked)
        if statsAllowed then ctx:addGetUpOption("Check Stats", {}, W.onCheckStats, me, clicked) end
        ctx:addGetUpOption("ContextMenu_Trade:" .. clicked.name, {}, W.onTrade, me, clicked)
    else
        ISWorldObjectContextMenu.fetchVars.clickedPlayer = nil
    end
    ctx:addOption("Sit on ground", nil, nil)
    return ctx
end

-- Geometry ------------------------------------------------------------------
eq("distToSegment perpendicular", PTS.Targets.distToSegment(5, 0, 0, -10, 0, 10), 5)
eq("distToSegment past end", PTS.Targets.distToSegment(0, 13, 0, -10, 0, 10), 3)

-- One player, clicked on: vanilla options kept, outline added ----------------
local bob = mkPlayer("bob", 11, 10)
others = { bob }
local bx, by = screenOf(bob)
local ctx = vanillaMenu(bob, bx, by - 20)
onFill(0, ctx, {}, false)
eq("single: vanilla options kept", names(ctx), "Walk to | ContextMenu_Medical_Check | ContextMenu_Trade:bob | Sit on ground")
eq("single: outline hook added", type(ctx.options[2].onHighlight), "function")

-- Test mode does nothing ------------------------------------------------------
local carl = mkPlayer("carl", 11, 10.4)
others = { bob, carl }
ctx = vanillaMenu(carl, bx, by - 20)
onFill(0, ctx, {}, true)
eq("test mode untouched", names(ctx), "Walk to | ContextMenu_Medical_Check | ContextMenu_Trade:carl | Sit on ground")

-- Crowd: submenus in vanilla's place --------------------------------------------
ctx = vanillaMenu(carl, bx, by - 20)
onFill(0, ctx, {}, false)
eq("crowd: submenus replace vanilla", names(ctx),
   "Walk to | ContextMenu_Medical_Check | ContextMenu_PlayerTargetSelection_Trade | Sit on ground")
eq("crowd: ids renumbered", idsOk(ctx), true)
eq("crowd: vanilla options pooled", #ctx.optionPool, 2)
local medSub = ctx.options[2].subMenu
local tradeSub = ctx.options[3].subMenu
eq("crowd: medical lists both", medSub and #medSub.options, 2)
eq("crowd: nearest first", medSub and medSub.options[1].name, "bob")
eq("crowd: trade handler", tradeSub and tradeSub.options[1].param1, ISWorldObjectContextMenu.onTrade)
eq("crowd: trade args", tradeSub and tradeSub.options[2].param3 == me and tradeSub.options[2].param4 == carl, true)

-- Hover outline and tick refresh ------------------------------------------------
local opt = tradeSub.options[2]
tradeSub.highlightedOption = opt
opt.onHighlight(opt, tradeSub, true, unpack(opt.onHighlightParams))
eq("hover: outline on", carl.outline[0], true)
eq("hover: vanilla world item colour", carl.outlineColor, hlColor)
carl.outline[0] = false            -- the game clears it each frame
onTick()
eq("tick: outline set again", carl.outline[0], true)
local opt1 = tradeSub.options[1]
opt.onHighlight(opt, tradeSub, false, carl)
opt1.onHighlight(opt1, tradeSub, true, bob)
eq("hover move: old cleared", carl.outline[0], false)
eq("hover move: new on", bob.outline[0], true)
tradeSub.visible = false
onTick()
eq("menu closed: cleared", bob.outline[0], false)
eq("menu closed: state dropped", PTS.Highlight.active[0], nil)

-- Click near players with no vanilla pick: options added at the end -----------
ctx = vanillaMenu(nil, bx + 20, by)
onFill(0, ctx, {}, false)
eq("no vanilla pick: added", names(ctx),
   "Walk to | Sit on ground | ContextMenu_Medical_Check | ContextMenu_PlayerTargetSelection_Trade")

-- Too far on screen: nothing added ----------------------------------------------
ctx = vanillaMenu(nil, bx + 500, by)
onFill(0, ctx, {}, false)
eq("far click: untouched", names(ctx), "Walk to | Sit on ground")

-- Filters ----------------------------------------------------------------------
carl.canSee = false
ctx = vanillaMenu(bob, bx, by - 20)
onFill(0, ctx, {}, false)
eq("hidden player not listed", names(ctx), "Walk to | ContextMenu_Medical_Check | ContextMenu_Trade:bob | Sit on ground")
carl.canSee = true
carl.invisible = true
ctx = vanillaMenu(bob, bx, by - 20)
onFill(0, ctx, {}, false)
eq("invisible: only bob in submenu-less trade", names(ctx),
   "Walk to | ContextMenu_Medical_Check | ContextMenu_Trade:bob | Sit on ground")
me.role = { hasCapability = function(_, c) return c == Capability.SeesInvisiblePlayers end }
ctx = vanillaMenu(bob, bx, by - 20)
onFill(0, ctx, {}, false)
eq("invisible seen by staff", ctx.options[3].subMenu and #ctx.options[3].subMenu.options, 2)
me.role = nil
carl.invisible = false

-- Animal (IsoAnimal is an IsoPlayer) is never a target
carl.animal = true
ctx = vanillaMenu(bob, bx, by - 20)
onFill(0, ctx, {}, false)
eq("animal skipped", names(ctx), "Walk to | ContextMenu_Medical_Check | ContextMenu_Trade:bob | Sit on ground")
carl.animal = false

-- Hemophobic: no medical check, trade still grouped
me.traits.HEMOPHOBIC = true
local W = ISWorldObjectContextMenu
ctx = ISContextMenu.newMenu(0); ctx.requestX, ctx.requestY = bx, by - 20
ctx:addGetUpOption("ContextMenu_Trade:carl", {}, W.onTrade, me, carl)
W.fetchVars.clickedPlayer = carl
onFill(0, ctx, {}, false)
eq("hemophobic: trade only", names(ctx), "ContextMenu_PlayerTargetSelection_Trade")
me.traits.HEMOPHOBIC = nil

-- Admin: Check Stats submenu shows account name when it differs -------------------
statsAllowed = true
carl.user = "carl_acct"
ctx = vanillaMenu(carl, bx, by - 20)
onFill(0, ctx, {}, false)
eq("stats: order kept", names(ctx),
   "Walk to | ContextMenu_Medical_Check | Check Stats | ContextMenu_PlayerTargetSelection_Trade | Sit on ground")
local statsSub = ctx.options[3].subMenu
eq("stats: admin label", statsSub and statsSub.options[2].name, "carl (carl_acct)")
statsAllowed = false

-- Disguise: trade submenu uses the disguised name
carl.disguised = true
ctx = vanillaMenu(carl, bx, by - 20)
onFill(0, ctx, {}, false)
eq("disguise in trade", ctx.options[3].subMenu.options[2].name, DISGUISED)
carl.disguised = nil

-- Trade too far: greyed out with vanilla tooltip
carl.x = 13.5
local cx, cy = screenOf(carl)
ctx = vanillaMenu(nil, (bx + cx) / 2, (by + cy) / 2 - 20)
PTS.HIT.margin = 3
onFill(0, ctx, {}, false)
PTS.HIT.margin = 1.0
local tsub = ctx.options[#ctx.options].subMenu
local carlOpt
for _, o in ipairs(tsub and tsub.options or {}) do if o.param4 == carl then carlOpt = o end end
eq("far trade greyed", carlOpt and carlOpt.notAvailable, true)
eq("far trade tooltip", carlOpt and carlOpt.toolTip.description, "ContextMenu_GetCloserToTrade:carl")
carl.x = 11

-- Wake up: debug only, asleep targets
debugMode = true
bob.asleep, carl.asleep = true, true
ctx = vanillaMenu(nil, bx, by - 20)
onFill(0, ctx, {}, false)
eq("wake submenu in debug", names(ctx),
   "Walk to | Sit on ground | ContextMenu_Medical_Check | ContextMenu_PlayerTargetSelection_WakeUp")
debugMode = false
bob.asleep, carl.asleep = false, false

-- alwaysSubmenu
PTS.alwaysSubmenu = true
others = { bob }
ctx = vanillaMenu(bob, bx, by - 20)
onFill(0, ctx, {}, false)
eq("alwaysSubmenu: single still a submenu", names(ctx),
   "Walk to | ContextMenu_Medical_Check | ContextMenu_PlayerTargetSelection_Trade | Sit on ground")
PTS.alwaysSubmenu = false

-- Disabled flag
PTS.enabled = false
others = { bob, carl }
ctx = vanillaMenu(carl, bx, by - 20)
onFill(0, ctx, {}, false)
eq("disabled flag", names(ctx), "Walk to | ContextMenu_Medical_Check | ContextMenu_Trade:carl | Sit on ground")
PTS.enabled = true

-- Name modes -------------------------------------------------------------------
local Names = PTS.Names
bob.fore, bob.sur = "Bob", "Baker"
carl.fore, carl.sur = "Carl", "Cole"
carl.user = "carl_acct"
local function setMode(v) SandboxVars.PlayerTargetSelection.NameShown = v end

SandboxVars = nil
eq("mode: default without sandbox vars", Names.mode(), Names.CHARACTER)
SandboxVars = { PlayerTargetSelection = {} }
eq("mode: default without option", Names.mode(), Names.CHARACTER)
setMode(1); eq("mode 1", Names.mode(), Names.CHARACTER)
setMode(2); eq("mode 2", Names.mode(), Names.CHAT)
setMode(3); eq("mode 3", Names.mode(), Names.ACCOUNT)

-- Character names in submenus
setMode(1)
others = { bob, carl }
ctx = vanillaMenu(carl, bx, by - 20)
onFill(0, ctx, {}, false)
eq("character: medical entries", ctx.options[2].subMenu.options[1].name, "Bob Baker")
eq("character: trade entries", ctx.options[3].subMenu.options[2].name, "Carl Cole")

-- Fallbacks: no descriptor or a blank name -> vanilla's display name
carl.noDesc = true
eq("character: no descriptor", Names.player(carl, true), "carl")
carl.noDesc = nil
carl.fore, carl.sur = " ", ""
eq("character: blank name", Names.player(carl, true), "carl")
carl.fore, carl.sur = "Carl", ""
eq("character: forename only", Names.player(carl, true), "Carl")
carl.sur = "Cole"

-- Disguise beats a character name, everywhere but Check Stats
-- UsernameDisguises only: getDisplayName and getDisguisedDisplayName are the same text, so comparing them
-- (the old check) missed the disguise and showed the character name.
carl.disguised = true
eq("character: disguised trade", Names.player(carl, true), DISGUISED)
eq("character: disguised where vanilla uses getDisplayName", Names.player(carl, false), DISGUISED)
eq("account: vanilla's getDisplayName spot", Names.player(carl, false, Names.ACCOUNT), DISGUISED)
eq("character: admin never disguised", Names.admin(carl), "Carl Cole (carl_acct)")
-- HideDisguisedUserName: getDisplayName is empty, getDisguisedDisplayName the disguised text.
hideNames = true
eq("hide: character disguised", Names.player(carl, false), DISGUISED)
eq("hide: account follows vanilla", Names.player(carl, false, Names.ACCOUNT), "")
hideNames = false
-- A viewer who can see player stats sees through the disguise, as in vanilla.
viewerAdmin = true
eq("admin viewer: character name", Names.player(carl, true), "Carl Cole")
eq("admin viewer: account name", Names.player(carl, true, Names.ACCOUNT), "carl")
viewerAdmin = false
carl.disguised = nil
eq("not disguised", Names.isDisguised(carl), false)
eq("character: admin label", Names.admin(carl), "Carl Cole (carl_acct)")
eq("account: admin label", Names.admin(carl, Names.ACCOUNT), "carl (carl_acct)")

-- Check Stats submenu in character mode
statsAllowed = true
ctx = vanillaMenu(carl, bx, by - 20)
onFill(0, ctx, {}, false)
eq("character: stats submenu", ctx.options[3].subMenu.options[2].name, "Carl Cole (carl_acct)")
statsAllowed = false

-- Chat names: Fungal RP Chat's profile, else the character name
setMode(2)
eq("chat: without Fungal RP Chat", Names.player(carl, true), "Carl Cole")
FungalRPChat = { Profiles = { name = function(u) return u == "carl_acct" and "Doc Cole" or "?" end } }
eq("chat: profile name", Names.player(carl, true), "Doc Cole")
carl.disguised = true
eq("chat: disguised", Names.player(carl, true), DISGUISED)
eq("chat: admin", Names.admin(carl), "Doc Cole (carl_acct)")
carl.disguised = nil
FungalRPChat.Profiles.name = function() return "" end
eq("chat: empty profile falls back", Names.player(carl, true), "Carl Cole")
FungalRPChat = nil

-- Single player near the click: vanilla's options kept, name switched in place
setMode(1)
others = { bob }
ctx = vanillaMenu(bob, bx, by - 20)
onFill(0, ctx, {}, false)
eq("relabel: flat trade", names(ctx), "Walk to | ContextMenu_Medical_Check | ContextMenu_Trade:Bob Baker | Sit on ground")
eq("relabel: handler kept", ctx.options[3].param1 == ISWorldObjectContextMenu.onTrade and ctx.options[3].param4 == bob, true)

-- Another mod's text is left alone
ctx = vanillaMenu(bob, bx, by - 20)
ctx.options[3].name = "Barter with bob"
onFill(0, ctx, {}, false)
eq("relabel: other mod's text kept", ctx.options[3].name, "Barter with bob")

-- Greyed-out tooltip switched too
ctx = vanillaMenu(bob, bx, by - 20)
ctx.options[3].toolTip = { description = "ContextMenu_GetCloserToTrade:bob" }
bob.x = 13.5
onFill(0, ctx, {}, false)
bob.x = 11
eq("relabel: tooltip", ctx.options[3].toolTip.description, "ContextMenu_GetCloserToTrade:Bob Baker")

-- Account mode keeps vanilla's text
setMode(3)
ctx = vanillaMenu(bob, bx, by - 20)
onFill(0, ctx, {}, false)
eq("account: flat trade untouched", ctx.options[3].name, "ContextMenu_Trade:bob")

-- Wake up in character mode
setMode(1)
debugMode = true
bob.asleep = true
eq("character: wake flat label", PTS.Targets.ACTIONS[2].flatLabel(bob), "ContextMenu_Wake_Other:Bob Baker")
debugMode = false
bob.asleep = false

print(fails == 0 and "\nall passed" or ("\n" .. fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
