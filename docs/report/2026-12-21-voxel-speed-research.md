# How voxel games stay fast: research against our numbers (2026-12-21)

Asked for by Block (2026-12-21): "Can you research that information, as well as Minecraft, and any similar game worlds."
The coordinator's brief named Vintage Story, Minecraft and its mods (Sodium-style renderers, chiseled or half-metre block mods), Luanti, Teardown, Valheim and Space Engineers, and asked for ideas ranked by likely gain for Godot 4.8 and GDScript and by fit with the planned systems.
This is research only: no game code, data or art changed, and nothing here is a decision.
The choices are questions 1620 to 1629 in `docs/questions/q1620-voxel-speed-research.md`.

## How it was done, and how far to trust it

- Public sources only: developer blogs and talks, the games' own documentation and settings files, the Godot documentation (source of its docs on GitHub), modders' public pages and changelogs, and forum threads.
  No game files were used, and no code was copied.
- Pages were read through a summarising fetch tool, so a figure is "as the page says it", not something I measured.
  Where a page is a mod author's own benchmark, or a forum player and not a developer, the report says so.
- Several things I looked for could not be confirmed from public sources, and are listed in "What I could not find" so nobody assumes they were checked.
- Our numbers come from the notes already in the repo (`docs/report/2026-12-21-draw-calls.md`, `2026-12-21-grass-triangle-cut.md`, the efficiency audit of PR 376, `docs/design/chunk-streaming.md`) and from reading `chunk_mesher.gd` and `chunk_renderer.gd` on main (`a9398008`).
  I did not run the game for this report.

## Where we stand, in one paragraph

The ground is cut into 16 x 16 x 16 block chunks, each meshed on worker threads by a face-culling mesher that splits faces next to 0.5 m cells, and drawn as one `MeshInstance3D` with an opaque and a water surface, hidden past the view distance by `visibility_range_end`.
There is no merging of coplanar faces, no hidden-chunk culling and no coarser ground far away, so a High view (300 m) is about 2,500 to 2,750 chunk meshes and about 850 draws per view in the census.
After the draw call pass (PR 371) the census view makes about 2,140 draws; Block's last F10 runs, made before PR 371, had a draw step of about 20 ms of a 28 to 35 ms frame, which follows view distance and draw count, not triangles.
Kyle's earlier runs (RX 5600 XT, before the grass and draw cuts) were limited by the graphics card instead: 20 to 24 million triangles and 6.8 to 7.3 GB of video memory on a 6 GB card.
So there are two limits to serve: draws on the main thread (Block's PC) and triangles and video memory on the graphics card (Kyle's PC).
Each idea below says which one it helps.

## What the other games do

### Minecraft (vanilla and the performance mods)

