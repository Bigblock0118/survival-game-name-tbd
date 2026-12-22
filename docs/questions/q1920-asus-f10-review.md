# Questions 1920 to 1929

Raised by reading the ASUS VivoBook's F10 reports of 2026-12-22 (asked for by Block; `docs/report/2026-12-22-asus-f10-review.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1920. **How should animals get cheaper on a slow processor?** On the ASUS (Ryzen 5 3500U) animals cost about 4 ms a frame on Medium and 8 ms on High, about 8 times what they cost on Block's PC, and frames of up to 39 ms on their own; they are the biggest steady script cost on that processor and the longest single part in its slow frames.
      Wild animals past 40 m from every player, and calm ones past 15 m, already step only ten times a second (Kyle's and Block's trims of 2026-12-20, `Animals.step_all`), so the cost left is in the near animals, their senses, spawning or herds, and the report doesn't split it.
      Options: (a) **first split the F10 "animals" line into its parts (senses, near steps, far steps, spawning, herds and predators), run it on the ASUS, then choose** (recommended: no change to how animals behave until the cost has a name); (b) put all animal steps under a per-frame time budget, so an animal that misses its turn banks the time as far ones do, which caps the long frames but lets near animals update less often on a slow processor; (c) step far and calm animals less often still (every 0.2 s instead of 0.1 s, and calm ones from 10 m), which saves less but changes nothing near the player.
      **Answered by Block (2026-12-22, on a card): (a), first split the F10 "animals" line into its parts (senses, near steps, far steps, spawning, herds and predators), run it on the ASUS, then choose.** Not built yet: needs code.
1921. **Should F10 wait for loading land to finish, and say which build it ran?** The ASUS High run started right after the Medium run, while land for the longer 300 m view was still loading, so its 17.2 FPS is the cost of that loading, not of High; the M8's High run looks the same.
      None of the reports names the commit they were built from.
      Options: (a) **before the sweep, F10 waits until new land, chunk meshes and tree tiles have been idle for a few seconds (at most two minutes), prints how long it waited, and prints the build's commit when the game is run from a git clone** (recommended: benchmark code only, no change to the game); (b) print a warning when land was loading during the sweep, without waiting; (c) leave F10 as it is and wait by hand.
      **Answered by Block (2026-12-22, on a card): (a), F10 waits until loading is idle for a few seconds (at most two minutes), prints how long it waited, and prints the build's commit when it has one.** Not built yet: needs code.
