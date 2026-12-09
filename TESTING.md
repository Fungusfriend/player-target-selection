# Testing Player Target Selection

## Offline tests

```powershell
.\tests\run-tests.ps1
```

They cover the menu rewrite (vanilla options found, removed and replaced in place, ids renumbered), each option's
rules (invisible, animal, Hemophobic, Check Stats, disguise, trade distance, debug-only Wake up), the screen hit test,
and the hover outline's tick refresh, with the game API stubbed out. They don't prove the game calls behave as
expected: that's what the in-game cases are for.

## Setup

Follow [`MP-TWO-CLIENTS.md`](https://github.com/Fungusfriend/pz-tools/blob/main/docs/MP-TWO-CLIENTS.md) in
[pz-tools](https://github.com/Fungusfriend/pz-tools). For this mod:

- Deploy with pz-tools' [`Deploy-PzMods.ps1`](https://github.com/Fungusfriend/pz-tools/blob/main/scripts/Deploy-PzMods.ps1):
  `Deploy-PzMods.ps1 player-target-selection -NoSteam`, then restart whatever was running.
- Server `servertest.ini`: `Mods=PlayerTargetSelection`.
- **A (`admin`) is the viewer** (right-clicks), **B (`tester2`) and C are the targets.** Cases marked **3** need a third
  client, which `MP-TWO-CLIENTS.md` doesn't cover yet; the rest work with two.
- Debug logging: start A with `-debug` to see `[PlayerTargetSelection] player 0: N nearby players, replaced M vanilla
  options` in A's `console.txt` each time the mod changes a menu.

## In-game cases

| # | Clients | Case | Pass |
|---|---|---|---|
| 1 | 2 | **Single player, vanilla look.** A right-clicks on B, standing next to B. Menu shows `Medical Check` and `Trade with tester2` as flat options, in vanilla's place. | [ ] |
| 2 | 2 | **Hover outline.** Hover `Trade with tester2`: B gets the same outline as a world item hovered in the inventory. Move off the option: outline goes. Close the menu with the option still hovered (Esc or click elsewhere): outline goes. No flicker while hovered. | [ ] |
| 3 | 2 | **Click near, not on.** A right-clicks the floor half a tile beside B (not on B's sprite). Vanilla gives no player options here; the mod adds them for B. A click 3+ tiles from B adds nothing. Tune `HIT.margin` if too tight or too loose. | [ ] |
| 4 | 2 | **Options work.** From the mod's options: Trade opens the trade request on B; Medical Check sends the request to B and, once accepted, A walks over and checks. | [ ] |
| 5 | 2 | **Too far.** B 3 tiles from A. Trade and Medical Check greyed out, tooltips `You need to get closer to ...`. | [ ] |
| 6 | 2 | **Check Stats.** A (admin) sees `Check Stats`; it opens B's stats. B right-clicking A doesn't see it. | [ ] |
| 7 | 2 | **Invisible.** A (admin) types `/invisible`. B right-clicks where A stands: no options for A. A still gets options on B. | [ ] |
| 8 | 2 | **Trade window open.** While A has a trade window open, A's right-click menu shows vanilla's "can't right-click while trading" text only (vanilla returns before the mod runs). | [ ] |
| 9 | 3 | **Crowd.** B and C on the same tile or adjacent. A right-clicks between them. `Medical Check` and `Trade` are submenus listing both, nearest to the click first. `Check Stats` is a submenu for A as admin. | [ ] |
| 10 | 3 | **Crowd outline.** Hover each name in a submenu: only that character is outlined. Moving between names moves the outline. | [ ] |
| 11 | 3 | **Right target.** In the crowd, pick each name in the Trade submenu: the request goes to that player. Same for Medical Check. | [ ] |
| 12 | 3 | **Mixed distance.** B next to A, C 3 tiles away, A clicks between them: in the Trade submenu, C is greyed out with the tooltip, B isn't. | [ ] |
| 13 | 2 | **Wake up (debug).** Server and A in debug mode, B asleep. A right-clicks B: `Wake up tester2` works. Without debug mode it isn't offered (vanilla). | [ ] |
| 14 | 2 | **Joypad.** If a controller is available: A's joypad context menu on B shows the options; navigating to them outlines B. | [ ] |
| 15 | 2 | **No errors.** Search A's `console.txt` for `PlayerTargetSelection`, `ERROR` and `tried to call nil`. | [ ] |

If case 2 flickers, the outline isn't surviving to the frame's render: move the refresh in `Highlight.lua` from
`OnTick` to `OnPreUIDraw` and retest.

## Results

| Build | Date | Pass / fail | Notes |
|---|---|---|---|
| | | | |

## Known limits

- Only vanilla's four player options are grouped. Options other mods add for a player are left as they are.
- Players on another floor are found only if vanilla's click picked them.
- The hit area is a fixed screen-space capsule around each body; very tall or prone characters may need a larger
  `HIT.margin`.
