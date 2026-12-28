# Chalk and flint-band pictures

- Pull requests: 986, and the flint redraw of 2026-12-28 (`docs/release/provenance/2026-12-28-chalk-flint-natural.md`)
- Files: `assets/textures/blocks/chalk_top.png`, `chalk_side.png`, `flint_band_top.png`, `flint_band_side.png`, `chalk_rubble.png`; `assets/textures/items/chalk_rubble.png`, `chalk_powder.png`, `white_paint.png`, `white_water_paint.png`
- How: the five block pictures are drawn by `tools/ground/chalk_textures.py` (numpy and Pillow, a fixed seed per picture; run from the repository root). The four item icons are the game's own `limestone_rubble`, `ochre_powder`, `red_paint` and `red_water_paint` icons, recoloured to white by the same script.
- Third-party material: none
- Changes to third-party material: none
