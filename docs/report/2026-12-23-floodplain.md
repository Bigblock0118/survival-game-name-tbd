# Build report: river floodplains, first draft (2026-12-23)

Asked for by Kyle (Block's biome list, number 6). Branch `claude/project-thread-n92nqt`, draft pull request.

- Basin rivers outside the first map get wide, flat flood plains of deep silt where the land round them lies low, with oxbow ponds at the river's level (`WorldGenerator`, `FLOOD_*`, `OXBOW_*`).
- Silt farms better (`Soil.traits`, `silt_nutrients`, `silt_moisture`).
- New tree: black alder, in the carr along the plain's waters (`TreeModels._alder`, textures, far views, wood, fuel and charcoal data).
- New plant: meadowsweet on the flood meadows, its tops and tea as remedies (voxel models, far sprites, icons, ground models).
- Field guide page "River floodplains"; Surroundings shows "River floodplain".
- Save version 66. The first map generates as before.
- Tests: `smoke_floodplain` passes alone; on the test seed region (2, 0) has about 26,000 plain columns, 99 percent flat, oxbows holding their water, 157 alders and 121 meadowsweet stands, all on the plain.
