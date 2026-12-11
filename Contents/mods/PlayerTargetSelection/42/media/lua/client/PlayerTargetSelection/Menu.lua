-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Replaces vanilla's player options in the world right-click menu.
--
-- Vanilla adds Medical Check / Wake up / Check Stats / Trade for one player (see Targets.lua). After vanilla
-- has filled the menu, this removes those options and adds them back in the same place for every player near
-- the click: a submenu listing the players when two or more qualify, else vanilla's flat option. Each
-- player's option outlines that character while hovered. Players are named as the sandbox option
-- NameShown says (Names.lua).

require "PlayerTargetSelection/Core"
require "PlayerTargetSelection/Names"
require "PlayerTargetSelection/Targets"
require "PlayerTargetSelection/Highlight"
local PTS = PlayerTargetSelection
local Names = PTS.Names
local Targets = PTS.Targets
local Highlight = PTS.Highlight

local Menu = {}
PTS.Menu = Menu

local function renumber(menu)
    for i, opt in ipairs(menu.options) do opt.id = i end
end

local function refreshSize(menu)
    menu:calcHeight()
    menu:setWidth(menu:calcWidth())
end

-- Removes the option at index i (1-based), returning it to the menu's pool like removeOptionByName does.
function Menu.removeAt(menu, i)
    local opt = table.remove(menu.options, i)
    table.insert(menu.optionPool, opt)
    menu.numOptions = menu.numOptions - 1
    renumber(menu)
end

-- Moves the last option to index i (1-based). Returns the option.
function Menu.moveLastTo(menu, i)
    local n = #menu.options
    if i == nil or i >= n then return menu.options[n] end
    local opt = table.remove(menu.options, n)
    table.insert(menu.options, i, opt)
    renumber(menu)
    return opt
end

-- Indexes of vanilla's player options, highest first, and the player vanilla used.
-- Java adds them with ISContextMenuWrapper.addGetUpOption, which stores param1 = handler,
-- param2 = worldobjects, param3 = the local player, param4 = the clicked player (same layout as Lua's
-- addGetUpOption). Match on the handler and the local player rather than onSelect: the wrapper reads
-- onGetUpAndThen with rawget, so don't rely on its value.
function Menu.findVanilla(menu, me)
    local handlers = {}
    for _, action in ipairs(Targets.ACTIONS) do
        local fn = action.handler()
        if fn then handlers[fn] = true end
    end
    local found, pick = {}, nil
    for i = #menu.options, 1, -1 do
        local opt = menu.options[i]
        if opt.param1 and handlers[opt.param1] and opt.param3 == me then
            found[#found + 1] = i
            pick = pick or opt.param4
        end
    end
    return found, pick
end

-- Vanilla's own options for one player, kept: switch the player's name in their text and greyed-out
-- tooltip to the name the sandbox option picks. Only text still equal to vanilla's is changed, so another
-- mod's edits to it stay.
function Menu.relabel(opt, me, other)
    local mode = Names.mode()
    if mode == Names.ACCOUNT then return end
    for _, action in ipairs(Targets.ACTIONS) do
        if opt.param1 == action.handler() then
            if opt.name == action.flatLabel(other, Names.ACCOUNT) then
                opt.name = action.flatLabel(other, mode)
            end
            local tip = opt.toolTip
            local old = action.blocked and action.blocked(me, other, Names.ACCOUNT)
            if old and type(tip) == "table" and tip.description == old then
                tip.description = action.blocked(me, other, mode)
            end
            return
        end
    end
end

local function addTargetOption(menu, action, label, worldobjects, me, other)
    local opt = menu:addGetUpOption(label, worldobjects, action.handler(), me, other)
    local reason = action.blocked and action.blocked(me, other)
    if reason then
        opt.notAvailable = true
        local tooltip = ISWorldObjectContextMenu.addToolTip()
        tooltip.description = reason
        opt.toolTip = tooltip
    end
    Highlight.initOption(opt, other)
    return opt
end

-- Adds one action's options at index insertAt (nil: append). Returns the next free index.
local function addAction(context, action, players, worldobjects, me, insertAt)
    local eligible = {}
    for _, p in ipairs(players) do
        if action.show(me, p) then eligible[#eligible + 1] = p end
    end
    if #eligible == 0 then return insertAt end

    if #eligible == 1 and not PTS.alwaysSubmenu then
        addTargetOption(context, action, action.flatLabel(eligible[1]), worldobjects, me, eligible[1])
    else
        local parent = context:addOption(action.parentLabel(), worldobjects, nil)
        local sub = ISContextMenu:getNew(context)
        context:addSubMenu(parent, sub)
        for _, p in ipairs(eligible) do
            addTargetOption(sub, action, action.itemLabel(p), worldobjects, me, p)
        end
    end
    Menu.moveLastTo(context, insertAt)
    return insertAt and insertAt + 1
end

-- OnFillWorldObjectContextMenu handler.
function Menu.onFill(playerNum, context, worldobjects, test)
    if test or not PTS.enabled then return end
    local me = getSpecificPlayer(playerNum)
    if not me then return end

    local vanillaIdx, vanillaPick = Menu.findVanilla(context, me)
    vanillaPick = vanillaPick or ISWorldObjectContextMenu.fetchVars.clickedPlayer

    local players = Targets.collect(playerNum, me, vanillaPick, worldobjects, context.requestX, context.requestY)
    if #players == 0 then return end
    -- Nothing to regroup: vanilla's options already cover the only player, so keep them (and any other
    -- mod's edits to them). Still add the hover outline and switch the name.
    if #players == 1 and #vanillaIdx > 0 and players[1] == vanillaPick and not PTS.alwaysSubmenu then
        for _, i in ipairs(vanillaIdx) do
            Highlight.initOption(context.options[i], vanillaPick)
            Menu.relabel(context.options[i], me, vanillaPick)
        end
        refreshSize(context)
        return
    end

    -- Indexes are highest first, so removing in order keeps the others valid.
    local insertAt = nil
    for _, i in ipairs(vanillaIdx) do
        Menu.removeAt(context, i)
        insertAt = i
    end

    for _, action in ipairs(Targets.ACTIONS) do
        insertAt = addAction(context, action, players, worldobjects, me, insertAt)
    end
    refreshSize(context)
    PTS.log("player %d: %d nearby players, replaced %d vanilla options", playerNum, #players, #vanillaIdx)
end

Events.OnFillWorldObjectContextMenu.Add(Menu.onFill)

return Menu
