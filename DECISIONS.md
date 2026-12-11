# Decisions

Why Player Target Selection is the way it is: the reason, what was rejected, and who decided. What the mod does is in
the README. Decisions that apply to every Fungusfriend mod (licensing, layout, testing) are in
[pz-tools `DECISIONS.md`](https://github.com/Fungusfriend/pz-tools/blob/main/DECISIONS.md).

One entry per decision. Add new entries at the end. When a decision changes, add a new entry and mark the old one
superseded rather than editing it. "By" is "Fungusfriend" for Fungusfriend's own instructions, and "Claude, accepted
by Fungusfriend" when Claude Code proposed it and Fungusfriend agreed. Entries up to 2026-12-08 were backfilled from a
review of the work sessions; where the review gave no date, the range of possible dates is shown.

A superseded entry gets a strikethrough on its heading and, as its first line, a **Status:** line saying when and by
what it was superseded, with a link. Don't otherwise change the heading: GitHub builds the anchor from the heading
text, so an emoji or added word would break links to the entry.

```markdown
### ~~Old decision~~

- **Status:** ❌ Superseded 2026-12-08 by [New decision](#new-decision).
- **Date:** ...
```

---

### Submenus listing nearby players

- **Date:** 2026-12-07
- **Decision:** Context menu options that target a player become submenus listing nearby players.
- **Reason:** It's difficult in the vanilla game to target the desired player when many players are standing close
  together.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Hovering a name outlines the player

- **Date:** Not recorded (2026-12-07 to 2026-12-08)
- **Decision:** Hovering a name in the submenu outlines that player, the way the inventory highlights an item.
- **Reason:** The menu lists account names, not character names, so it can be unclear which character is the one you
  want. Highlighting them can help.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Options covered

- **Date:** Not recorded (2026-12-07 to 2026-12-08)
- **Decision:** The mod covers Medical Check, Wake up, Check Stats and Trade. Wake up is debug-only in vanilla; Claude
  found it.
- **Reason:** Any option that targets a player should be covered.
- **Rejected:** None recorded.
- **By:** Fungusfriend (Wake up: Claude, accepted by Fungusfriend)

### Client-only, calling vanilla's handlers

- **Date:** Not recorded (2026-12-07 to 2026-12-08)
- **Decision:** The mod is client-only. Each submenu entry calls vanilla's handler with vanilla's arguments.
- **Reason:** It's best not to overwrite anything that doesn't need to be overwritten.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Targets.lua is not GPL

- **Date:** 2026-12-08
- **Decision:** `Targets.lua` (ported from vanilla's `doClickedPlayerMenu` and `MedicalRequests.isCheckForbidden`) is
  (C) The Indie Stone, not GPL, with a GPLv3 section 7 additional permission in its header and the README.
- **Reason:** It is ported game code. See "Ported game code is not GPL" in pz-tools.
- **Rejected:** Keeping it under the GPL.
- **By:** Claude found it, Fungusfriend chose the same treatment as `chat-bubble-fix` `Text.lua`
