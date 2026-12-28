# Red ochre seams and pyrite nodules

- Pull request: 1048
- Files: `assets/models/voxel_plants.json` (plant.ochre_seam and plant.pyrite_nodules, mature and dug, two each), `assets/textures/entities/` (plant_ochre_seam and plant_pyrite_nodules, mature and dug, two each), `data/far_art.json` (their frame sizes)
- How: made with an AI assistant as a generator script, in the colours of a first set of AI-assisted models it replaces, kept as `tools/plants/limestone_deposits_models.py`, which writes the voxel models; the far sprites are baked from them by `tools/plants/far_sprites.py ochre_seam,pyrite_nodules`. Run both from the repository root.
- Third-party material: none ships. Mineral photographs were looked at as reference only, licences not checked: [mindat.org](https://www.mindat.org/min-5579.html), [mineralmike.com](https://www.mineralmike.com/products/complex-intergrown-pyrite-cube-specimen), [cristallia-mineraux.com](https://cristallia-mineraux.com/pierres-brutes/2285-pyrite-espagne.html).
- Changes to third-party material: none
