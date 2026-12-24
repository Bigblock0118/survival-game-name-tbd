# Far bare trees show their branches (2026-12-23)

Asked for by Kyle ("leafs are bugging", "fix the bare trees"), from a winter screenshot: the near oak was drawn from its real branches, and every tree behind it was a see-through cloud of specks.

## The cause

A tree further off than 25 m (oak, birch) or the tree detail distance (elm, alder) is one quad showing a baked picture of the tree in leaf.
When the leaves were down, `tree_impostor.gdshader` hid four crown pixels in five and painted the rest twig brown.
The picture has no branches under its leaves to show, so what was left was the crown's outline in random dots.

## What changed

- Each far view of a leaf-dropping tree has a second picture, the bare tree in the same frames: `oak_bare.png`, `birch_bare.png` and three each for elm and alder under `assets/models/trees/impostors/`.
  `tools/trees/bake_impostors.gd` draws the pack models without their leaf surfaces; `tools/trees/bake_built_impostors.gd` draws the built trees with the season set to full winter.
  `-- bare` on either bakes only these, so the leafy pictures in the repository are untouched.
- `tree_impostor.gdshader` shows the bare picture in each cell whose leaves have fallen (`bare_tex`, `has_bare`), and all of it once the tree is bare.
  It takes the nearer of the two frames for the bare picture's cover, not both, so branches aren't doubled between frames.
- The data names the picture (`"bare"` in `data/textures.json` impostors and `data/far_art.json` far views); `BlockTextures` checks the file exists.
- Evergreens and summer are unchanged. No save change.

## Cost

Eight more compressed atlases with mipmaps, about 33 MB of video memory, loaded with the far views.
No more draws, and one or two more texture reads a pixel only where leaves have fallen.

## Checks

`tests/smoke_far_art.gd` (elm and alder views each have a bare atlas the size of the leafy one, pine has none, the materials are set) and `tests/smoke_tree_pack.gd` (oak and birch).
Pictures were rendered with lavapipe (Vulkan), and Kyle looked at far winter trees on his graphics card (Radeon RX 5600 XT): "looks good".

## Not done

- Leaves part-fallen still go in square cells on the far view, as before.
- The wildwood's trees (pull request 554) need their bare pictures baked once it is on main.
