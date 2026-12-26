# Direct3D 12 crash on opening a world: texture array split

Found 2026-12-24 while making a playtest build of main (27415866) for Block to send a friend.

## What happened

- The exported Windows build closed as soon as a world started drawing, every time, on Block's PC (RTX 4070, Direct3D 12).
- Godot's log ended with a fatal check in its Direct3D 12 driver: `subresource_states.size() > BarrierRequest::MAX_SUBRESOURCES` (`rendering_device_driver_d3d12.cpp:703`).
- Main run from the project (not exported) crashed the same way, so it is not an export problem.
- The same build started with `--rendering-driver vulkan` played.

## Cause

- `BlockTextures` put every block face and every entity texture (bark, foliage, plant sprites, coats...) in one `Texture2DArray`.
- Godot 4.8's Direct3D 12 driver allows at most 4096 subresources (layers x mip levels) per texture.
- The array had 600 layers of 64 px art with 7 mip levels each, 4200 subresources; the merge of the wildwood trees (pull request 554) took it past 585 layers.
- CI runs on Linux with Vulkan, which has no such limit, so nothing caught it.

## Fix

- The entity textures now have their own array (`BlockTextures.entity_texture_array`), white at layer 0 like the block array.
  The diagonal path drawings (`pathdiag.*`) stay in the block array, since the ground shader reads them there (`BLOCK_ENTITY_KINDS`).
- `entity_layer` returns a key's layer in whichever array holds it, so callers are unchanged apart from asking for the entity array: `EntityViews`, `AnimalModels`, `Feedback` and `PlayerModel`.
- Now: block array 133 layers (931 subresources), entity array 468 layers (3276).
  The entity array has room for about 117 more textures before it needs splitting again.
- `reload_textures` reports an array over the limit as an error, and the smoke test (`test_textures`) checks both arrays, so the next overflow fails CI instead of crashing Windows players.
- Windows stays on Direct3D 12 (Vulkan drew black, streaky shadows on Kyle's AMD RX 5600 XT).

## Tested

- `test_textures`, `smoke_trail_look`, `smoke_animal_look`, `smoke_player_look`, `smoke_far_art`, `smoke_season_look` and `smoke_wildwood` pass with `--only`; the full smoke test was run on Block's PC.
- Main from this branch opened a world on Direct3D 12 on Block's PC and ran for two minutes without the crash (it crashed within seconds before).
