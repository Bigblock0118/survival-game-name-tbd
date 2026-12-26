# Entity textures in pages (2026-12-24)

Asked for by Kyle through Block: "split the textures further ... With every PR merged, the game would go over your graphics card's limit." Pull request 819, on top of pull request 738's split of the block and entity arrays.

## Measured

Direct3D 12 (Windows) crashes on a texture with more than 4096 layers x mip levels (`BlockTextures.MAX_SUBRESOURCES`); 64 px art has 7 mip levels, so one array holds at most 585 layers.

- Main at 873101b2: block array 133 layers (931), entity array 500 layers (3,500), room for 85 more entity layers.
- With the art of every open pull request added (66 open at the time; textures read from `data/textures.json` and `data/textures/*.json` at each pull request's head, counting only what it adds over its merge base and over main): block array 136 layers (952), entity array 643 layers (4,501), over the limit.
- The pull requests that add entity layers: 556 fen and bog (+41, and 3 block layers), 743 taiga (+36), 787 shellfish farms (+28), 813 sea food poisoning (+23), 772 sea biomes (+18), 659 sea skerries (+18), 807 sea dangers (+9), 797 seals and otters (+8), 776 sea animals far out (+4), 679 and 638 seabird nests (+3 each), 809 squid and octopus (+2).
- Plant sprites are most of it: 491 of the 643 layers would be `plant.*`, 85 `surface.*`.
- The block array is far from its limit and is left as it is.

## Change

- The entity textures are cut into pages of 512 layers (`BlockTextures.ENTITY_PAGE_LAYERS`), one `Texture2DArray` each, and there are three pages, so 1,536 layers fit (643 with everything merged uses 42% of that).
  A full page is 3,584 layers x mip levels; 512 would still fit with 128 px art (8 levels, 4,096).
- A layer keeps the number it had in one array, so `entity_layer`, instance data, materials and the shaders' per-layer hashes (the conifers' spring shoots) are unchanged.
- The five shaders that read entity textures (`entity_textured`, `log_textured`, `surface_textured`, `surface_baked`, `player_surface`) include `entity_pages.gdshaderinc` and read through `ent_tex` and `ent_tex_grad`, which pick the page by the layer.
  The layer is the same over a whole draw (a material's `layer`) or a whole instance (a flat varying), so the branch never splits a 2x2 pixel quad and the mip level is the one one array gave.
- `entity_texture_array` is replaced by `entity_texture_pages`, with `bind_entity_pages` and `entity_pages_of`; `EntityViews`, `AnimalModels`, `AnimalFar`, `PlayerModel` and `Feedback` use them.
- Nothing about saves, data files or co-op changes: textures are built on each machine from the same data, and no layer number is saved or sent.
- Video memory is the same: the same layers, in up to three arrays instead of one (the white layer is repeated on a page with nothing on it).

## Tested

- Pixels, on lavapipe (Vulkan, fixed 60 fps): a scene of trees of every trunk step, voxel plants and items, felled logs and stumps of eight species, eight animals, sixty far plant sprites and a box in the player's surface shader (960 x 540 and 640 x 360), and 112 boxes in the surface and player shaders at layers 1 to 499, nine apart.
  Main, this branch, and this branch with its pages cut to 200 layers (so all three pages are read, 57 of the scene's texture keys on the second and third) gave the same pictures, pixel for pixel.
  The lavapipe shots took about 20 minutes a frame set, so the far spots were not shot.
- Smoke test, 4 shards, and `test_textures` alone (new checks: the pages hold the layers in order, every page within the limit, the include's page size and uniforms match `BlockTextures`, no shader reads `textures` directly, 1,100 layers cut into 512, 512 and 76).

## Left open

- Question 81900: four systems each build their own copy of the entity textures on the graphics card (about 33 MB of copies today).
