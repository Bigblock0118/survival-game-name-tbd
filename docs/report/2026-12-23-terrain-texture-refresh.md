# Terrain texture refresh (Kyle)

First draft on branch `codex/terrain-texture-refresh`, approved from the artwork review sheets and awaiting Claude Code review and in-game visual testing.
19 original replacement block albedos use the existing 64×64 RGB format and filenames: dirt, grass, loose dirt, granite, granite rubble, bedrock, limestone, limestone rubble, chert, chert rubble, gravel, loose gravel, clay and loose clay.
Dirt, grass and granite variants share a close mean colour, and the terrain art is drawn with wrapping features instead of baked directional lighting.
The grass side keeps its grass cap and horizontally repeats.
Sand, path and other terrain artwork stay unchanged to avoid overlapping existing pull requests.
This branch changes no gameplay, texture registry, import settings, shaders, world-generation code or save format.
All 19 PNGs match the approved review package byte for byte.
Godot 4.8 stable asset import passed, and the targeted `test_textures` smoke run passed 55 checks with zero failures, including the 559-layer 64×64 texture array, valid mesh layer indices and one brightness shade on open grass tops.
Full CI and in-game visual testing remain.
