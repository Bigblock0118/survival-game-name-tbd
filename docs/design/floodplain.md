# Floodplains along big rivers (current design)

Block's biome list number 6 (`docs/roadmap/biomes.md`), started by Kyle on 2026-12-23.
First draft; this is how it works now and it may change.

## Where

- Beside every basin river (`Basins.RIVER` channels), never in the first 1024 m map, which keeps its biomes (Block, question 2502).
- The plain reaches about `FLOOD_W` (72 m) from the river's line, wandering `FLOOD_WANDER` (22 m) either way with the `flood` noise, fading over `FLOOD_EDGE` (20 m).
- Only where the land round the river lies low: it fades from `FLOOD_LOW` (6 m) to `FLOOD_HIGH` (13 m) of natural ground above the river, so it ends against the valley sides like a terrace and shrinks where a river runs between hills.
- Only on stretches where the `flood` noise is above `FLOOD_PATCH`, about two thirds of a river's length on the test seed.
- The river's banks keep their own taper: the plain starts a few metres past the bank (`BANK_TAPER` plus 4 m).

## Ground

- The floor is pulled toward one block above the river's level at its nearest point, rising up to `FLOOD_RISE` (1 m) toward its edge, with low swells of up to half a block (old levees and bars).
- It never drops below the floor any other water's valley keeps there (`wet_floor`), so streams and lakes beside it keep their water.
- Its soil is alluvial silt `FLOOD_SOIL` (6) blocks deep (elsewhere soil is at most 4), under grass; there is no silt block (question 3431).
  `WorldGenerator.on_floodplain(world, x, z)` reads that depth from `VoxelWorld.soil_at`, so it costs one lookup.
- `Soil.traits` gives the silt `silt_nutrients` and `silt_moisture` more (`data/soil.json`), so a field tilled there starts richer (Farming reads it).
- Clay banks by its waters as by any water (`wd < 6`).
- The hills and mountains fade out over it (`hm` and `Mountains.gap` times one less the floodplain share).

## Oxbow ponds

- Reeds and rushes grow on low grass or clay within the same six metre marsh belt as at listed ponds (Block, 3435).
  The generator checks for still water beside the floodplain and uses the same falloff and patch density as at a pond.
  Sphagnum keeps its listed pond sites.

- Old cut-off loops: ribbons `OXBOW_HALF` (4.5 m) either side of the zero line of the `oxbow` noise, in patches where a second sample of it is above 0, at the river's own level, `OXBOW_DEEP` (1.5 m) deep in the middle with the usual shallow ring.
- Only on the full plain (share above 0.95), 16 m or more from the river's edge and 12 m inside the plain's edge, away from other water, and where the river's level doesn't step, so their still water never meets water at another level.
- Their water is still pond water (`ch_kind` 3): sand or clay beds, no current; cattails come up in their shallows like any pond's.

## Alder carr and flood meadow

- `GenPlacement._place_trees`: within `CARR_M` (24, water distance) of water on a floodplain the canopy is at least `CARR_CANOPY` and `CARR_ALDER` of the trees are alders; further out the flood meadow keeps `MEADOW_TREES` of its trees, now and then an alder.
- Alder (`TreeLogic.SPECIES`, `TreeModels._alder`): a straight stem to the top, short regular branches, a narrow cone-to-oval crown of dark round leaves; 30 percent grow as two stems and 15 percent as three from one stool.
  13 to 19 m tall. Textures from `tools/trees/alder_textures.py` (recoloured from elm), far views baked by `tools/trees/bake_built_impostors.gd -- alder`.
  Its autumn uses oak's season code (2): late, dull brown (question 3433).
  Wood (`data/materials.json` "alder"): soft and easy to work, rots in the open; fuel, tinder and charcoal numbers in `data/fire.json`.
- Meadowsweet (`data/plants.json`, where `floodplain`: on the plain 4 or more from water): a clump of leafy stems with frothy cream flowers in summer; voxel model in `tools/plants/plants_voxel.py`.
  It gives `meadowsweet_tops`, a remedy that eases aches for 6 game hours and boils into `meadowsweet_tea` (12 hours), milder than willow bark.

## Finding one

The F6 panel's Player page has "To the nearest floodplain" (`Floodplains.nearest`): it walks the basin rivers within three regions of the player, nearest first, makes the land at up to 14 places along them and stands the player on the first spot whose soil is floodplain silt.
It is a testing aid: each place it tries makes that land at once, so it can take a few seconds.

## Checks

`tests/smoke_floodplain.gd` (step `smoke_floodplain`): none in the first map, alder's shape and wood, meadowsweet's data, and a generated region beside a river (region (2, 0) of the test seed) with a wide flat plain, oxbows that hold their water, richer silt, alders and meadowsweet only on the plain, and the F6 jump finding that plain from the region's middle.
