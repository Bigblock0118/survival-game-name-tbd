# Trails get their own look (2026-12-20)

Asked for by Block (2026-12-20): "Trampled paths should have a unique texture not the same as just plain dirt the paths made from walking and animal trails need to look more natural in the free world."
Branch `claude/project-thread-bnl45i`.
Previews: `trail-look/` in the project files (`trails_before_after_v1`, `trail_textures_v1`, `guide_trail_stages_v1`, and the shot script `_shot_trails.gd`), shown to Block before the textures went in.

## What the player sees

- **Trodden grass** (the first stage, 5 passes): grass pressed flat, its blades lying down, paler where crushed, with bits of earth showing.
- **Trail earth** (the bare stage, 50 passes, and every game trail from the start): dusty compacted earth, lighter and greyer than dug dirt, with few pebbles, faint hoof and foot prints and a little dry grass litter. Dug dirt keeps its own look, so a path no longer reads as a row of dug blocks.
- **Packed earth** (300 passes): redrawn as a pale, smooth, hard crust with pebbles pressed flush and faint hairline cracks.
- **Frayed edges:** a path frays into the grass beside it, and its stages into each other, in a ragged line that runs on across blocks instead of stopping at a block's side; grass right at a path's edge is a little paler and crushed.
- The field guide's Trails page says so and has a picture of the four stages (`trail_stages`).

## How it works

- Two new block types, `trodden_grass` and `trail_earth`, with half-height states for the hills' 0.5 m steps (placed after `obsidian_half` so they stay within the first 64 states; later states shift, which saves keep by name, so the save version is unchanged).
  `Trails.tread` sets them at the trodden and bare stages; fading loosens packed earth into trail earth and springs trodden grass back to grass; `PlantSpread` lets grass creep back over unused trail earth as over dirt.
  Game trails (`seed_game_trails`, `restamp`) lay trail earth.
  A spade still cuts a sod block from trodden grass and a dirt block from trail earth (`ToolDefs.cut_yield`); both can be tilled and dug for roots.
- `worn` in `blocks.json` (1 grass and cut sod, 2 trodden grass, 3 trail earth, 4 packed earth) is read into `BlockRegistry.tables()["worn"]` and the mesher's snapshot.
  `ChunkMesher._edge_code` packs a top's own wear and its 8 neighbours' (base-5 digits) into the top face's UV.y, which only side faces used before; plain ground with no other wear beside it gets 0 and draws as before.
  `blocks.gdshader` (`path_edge`) picks at each point the wear whose ground is nearest, pushed by a world-position noise, and the renderer hands it each wear's top layer (`worn_layers`).
- Cost: no new vertices, materials or draw calls; only top faces at a path's edge run the blend (one or two extra texture reads and a little noise).
- Textures: `tools/ground/trail_textures.py` builds all six from the game's own grass and dirt textures; guide picture from `tools/guide/guide_art9.py`.
- Old saves: trails already worn bare stay plain dirt until walked on again; game trails in untouched land are laid as trail earth when that land is next built.

## Tests

- `tests/smoke_trail_look.gd` (step `smoke_trail_look`): the new blocks are solid and textured, with their own top textures and half states; wear values; spade cuts; edge codes for a trail and the grass beside it, none for plain ground, dug dirt or covered neighbours; the shader's wear layers; a meshed chunk carries the codes.
- `_test_trails` now expects trodden grass and trail earth, packed earth loosening into trail earth, and grass taking back an abandoned trail's earth.
- `_test_save_load`'s "every unedited chunk matches a fresh generation" check now allows game trails' trail earth (from grass, dirt, cut sod or cut dirt, and the half states), not only grass worn to dirt, and says how many chunks had them.
  It failed only in a full unsharded run, where earlier steps had seeded game trails before it; alone or in its CI shard no trails were laid yet (fix after PR 324, 2026-12-20).
