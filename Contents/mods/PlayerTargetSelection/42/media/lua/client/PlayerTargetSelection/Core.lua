-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Shared namespace and tuning for Player Target Selection.

PlayerTargetSelection = PlayerTargetSelection or {}
local PTS = PlayerTargetSelection

PTS.VERSION = "0.1.0"

-- Set to false from another mod to leave vanilla's player options alone.
if PTS.enabled == nil then
    PTS.enabled = true
end

-- With one eligible player, keep vanilla's flat option ("Trade with Bob") instead of a one-entry submenu.
-- The option still outlines the player on hover. Set to true to always use a submenu.
if PTS.alwaysSubmenu == nil then
    PTS.alwaysSubmenu = false
end

-- Screen-space hit test for "near the click" (mouse only). Units are the screen width of half a tile at
-- the current zoom, so the test scales with zoom and tile size.
--   bodyHeightZ: character height in floor levels (feet at z, head at z + bodyHeightZ).
--   bodyHalfWidth: half the character's width.
--   margin: how far outside the body a click still counts. Raise it to catch more of a crowd.
PTS.HIT = {
    bodyHeightZ = 0.7,
    bodyHalfWidth = 0.4,
    margin = 1.0,
}

function PTS.info(fmt, ...)
    print("[PlayerTargetSelection] " .. string.format(fmt, ...))
end

-- Printed only in debug mode (-debug).
function PTS.log(fmt, ...)
    if isDebugEnabled() then
        PTS.info(fmt, ...)
    end
end

return PTS
