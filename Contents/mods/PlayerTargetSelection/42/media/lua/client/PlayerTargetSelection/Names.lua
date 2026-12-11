-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Which name the menus show for a player: the character's name (default), the Fungal RP Chat name, or the
-- name vanilla shows (the account name in multiplayer). Sandbox option PlayerTargetSelection.NameShown.
--
-- A disguise always wins over a character or chat name: when vanilla hides the player's name behind a disguise
-- (Names.isDisguised), the menu shows vanilla's disguised text, so the name can't reveal who is behind the mask. Account names follow vanilla exactly (Targets.lua says where vanilla disguises).
-- Check Stats is an admin tool: it shows the name undisguised, plus the account name when it differs.

require "PlayerTargetSelection/Core"
local PTS = PlayerTargetSelection

local Names = {}
PTS.Names = Names

Names.CHARACTER, Names.CHAT, Names.ACCOUNT = "character", "chat", "account"
-- Sandbox enum value (1-based) -> mode.
Names.MODES = { Names.CHARACTER, Names.CHAT, Names.ACCOUNT }

-- Mode from the sandbox option; character names when it's missing (e.g. a save from before the option).
function Names.mode()
    local sv = SandboxVars and SandboxVars.PlayerTargetSelection
    return (sv and Names.MODES[sv.NameShown]) or Names.CHARACTER
end

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- "Forename Surname" from the character's descriptor, or nil if it has none.
function Names.character(p)
    local d = p:getDescriptor()
    if d == nil then return nil end
    local n = trim(tostring(d:getForename() or "") .. " " .. tostring(d:getSurname() or ""))
    if n == "" then return nil end
    return n
end

-- Fungal RP Chat name, or nil without that mod. Its Profiles.name falls back to the character name.
function Names.chat(p)
    local frpc = FungalRPChat
    local profiles = frpc and frpc.Profiles
    local user = p:getUsername()
    if not (profiles and profiles.name and user and user ~= "") then return nil end
    local n = profiles.name(user)
    if type(n) ~= "string" or n == "" then return nil end
    return n
end

-- The chosen name, never disguised. Falls back to the character name, then vanilla's display name.
function Names.real(p, mode)
    mode = mode or Names.mode()
    if mode == Names.ACCOUNT then return p:getDisplayName() end
    if mode == Names.CHAT then
        local n = Names.chat(p)
        if n then return n end
    end
    return Names.character(p) or p:getDisplayName()
end

-- Whether vanilla hides this player's name from the local player behind a disguise.
-- getDisplayName and getDisguisedDisplayName read the same cached name, and both already swap in the
-- disguise (IsoPlayer.getUsername(Boolean, Boolean), build 26486631), so comparing them doesn't work. Vanilla
-- shows a disguised player as IGUI_Disguised_Player_Name, except to viewers whose role can see player stats,
-- who get the real name: so the player is disguised for us when that text is what vanilla shows.
-- getDisguisedDisplayName runs first: building the cached name updates isDisguised().
function Names.isDisguised(p)
    local shown = p:getDisguisedDisplayName()
    return p:isDisguised() and shown == getText("IGUI_Disguised_Player_Name")
end

-- Name for a player in a menu label or tooltip.
--   vanillaDisguised: whether vanilla's text at this spot uses getDisguisedDisplayName. Only account mode
--   follows it; character and chat names are always hidden behind a disguise.
--   mode: defaults to the sandbox option.
function Names.player(p, vanillaDisguised, mode)
    mode = mode or Names.mode()
    if mode == Names.ACCOUNT then
        if vanillaDisguised then return p:getDisguisedDisplayName() end
        return p:getDisplayName()
    end
    if Names.isDisguised(p) then return p:getDisguisedDisplayName() end
    return Names.real(p, mode)
end

-- Check Stats entry: the chosen name undisguised, then the account name when it differs.
function Names.admin(p, mode)
    local shown, user = Names.real(p, mode), p:getUsername()
    if user and user ~= "" and user ~= shown then
        return shown .. " (" .. user .. ")"
    end
    return shown
end

return Names
