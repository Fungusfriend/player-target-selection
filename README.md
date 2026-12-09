# Player Target Selection

Project Zomboid (Build 42) client mod. When players stand close together, right-click options that target a player
open a submenu listing every player near the click. Hovering a name outlines that character, the same way a world item
is outlined when you hover it in the inventory.

## The problem

Vanilla builds the world right-click menu in Java (`ISWorldObjectContextMenuLogic`, build 42). Its `fetch` step stores a
single `fetch.clickedPlayer`; every other player found under the click overwrites it. So in a crowd only one player gets
options, and which one depends on exactly where you clicked.

## What it changes

Options that target another player (all from `doClickedPlayerMenu`):

| Option | Vanilla shows it when | Submenu entry name |
|---|---|---|
| Medical Check | you aren't Hemophobic; greyed out beyond 2 tiles or a floor apart | disguised name |
| Wake up | debug mode only, target asleep | display name |
| Check Stats | multiplayer, your role can see player stats (admins) | display name (account name) |
| Trade | multiplayer, target awake, no trade window open; greyed out beyond 2 tiles | disguised name |

After vanilla fills the menu (`OnFillWorldObjectContextMenu`), the mod:

1. Finds the players the click could mean: vanilla's pick, any player in the clicked objects, and (mouse only) any
   visible player whose body on screen is within a short distance of the click. Nearest first.
2. Removes vanilla's player options and adds them back in the same place: a submenu of players when two or more
   qualify, vanilla's flat option when one does. Same handlers, same rules, same tooltips.
3. Outlines the hovered option's player with the world item highlight colour.

With one player near the click and vanilla's options already pointing at them, the menu is left as is (plus the hover
outline).

## For other mods

```lua
PlayerTargetSelection.enabled = false        -- leave vanilla's player options alone
PlayerTargetSelection.alwaysSubmenu = true   -- use a submenu even for one player
PlayerTargetSelection.HIT.margin = 1.5       -- catch players further from the click (half-tile units)
```

The handlers are looked up when the menu is built, so wrapping `ISWorldObjectContextMenu.onTrade` etc. still works.

## Layout

| File | What it does |
|---|---|
| `Core.lua` | Namespace, flags, hit-test tuning, logging (`log` only with `-debug`). |
| `Targets.lua` | Port of vanilla's rules per option; finds and sorts players near the click. |
| `Highlight.lua` | Hover outline, set again every tick while the option is highlighted. |
| `Menu.lua` | Removes vanilla's options and adds the grouped ones. |

## Testing

See [TESTING.md](TESTING.md). Offline tests: `.\tests\run-tests.ps1` (needs LuaJIT).

## Contributing

Bug reports, fixes and translations are welcome: see the shared
[contributing guide](https://github.com/Fungusfriend/pz-tools/blob/main/CONTRIBUTING.md) in pz-tools.
Every commit needs a DCO sign-off (`git commit -s`), and AI-generated parts must be disclosed in the pull request.

## License

Copyright (C) 2026 Fungusfriend. Licensed under the GNU General Public License v3.0 or later (GPL-3.0-or-later):
see [LICENSE](LICENSE). A copy ships with the mod in `Contents/mods/PlayerTargetSelection/LICENSE`.

### Exception: code ported from the game

`Targets.lua` ports Java code from Project Zomboid (`ISWorldObjectContextMenuLogic` player menu rules and
`MedicalRequests.isCheckForbidden`), which belongs to The Indie Stone. That file is not licensed under the GPL; its
header says so.

Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by combining it
with `Targets.lua` (or a modified version of it), containing parts covered by the terms of Project Zomboid's licence,
the licensors of this mod grant you additional permission to convey the resulting work.
