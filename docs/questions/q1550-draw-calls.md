# Questions 1550 to 1559

Raised by the draw call pass (2026-12-21, from Block's F10 report of that morning: High, 28 FPS, 19.2 ms of the 35.5 ms frame in the engine's draw step, only 5 ms of it the renderer's own measured time).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1550. **Merge the ground's chunk meshes in the middle distance?** After the draw call pass the ground is the largest source of draws left: at High about 850 of the 2,100 draws in the census view (2,755 chunk meshes in Block's run, one draw each per pass).
      Chunks from about 64 m out to a little inside the view edge could be drawn as one mesh per 64 m group (built on the worker threads, swapped in when ready), leaving the near ones as they are for quick edits and the outer ring as they are so the view edge cuts off chunk by chunk as now (same picture).
      It costs some memory (a group keeps its chunks' arrays) and a remesh of a group when a chunk in it changes.
      Options: (a) **build it if Block's next F10 run on this branch still shows a draw step well above the renderer's own time** (recommended); (b) build it now; (c) leave the ground as it is.
1551. **Share the fallen logs' meshes?** *(answered: Block, 2026-12-21, "do all 3 [performance options] as separate threads"; built as `LogBatches`, see below)*
      The world's generated fallen logs (about 2,900 loaded in the census) were each their own cylinder plus their split lines and broken limbs, so the ones in view made about 340 draws at High.
      Options were: (a) leave them until the ground and Block's next F10 run are done, (b) share rounded cylinders, (c) draw far logs without their split lines and limbs.
      Built a fourth way, so nothing is rounded and nothing is dropped: the logs of a 256 m block of ground are one MultiMesh of a unit cylinder (each instance's radius and length, bark layer and end grain layer in its custom data, the size applied in `log_textured.gdshader`), and their split lines and limbs are one mesh baked to world space, so a block draws in 2 or 3 draws instead of about 3 per log (7,400 logs in a test field: 8,900 to 9,700 draws before, 36 to 53 after).
      Compared with main, 0.04 to 0.13% of the pixels differ, all single pixels on the silhouettes of logs far away (the vertices are sized in the shader, so they round differently in the last bit); logs near the camera, their limbs and split lines come out the same.
