# Grass, ground and animal answers built (2026-12-22)

Block answered questions 1711, 1712 and 1552 on cards (2026-12-21, recorded in docs PR 420) and asked for them to be built.
Questions 1710 and 1713 were answered "keep as built" and need no code.
Question 1681 (compress the pack tree textures) was answered "pictures first": the pictures were made, and Block then chose high-quality compression (BPTC), built here.
Branch `claude/project-thread-gdkn74`.

## Low's near grass (question 1711)

- New Graphics option "Full grass detail to", 6 or 12 m (Low 6, Medium and High 12; `GameSettings` `graphics/grass_detail_m`).
- At 6 m a grass clump hands over to its half-size cubes at 5 to 7 m and its quarter-size cubes at 11.5 to 13 m (`TallGrassView.LOD_LIGHT_NEAR_M`, `LOD_LIGHT_FAR_M`), instead of 11 to 13 m and 23 to 26 m; the distant tufts take over at 30 to 34 m as before.
- The bands in use live in Engine metadata (`TallGrassView.lod_bands`), so the static helpers (`levels_between`, `cell_masks`) and the materials (`set_detail`) agree; a change of the option shows on the next frame.
- The F10 settings sweep has a row "full grass detail to 6 m".
- Measured on Low (lavapipe, three views at the start spot): grass 844 k to 568 k, 797 k to 483 k and 1,249 k to 827 k triangles (33 to 39 % fewer), the whole frame 15 to 21 % fewer.
- Pictures (above 12 m, below 6 m): `/mnt/project-files/previews/grass-detail-low/`.
- Smoke step `smoke_grass_detail`.

## Far animals' colours (question 1712)

- `AnimalFar.bake` groups an animal's parts by a shared far material: one for every flat colour, one per texture layer and repeat.
  Each vertex carries its part's tint or flat colour, in linear light as the uniform was, and its roughness in CUSTOM2; `surface_baked.gdshader` reads them.
- Every species is now 3 surfaces far off; a goose was 10.
- Lavapipe shot of 13 species before and after: 8 of 921,600 pixels differ, by one level of 255.
- Checks in `smoke_low_trims`.

## Hidden chunks in ground groups (question 1552)

- A joined group's chunks that `ChunkCulling` hides are joined into a second mesh, a child of the group's node, drawn for shadows only; the group's own mesh holds the rest.
- A search that changes which of a group's chunks are hidden joins the group again once no such change has come for 5 s (`HIDDEN_SETTLE_MS`).
  At first it joined again after the usual 0.3 s, and a walk into new land joined groups half as often again as `main` (617 joins to 404, ground groups 1.3 ms a frame against 0.7); with the 5 s wait it was 517 joins and 0.95 ms, most of the extra while standing.
  Until the new mesh is in, a chunk that came into sight while in the shadow-only mesh is drawn by drawing that whole mesh normally, so nothing in sight goes missing.
- Real game at High, after a 45 s warm-up at the start spot, ground only: 36 groups, 870 joined chunks, 277 of them shadow-only.
  Three views: 901 k to 747 k, 1,021 k to 1,018 k and 1,277 k to 1,191 k triangles (17 %, 0.2 % and 7 % fewer), 2 to 10 fewer draws.
  The picture was the same: the only pixels that differed were on the moving river, which differs as much between two frames with the setting unchanged.
- Checks in `smoke_ground_groups`.
- Walk test on this 4-core cloud machine: High had 3 to 7 frames over 100 ms a run, as `main` had (7 and 7); Low with 2 threads passed with none.

## Pack tree textures close up (question 1681)

- The 14 birch and oak model textures rendered with the game's light, before (uncompressed) and after two compressed imports: the far views' setting (S3TC, about 6 MB on disk for all 14) and high-quality BPTC (about 12 MB); uncompressed they are about 46 MB of video memory with mipmaps.
- Pictures: `/mnt/project-files/previews/tree-textures-close/`.
- Against the uncompressed picture, S3TC pixels differ by up to 14 of 255 (mean 0.3 to 1.2) and its bark shows faint grey-green blotches up close; BPTC differs by up to 9 (mean 0.1 to 0.3) and looks the same.
  Block chose BPTC on a card (2026-12-22): the 14 textures now import VRAM compressed, high quality, with mipmaps (their `.import` files), about 46 MB of video memory down to about 12 MB.