- **Chunk sections, face culling and one buffer per section** are the baseline everyone starts from; our mesher already does the first two.
- **Cave culling** (Tommaso Checchi, 2014, public blog): for each 16 x 16 x 16 section, a flood fill through its open blocks records which of its six faces connect (15 bits a section, recomputed when an opaque block changes, about 0.1 to 0.2 ms on a phone, done on a background thread).
  At render time a search from the camera follows only paths that can enter and leave through connected faces.
  The author reports it culls 50% to 99% of cave geometry, and that it was backported to the PC game.
  A later write-up (Douira's angle check for Sodium, and a faster variant by another author) adds about 11% and then 5 to 25% more sections culled for about 60 ns more per search step.
  Sodium has since moved this graph search to run asynchronously, independent of the frame (changelog 0.9.1: "avoids the frame rate dropping when the camera is moved").
- **Sodium's draw submission**: Sodium replaces the chunk renderer with multi-draw (many chunk draws in one call) and compact vertices; its own pages name no figures.
  A third-party article quotes about 90% less CPU overhead and about 40% less video memory and bandwidth, but doesn't say where the numbers come from, so treat them as unconfirmed.
  The latest changelogs add an "incrementally defragmenting auto-sizing multi-arena allocator" for terrain buffers, to cut buffers being resized as chunks load and unload.
  Sodium needs OpenGL 4.5, against vanilla's 3.3.
  The lesson for us is not to copy this (Godot owns draw submission and doesn't offer multi-draw for `MeshInstance3D`), but to see what it replaces: thousands of separate chunk draws.
- **Nvidium** goes further (mesh shaders, nearly GPU-driven culling, Turing or newer only), which shows where the ceiling is, and is not reachable from Godot's high-level rendering.
- **Level of detail**: Distant Horizons draws far terrain as simplified models out to thousands of blocks, recommends a vanilla distance of 8 to 12 chunks, and says to expect "at least 2 to 4 GB more RAM than vanilla" at higher settings.
  Voxy does the same and needs OpenGL 4.6.
- **Entity Culling** (a mod) tests line of sight on spare CPU threads every few ticks and skips drawing, and optionally ticking, entities and block entities that can't be seen; it needs a spare core to help.
- **Vulkan**: Mojang announced (2026) that Java Edition is moving from OpenGL to Vulkan for "eventual performance gains", with no numbers.

### Vintage Story (the closest game to ours)

- It meshes blocks into shared mesh pools (`MeshDataPool` groups many meshes into large shared vertex buffers to avoid many small GPU allocations), sorts them into render passes (opaque, liquid, transparent, top) and packs block textures into atlases (public API docs).
- The developer (Tyron, in a 2023 forum post) said they would "rather suggest to add better LOD and/or switch to Vulkan" if the team went after GPU-bound work, and that they wouldn't start before late 2025 or much later.
  So stock Vintage Story has no far-ground LOD; the wiki says "much above 512 blocks" is very demanding and suggests 128 to 192 blocks for low memory.
- Players on an RX 5700 and Ryzen 5 3600 report about 60 FPS at a view distance of 192 to 224 (forum posts, not developers).
  Our High preset draws 300 m and Medium 160 m, so Medium is in the same range as what VS players on Kyle's class of card settle on.
  The games' chunks and content differ, so this is a rough guide only.
- **Performance mods tell us where the stock game hurts** (the authors' own tests, so figures are theirs):
  - Optimum: chunk building moved from one thread to several; greedy meshing is listed among its changes; terrain builds 41% faster than stock in one release; at 4K and a view distance of 512 it reports 3.5 to 3.7 GB of RAM against 4.7 to 4.9 GB stock; re-tessellating dressed NPCs cost 50 to 230 ms in one frame, brought to about 7 to 9 ms with an opt-in setting; block entities rebuild their mesh only when their look changes; cold fire pits stop ticking.
  - Komet: its own tessellator writes straight into mesh arrays; distant chunks are built at half or quarter resolution (one bench at view distance 1,536 went from 7.5 to 5.2 ms a frame, about 30%); a far level of detail draws distant chunks as two-block and four-block cells (one scene 53 to 113 FPS, camera-pass triangles 16.1 to 6.9 million); chunk-mesh upload and build budgets spread over frames, and slow frames upload only one chunk; batched GPU occlusion culling (experimental when last noted); "skip deep chunks" stopped about 2,800 rebuilds every 10 seconds.
  - Tungsten (server side): claims 30 to 40% fewer garbage collection pauses by reusing lists and cutting allocations; one test avoided about 680,000 allocations in 12 minutes.
- **Chiseled blocks**: the game's own forum thread on why chiseled blocks lag has no developer answer, only players saying more detail means more surfaces to process.
  A mod author asks for a tool that merges a finished chiseled build into one mesh because the game "eventually starts to slow down" as detail grows.
  Nothing public that I found says how the game meshes a chiseled block.
- **Specs** (official page): minimum is a 2nd-generation Intel Core i3 or i5, 8 GB of RAM, a GeForce GT 440 class card or integrated graphics from 2016 or later (Intel HD 620, Radeon R5) with OpenGL 4.3, for about 25 FPS on low graphics with no mods; recommended is any Ryzen or a 4th-generation Core i5 or i7, 16 GB, a GT 1030 or RX 560 class card, for about 30 FPS on medium.
  An older third-party listing gives OpenGL 3.3 and 2 GB of video memory; I trust the official page.

### Luanti (formerly Minetest), open source

- Its settings file is itself documentation: `client_mesh_chunk` meshes an N x N x N cube of mapblocks together ("larger values reduce draw calls on strong GPUs"), `mesh_generation_threads` and `mesh_generation_interval` set the worker count and spacing, and `client_mapblock_limit` (7,500) and `client_unload_unused_data_timeout` (600 s) keep client memory bounded.
- Culling: `occlusion_culler` defaults to a breadth-first search (the old one is O(n³)), `enable_raytraced_culling` tests visibility by ray for small mesh chunks, and `server_side_occlusion_culling` can cut the blocks sent to clients by 50 to 80%.
- The default viewing range is 190 nodes, `undersampling` lowers the world's render resolution, and `transparency_sorting_distance` (16) limits depth sorting to the near field.
- Godot's `VoxelTools` (a public module for Godot 4) says much the same: a mesh block size of 32 instead of 16 cuts draw calls but slows edits; main-thread work is capped at about 8 ms a frame; in Godot 4 on Vulkan, destroying many mesh buffers at once makes main-thread spikes when moving fast (its mitigations: bigger blocks, a speed limit, a shorter LOD distance); collider creation costs 3 to 5 times the meshing.

### Teardown, Valheim, Space Engineers

- **Teardown** isn't a mesh game: each object is a 3D volume texture, one byte a voxel through a 256-colour palette, drawn as its bounding box and ray-marched, with extra half-size and quarter-size levels so empty 2 x 2 x 2 and 4 x 4 x 4 blocks are skipped (Dennis Gustafsson's renderer, described in a public write-up).
  The world's shadows come from a coarse 1-bit occupancy volume (262 MB for the Marina level).
  Its destruction splits objects into disconnected pieces, each its own object.
  What carries over: skip empty space in blocks cheaply (we already do for empty and solid chunks), and keep a separate coarse picture of the world for things that don't need detail.
  Its ray-marched renderer does not carry over to Godot.
- **Valheim** is not a voxel game, but its public performance mod lists the fixes the community needed: batching with a stated limit ("dense forests lose front-to-back sorting, which can waste GPU fill and cancel the gains"), a cap on physics updates a frame, threaded terrain collision baking (terrain can vanish with it on), caching structural-integrity results for large bases, culling audio sources and particles, and time-slicing reflection probes.
  The structural-integrity caching is the nearest thing to our support and falling checks, and the dense-forest warning is relevant to our tile batching.
- **Space Engineers**: the studio's 2016 render plan (public blog) merges models into shared buffers by triangle-count bucket, instances per model, culls on the GPU with a depth pyramid, drops far grids, and moves updates to a low-priority thread.
  It is a plan, not a results report, and its engine is custom.

### General

- **Greedy meshing** (a well-known public write-up by Mikola Lysenko): naive meshing makes 6 quads a voxel, culled meshing keeps only surface quads, greedy merges coplanar neighbours into rectangles.
  In its own demos 690 quads became 22, a sphere 4,770 became 2,100 and noise 2,198 became 1,670.
  Caveats the author names: faces only merge where lighting at their corners matches (ambient occlusion limits it) and where the block type or texture matches, and merged quads can leave T-junction cracks.
  The write-up suggests a fast mesher first and the greedy pass later when idle.
- **A small engine's lessons** ("The Poor Man's Voxel Engine"): big 80 x 80 x 80 arrays ended up in .NET's large object heap and caused collection trouble, so they were split into 10 x 10 x 10 sub-chunks because about 90% were empty; vertex and index arrays were pooled in power-of-two sizes; partial vertex buffer updates "never really worked reliably".
- **Godot's own advice** (docs on GitHub):
  - A `MultiMesh` has no culling of individual instances, only all or none, so use one per area of the world.
  - Meshes with the same mesh and material are instanced automatically in Forward+ if opaque or alpha-tested.
  - Visibility ranges (HLOD) can swap a group of meshes for one coarser mesh at a distance, keeping the culling of the small ones up close.
  - Automatic mesh LOD (meshoptimizer) works on imported scenes and also on `MultiMeshInstance3D`, and has a per-viewport pixel threshold, `mesh_lod_threshold`.
  - Occlusion culling in Godot uses baked occluder meshes of static geometry, drawn to a small CPU buffer; the docs warn that detailed occluders can overload the CPU, and that `MultiMeshInstance3D` is not baked.
  - Large worlds should load in tiles on demand to keep memory in check.

## Published specs, side by side

| Game | Minimum | Recommended |
|---|---|---|
| Minecraft Java, new (July 2026) | 4 cores (i3-10100, Ryzen 3 3100, M1), GTX 950 / RX 460 / Arc A310 / the i5-6400's integrated graphics, 8 GB (12 GB with integrated graphics), Vulkan 1.3 card with 2 GB; aim 1080p at 30 FPS on Fast | i5-12400 / Ryzen 5 5600 / M2 Pro, **RTX 2060 / RX 5600 XT** / Arc A580, 6 GB of video memory, 16 GB; aim 1080p at 60 FPS on Fancy |
| Minecraft Java, old | i3-3210, Intel HD 4000, 2 GB | i5-4690, GeForce 700 series, 4 GB |
| Vintage Story | i3/i5 2nd generation, GT 440 or integrated from 2016 (HD 620), OpenGL 4.3, 8 GB; about 25 FPS low | Ryzen or 4th-gen i5/i7, GT 1030 / RX 560, 16 GB; about 30 FPS medium |
| Valheim | quad core, GTX 950 / HD 7970, 8 GB | i5 or Ryzen 5, GTX 1060 / RX 580, 16 GB |
| Space Engineers | i5-7600K, GTX 750 Ti / R9 270X, 8 GB | quad i7 at 4.5 GHz, GTX 1070 / Vega 56, 16 GB |
| Teardown (third-party docs site) | quad core, GTX 1060, 4 GB | i7, RTX 30 series, 16 GB; integrated graphics not supported |
| Godot 4 exported games (Forward+) | integrated graphics with full Vulkan 1.0 (HD 510, Radeon R5) | dedicated with Vulkan 1.2 (GTX 1050, RX 460), 4 cores (i5-6600K, Ryzen 5 1600) |
| Sodium | OpenGL 4.5 | |

Two things stand out for the spec-tier thread:

- Minecraft's new recommended card is the RTX 2060 and the RX 5600 XT, the same two cards behind our own target (an RTX 2060 class card, with Kyle's RX 5600 XT as the measure; Block, 2026-12-21), and it states its targets as a resolution, a frame rate and a preset (1080p, 30 FPS, Fast; 1080p, 60 FPS, Fancy), not as a card alone.
- Minecraft needs 12 GB of RAM with integrated graphics and Vintage Story names integrated graphics from 2016 as its minimum, so "playable by anyone who plays Minecraft mods and Vintage Story" (Block, 2026-12-21) points at a floor of a 4-core CPU, integrated graphics or a GTX 950 class card, and 8 to 12 GB of RAM, running a Low preset at roughly 30 FPS.
  Block's test machines (ASUS VivoBook with a GTX 1050, GMKtec K10 with Iris Xe, GMKtec M8 with a Radeon 660M) sit at or just above that floor, so F10 runs on them are the proof.

## Ideas, compared with our numbers, ranked

"Gain" is a guess from the sources and our census notes, not a measurement.
"Helps" says which limit: **draws** (main thread, Block's PC), **GPU** (triangles and video memory, Kyle's PC) or **RAM**.

| Rank | Idea | Helps | Likely gain | Fit and cost |
|---|---|---|---|---|
| 1 | Merge the middle-distance ground into big meshes and coarsen the far ground (question 1550 and 1620) | draws, GPU | High: the ground is the biggest source of draws left (about 850 of 2,100) and the High view is 2,500 meshes | Backed by Luanti (`client_mesh_chunk`), Zylann (block 32), Komet (far levels), Godot's HLOD advice. Medium effort; needs seams and a remesh of a group on an edit; fits quarter-block terrain |
| 2 | Three throwaway measurements before building anything (question 1621) | all | Tells us the real gain of ranks 3 and 4, and what the chunk meshes cost in video memory, for a few hours of probe work | No game change. How many quads greedy meshing would remove, how many chunks are hidden, how much video memory the chunk meshes hold |
| 3 | Greedy quad merging for flat faces (question 1622) | GPU, RAM | Medium: fewer triangles and vertices; little for draws. Kyle's card was triangle-limited, Block's is not | Our block shader samples a texture array with world-position UVs and Kyle's one-shade-per-material change removed the random tint, so merged faces would tile and match; 0.5 m cells, water and wear marks limit it. Worker-thread cost in GDScript is the risk |
| 4 | Skip chunks that can't be seen (question 1623) | draws, GPU | Unknown on the surface, high in caves and when digging down; cheap first step is to not draw enclosed chunks | Our terrain is mostly open and rolling, so a full visibility graph pays mainly in karst caves (`docs/design/caves.md`) and mines; Godot's built-in occluders don't suit changing voxels |
| 5 | Give memory back (PR 376's question 1602, with Luanti's limits as a model) | RAM | High for long sessions: 60 MB a region, never freed | Luanti keeps at most 7,500 client blocks and drops unused data after 600 s; Optimum's 512-block view held 3.5 GB; already ranked 4 in the efficiency audit |
| 6 | Free and upload chunk meshes gradually (question 1624) | draws (spikes) | Low to medium: Zylann reports spikes when many buffers are destroyed at once on Vulkan | Our walk test would show it; `FrameBudget` already spreads builds, freeing may not be spread |
| 7 | Don't run or draw what can't be seen: animals and entities (question 1625) | draws, CPU | Low to medium: animals were about 530 draws after PR 371; far animals already step less often | Entity Culling and Godot's `VisibleOnScreenEnabler3D`; fits husbandry with big herds |
| 8 | Keep 0.5 m the finest sub-block step (question 1626) | all | Protects every number above | Vintage Story lets players chisel far finer and its community reports the slowdown; we have 8 cells a block and a fixed ceiling on cell faces |
| 9 | Cache support and cave-in checks (question 1627) | CPU | Low now, matters with big builds and mines | Valheim's mod caches structural integrity for large bases; not measured here |
| 10 | State the specs as target, resolution and preset (question 1628, and 1629 for the lowest tier) | none | Makes the spec tiers testable | Minecraft's wording; goes to the spec-tier thread |

Things the sources suggest we should **not** chase:

- Multi-draw, GPU-driven culling, mesh shaders and ray-marched voxels (Sodium, Nvidium, Space Engineers, Teardown): they replace the renderer's draw path, which Godot's high-level API doesn't let us do.
  The gain they chase (fewer, bigger draws) is what ranks 1 and 3 get by making fewer, bigger meshes.
- A Godot occlusion-culling setup for the ground (baked occluders don't follow digging, and a detailed occluder costs CPU).
- Separate GPU-instanced everything: our `TileBatches` already joins tiles per 4 x 4 block, and Valheim's mod notes the cost of over-batching dense forests (no front-to-back sort), which is the first thing to check if forests get slow after batching.

### What we already do that others describe

- Worker-thread meshing with static functions and packed arrays (Zylann: use bulk calls; Optimum: several workers); a per-frame upload and build budget (`FrameBudget`, as Komet and Zylann's 8 ms cap).
- Impostors for far trees and plants, and `visibility_range_end` per tile (Godot's own advice).
- One shared mesh per animal part so the renderer instances them (Forward+ automatic instancing).
- Tall grass in detail levels sent cell by cell, 210 draws and 0.8 ms a frame on Block's PC.
- Empty and uniform chunks are stored compactly and an empty mesh draws nothing (`VoxelWorld`; Teardown likewise skips empty blocks).
- Far animals and unseen calm animals step less often (the efficiency audit's item 10 asks for an index, which fits Entity Culling's idea).

## Chiseled blocks and gravity

- **Chiseled and half-metre blocks:** the evidence is thin.
  Vintage Story lets players chisel a block into many small voxels, and its community says builds with a lot of chiseling make the game slow down, without the developer saying why.
  Our cells are 0.5 m, 2 x 2 x 2 a block, and `ChunkMesher` emits per-cell faces only for blocks that are split, so the worst case is 8 cells and 24 outward faces a block.
  The cheap protections to keep: collapse a split block whose 8 cells are the same material back to one full block (check whether `Quality` or digging already does), and keep finer detail in placed voxel pieces (`VoxelShapes`), which are models and not ground cells.
  Question 1626 asks Block to confirm that 0.5 m stays the finest.
- **Gravity and falling blocks:** the public sources have almost nothing about the cost.
  Teardown turns disconnected pieces into new objects and syncs the destruction commands, not the voxels, over the network (80.lv interview); Valheim's mod caches structural integrity results.
  Our support and falling (`docs/design/shapes.md`) and the cave-in checks in mining are the places this would matter; I did not measure them, so question 1627 is a note for the next building or mining pass, not a finding.

## What I could not find

- How Sodium arranges its regions and culls, beyond changelog lines: I couldn't reach its source or an authoritative write-up through the fetch tool, and its README names no techniques.
- Any developer statement on how Vintage Story or a Minecraft chiseling mod meshes chiseled blocks.
- Draw call, vertex or memory figures per chunk in any of these games, apart from the ones quoted above.
- Valheim's and Space Engineers' terrain internals (only a mod page and a 2016 plan).
- Luanti's mesh-building internals beyond its settings (the mapblock mesh source is public and could be read for a follow-up).
- Godot's documented limit on how many `MeshInstance3D` draws the Forward+ renderer replays cheaply: our own census (PR 371) is the best number we have.

## Sources

- Minecraft Java system requirements, minecraft.net (July 2026): https://www.minecraft.net/article/minecraft-java-edition-system-requirements; and Tom's Hardware, 26 July 2026: https://www.tomshardware.com/video-games/pc-gaming/minecraft-system-requirements-raised-for-the-first-time-in-17-years-microsoft-now-recommends-16gb-of-ram-and-a-2020s-or-newer-cpu-to-run-the-java-edition
- Minecraft Vulkan announcement: https://www.minecraft.net/article/another-step-towards-vibrant-visuals-for-java-edition
- Advanced Cave Culling (Tommaso Checchi): https://tomcc.github.io/2014/08/31/visibility-1.html and https://tomcc.github.io/2014/08/31/visibility-2.html
- Voxel visibility write-up (angle refinement, faster search): https://cod.ifies.com/voxel-visibility
- Sodium (Modrinth page, README, changelog): https://modrinth.com/mod/sodium, https://github.com/CaffeineMC/sodium, https://modrinth.com/mod/sodium/changelog?page=5
- Third-party Sodium summary (figures unconfirmed): https://www.switchbladegaming.com/minecraft/sodium-vs-optifine/
- Nvidium: https://modrinth.com/mod/nvidium; Voxy: https://modrinth.com/mod/voxy; Entity Culling: https://modrinth.com/mod/entityculling
- Distant Horizons FAQ: https://blog.curseforge.com/distant-horizons-frequently-asked-questions/
- Vintage Story system requirements: https://www.vintagestory.at/sysrequirements; wiki performance page: https://wiki.vintagestory.at/Framerate_and_Performance
- Vintage Story API (mesh data and pools): https://deepwiki.com/anegostudios/vsapi/5.1-rendering-pipeline-and-meshes and https://apidocs.vintagestory.at/api/Vintagestory.API.Client.MeshDataPool.html
- Vintage Story forum: LOD thread https://www.vintagestory.at/forums/topic/11210-lods; view distance https://www.vintagestory.at/forums/topic/17715-question-about-render-distance/; chiseled blocks https://www.vintagestory.at/forums/topic/20340-why-do-chiselled-blocks-lag-game-clients/; merge mod request https://www.vintagestory.at/forums/topic/20368-merge-geometry-meshes-mod/
- Vintage Story performance mods (authors' own tests): https://mods.vintagestory.at/show/mod/57052 (Optimum), https://mods.vintagestory.at/show/mod/66599 (Komet), https://mods.vintagestory.at/tungsten (Tungsten)
- Luanti settings (`minetest.conf.example`): https://gogs.librecmc.org/OWEALs/minetest/raw/master/minetest.conf.example
- Godot VoxelTools performance page: https://voxel-tools.readthedocs.io/en/latest/performance/
- Godot documentation, 3D optimization, MultiMesh, mesh LOD, visibility ranges, occlusion culling, system requirements: https://github.com/godotengine/godot-docs/tree/master/tutorials/performance, https://github.com/godotengine/godot-docs/tree/master/tutorials/3d and https://github.com/godotengine/godot-docs/blob/master/about/system_requirements.rst
- Meshing in a Minecraft game (greedy meshing): https://0fps.net/2012/06/30/meshing-in-a-minecraft-game/
- The Poor Man's Voxel Engine: https://www.gamedeveloper.com/programming/the-poor-man-s-voxel-engine
- Teardown renderer (Acko): https://acko.net/blog/teardown-frame-teardown/; destruction and multiplayer: https://80.lv/articles/teardown-developer-breaks-down-multiplayer-and-voxel-destruction-tech
- Valheim Performance Optimizations mod: https://github.com/ontrigger/ValheimPerformanceOptimizations/wiki; Valheim requirements: https://ensigame.com/games/valheim/system-requirements
- Space Engineers: render plan https://blog.marekrosa.org/2016/08/guest-post-by-jan-hlousek-vrage-render_25/; requirements https://spaceengineersgame.com/system-requirements
- Teardown requirements (third-party): https://get-teardown.readthedocs.io/en/latest/tech/system-requirements.html
- Plant batching in Unity, as a comparison: https://discussions.unity.com/t/cornucopia-raw-dev-log-1-gpu-instancing-or-how-2-583-plants-became-3-draw-calls/1715462/1
