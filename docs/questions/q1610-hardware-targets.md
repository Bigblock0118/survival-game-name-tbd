# Questions 1610 to 1619

Raised by the hardware targets check (2026-12-21), after Block set Vintage Story's three tiers as the game's targets (`docs/roadmap/hardware-targets.md`; numbers in `docs/report/2026-12-21-hardware-targets.md`).
Questions 1611 to 1613 are the Low preset plan, ranked by what each would save at Low in the census view (one view on the software renderer, 569 draws and 1.84 million triangles in all); what a preset below Low cuts is question 1629, from the voxel speed research, and the numbers here are added to it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1610. **What should the game do on a graphics card without Vulkan, Direct3D 12 or Metal 3 (the Minimum tier's GT 440)?** Today Godot falls back to its Compatibility renderer (OpenGL 3.3) by itself.
      The game starts and draws that way here, but lighter than Forward+, without ambient occlusion or rain splashes, with about three times the draws, and nobody has played it so.
      Options: (a) **support it as a tested path: a boot check in the Compatibility renderer in CI, the colour matched to Forward+, and a line in the options saying which renderer is in use** (recommended: it is what lets a GT 440 run the game at all); (b) leave the automatic fallback untested; (c) drop the GT 440 from the Minimum tier and name cards from 2012 on (GTX 600, Radeon HD 7000), which all have Vulkan.
      **Answered by Block (2026-12-21, on a card): (c), drop the GT 440 from the Minimum tier and name cards from 2012 on (GTX 600, Radeon HD 7000), which all have Vulkan.**
      So no Compatibility renderer check is built; the Minimum tier's graphics line in `CLAUDE.md`, `ROADMAP.md` and `docs/roadmap/hardware-targets.md` is changed to match.

1611. **Draw less tall grass on Low?** Tall grass is about 40% of the triangles at Low (about 750,000 of 1.84 million in the census view), drawn to 46 m.
      Options: (a) **Low draws it to 24 m, and the grass distance option gets an "Off" step** (recommended: about three quarters of that grass goes, and the grass near the player looks the same); (b) Low turns tall grass off; (c) keep 46 m.
      **Answered by Block (2026-12-21, on a card): (a), Low draws tall grass to 24 m and the grass distance option gets an "Off" step.** Not built yet: needs code, sent to the coordinator.

1612. **Draw trees more cheaply on Low?** The art-pack tree and plant models are about 45% of the triangles at Low (about 840,000), with the built trees near the player another 160,000.
      Options: (a) **on Low, hand trees over to their far view (impostor) sooner, at about 30 m instead of 60 m, and keep the plant models as they are** (recommended: it also cuts `EntityViews`, the largest script cost); (b) make lower-detail tree models for Low (new art); (c) keep them as they are.
      **Answered by Block (2026-12-21, on a card): (a), on Low trees hand over to their far view at about 30 m instead of 60 m; plant models stay as they are.** Not built yet: needs code, sent to the coordinator.
1613. **Draw animals more cheaply on Low?** Animals are over half the draws at Low (309 of 569 for 59 animals), because each one is many box parts with their own materials.
      Question 1625 (pause what can't be seen) is about their animation and ticking; this one is about their draws.
      Options: (a) **join each animal's parts into one mesh past about 30 m (one draw an animal), on every preset** (recommended: the picture stays the same; near animals keep their moving parts); (b) on Low only, draw animals past 60 m as nothing; (c) leave them.
      **Answered by Block (2026-12-21, on a card): (a), join each animal's parts into one mesh past about 30 m on every preset.** Not built yet: needs code, sent to the coordinator.
1614. **Look into `EntityViews` still costing about 13 ms a frame 20 s after the player stops?** It was the same on Low and Medium and with 2 or 4 threads, so it is not something a preset can lower, and on a 2nd generation i3 it alone is a third of the Minimum tier's 40 ms frame.
      Options: (a) **find out what it keeps doing after the land has loaded, and fix it if it is waste** (recommended: it helps every tier); (b) cap it with a smaller share of the frame budget on Low; (c) leave it.
      **Answered by Block (2026-12-21, on a card): (a), find out what `EntityViews` keeps doing after the land has loaded, and fix it if it is waste.** Not built yet: needs code, sent to the coordinator.
1615. **Make memory part of the Minimum tier work?** About 2.4 to 2.5 GB after loading and a 300 m walk, plus 0.7 to 0.8 GB of video memory at Low, which integrated graphics take from the same 8 GB; it grows about 60 MB per region visited and is never freed.
      Options: (a) **answer questions 1601 (compress the far tree pictures, about 200 MB of video memory saved) and 1602 (give back memory for land left behind) as part of reaching the Minimum tier** (recommended); (b) only 1601 now; (c) leave memory until a test on an 8 GB machine shows trouble.
      **Answered by Block (2026-12-21, on a card): (a), questions 1601 and 1602 are part of reaching the Minimum tier.** Their own answers stand (1601 after before and after pictures; 1602 is on its own card).
1616. **When should the game get builds for Windows, macOS and Linux?** There are no export presets yet, so no one outside the two developers can play it, and macOS and Linux have never been tried (macOS needs Metal 3 for Forward+, or it falls back to OpenGL).
      Options: (a) **add export presets for all three now, and build Windows and Linux in CI, macOS later when someone can test it** (recommended: the tier list names all three); (b) Windows only for now; (c) wait until the Stone Age playtest is done.
      **Answered by Block (2026-12-21, on a card): (b), Windows builds only for now.** Not built yet: needs a Windows export preset and build; macOS and Linux wait. The Minimum tier still names all three systems as targets.
1617. **Add a check in CI for the Minimum tier?** The walk test runs on High with every thread the CI machine has.
      Options: (a) **also run the walk test on Low limited to 2 threads, with the same limits (no frame over 300 ms)** (recommended: it would catch script work that only shows on slow processors); (b) no new check; (c) a full Minimum tier run with a frame-time limit, which the CI machine can't judge fairly.
      **Answered by Block (2026-12-21, on a card): (a), also run the walk test on Low limited to 2 threads, with the same limits (no frame over 300 ms).** Not built yet: needs code, sent to the coordinator.
