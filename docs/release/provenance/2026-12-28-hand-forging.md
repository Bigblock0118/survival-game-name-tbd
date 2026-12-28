# Metal being forged

- Pull request: 1089
- Files: `scripts/entities/smith_models.gd`, `scripts/entities/hot_metal.gdshader`, the "ring" sound in `scripts/player/feedback.gd`
- How: the models are built from cubes in code from `data/smithing.json`, the glow is a shader, and the hammer's ring is synthesised in code like the game's other tool sounds; written with an AI assistant
- Also `assets/models/power_models_fans.json`: the two fans split into a still part, a crank and a pulley by `tools/items/forge_art.py`, from the same cells as before
- Third-party material: none
- Changes to third-party material: none
