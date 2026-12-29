---
paths:
  - "scripts/**/*.gd"
  - "**/*.gdshader"
  - "**/*.gdshaderinc"
  - "assets/**"
---

# UI look, materials, draw calls and video memory

These rules were moved here word for word from "Engine and code" in `CLAUDE.md` (decided by Block, 2026-12-24), so a session reads them only when it works on the files they are about.
They bind every agent exactly as they did there, and "Leave alone" in `CLAUDE.md` still covers them.
Claude Code loads this file by itself when a session reads or edits a matching file; other agents, and any session that changes such a file another way, read it first.

- **UI look (Block, style B):** colours, fonts, nine-patch art (`assets/ui/`, from Block's art pack via `tools/ui/import_ui_art.py`) and Themes come from `UiStyle` (leather for the HUD and menus, parchment for the field guide).
  New panels use `HUD.panel_style()` or the root Theme instead of their own colours; new UI art goes in `assets/ui/` with its margins in `UiStyle.MARGINS`.
  Set font sizes with the Theme or `add_theme_font_size_override` so the text size option scales them (`TextSize`); a size passed to `draw_string` doesn't follow it.
  Never cache a Theme or Font in `Engine` metadata: it outlives the renderer and crashes headless runs at exit.
- **A new shader that draws something in the world ends with `ALBEDO = dreary_look(...)`** (`scripts/world/dreary.gdshaderinc`), so a dreary day drains its colour too, or is named in `tests/smoke_dreary_days.gd` with why not (`docs/design/dreary-days.md`).
- **Share materials between things the world has many of.** Every material makes a uniform set on the graphics card, and a long run that explores a lot used up the D3D12 descriptor heap (Kyle, 2026-12-20: about 8,000 generated logs with three materials each); after that new trees, tiles and water weren't drawn.
  Give a log, stump, item or piece a material shared by its kind (cached on the view, like `EntityViews._surf`, `_wood_material` and `marks_material`), and put what differs per thing in `instance uniform`s (`set_instance_shader_parameter`) or the MultiMesh's instance data, never a new material per entity.
- **Keep draw calls down: share meshes too, and batch MultiMeshes (the draw call pass, 2026-12-21).** Block's High F10 run spent 20 of a 26 ms frame in the engine's draw step, which grows with the draws (the renderer records every draw again when the frame ends), not with triangles.
  The renderer draws MeshInstance3Ds with the same mesh and material as one instanced draw, so give the parts of things the world has many of a shared mesh per size or shape (cached, like `AnimalModels._box`), never a new mesh each.
  A MultiMesh is always a draw of its own (in every pass, shadows too): don't make one per small group of things; join them over a wide area as `TileBatches` does for `EntityViews`' tiles and `LogBatches` for the lying logs (a shader that needs a size per instance takes it from the MultiMesh's custom data and applies it itself, and the MultiMesh gets a `custom_aabb`; question 1551), and `GroundGroups` does for the ground's chunks in the middle distance.
  To see where draws come from, hide groups of nodes and read `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` on lavapipe (the census probe in `/mnt/project-files/tools/lag-probe/`).
- **Mind video memory: a 6 GB card is the Optimum tier's measure (the video memory pass, 2026-12-21).** Kyle's RX 5600 XT showed 6.8 to 7.3 GB on High before the grass and draw call passes.
  Don't keep a whole copy of a mesh per variant on the graphics card: vary it in the shader by an instance parameter, as tree trunk steps do (`TreeGirth`, `girth_k`), and keep points only the CPU reads in main memory (`TreeGirth.positions`).
  Build meshes made in code by the hundred indexed and packed, as `VoxelItems` does (`VoxelItems.PACKED`); a copy keeps the flag.
  Picture files the world draws are compressed with mipmaps unless Block chose otherwise after pictures (question 1601).
  A texture array stays within Direct3D 12's 4096 layers x mip levels (`BlockTextures.MAX_SUBRESOURCES`, at most 585 layers of 64 px art): one array of 600 crashed every Windows run as a world opened (2026-12-24), and the Linux CI on Vulkan never sees it, so the smoke test checks it; when an array nears the limit, split it as the block and entity arrays are (`docs/design/textures-and-models.md`).
  The entity textures come in pages of 512 layers (`BlockTextures.ENTITY_PAGE_LAYERS`, three pages, 1,536 layers; pull request 819): a new shader that reads them includes `entity_pages.gdshaderinc` and samples with `ent_tex`/`ent_tex_grad`, never `texture(textures, ...)`, and a material gets them from `BlockTextures.bind_entity_pages` (the smoke test fails a shader that reads `textures` directly).
  To see where video memory goes, read `RENDER_TEXTURE_MEM_USED` and `RENDER_BUFFER_MEM_USED` (the F10 report prints both) and measure caches with `RenderingServer.mesh_get_surface` on lavapipe (`docs/report/2026-12-21-video-memory.md`).
