# Packed dry stone, diagonal paths and golder grain (2026-12-21)

Branch `claude/project-thread-tyckqg`, built after Block approved the previews (`/mnt/project-files/previews/chink-path-grain/`).
Answers built: questions 1403 (c), 1404 (b) and 1422 (b); new questions 1770 to 1772 (`docs/questions/q1770-packed-stone-diagonal-paths-grain.md`).

- Dry stone with its joints packed is two blocks now, `moss_packed_dry_stone_<rock>` (1 sphagnum) and `clay_packed_dry_stone_<rock>` (1 daub), each with its own texture on all six rocks, replacing `chinked_dry_stone_<rock>`.
  Block asked that "chinked" go from names because it resembles a slur and chose "packed".
  Saves from the first version load the old block as moss-packed (`BlockRegistry.id_of_saved`).
  The log wall and its feedback line still carry the old word; renaming them is the name-check thread's.
- A trodden, trail or packed top on a diagonal path reads its own diagonal drawing (`ChunkMesher._edge_code` marks it with 2 or 3 times `TURN_CODE`, the block shader reads `worn_diag_shift` layers on, mirrored for north-east).
  The drawings are the `pathdiag.*` entity textures, made by `ANGLE=45 tools/ground/trail_textures.py` (the straight drawings come out byte for byte as before).
- Ripe einkorn and barley are a warmer gold (`tools/plants/golden_grain.py`), and their far sprites are re-baked.
- Checks: `smoke_building_answers` (both packed blocks, their textures, the old save name) and `smoke_trail_look` (diagonal marks, wide patch has no direction, diagonal layers).
  The block shader compiles and draws a diagonal path on lavapipe (Vulkan), looked at once at low resolution; a colour check in game is Block's.
