# Questions 660 to 669

Raised by caves (world generation phase 3, asked for by Block, 2026-12-18). See "Open questions" in `ROADMAP.md` for the rules.

660. **Which caves the world has:** answered by Block (2026-12-18): **karst plus small fissure caves.**
     Solution caves in the limestone (passages along the beds, mouths on hillsides, side passages and chambers), plus narrow cracks and shallow rock shelters in sandstone and granite.
     Built (first draft): see "World generation, phase 3" in `docs/roadmap/world-gen-phase-3.md`.
661. **How dark it is inside caves:** answered by Block (2026-12-18): **(a) dark past the entrance.**
     Built (first draft): daylight fades over the first few metres from an opening (`lit_m`, `fade_m` in `data/caves.json`); deeper in, only a torch, lamp or fire lights the rock.
662. **How common caves are:** answered by Block (2026-12-18): **(a) a few systems per region.**
     Built (first draft): 2 to 4 karst systems per 512 m region where there is limestone, each 50 to 200 m of passage with side passages.
663. **What the first caves hold:** answered by Block (2026-12-18): **(b) formations plus finds (bones, ochre, chert, bat roosts).**
     Built (first draft): stalagmites, stalactites and clay patches on the floors, and old bones, red ochre seams and chert stones on the floors deep enough in.
     Bat roosts are not built yet (there are no bats yet); they come when bats are added.
664. **Cave air:** answered by Block (2026-12-18): **(a) steady like a cellar.**
     Deep in a cave the air is pulled toward the deep ground's temperature by latitude (`Cellars.earth_c`, `air_share`), out of the wind, and food in placed storage keeps as in a cellar.
     Built (first draft).
665. **Fissures and rock shelters where sandstone and granite are rare:** answered by Block (2026-12-18): **(a) prefer sandstone and granite, else any rock.**
     The rock beds put limestone on top nearly everywhere (sandstone and granite lie 10 or more blocks down except in deep valleys), so each fissure or shelter tries for sandstone or granite first and, failing that, forms in any natural rock.
     Built (first draft).
666. **Cave pools and streams:** open (Claude's suggestion).
     The first caves are dry: passages keep clear of water by `water_clear_m` and never go below a river or pond, so nothing floods.
     Options: (a) leave caves dry for now; (b) still pools in low spots of cave floors (generator water, like ponds); (c) streams running out of some cave mouths as springs, tied to the drainage basins.
     Recommended: (b) next, (c) with the drainage work.
667. **Digging inside natural caves:** open (Claude's suggestion).
     Natural cave roofs stand as generated; digging a cell under one uses the mining cave-in rule (Block, question 600), so breaking a wall in a chamber wider than the rock's span brings warning dust and then a fall.
     Options: (a) keep it, caves are as dangerous to dig in as mines; (b) natural roofs never fall, only roofs the player opened; (c) natural roofs hold a wider span than dug ones.
     Recommended: (a).
