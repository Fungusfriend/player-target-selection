-- NOT licensed under the GPL, unlike the rest of this mod. This file ports Java code from Project Zomboid
-- (ISWorldObjectContextMenuLogic: clickedPlayerConditionsCheck, doClickedPlayerMenu; MedicalRequests.isCheckForbidden),
-- which is Copyright (C) The Indie Stone. Lua port: 2026 Fungusfriend.
--
-- Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by
-- combining it with this file (or a modified version of it), containing parts covered by the terms of Project
-- Zomboid's licence, the licensors of this mod grant you additional permission to convey the resulting work.

-- Which players a right-click could mean, and the vanilla rules for each player option.
--
-- Vanilla (Java ISWorldObjectContextMenuLogic.fetch, build 42) stores one fetch.clickedPlayer: every other
-- IsoPlayer found under the click overwrites it, so in a crowd only the last one gets options.
-- doClickedPlayerMenu then adds Medical Check, Wake up, Check Stats, and Trade for that one player.
-- The rules below are ported from doClickedPlayerMenu and MedicalRequests.isCheckForbidden. After a game
-- update, diff those in the bytecode dump.

require "PlayerTargetSelection/Core"
require "PlayerTargetSelection/Names"
local PTS = PlayerTargetSelection
local Names = PTS.Names

local Targets = {}
PTS.Targets = Targets

-- Vanilla's clickedPlayerConditionsCheck: not an animal (IsoAnimal extends IsoPlayer), and not invisible
-- unless the viewer's role can see invisible players.
function Targets.canSee(me, other)
    if other:isAnimal() then return false end
    if not other:isInvisible() then return true end
    local role = me:getRole()
    return role ~= nil and role:hasCapability(Capability.SeesInvisiblePlayers)
end

-- Trade and Medical Check both need the other player within 2 tiles on x and y.
-- MedicalRequests.isCheckForbidden also needs less than one floor between them; Trade doesn't check z.
local function within2(me, other)
    return math.abs(other:getX() - me:getX()) <= 2 and math.abs(other:getY() - me:getY()) <= 2
end

function Targets.medicalForbidden(me, other)
    return not within2(me, other) or math.abs(other:getZ() - me:getZ()) >= 1
end

local function tradingUIOpen(me)
    if not ISTradingUI or not ISTradingUI.GetUIForPlayer then return false end
    local ui = ISTradingUI.GetUIForPlayer(me)
    return ui ~= nil and ui:isVisible()
end

-- One entry per vanilla option, in vanilla's order. handler() is looked up when the menu is built, so other
-- mods' wrappers of these functions still run. Each option calls handler(worldobjects, me, other).
--   show(me, other)  -> whether vanilla would offer it for this player
--   blocked(me, other, mode) -> tooltip text when it's offered but greyed out, else nil
--   flatLabel(other, mode) -> vanilla's text for the single-player option
--   parentLabel()    -> text of the submenu's parent option
--   itemLabel(other, mode) -> text of the player's entry in the submenu
-- Player names come from Names.lua; mode (Names.CHARACTER / CHAT / ACCOUNT) defaults to the sandbox option.
-- With Names.ACCOUNT the texts are vanilla's: the second argument of Names.player says whether vanilla uses
-- the disguised name there. Submenu entries for Trade and Medical Check use the disguised name, as vanilla's
-- "Trade with %1" does, so the menu doesn't reveal who is behind a mask.
Targets.ACTIONS = {
    {
        id = "medical",
        handler = function() return ISWorldObjectContextMenu.onMedicalCheck end,
        show = function(me, other)
            return not me:hasTrait(CharacterTrait.HEMOPHOBIC) and Targets.canSee(me, other)
        end,
        blocked = function(me, other, mode)
            if Targets.medicalForbidden(me, other) then
                return getText("ContextMenu_GetCloser", Names.player(other, false, mode))
            end
        end,
        flatLabel = function() return getText("ContextMenu_Medical_Check") end,
        parentLabel = function() return getText("ContextMenu_Medical_Check") end,
        itemLabel = function(other, mode) return Names.player(other, true, mode) end,
    },
    {
        id = "wake",
        handler = function() return ISWorldObjectContextMenu.onWakeOther end,
        -- Vanilla checks Core.debug: debug mode only.
        show = function(me, other) return other:isAsleep() and isDebugEnabled() end,
        flatLabel = function(other, mode)
            return getText("ContextMenu_Wake_Other", Names.player(other, false, mode))
        end,
        parentLabel = function() return getText("ContextMenu_PlayerTargetSelection_WakeUp") end,
        itemLabel = function(other, mode) return Names.player(other, false, mode) end,
    },
    {
        id = "stats",
        handler = function() return ISWorldObjectContextMenu.onCheckStats end,
        show = function(me, other)
            return isClient() and Targets.canSee(me, other) and canSeePlayerStats()
        end,
        -- Vanilla's text is a literal, not a translation key.
        flatLabel = function() return "Check Stats" end,
        parentLabel = function() return "Check Stats" end,
        itemLabel = Names.admin,
    },
    {
        id = "trade",
        handler = function() return ISWorldObjectContextMenu.onTrade end,
        show = function(me, other)
            return not other:isAsleep() and Targets.canSee(me, other) and isClient() and not tradingUIOpen(me)
        end,
        blocked = function(me, other, mode)
            if not within2(me, other) then
                return getText("ContextMenu_GetCloserToTrade", Names.player(other, true, mode))
            end
        end,
        flatLabel = function(other, mode)
            return getText("ContextMenu_Trade", Names.player(other, true, mode))
        end,
        parentLabel = function() return getText("ContextMenu_PlayerTargetSelection_Trade") end,
        itemLabel = function(other, mode) return Names.player(other, true, mode) end,
    },
}

