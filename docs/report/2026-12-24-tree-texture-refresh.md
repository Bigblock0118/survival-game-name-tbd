# Tree texture refresh (asked for by Kyle, 2026-12-24)

Branch `claude/project-thread-uecmuj`.
Kyle had ChatGPT redraw the old tree art from the "old textures" list; this branch swaps the 26 files in.

## What the player sees
- New bark for oak, birch (and its dark foot), Scots pine (and its upper flakes), spruce, elm and yew.
- New leaf and needle surfaces for the six species, new cut-out leaf and spray cards for oak, birch, pine, elm and yew (spruce uses `spray_spruce`), and new cut-log end grain for all six.

## How it works
- Art only: the 26 PNGs in `assets/textures/entities/` are replaced under the same names, so `data/textures.json` and every `.import` file stay as they were.
  All are 64x64, the same colour mode as the files they replace (RGB, or RGBA for cut-out cards).
- The imports are unchanged (`importer="image"`); the game builds mipmaps and compresses when it loads them, as for every other entity texture.

## Not covered (left for follow-up)
- Standing oak and birch are `.glb` models with their art embedded, so these PNGs don't change the standing trees themselves (they do change logs, stumps and end grain).
- Far views of pine, spruce, elm and yew are baked impostors (`assets/models/trees/impostors/built/`) and still show the old art until `tools/trees/bake_built_impostors.gd` is run again.
- Not tried on a real graphics card yet.

## Tested
- Smoke test (see the pull request).
- Old against new pictures: `/mnt/project-files/tree-texture-refresh/old_vs_new.jpg` (project files).
