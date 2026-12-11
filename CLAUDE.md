# Player Target Selection

## Scope
- Groups vanilla's player-targeted world right-click options (Medical Check, Wake up, Check Stats, Trade) into
  per-option submenus listing nearby players, and outlines the hovered player.
- Client-only. Don't change what an option does: call vanilla's handlers with vanilla's arguments.
- Rules per option are a port of Java `ISWorldObjectContextMenuLogic.doClickedPlayerMenu` and
  `MedicalRequests.isCheckForbidden` (see `Targets.lua`). After a game update, diff those in the bytecode dump.
- License: GPL-3.0-or-later, except `Targets.lua` (ported game code, The Indie Stone's; see README License). New code
  ported from the game goes in `Targets.lua` or another file headed the same way, never in a GPL file.
- Player names: `Names.lua`, chosen by sandbox option `NameShown` (character, Fungal RP Chat, account; character by
  default). Chat names come from `FungalRPChat.Profiles.name(username)`, an optional soft dependency (no `require=`);
  if that API changes, chat names fall back to character names. A disguise always wins over a character or chat name.
  After a game update, check that `IsoPlayer.getDisguisedDisplayName` still returns `IGUI_Disguised_Player_Name`
  for a disguised player, except to viewers who can see player stats (`Names.isDisguised` relies on it; don't
  compare it with `getDisplayName`, which returns the same text, or "" with `HideDisguisedUserName`), and check
  `SurvivorDesc.getForename` / `getSurname`.
- Character outlines are cleared every frame by `IsoMovingObject.renderlast`; `Highlight.lua` sets them again on
  `OnTick`, as vanilla's `DebugContextMenu.onTick` does.

## Testing
- `tests/run-tests.ps1` runs the offline tests (LuaJIT with stubs for the game API).
- In-game checks are in `TESTING.md`. Most need two or three clients; see `pz-tools\docs\MP-TWO-CLIENTS.md`.
