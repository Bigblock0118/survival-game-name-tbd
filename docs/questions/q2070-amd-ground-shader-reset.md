# Questions 2070 to 2072: the ground shader and AMD driver resets

Nothing here waits on an answer; issue #1225 is closed.

Raised by Kyle's crashes on 2026-12-21 and 2026-12-22 (AMD Radeon RX 5600 XT, driver 32.0.21045.35002): every build since PR 407 (diagonal paths) reset his graphics driver one to four minutes after a world loaded.
Swapping files one at a time on his PC narrowed it to the new `fragment()` code in `scripts/world/blocks.gdshader`; the fix rewrites that code with selects and is recorded in `docs/design/plants-and-trails.md`.
The exact construct the driver fails on is not known: the layers and shifts were all valid, and a first rewrite that only removed the worked-out indexes and clamped the layers still reset the card.

2070. **A rule for the ground shader?**
     (a) Add a line under "Engine and code" in `CLAUDE.md`: a change to `blocks.gdshader`'s `fragment()` is tried on an AMD card (Kyle's PC) before it merges (recommended).
     (b) Leave it to the note in the design file and the smoke check.
     **Answered by Block (2026-12-22, on a card): (b), no new rule in `CLAUDE.md`; the note in the design file and the smoke check cover it.**
2071. **PR 451 (one-wide diagonal paths joined across corners)** changes the same shader and still has the old `fragment()` form.
     It needs the select form merged in, and a run on Kyle's card, before it merges.
     Its new `path_edge` loops are untried on that card.
      **Answered by Block (2026-12-24, on a card): (b), merge its select form now.** PR 451 merged earlier and main already has the select form in `blocks.gdshader`, so nothing is left to merge; the path_edge loops are still untried on Kyle's card.
2072. **Other shaders written the same way** (a whole-number mode worked out of a varying, then branched on) have not been searched for.
     Worth a pass if the resets come back.
      **Answered by Block (2026-12-24, on a card): (a), search only if resets come back.** Not searched now.
