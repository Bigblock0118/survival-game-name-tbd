# Block texture style guide

Written by **Block** (2026-12-15). This is the baseline for all future block textures.

- **Style:** clean stylized realism. Readable at distance, with clear distinction between materials. Not photorealistic and not pure pixel art. Restrained detail, not busy or overly textured.
- **Lighting:** neutral and even, with no directional shadows or strong highlights. Soft and flat enough for voxel lighting.
- **Tiling:** must be seamless. Edges match so blocks sit cleanly next to each other.
- **Variants:** variants of one material share the same colour, density and overall look. They only rearrange detail (stones, blades, grain), so that blocks placed together don't form obvious repeating patterns.
- **Consistency:** related faces must match. For example, grass top and grass side use the same green, and the dirt under grass matches standalone dirt.
- **Colour direction so far:**
  - Grass: medium olive green, subdued, not bright or yellow.
  - Dirt: a slightly darker medium warm brown, with moderate small pebbles.
- **Resolution and format:** 64×64 source textures, one per 1 m block face. Separate top, side and bottom where useful. Designed for a texture array (one texture per layer) and world-position UVs, so 0.5 m cells show continuous quarters of the parent texture.
- **Avoid:** neon or saturated colours, heavy noise, strong vignettes, baked lighting, watermarks, text, and highly detailed photoreal surfaces.

## How textures get into the game

- Block images go in `assets/textures/blocks/<name>.png` (64×64 PNG). Their `.import` file must use `importer="image"` (copy one from a neighbour), because the game builds the texture array from the images at startup.
- A block image's alpha is the height of its surface (Block, 2026-12-28): 255 is the block's face, lower is deeper into it, with soft slopes 2 to 3 pixels wide and never 0.
  Alpha 255 all over means no height is given, and the game works one out from the brightness.
  The colour is not multiplied by the alpha.
- An image listed under `turn` in `data/block_looks.json` is turned and mirrored at random per block, so its outer two pixels stay plain: no pebble or crack is cut at an edge.
- Item icons go in `assets/textures/items/<item_id>.png` (64×64 PNG with transparency), imported as a normal texture.
- List them in `data/textures.json`: each block (by its `VoxelDefs` constant name) gets `all`, or `top`, `side` and `bottom`, each a list of variant images. A block or item that isn't listed keeps its flat colour or drawn placeholder icon.
- The smoke test checks that every listed image exists, is the right size, and that meshes carry valid texture layers.
