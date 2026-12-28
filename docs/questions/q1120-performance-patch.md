# Questions 1120 to 1129

Raised by the performance patch (asked for by Kyle, 2026-12-20: "lets work on performance patch").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1120. **Where should tall grass change to its lighter clumps?** Built as a first draft: full clumps to 11 to 13 m, cubes twice the size to 23 to 26 m, four times beyond, each clump up to 2 m either way (`TallGrassView.LOD_NEAR_M`, `LOD_FAR_M`, `LOD_JITTER_M`).
      Options: (a) keep these (recommended: the before and after sheets in `docs/previews/grass/` are hard to tell apart, and the grass goes from 15.0 to 4.4 million triangles); (b) nearer (about 8 and 18 m) for more speed on weak graphics cards; (c) further (about 16 and 30 m) if the change shows in play.
     **Answered by Block (2026-12-21): (a), keep the grass clump distances.**
1121. **Should far wild animals step less often still?** Built: wild animals more than 40 m from every player step ten times a second (`Animals.FAR_WILD_M`, `FAR_WILD_STEP_S`).
      Options: (a) keep (recommended); (b) five times a second like far kept animals, if their walk still looks smooth at that distance; (c) every frame again, if anyone sees them move in jumps.
     **Answered by Block (2026-12-21): (a), keep far wild animals stepping ten times a second.**
1122. **What next for speed?** Measured on Kyle's PC (Ryzen 7 5800X3D, RX 5600 XT, 2560 x 1440, High, 300 m view) before this patch: 22 to 32 FPS, the graphics card the limit at 25 to 31 ms a frame for 20 to 24 million triangles.
      Not built, most gain first: (a) lighter far versions of the built trees (pine, spruce, elm, yew: about 6.4 million triangles within 300 m, four fifths of them past 128 m; changes how far trees look, so previews first); (b) logs, stumps, fires and traps get a node each across the whole explored map (43,000 nodes in Kyle's long-played world against 8,000 in a new one): draw them in tiles near the player like trees; (c) one frame of 0.18 to 0.24 s in "animals" in each of Kyle's F10 runs, not reproduced here in a 25-region world by day or night: have the F10 report name the animal step or spawn behind its worst frame; (d) an autosave still holds one frame about 0.2 s.
     **Answered by Block (2026-12-21): (a), next speed work is lighter far versions of the built trees (pine, spruce, elm, yew), with previews to Block first. NEEDS ART/CODE.**
     **Built (branch `claude/project-thread-3sr0jy`, 2026-12-21):** the built trees past `EntityViews.BUILT_NEAR_M` (60 m, handed over by a dither) are drawn as baked far views, see questions 1420 to 1423.
     **First draft on main (pull request 388):** (b), far logs, stumps, fires and traps are parked without a node until their tile comes into range (`FarNodes`, `docs/roadmap/memory-release.md` step 2).
