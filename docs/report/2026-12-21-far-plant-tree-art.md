# Far plant sprites, seed heads and far trees (2026-12-21)

Asked for by Block (questions 1122, 1151, 1152; previews shown, "Build all three" chosen). Branch `claude/project-thread-3sr0jy`.

- **Far plant sprites:** `tools/plants/far_sprites.py` renders each voxel plant model (`voxel_plants.json` and the cereals in `voxel_scenes.json`) to its 64 px sprite (yaw 24, 4x supersampled, colours x0.66 as in the world). 96 sprites replaced. A sprite's frame is a square sized to its model (metres in `sprite_frames`, `data/far_art.json`); `EntityViews._plant_instance` draws it that size, so a far plant is the size its near model is. The old quads were stretched to the plant's height, which never matched the models (a mullein rosette 0.15 m high drew 1.4 m wide).
- **Seed heads:** the two tall grass models with straw heads (`grass.tall_grass_meadow` 431 -> 455 cells, `_seeded` 660 -> 721) are recoloured purple-brown with feathery sprays on the top of tall columns. The distant tuft tint follows. The "Cut grass triangle load" thread's darker tint will stack on this.
- **Far trees:** pine, spruce, elm and yew drawn from parts only within 60 m (`BUILT_NEAR_M`, dithered over 14 m), baked 16-direction views beyond (3 per species, `tools/trees/bake_built_impostors.gd`; tree picks one by its id). Pine ids were chosen so a third are the open-grown wide form, as about 35% of generated pines are. 330 trees past 55 m: 1,068,682 -> 660 triangles in the lab. Per-species `shade` set from side-by-side luminance (pine 1.03, spruce 1.12, elm 0.93, yew 0.92).
- Tests: `tests/smoke_far_art.gd` (step `smoke_far_art`).
- Not done / open: questions 1421 to 1423. Real GPU frame times were not measured (Block's F10 run is the test).
