# Empty duck, goose and grouse nests

- Pull request: 902 (Fixes pack); the art first came in pull request 680.
- Files: `plant.*_nest_empty_*` in `assets/models/voxel_plants.json`, `assets/textures/entities/plant_{duck,goose,grouse}_nest_empty_{1,2}.png`, their entries in `data/textures/empty_nests.json` and `data/far_art.json`.
- Made by: Codex drew the voxel models (pull request 680); Claude Code put them in the game and added the distant sprites.
- How: the models were built by Python scripts (NumPy, Pillow) that the [art pack's notes](../../previews/codex-bird-nest-art/approved-assets/README.txt) name as `source/nest_models.py` and `source/render_nests.py`; those scripts are not in the repository.
- Third-party material: real nest photographs, listed in [PHOTO_REFERENCES.txt](../../previews/codex-bird-nest-art/approved-assets/PHOTO_REFERENCES.txt), used as reference only; the pack's notes say no photo pixels are copied into the art. Their licences are not recorded, and none of them ships.
- Changes to third-party material: none.
- Approved by: Kyle, from the preview pictures of pull request 680, which the pack's notes call "optional" for the empty nests; wiring them in was Kyle's ask on 2026-12-26.
- Unknown: the AI model Codex used; how the distant sprites of the empty nests were baked.
