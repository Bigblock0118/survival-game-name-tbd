# Questions 700-709: the last smooth art packs

Part of the open questions in `ROADMAP.md`.
Asked while rebuilding item sheets 01-06 and the foraged-food and farming packs as voxel models (2026-12-18, branch `claude/project-thread-kezgxs`, asked for by Block).

- **700. Delete the smooth pack files these replace?** Answered.
  The 104 `.glb` files of sheets 01-06, the foraged-food pack and the farming pack's items (and their `.import` files) stay on disk and in `data/textures.json` (the held torches, fat lamp, incisor chisel and hoe find their voxel model through that entry's file), but nothing loads them any more.
  (a) Delete them and point the `held.<id>` entries at the voxel models (smaller download; Claude's recommendation once Block has approved the look).
  (b) Keep them for now, in case a voxel model is sent back.
  **Answered by Block (2026-12-19): (a), delete them and point the `held.<id>` entries at the voxel models** (done, branch `claude/project-thread-kezgxs`: 108 models with their `.import` files and textures deleted; the held torches, fat lamp, incisor chisel and hoe name `voxel:<id>`).
- **701. The farming pack's wild barley and einkorn plants (20 growth-stage models)?** Answered.
  They are still smooth: (a) hand-build them in the same voxel style (Claude's recommendation, with previews first); (b) wait for Block's own sheet.
  **Answered by Block (2026-12-19): (a), hand-build them in the same voxel style, with previews first** (done, branch `claude/project-thread-kezgxs`: two variants of each stage in `assets/models/voxel_scenes.json`; Block saw the previews, 2026-12-19, and said to put them in).
- **702. The fireplace, sled, tall grass and tree packs?** Answered.
  The campfire stages (4), travois and sledge (2), tall grass clumps (4) and pack birch and oak (4) are still smooth; which group comes next, and should trees and tall grass (which other threads own) stay as they are for now?
  **Answered by Block (2026-12-19): all four groups are rebuilt in voxel style (campfire stages, travois and sledge, tall grass clumps, pack birch and oak), with previews first and in step with the threads that own trees and tall grass** (done, branch `claude/project-thread-kezgxs`, after Block saw the previews, 2026-12-19: "implement these"; the smooth crop, campfire, hauler and tall grass files are deleted, and the birch and oak `.glb` files are kept for now, decided by Block: "dont delete the trees yet").
  **Trees back to the pack models (decided by Block, 2026-12-19 04:09 UTC: "use the last tree models"):** the birch and oak are drawn from the v04 pack models again, with their old far views; the voxel trees stay in `voxel_scenes.json`, unused.
