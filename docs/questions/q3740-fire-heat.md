# Questions 3740 to 3749: fire heat shown as colour and number

Nothing here waits on an answer; issue #1238 is closed.

Raised while building Block's answer to question 3535 (a fire's heat shown as colour and shimmer in the world and a number in degrees in the target box), pull request 656.
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.

3740. **Should the heat shimmer show on Low?**
      The shimmer over a hot fire reads the screen behind it, which costs the graphics card a copy of the screen in any frame where a hot fire is in view.
      As built it follows the Bloom option (renamed "Bloom and heat shimmer"), so it is off on Low and on on Medium and High.
      Options: (a) keep it with Bloom, as built; (b) its own option, on for Medium and High; (c) on for every preset, Low included.
      Claude's suggestion, not decided: (a), since Low is for the oldest cards and both are glow round fire.
      **Answered by Block (2026-12-29, on a card): (b), the shimmer gets its own option, on for Medium and High.** Not built yet. An earlier card pick (2026-12-24) was (a), keep it with Bloom; the newer one stands unless Block says otherwise.
3741. **Should a fire's own heat depend on its wood?**
      As built, every wood fire reads the same heat (the heat a crucible in it moves toward, `metal.json` smelting `wood_c`), whatever the species; only the warmth beside it follows the wood (oak and birch hotter than pine and spruce).
      Options: (a) keep one heat for all wood, as built; (b) the fire's heat and the crucible's follow the wood's heat value too, so an oak fire runs hotter than a spruce one; (c) the shown heat dips while the fire is nearly burned out.
      Claude's suggestion, not decided: (a) until the playtest, since (b) and (c) change how fast a crucible heats.
      **Answered by Block (2026-12-29, on a card): (b), the fire's and crucible's heat follow the wood.** Not built yet. An earlier card pick (2026-12-24) was (a), one heat for all wood; the newer one stands unless Block says otherwise.
