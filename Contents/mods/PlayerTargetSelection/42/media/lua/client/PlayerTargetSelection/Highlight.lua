-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Outlines the player a menu option targets while the mouse (or joypad focus) is on that option, with the
-- same colour and outline vanilla uses for a world item hovered in the inventory or a context menu.
--
-- A character's outline doesn't stay on by itself: IsoMovingObject.renderlast clears it every frame unless
-- it was set during that frame's UI update or render. So, like vanilla's debug menu
-- (DebugContextMenu.onTick), set it again every tick while the option stays highlighted.

require "PlayerTargetSelection/Core"
local PTS = PlayerTargetSelection

local Highlight = {}
PTS.Highlight = Highlight

-- playerNum -> { target = IsoPlayer, menu = ISContextMenu }
Highlight.active = {}

local function apply(playerNum, target, on)
    target:setHighlighted(playerNum, on, false)
    target:setOutlineHighlight(playerNum, on)
    if on then
        local color = getCore():getWorldItemHighlightColor()
        target:setHighlightColor(playerNum, color)
        target:setOutlineHighlightCol(playerNum, color)
    end
end

function Highlight.clear(playerNum)
    local entry = Highlight.active[playerNum]
    if not entry then return end
    Highlight.active[playerNum] = nil
    apply(playerNum, entry.target, false)
end

function Highlight.set(playerNum, target, menu)
    local entry = Highlight.active[playerNum]
    if entry and entry.target ~= target then
        Highlight.clear(playerNum)
    end
    Highlight.active[playerNum] = { target = target, menu = menu }
    apply(playerNum, target, true)
end

-- ISContextMenu calls option:onHighlight(menu, isHighlighted, unpack(option.onHighlightParams)).
local function onHighlight(_option, menu, isHighlighted, target)
    local playerNum = menu.player
    if isHighlighted then
        Highlight.set(playerNum, target, menu)
    else
        local entry = Highlight.active[playerNum]
        if entry and entry.target == target then
            Highlight.clear(playerNum)
        end
    end
end

function Highlight.initOption(option, target)
    option.onHighlightParams = { target }
    option.onHighlight = onHighlight
end

local function onTick()
    for playerNum, entry in pairs(Highlight.active) do
        -- Stop once the menu holding the option has closed, even if no un-highlight call came.
        if entry.menu:getIsVisible() and entry.menu.highlightedOption ~= nil then
            apply(playerNum, entry.target, true)
        else
            Highlight.clear(playerNum)
        end
    end
end

Events.OnTick.Add(onTick)

return Highlight
