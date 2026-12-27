# Questions 3820 to 3829: weathered limestone on the mountains

Raised by the mountain look pass (asked for by Kyle, 2026-12-23; `docs/roadmap/world-height-and-mountains.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3820. **How should bare mountain rock look so lying snow stands out against it?** (open; asked for by Kyle, 2026-12-23: "add plans for new limestone")
      **Answered by Block (2026-12-26, on a card): (a), a new weathered limestone block on bare mountain rock above the tree line; lowland limestone keeps its look. Not built yet.**
      Limestone is drawn nearly white, so on the mountains snow and bare rock look alike in the previews (`/mnt/project-files/mountain-previews/` in Kyle's project; the pull request shows them).
      (a) A new block, weathered limestone: the top block of bare mountain rock above the tree line is a darker, grey, lichen-spotted limestone; breaking it gives limestone rubble, and the rock under it stays limestone (recommended: snow stands out, lowland limestone keeps its look).
      (b) Darken every limestone block in the game, lowland outcrops and dry stone included.
      (c) A tint in the ground shader by height on limestone faces, with no new block (needs a look on a real graphics card).
3821. **Does weathered limestone behave any differently from limestone?**
      (a) Only its look: it breaks, drops and quarries like limestone (recommended).
      (b) It is softer (frost-shattered) and breaks a little faster, giving more rubble.
      **Answered by Block (2026-12-26, on a card): (a), only its look: it breaks, drops and quarries like limestone. Not built yet.**
3822. **Where else does weathered limestone show?**
      (a) Only on bare mountain rock and cliff faces above the tree line (recommended).
      (b) Also on the lowland's bare limestone hilltops and outcrops.
      **Answered by Block (2026-12-26, on a card): (a), only on bare mountain rock and cliff faces above the tree line; lowland limestone keeps its look. Not built yet.**
3823. **Should weathered limestone take one of the first 64 block states, which the generator writes fastest, or a later one?** (open)
      Block states are 16-bit, so there is no cap on how many block types the game has. The first 64 states are the generator's raw-byte set, and a block past them is placed through the slower palette path, which has not been measured for bare rock. Half-height ground blocks must sit in the first 64.
      (a) One of the first 64 states, if one is free when it is built (recommended: bare mountain rock is generated in bulk, so the fast path helps).
      (b) A later state, on the slower palette path.
      **Answered by Block (2026-12-26, on a card): (a), one of the first 64 states if one is free when it is built. Not built yet.**
      None was free when it came to be built: bog moss took the last one (state 63).
      Block first picked on a card (2026-12-27) to move rarely used blocks (the post, the old leaf bedding and the unknown block) past the first 64 states; raising the limit to 128 and laying it after the land is made were the other options.
      **Then answered by Block (2026-12-27): remove the limit instead ("build the fix"): the generator writes any block state at full speed, with a short per-chunk list for states past the first 64, so weathered limestone and its half block need no free slot and nothing is moved. The fix is a first draft on main (pull request 973); weathered limestone itself is not built yet.**
