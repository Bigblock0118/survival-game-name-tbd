# Block looks: relief, puddles, land tone, damp banks (current design)

How `blocks.gdshader` draws the ground and built blocks beyond their pictures (asked for by Block, 2026-12-28).
It is a first draft that may change; when a branch changes it, it updates this file in the same pull request.
Nothing here adds a texture array, a layer, a material per block or a triangle.

- **Corner shading** (`ChunkMesher._corner_code`, `_corner_blocks`, `_corner_cell`): each corner of a square face is darkened by the three cells round it in the layer in front of the face, one of four levels (`CORNER_SHADE`), and two solid sides that meet shut the corner whatever is between them.
  It goes into the vertex colour's red, green and blue; the alpha stays the daylight underground (`docs/design/caves.md`).
  A quad whose corners differ is split along its other diagonal when that is smoother.
  The shader clamps the vertex colour before use: with anti-aliasing on, a pixel at the rim of a face seen edge-on reads past the face, where the shading can run below 0, and on a real graphics card that gave broken pixels which bloom spread into white spots (the software renderer hides it).
  Full, half and dug blocks count, and so does a built piece that fills its whole block (plank, log, brick, stone, daub and framed walls; the `crowd` table in `BlockRegistry`), so rooms get dark corners.
  Such a wall on a half-height step reaches down to the step, and its foot counts too (`_wall_feet`, `_wall_faces`).
  Posts, thin wall pieces, floors, roofs, piece models and trees don't count, and rely on ambient occlusion.
  The snapshot carries the blocks of the chunks that touch only at an edge or corner (`nround`, `VoxelWorld._round_blocks`), and an edit redraws those chunks too (`_mark_edit`).
- **Looks per picture** (`data/block_looks.json`, `BlockTextures._looks`): the lists `tone`, `stone` and `turn` name block pictures, and a face takes a look when every picture it picks from is listed.
  The mesh table carries it (`LOOK_AT`, `LOOK_TONE`, `LOOK_STONE`, `LOOK_TURN`), and the mesher writes it after the point of UV.x, in 32nds: 1 land tone, 2 stone, 4 times one of eight turns.
- **Height in the alpha** (`BlockTextures._heights`): a block picture's alpha is the height of its surface, 255 at the block's face and lower deeper into it (sand and clay about 205 to 255, dirt and grass 150 to 255, cracks and mortar 60 to 255).
  A picture whose alpha is 255 all over has none given, and gets one from its brightness at load: the darker, the deeper.
  Code that shows a block picture as a picture must ignore the alpha (`GuideBlockPicture`).
- **Relief:** the shader leans the face's normal down the slope of the height, found from the screen's neighbouring pixels, `relief_m` (0.03 m) deep, and fades it out as the picture's pixels get smaller than the screen's, so far ground doesn't shimmer.
- **Shine:** 0.96 rough everywhere, down to 0.72 on the raised parts of pictures listed as stone.
- **Puddles:** once the ground is wetter than `PUDDLE_WET`, water stands in the low parts of tops open to the sky, deeper in some spots than others (noise over the land); it is smooth, flat and dark, and what stands clear of it is only damp.
  `SnowView` builds its cover map while the ground is that wet too, so there are none under a roof; outside the map every top counts as open, as for snow.
- **Land tone** (`ground_tone.gdshaderinc`): natural ground changes slowly in brightness (up to about 9 percent as drawn) and warmth over patches of 24 m and 6 m, worked out at the vertices from the place in the world.
  Tall grass takes the tone of the ground at its foot, so the two match.
  It is smooth across blocks on purpose: a tint per block showed as light and dark squares (Kyle, 2026-12-21).
- **Turned pictures:** pictures with no direction to them (dirt, grass tops, sand, gravel, granite, limestone tops, subsoil) are turned by quarters and mirrored at random per block.
  Such a picture keeps its outer two pixels plain, since any side can meet any other (`docs/texture_style.md`).
  At load their slow light and dark patches are evened out toward the edges (`BlockTextures._even_edges`), so a dark side never meets a light one in a straight line; pebbles, blades and the middle stay as drawn.
  A path's worn tops never turn; they lie along the path.
- **Damp banks** (`ShoreDamp`, `scripts/world/shore_damp.gd`): ground within about 0.35 m of a water surface's edge, to the side or up a bank, is darker and a little glossier, with a ragged edge.
  The mesher marks each vertex by how near an edge it lies, in 128ths under the look bits of UV.x (2 on it, 1 half a metre off), and the shader draws the band from the value between them.
  The sea's band sits at its top level and doesn't follow the tide.
- **Rings at the foot of trunks and stones** (`ContactShade`): one MultiMesh of soft dark discs on the ground, one draw call, for trees and stumps within 32 m of the camera and loose stones within 16 m, placed again with the near models.
  A tree's roots spread 1.3 to 2.1 times as wide as its trunk (`FOOT`, held to the models by the smoke check), so the ring starts where they end and fades out 0.95 m on; sized to the trunk alone it lay hidden under them.
  Its strength is written as it looks (58 percent darker, like the blocks' corner numbers) and turned into linear light in the shader, where the same share would look much fainter.
  A disc is cut off where the level ground ends (`level_reach`), so none hangs over a step.

What it costs (2026-12-28):

- The baked parts (corner shading, damp banks, the picture's turn) take 16 percent more meshing time on the worker threads (5.2 to 6.05 ms a chunk in a cloud container) and about 0.02 ms a chunk on the main thread; triangles, layers and video memory are unchanged.
- On Block's PC (RTX 4070) the block shader takes under 0.1 ms on Medium and 0.1 to 0.2 ms on High, ambient occlusion about 0.45 ms on Medium, where it is new, and 0.5 to 0.65 ms on High, the rings at most 0.1 ms, and puddles and AgX nothing measurable (`docs/benchmarks/block/look_bench_2026-12-28*`).
- Ambient occlusion on Medium is the one part a slow card would feel; it has its own switch in the graphics options, and it hasn't been measured on a slow card.

Checks: `tests/smoke_corner_shading.gd`, `tests/smoke_block_looks.gd`, `tests/smoke_damp_and_contact.gd`.
Numbers waiting for a playtest: `docs/questions/q115000-terrain-look.md`.
