# Compressed far-tree textures (2026-12-21)

From the efficiency audit (questions 1600 and 1601, `docs/report/2026-12-21-efficiency-audit.md`): goes in only once Block approves the before and after pictures.
Branch `claude/tree-impostor-compress`.

## What changed

- The 24 baked far-view atlases of the built trees (`assets/models/trees/impostors/built/`, pine, spruce, elm and yew, albedo and normal, 2048 px) were imported uncompressed with no mipmaps, while the shader samples them with mipmaps.
  They now use the same import settings as the birch and oak far views: VRAM compressed (S3TC/BPTC on desktop), mipmaps, alpha test coverage kept.
- The normal atlases stay ordinary textures, not normal maps: their alpha holds the crown depth the shader reads.

## Numbers

Lavapipe (Vulkan, Forward+), WorldLighting at midday, a stand of built trees from 62 m out:

- Texture memory: 376 MB before, 178 MB after (about 200 MB less).
- Pixels that differ visibly (any channel by more than 16 of 255): 0.8 % of the wide view, 0.6 % of a long-lens view at the 60 m hand-over, 1.4 % of a very long lens on the crowns.
- Pictures: `/mnt/project-files/previews/tree-textures/far_trees_1.png` to `_3.png` (before above, after below).
