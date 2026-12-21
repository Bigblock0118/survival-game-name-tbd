# Video memory pass (2026-12-21)

Asked for by Block (2026-12-21) as one of three performance threads: cut video memory for 6 GB cards such as Kyle's RX 5600 XT, whose High runs on 2026-12-20 (before the grass and draw call passes) showed 6.8 to 7.3 GB of video memory.
The look must not change.

## How it was measured

Godot's own counters (`RENDER_VIDEO_MEM_USED`, `RENDER_TEXTURE_MEM_USED`, `RENDER_BUFFER_MEM_USED`) on the software Vulkan renderer (lavapipe, Forward+), the real game on High after 40 s with 3D drawing off while the land loaded, then drawn at the window size the game picked (1896 x 1067, 4x MSAA).
A throwaway probe split the textures by folder (`ResourceLoader.has_cached`) and the mesh buffers by cache (`ModelMeshes`, `VoxelItems`, `VoxelShapes`, chunk meshes, EntityViews' MultiMeshes) with `RenderingServer.mesh_get_surface`.
A real card's driver counts differently, so these are for comparing parts, not a prediction of Kyle's number.

## Where the video memory was (main `2932a82`, High)

| Part | MB |
| --- | --- |
| All video memory, drawn | 1,397 |
| Screen render buffers and shadow maps (grew when drawing started) | about 470, of which 4x MSAA about 280 |
| Built trees' far-view pictures (24 files, uncompressed, no mipmaps) | 313 (PR 383 cuts this to about 100) |
| Voxel ground item, plant and tool meshes (593, all built behind the loading screen) | 101 |
| Pack tree trunk-step copies (20 whole copies of the birch and oak models) | 93 |
| Ground chunk meshes (1,060) | 70 |
| Other picture files and game-made textures | about 120 |
| Merged pack models (birch, oak, plants, items) | 40 |
| Faded tree copies drawn (one per trunk step in view) | 27 |
| Placed voxel pieces (traps, mills, power) | 7 |

At Kyle's 2560 x 1440 the render buffers grow with the pixels: about 860 MB, about 510 MB of it MSAA.

## What changed

- **Tree trunk steps drawn from one mesh.** A pack tree's trunk is widened or slimmed toward its own radius (`TreeGirth`, Kyle, 2026-12-18) in six steps.
  Each step was a whole copy of the model on the graphics card (about 7.5 MB for the full oak), built behind the loading screen, plus a faded copy of each step in view.
  Now `pack_tree.gdshader` pushes the trunk out by the same sum (`girth_push`, `TreeGirth.push`), from the drawing's `girth_k` (an instance parameter on the step's MultiMesh) and the material's trunk axis (`TreeGirth.shader_params`); every step shares the model's one faded mesh (`EntityViews._tree_meshes`).
  The cut and the fall read the moved points, worked out once behind the loading screen and kept in main memory (`TreeGirth.positions`, about 32 MB of points instead of 93 MB of meshes); `FellingViews.model_profile` takes those points.
- **Voxel meshes stored indexed and packed.** `VoxelItems` meshes (ground items, voxel plants and trees, scenes, placed voxel pieces through `grid_mesh`) had six points a face in floats; now a corner is shared by the faces meeting there (`SurfaceTool.index`) and points and normals are packed (`Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES`).
  The triangles are the same.
  Tall grass keeps its own unpacked faces (`grid_mesh(..., pack = false)`).
- **The F10 report splits video memory by kind** (textures and render targets, meshes, other), so the next run on Kyle's card names its biggest part.

## Result (same probe, same spot)

| | Before | After |
| --- | --- | --- |
| Mesh buffers before drawing | 357 MB | 186 MB |
| All video memory, drawn | 1,397 MB | 1,226 MB |
| Voxel meshes (`VoxelItems` + `VoxelShapes`) | 109 MB | 50 MB |
| Tree trunk steps + their faded copies | 120 MB | 11 MB of faded meshes |

With PR 383 (far-view pictures) the two together take about 380 MB off what Kyle's card holds on High.

Pictures: six spots of a test forest (every trunk step of oak and birch up close, voxel plants and items, far trees), lavapipe Forward+ at fixed fps, before and after.
The voxel plants and items are identical; trunks match; about 1 to 2% of pixels in leafy crowns differ by one step of colour and about 0.05% by more (leaf edges cut by the alpha scissor), from the shader's extra vertex sum.

## Still left (questions 1680 to 1682)

- 4x MSAA on High is the largest part left at 1440p (question 1680).
- Pack tree model textures, uncompressed (question 1681).
- Merged pack models kept on the card only to be read back (question 1682).
- Ground chunk meshes (70 MB) are the draw call thread's (merging middle-ring chunks, question 1550); the voxel speed research's chunk VRAM probe (question 1621) covers them.
- The field guide's pictures (about 96 MB uncompressed) load only when the guide opens; not measured while it is open.
