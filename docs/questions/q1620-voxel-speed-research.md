# Questions 1620 to 1629

Raised by the research into how other voxel games stay fast (asked for by Block, 2026-12-21; report `docs/report/2026-12-21-voxel-speed-research.md`).
Nothing was built; every question is open.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1620. **Do the ground chunks' far end as a coarser, merged ring, and not only merge the middle ring?** Question 1550 merges chunk meshes from about 64 m out to a little inside the view edge into one mesh per 64 m group, with the same picture.
      The research backs that (Luanti meshes N x N x N mapblocks together, the Godot voxel module says a bigger mesh block cuts draw calls but slows edits, Komet draws far chunks as two-block and four-block cells and reports about 30% less frame time and less than half the triangles in its own benches).
      A coarser far ring would also cut triangles, which is what Kyle's card was limited by, but it changes the look at a distance (0.5 m steps become blockier past about 100 m) and needs seams between the rings.
      Options: (a) **do question 1550 (a) first, and look at a coarser far ring only if Kyle's next F10 run on Medium or High is still limited by the graphics card** (recommended); (b) build the merge and a coarser far ring together; (c) neither.
1621. **Measure three things before building greedy meshing or hidden-chunk culling?** Throwaway probes, nothing in the game: how many quads a greedy merge of flat faces would remove in the test world, how many chunks at High are fully hidden (enclosed, under the surface, or behind a hill), and how much video memory the chunk meshes hold.
      Options: (a) **measure all three, report the numbers, then ask** (recommended: a few hours, no game change); (b) measure only the video memory first (the thing Kyle's 6 GB card ran out of); (c) skip measuring and pick from the report.
1622. **Merge flat faces of the same material in the mesher (greedy meshing)?** Fewer triangles and vertices (in one public write-up 690 quads became 22 on a flat test shape and 2,198 became 1,670 on noise), so less video memory and less to draw, but about the same number of draws.
      It helps Kyle's card more than Block's.
      The block shader samples a texture array by world position and Kyle's one-shade-per-material change removed the random tint, so merged faces would tile and match; 0.5 m cells, water, wear marks and trail edges would limit it, and T-junction cracks need care.
      Options: (a) **wait for the measurement in question 1621, then build it for the whole faces of full blocks only if it removes a third or more of the quads** (recommended); (b) build it now; (c) leave the mesher as it is.
1623. **Stop drawing chunks nobody can see?** Minecraft's cave culling keeps 15 bits a chunk (which pairs of its faces connect) and searches from the camera; it culls 50% to 99% of cave geometry and costs about 0.1 to 0.2 ms to update a chunk on a phone.
      Our land is mostly open and rolling, so the gain is mainly in karst caves, mines, cellars and when digging down; Godot's built-in occluders are baked from static meshes and don't suit changing voxels.
      Options: (a) **first count the hidden chunks (question 1621); if many, skip drawing chunks that are fully enclosed, then the face-connection bits on the worker threads if caves and mines need more** (recommended); (b) build the face-connection search now; (c) leave it.
1624. **Free chunk meshes a few at a time?** The Godot voxel module reports main-thread spikes on Vulkan when many mesh buffers are destroyed at once while moving fast.
      The shared frame budget (`FrameBudget`) spreads building new land, but nothing is known about how chunk meshes are freed.
      Options: (a) **look at the walk test's worst frames while turning round and sprinting, and spread the freeing over frames only if it shows** (recommended); (b) spread it now; (c) leave it.
1625. **Pause what can't be seen: animals' animation and far entities' views?** Entity Culling skips drawing and (optionally) ticking what the player can't see, and Godot's docs suggest slowing or stopping animation for distant or hidden meshes.
      After PR 371 animals are about 530 draws, and far wild animals already step less often (`Animals.FAR_WILD_M`).
      Options: (a) **do it with big herds and draft animals, together with the animal lookup index in the efficiency audit (item 10)** (recommended); (b) now; (c) leave animals as they are.
1626. **Keep 0.5 m cells as the finest step in the ground and blocks?** Vintage Story lets players chisel a block into far finer voxels and its community reports the game slowing as detail grows; we have 2 x 2 x 2 cells a block, so a block shows at most 24 outer faces, and finer detail lives in placed voxel pieces that are models.
      Options: (a) **yes, 0.5 m stays the finest; decorative detail is a placed voxel piece** (recommended); (b) allow a finer step only for decoration, with a cap on finer blocks per chunk; (c) decide later.
1627. **Cache the results of support and cave-in checks when building and mining grow?** Valheim's performance mod caches structural-integrity results for large bases; our support, falling and cave-in checks (`docs/design/shapes.md`, `docs/design/mining.md`) were not measured for this report.
      Options: (a) **measure them with a big frame and a big mine in the next building or mining pass, and cache per structure if they show** (recommended); (b) cache now; (c) leave them.
1628. **Write the spec tiers as a target, a resolution and a preset?** Minecraft's July 2026 requirements say "1080p at 30 FPS on Fast" for the minimum and "1080p at 60 FPS on Fancy" for the recommended, and its recommended cards are the RTX 2060 and the RX 5600 XT, our own target cards.
      The spec-tier thread ("Set minimum, recommended and optimum specs") can take the same shape, and its floor can follow the research: a 4-core CPU, integrated graphics or a GTX 950 class card, and 8 to 12 GB of RAM at the Low preset.
      Options: (a) **pass this report and the table in it to the spec-tier thread as input; it writes the tiers, with Block's F10 runs on the ASUS and the K10 as the proof** (recommended); (b) write the tiers from this report now; (c) keep "an RTX 2060 with 16 GB" as the only spec.
1629. **Add a preset below Low for integrated graphics?** Low is a 96 m view at 75% render scale with no shadows or anti-aliasing; Minecraft's minimum is aimed at 30 FPS on its Fast setting with 12 GB of RAM on integrated graphics, and Vintage Story's at about 25 FPS on low.
      Options: (a) **wait for F10 runs on Block's integrated-graphics machines (the K10 and the M8), then decide what a lowest preset cuts first** (recommended); (b) add one now with a 64 m view, 50% render scale and the grass at 46 m; (c) no, Low is the floor.
