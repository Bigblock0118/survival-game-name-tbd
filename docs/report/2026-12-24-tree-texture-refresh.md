# Tree texture refresh (asked for by Kyle, 2026-12-24)

Branch `claude/project-thread-uecmuj`.
Kyle had ChatGPT redraw the old tree art from the "old textures" list; this branch swaps in 20 of the 26 files.
The six end grain files are left to PR 731 (wood rings on both cut faces), which owns them.

## What the player sees
- New bark for oak, birch (and its dark foot), Scots pine (and its upper flakes), spruce, elm and yew.
- New leaf and needle surfaces for the six species, new cut-out leaf and spray cards for oak, birch, pine, elm and yew (spruce uses `spray_spruce`).

## How it works
- Art only: the 20 PNGs in `assets/textures/entities/` are replaced under the same names, so `data/textures.json` and every `.import` file stay as they were.
  All are 64x64, the same colour mode as the files they replace (RGB, or RGBA for cut-out cards).
- The imports are unchanged (`importer="image"`); the game builds mipmaps and compresses when it loads them, as for every other entity texture.

## Far views
- The baked far views of pine, spruce, elm and yew (`assets/models/trees/impostors/built/`, 3 trees each, albedo and normal) were re-baked with `tools/trees/bake_built_impostors.gd --only=pine,spruce,elm,yew` so the far trees match the new near art.
- `data/far_art.json` got the new quad sizes from the bake (a few hundredths of a metre) and its numbers were rewritten as `4` for `4.0`.
- Overlap: PR 664 (far bare trees) also edits `data/far_art.json` and the bake tool, and adds `_bare` atlases; expect a small conflict in `far_art.json` for whichever merges second (re-run the bake then).

## Not covered (left for follow-up)
- Standing oak and birch are `.glb` models with their art embedded, so these PNGs don't change the standing trees themselves (they do change logs, stumps and end grain).
- Not tried on a real graphics card yet.

## Tested
- Texture, tree and far-art smoke steps: 0 failed.
- Old against new pictures: `/mnt/project-files/tree-texture-refresh/old_vs_new.jpg` (project files).
