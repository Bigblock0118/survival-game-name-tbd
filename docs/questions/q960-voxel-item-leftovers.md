# Questions 960 to 969: last non-voxel items

Raised while making the last non-voxel items voxel (asked for by Kyle, 2026-12-19, branch `claude/project-thread-hiqsch`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

960. **Delete the smooth tool pack files?** The 32 primitive tool pack models (`assets/models/tools/*_v01.glb` with their `.import` and texture files) and the foraged pack's `assets/models/foraged/mussel_shell.glb` (still named by `item.mussel_shell` in `data/textures.json`) are no longer drawn: the voxel cells win in the hand, on the ground and now in the icons.
     `HeldModels.pack_model` still falls back to a `.glb` if a tool had no voxel model.
     Options: (a) delete them like the files of question 700, and drop the fallback and the `item.mussel_shell` entry (smaller download; recommended); (b) keep them for now.
     **Answered by Block (2026-12-20): (b), keep the smooth tool pack files and the .glb fallback for now.**
961. **Placed pieces built from round parts?** Some placed things are still drawn in code with cylinders, spheres and rings rather than boxes: traps (`PieceMeshes`), sap spouts and buckets on birches (`SapViews`), the poles of the clothes and tool racks and the placed loom (`RackModels`), rope and grips on the haulers (`HaulerMeshes`), parts of fires (`FireMeshes`) and stores (`StorageMeshes`).
     Options: (a) rebuild them in the same voxel style, a group at a time with previews first (recommended); (b) leave them, since they are pieces rather than items.
     **Answered by Block (2026-12-20): (a), rebuild them in the same voxel style, a group at a time with previews first.**
     Built on branch `claude/project-thread-0gwfsh` in six groups, each shown to Block on its preview before it went in (traps, sap taps, rack and loom frames, hauler extras, fire parts, stores and work pieces); see `docs/report/2026-12-20-voxel-pieces.md`.
962. **Chert colour on the voxel tools?** The voxel pack tools' chert (flake, scraper, hand axe, knife blade, axe head) is a cool grey, while the old icons and chert elsewhere (`HeldModels.CHERT_RED`) are slightly red; the new icons show the grey the game draws.
     Options: (a) warm the voxel tools' chert to match the rest (recommended); (b) keep the grey.
     **Answered by Block (2026-12-20): (a), warm the voxel tools' chert to match the slight red used elsewhere.**
     Built on branch `claude/project-thread-0gwfsh`: the chert is neutral grey times `CHERT_RED`, at full strength (Block chose full over half as warm on the preview, 2026-12-20).
