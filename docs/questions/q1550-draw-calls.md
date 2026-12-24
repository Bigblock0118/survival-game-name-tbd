# Questions 1550 to 1559

Raised by the draw call pass (2026-12-21, from Block's F10 report of that morning: High, 28 FPS, 19.2 ms of the 35.5 ms frame in the engine's draw step, only 5 ms of it the renderer's own measured time).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1550. **Merge the ground's chunk meshes in the middle distance?** After the draw call pass the ground is the largest source of draws left: at High about 850 of the 2,100 draws in the census view (2,755 chunk meshes in Block's run, one draw each per pass).
      Chunks from about 64 m out to a little inside the view edge could be drawn as one mesh per 64 m group (built on the worker threads, swapped in when ready), leaving the near ones as they are for quick edits and the outer ring as they are so the view edge cuts off chunk by chunk as now (same picture).
      It costs some memory (a group keeps its chunks' arrays) and a remesh of a group when a chunk in it changes.
      Options: (a) **build it if Block's next F10 run on this branch still shows a draw step well above the renderer's own time** (recommended); (b) build it now; (c) leave the ground as it is.
      **Answered by Block (2026-12-21, on a card): (b), build it now.**
      Built (`GroundGroups`, branch `claude/project-thread-wa87b7`, report `docs/report/2026-12-21-ground-groups.md`): the ground's draws at High went from 839 to 1,030 a view to 418 to 595, the picture the same (0 to 4 pixels differed); a joined group's chunks keep their arrays (about 127 MB more memory at High), video memory unchanged.
1551. **Share the fallen logs' meshes?** The world's generated fallen logs (about 2,900 loaded in the census) are each their own cylinder plus their split lines and broken limbs, so the ones in view make about 340 draws at High.
      Sharing a cylinder between logs of the same size (radius to the centimetre, length to 5 cm) would let the renderer draw them together, but every log would then be up to half a centimetre off its own size (`log_textured.gdshader` reads each log's radii from its own mesh); the split lines and limbs would stay a draw each.
      Options: (a) **leave the logs as they are until the ground and Block's next F10 run are done** (recommended); (b) share rounded cylinders now; (c) draw far logs (past 60 m) without their split lines and limbs, which hides small detail in the distance.
      **Answered by Block (2026-12-21, on a card): (b), share rounded cylinders now.**
      Built (`LogBatches`, branch `claude/project-thread-4hazjn`) one step better than (b), so nothing is rounded: the logs of a 256 m block of ground are one MultiMesh of a unit cylinder, each instance's radius and length, bark layer and end grain layer in its custom data, the size applied in `log_textured.gdshader`; their split lines and limbs are one mesh baked to world space.
      A block draws in 2 or 3 draws instead of about 3 per log (7,400 logs in a test field: 8,045 to 9,688 draws before, 36 to 53 after).
      Compared with main, 0.04 to 0.13% of the pixels differ, all single pixels on the silhouettes of far logs (the vertices are sized in the shader, so they round differently in the last bit); near logs, their limbs and split lines come out the same.
1552. **Leave chunks nobody can see out of the ground groups' meshes too?** Hidden chunks (question 1623) are drawn for shadows only, but a chunk inside a joined ground group stays in the group's mesh: from the start spot at High 306 of the 771 hidden chunks are in groups, and hidden chunks hold 619 k of the 2,398 k ground triangles (26 %).
      Leaving them out would cut those triangles from the passes the camera sees, but their shadows must stay, so a group with hidden chunks would need a second, shadow-only mesh (one more draw in the shadow pass per such group), and each search that changes a group's hidden chunks would join it again on the workers.
      Options: (a) **wait for Kyle's next F10 run on Medium or High and build it only if his card is still limited by triangles** (recommended); (b) build it now; (c) leave it.
      Kyle's High run of 2026-12-21 21:46 UTC (`docs/benchmarks/kyle/`, read in `docs/report/2026-12-21-kyle-f10-review.md`) was made before the ground groups and the shadow-only hidden chunks (PRs 411 and 417) were on `main`.
      Even then his card was not the limit: 9.5 ms of graphics card time against a 12.4 ms frame, 5.6 M triangles, with the main thread's draw step (7.5 ms) the larger part.
      Both PRs only take work off the card, so the condition in (a) is not met; a run on today's `main` would confirm it.
      **Answered by Block (2026-12-21, on a card): (b), build it now: leave hidden chunks out of the ground groups' meshes, with a shadow-only mesh for a group that has them.** Built on main (`GroundGroups`, `tests/smoke_chunk_culling.gd`).
      Built (branch `claude/project-thread-gdkn74`, report `docs/report/2026-12-22-grass-ground-animal-answers.md`): at High 277 joined chunks were drawn shadow-only, and a view drew 0.2 to 17 % fewer ground triangles (most where hills hide valleys), the picture the same.
