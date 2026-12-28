# Red ochre seams and pyrite nodules

- Pull request: PRNUM
- Files: `assets/models/voxel_plants.json` (plant.ochre_seam_mature_1 and _2, plant.pyrite_nodules_mature_1 and _2), `assets/textures/entities/` (plant_ochre_seam_mature_1 and _2, plant_pyrite_nodules_mature_1 and _2), `data/far_art.json` (their frame sizes)
- How: made with an AI assistant as a generator script, kept as `tools/plants/limestone_deposits_models.py`, which writes the voxel models; the far sprites are baked from them by `tools/plants/far_sprites.py ochre_seam,pyrite_nodules`. Run both from the repository root.
- Third-party material: none ships. Mineral photographs were looked at as reference only, licences not checked: [mindat.org](https://www.mindat.org/min-5579.html), [mineralmike.com](https://www.mineralmike.com/products/complex-intergrown-pyrite-cube-specimen), [cristallia-mineraux.com](https://cristallia-mineraux.com/pierres-brutes/2285-pyrite-espagne.html).
- Changes to third-party material: none
