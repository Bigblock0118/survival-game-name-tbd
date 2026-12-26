STONE AND EMBERS — BIRD NESTS AND EGGS
Private art review. No repository modifications or pull requests posted.

6 original world nest models (2 variations each of duck, goose, grouse).
6 optional bare/empty nest models for future use after egg collection.
3 picked egg models (raw, boiled, roasted), 3 matching inventory icons,
and 9 matching distant sprites (6 stage variants, 3 legacy aliases).

The native voxel data preserves the game's existing species and item IDs.
Clutch sizes follow plants.json at the inspected main snapshot (duck 5,
goose 4, grouse 3), rather than real wildlife clutch counts. Nest silhouettes
and bedding are influenced by real bird nest photographs, but all geometry
and textures were constructed originally, using angular cuboid cells.

AFTER APPROVAL — Claude / integration owner:
- Merge nest_voxel_models.json into assets/models/voxel_plants.json.
- Merge nest_model_registrations.json into data/textures.json's models map.
- Merge egg_voxel_items.json into assets/models/voxel_items.json.
- Merge sprite_frames.json into data/far_art.json's sprite_frames map.
- Copy the corresponding 9 entity sprites and 3 item icons from assets/ to
  the equivalent existing paths in the checkout. Retain unrelated entries.
- Do not replace whole shared registry files; only merge the listed keys.
- The optional_empty_nests.json models are art-only extras and are NOT
  registered. The current game doesn't expose a separate empty-nest art
  stage. Claude may wire them up in a separate integration if wanted.
- Keep gameplay, species definitions, spawning, picking and cooking unchanged.
- Test Godot import, near/far visual transitions and game performance.
  The new nests have more cell geometry than most original plants, and the
  picked eggs use more boxes. The models use the native scheme but have not
  been play-tested. Validation.json shows measured sizes and counts, including
  the <=32 distinct colors constraint for picked egg models.

Base snapshot inspected: 6606a5a313b13966ab3ea4950f8047fe7e3903d5.
Source generation is reproducible: GAME_REPO=/path/to/game python
source/nest_models.py then GAME_REPO=/path/to/game python source/render_nests.py
(Python, NumPy and Pillow; uses the repo's Grid and far_sprites helper).
Preview JPEGs show actual exposed cube faces under review lighting, not
in-engine captures. All models are rooted at surface level. No photo pixels
are copied into the assets.
