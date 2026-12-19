# Grass and plants fade in (2026-12-19)

Asked for by Block (2026-12-19): "another fix we need to add is the grass and plant pop in currently instead of a smooth transition".
Branch `claude/project-thread-w6gezx`.

## What the player sees

- Tall grass no longer appears a 16 m square at a time.
  It reaches the same distance all round, and at its edge each clump rises out of the ground and fills in, clump by clump, between 34 and 46 m away.
- Grass found late (just after loading, after a respawn, when running fast) comes in over about half a second instead of snapping on.
- Wild grain and ground items with a 3D model no longer swap with their flat far look at 40 m: the two hand over by a fine dither, each plant or item at its own distance, like the birch and oak do.
- Plant sprites and ground items thin out over the last 24 m before the view distance instead of ending with a whole 64 m tile, and no longer stand past where the ground ends.
- Nothing in the rules or the save changes.

## How it works

- `fade_dither.gdshaderinc` is the shared fade: a band of distances from the camera, an ordered dither, and a per-spot jitter. The pack trees' shader now includes it instead of its own copy.
- Tall grass: `TallGrassView.columns_within` picks chunk columns by true distance (`DRAW_M`), and `grass_sway.gdshaderinc` fades clumps by distance (`grass_fade`) and by a per-column `appear`.
- Plants and items: the tiles hold every sprite and shape at any camera distance, the ones with a near model in "fade." MultiMeshes whose material fades in at `MODEL_FAR_M`; models carry their band per instance (`ModelFade.band`), read by `voxel_pixel.gdshader`, `surface_textured.gdshader` and `pack_tree.gdshader`.
- Tiles are no longer rebuilt each time the camera moves 6 m (only the near models are found again), which removes a regular tile rebuild while walking.
- Design notes: `docs/design/tall-grass.md`, `docs/design/textures-and-models.md`, `docs/design/chunk-streaming.md`.

## Cost

- Tall grass draws about as many chunk columns as before (37 then, 34 to 41 now, depending on where you stand in your chunk), because a clump is 1,800 to 5,000 triangles; a clump that is all the way out is drawn as nothing.
  The price is that grass no longer shows past 46 m, where before some of it showed to about 70 m in some directions (question 890).
- Plants and items, measured headless on a dense test field (3,600 plants and items in a 120 m square, far denser than the world): finding the near models after the camera moves 6 m took 19 ms before and 22 ms now, with 41% more models found (they are drawn out to the hand-over's reach).
  Before, the same move also packed the tiles round the camera again (85 ms for the four tiles there, spread over frames); now it packs none.
  Packing a tile when it does change (a new game hour, something picked up) went from 85 to 96 ms for those four tiles, since a tile now holds the near things too.
- On a graphics card the fade adds one distance per vertex and one comparison per pixel; the frame rate with it was not measured (no graphics card here).

## Tests

- New smoke step `smoke_plant_fade` (`tests/smoke_plant_fade.gd`, 22 checks): every spot within the grass's fade distance lies in a drawn column, the grass material's band, the shaders include the fade, the jitter and band mark match between GDScript and shader, sprites with and without a near model go to the right MultiMesh and material, the view-distance band follows the option, which model shows at which distance, each model's band, models drawn within the hand-over's reach, voxel models keep their materials, plain pack materials are swapped and stay crisp.
- The shaders were compiled and looked at in a real renderer (OpenGL, software) on a test field, before and after: the smoke test runs headless and can't compile shaders.
  That found plant models drawing black when a MultiMesh has custom data but no colours; fixed by giving the instances white.

## What is left

- Questions 890 to 892: how far the grass reaches, trees and ground at the view distance, dither or true see-through.
- No field guide page: this is a look fix with no mechanic to explain.
