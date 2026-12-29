# Block texture style guide

Written by **Block** (2026-12-15). This is the baseline for all future block textures.

- **Style:** clean stylized realism. Readable at distance, with clear distinction between materials. Not photorealistic and not pure pixel art. Restrained detail, not busy or overly textured.
- **Mood:** the whole game's look is dreary industrial (Block, 2026-12-28); see [art_mood.md](art_mood.md).
- **Lighting:** neutral and even, with no directional shadows or strong highlights. Soft and flat enough for voxel lighting.
- **Tiling:** must be seamless. Edges match so blocks sit cleanly next to each other.
- **Variants:** variants of one material share the same colour, density and overall look. They only rearrange detail (stones, blades, grain), so that blocks placed together don't form obvious repeating patterns.
- **Consistency:** related faces must match. For example, grass top and grass side use the same green, and the dirt under grass matches standalone dirt.
- **Colour direction so far:**
  - Grass: medium olive green, subdued, not bright or yellow.
  - Dirt: a slightly darker medium warm brown, with moderate small pebbles.
- **Resolution and format:** 64×64 source textures, one per 1 m block face. Separate top, side and bottom where useful. Designed for a texture array (one texture per layer) and world-position UVs, so 0.5 m cells show continuous quarters of the parent texture.
- **Avoid:** neon or saturated colours, heavy noise, strong vignettes, baked lighting, watermarks, text, and highly detailed photoreal surfaces.

## Rules added 2026-12-28 (Block)

Block gave these after looking at the block PNGs of that day; they sharpen the style above.

1. **Macro shapes first, noise last:** "Every material needs recognizable structural geometry before fine grain—cracks/bedding planes for limestone/slate/sandstone, clustered angular facets for granite/basalt, layered clods & root wisps for dirt/subsoil, tight irregular fitted stone courses with sunlit upper edges and recessed warm-grey shadow crevices (never pure black borders!) for dry-stone walls."
2. **Hue-shift shadows and highlights:** "Never darken with pure black or lighten with pure white. Shift shadows slightly cooler/deeper (warm dirt → cool umber-brown shadows; grey stone → cool slate crevices; olive grass → cool blue-green shadows with warm straw-olive tips)."
3. **Readability test at 3 distances:** "Check every texture tiled 4×4 at close-up (1 m), mid-range (10 m), and hillside distance (40 m). If a pebble or fleck creates a visible polka-dot grid at 40 m, lower its contrast by half."

The lit upper edges in rule 1 are Block's exception to "no directional shadows" above, for stone courses, clods, pebbles and board seams.
Planks get a little tone and warmth variation from board to board, soft peg outlines, a lit top edge and a shaded bottom edge along each seam (Block, the same message).

For making them:

- **Height in the alpha channel:** 255 is the block's outer surface and lower is deeper (about 205 to 255 for sand and clay, 150 to 255 for dirt and grass, 60 to 255 for cracks, joints and plank seams; never 0).
  Colour is not multiplied by alpha.
  A picture with 255 everywhere has no height given.
- **Faces the game may turn and mirror per block** (dirt, subsoil, sand, gravel, grass top, granite, limestone top) keep their outer 2 pixels free of pebbles, roots and cracks, so any side can meet any other.
- **Material Maker (picked by Block for every block face, 2026-12-28):** the graphs are in `tools/materials/`, one `.ptex` file per face, and [`tools/materials/README.md`](../tools/materials/README.md) says how to edit, export and pack them.
  Dirt, subsoil, gravel, granite, limestone, the dry stone walls, the plank block and the natural ground (grass, litter, heath, moss, peat, sand, clay, mud, loose heaps, tilled soil and paths), the rock and ore faces (with their rubble, the crusts and drip stone) and the made faces (wood, logs, thatch, weaving, brick, plaster, beds and dams) are drawn there.

## How textures get into the game

- Block images go in `assets/textures/blocks/<name>.png` (64×64 PNG). Their `.import` file must use `importer="image"` (copy one from a neighbour), because the game builds the texture array from the images at startup.
- A block image's alpha is the height of its surface (Block, 2026-12-28): 255 is the block's face, lower is deeper into it, with soft slopes 2 to 3 pixels wide and never 0.
  Alpha 255 all over means no height is given, and the game works one out from the brightness.
  The colour is not multiplied by the alpha.
- An image listed under `turn` in `data/block_looks.json` is turned and mirrored at random per block, so its outer two pixels stay plain: no pebble or crack is cut at an edge.
- Item icons go in `assets/textures/items/<item_id>.png` (64×64 PNG with transparency), imported as a normal texture.
- List them in `data/textures.json`: each block (by its `VoxelDefs` constant name) gets `all`, or `top`, `side` and `bottom`, each a list of variant images. A block or item that isn't listed keeps its flat colour or drawn placeholder icon.
- The smoke test checks that every listed image exists, is the right size, and that meshes carry valid texture layers.
