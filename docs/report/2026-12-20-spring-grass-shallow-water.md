# Spring grass, a shallow ring at the water's edge, and smooth slanted falls (2026-12-20)

Block's 2026-12-20 answers to questions 910, 920 and 921, on branch `claude/project-thread-1630hu`.
Previews (shown to Block before they went in) are in `previews/spring-water/` (project files).

## What the player sees

- Grass blocks and tall grass green up brighter through the early spring, a lighter, yellower fresh green like the new leaves, fading back to the summer colour by early summer (question 910).
  Seed heads, straw and earth keep their colour.
- The outermost ring of every river, stream, pond and lake is about 0.5 m deep, a half block of bed with water over it, so the bank steps down under the water as well as above it (question 920).
  You can wade in, drink, fill containers and pan there, and reeds and the other shallow-water plants grow in it.
- Where a river crosses a waterfall's lip at a slant, the falling sheet is one smooth slanted face with a straight top edge instead of steps (question 921, Block's exception to the blocky look).
- The field guide's swimming and season pages say so.

## How it works

- `season_spring_grass` in `season.gdshaderinc` lifts the green parts of a colour by `SPRING_LIFT_GRASS` (data `lift_grass` in `data/climate.json` "season_look" "spring") while `season_look.w` is up; `blocks.gdshader` and `grass_sway.gdshaderinc` call it before `season_dry`.
- `WorldGenerator._column_data` gives water columns within `SHALLOW_RING` (1 m) of the edge a depth of `SHALLOW_DEPTH` (0.5 m), which the existing half-metre bed steps turn into a bed half block at the water's level.
  Such a column's water top equals its height, so `VoxelWorld.water_surface`, `base_water_surface` and the flow map count it through `VoxelWorld.wet_over`; `is_wet_half` (and `WorldGenerator.gen_is_wet_half`) answer for code that looked for a whole water block over the ground: maps, plant spread, marsh plant placement, snow lying in water, sledges on ice.
- `FallSheet` (new, `scripts/world/fall_sheet.gd`): when a fall is laid out, `note` works out the corners of the stepped water past a slanted lip and where each goes on one line across the river (`VoxelWorld.fall_sheet`, by chunk column, from the seed); the chunk mesher moves the water vertices at those corners (`FallSheet.apply`, static, on its worker thread).
  Only the water mesh changes.
- Save version 40 (generated terrain at the water's edge changes).

## Tests

- New `tests/smoke_shallow_edges.gd` (step `smoke_shallow_edges`): the ring around rivers, streams and ponds, deeper water inside it, the readers that must see it wet, the sheet's corners on one line, and a meshed slanted curtain drawn as one flat face.
- `tests/smoke_season_look.gd`: `lift_grass` matches the shader and both grass shaders lift before they dry.
- Changed on purpose: the world layout's "no water beside open air" check and `tests/smoke_water_edges.gd`'s flow check now take a bank beside the shallow ring (water only in a bed half block's upper half).

## Left open

- Questions 1020 (marsh plants in both shallow rings or only the 0.5 m one) and 1021 (player dams spilling over a slant stay stepped).