-- Distance from point (px, py) to the segment (ax, ay)-(bx, by).
function Targets.distToSegment(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local t = 0
    if len2 > 0 then
        t = ((px - ax) * dx + (py - ay) * dy) / len2
        if t < 0 then t = 0 elseif t > 1 then t = 1 end
    end
    local cx, cy = ax + t * dx - px, ay + t * dy - py
    return math.sqrt(cx * cx + cy * cy)
end

-- Screen distance from the click to the player's body (a line from feet to head), or nil when the click
-- is too far away. Units: screen pixels.
function Targets.screenDistance(playerNum, other, sx, sy)
    local x, y, z = other:getX(), other:getY(), other:getZ()
    local fx, fy = isoToScreenX(playerNum, x, y, z), isoToScreenY(playerNum, x, y, z)
    local hz = z + PTS.HIT.bodyHeightZ
    local hx, hy = isoToScreenX(playerNum, x, y, hz), isoToScreenY(playerNum, x, y, hz)
    -- One tile step along iso x moves half a tile's width on screen.
    local unit = math.abs(isoToScreenX(playerNum, x + 1, y, z) - fx)
    local reach = (PTS.HIT.bodyHalfWidth + PTS.HIT.margin) * unit
    local d = Targets.distToSegment(sx, sy, fx, fy, hx, hy)
    if d <= reach then return d end
    return nil
end

local function usingJoypad(playerNum)
    return JoypadState and JoypadState.players and JoypadState.players[playerNum + 1] ~= nil
end

-- Players the right-click could mean, nearest to the click first.
--   vanillaPick: the player vanilla chose (fetch.clickedPlayer), always kept if eligible.
--   worldobjects: the objects vanilla got from the click; IsoPlayers among them are kept.
--   sx, sy: click position on screen; players whose body is near it are added (mouse only).
function Targets.collect(playerNum, me, vanillaPick, worldobjects, sx, sy)
    local seen, found = {}, {}
    local function eligible(p)
        if not p or seen[p] or p == me then return false end
        if not instanceof(p, "IsoPlayer") or p:isAnimal() or p:isDead() then return false end
        return p:getCurrentSquare() ~= nil
    end
    -- dist nil: kept, but outside the hit area (sorts last).
    local function add(p, dist)
        seen[p] = true
        found[#found + 1] = { player = p, dist = dist }
    end
    local function distOf(p)
        if sx and sy then return Targets.screenDistance(playerNum, p, sx, sy) end
        return nil
    end

    -- Vanilla already filtered these by what the click hit.
    if eligible(vanillaPick) then add(vanillaPick, distOf(vanillaPick)) end
    for _, obj in ipairs(worldobjects or {}) do
        if eligible(obj) then add(obj, distOf(obj)) end
    end

    if sx and sy and not usingJoypad(playerNum) then
        local pool = {}
        for i = 0, getNumActivePlayers() - 1 do
            pool[#pool + 1] = getSpecificPlayer(i)
        end
        if isClient() then
            local online = getOnlinePlayers()
            for i = 0, online:size() - 1 do
                pool[#pool + 1] = online:get(i)
            end
        end
        for _, p in ipairs(pool) do
            -- Only players this player can see now, so the list never names someone hidden behind a wall.
            if eligible(p) and p:getCurrentSquare():isCanSee(playerNum) then
                local d = Targets.screenDistance(playerNum, p, sx, sy)
                if d then add(p, d) end
            end
        end
    end

    table.sort(found, function(a, b)
        local da, db = a.dist or 1e30, b.dist or 1e30
        if da ~= db then return da < db end
        return tostring(Names.player(a.player, true)) < tostring(Names.player(b.player, true))
    end)
    local list = {}
    for i, e in ipairs(found) do list[i] = e.player end
    return list
end

return Targets
