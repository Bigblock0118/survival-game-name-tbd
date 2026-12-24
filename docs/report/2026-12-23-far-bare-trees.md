# Far bare trees show their branches (2026-12-23)

Asked for by Kyle ("leafs are bugging", "fix the bare trees"), from a winter screenshot: the near oak was drawn from its real branches, and every tree behind it was a see-through cloud of specks.

## The cause

A tree further off than 25 m (oak, birch) or the tree detail distance (elm, alder) is one quad showing a baked picture of the tree in leaf.
When the leaves were down, `tree_impostor.gdshader` hid four crown pixels in five and painted the rest twig brown.
The picture has no branches under its leaves to show, so what was left was the crown's outline in random dots.

## What changed

- Each far view of a leaf-dropping tree has a second picture, the bare tree in the same frames: `oak_bare.png`, `birch_bare.png` and three each for elm, alder and the wildwood's beech, lime, ash, maple, hornbeam, crab apple and wild cherry under `assets/models/trees/impostors/`.
  `tools/trees/bake_impostors.gd` draws the pack models without their leaf surfaces; `tools/trees/bake_built_impostors.gd` draws the built trees with the season set to full winter.
  `-- bare` on either bakes only these, so the leafy pictures in the repository are untouched.
- `tree_impostor.gdshader` shows the bare picture in each cell whose leaves have fallen (`bare_tex`, `has_bare`), and all of it once the tree is bare.
  It takes the nearer of the two frames for the bare picture's cover, not both, so branches aren't doubled between frames.
- The data names the picture (`"bare"` in `data/textures.json` impostors and `data/far_art.json` far views); `BlockTextures` checks the file exists.
- Evergreens and summer are unchanged. No save change.

## Cost

29 more compressed atlases with mipmaps, about 100 MB of video memory, loaded with the far views.
The wildwood's own leafy and normal atlases (30 files from pull request 554) are imported uncompressed and without mipmaps, which is several times that; this branch leaves them alone and says so in the pull request.
No more draws, and one or two more texture reads a pixel only where leaves have fallen.

## Checks

`tests/smoke_far_art.gd` (every leaf-dropping built tree's views each have a bare atlas the size of the leafy one, pine has none, the materials are set) and `tests/smoke_tree_pack.gd` (oak and birch).
Pictures were rendered with lavapipe (Vulkan), and Kyle looked at far winter trees on his graphics card (Radeon RX 5600 XT): "looks good".

## Leaves part out or part fallen

Kyle saw dark spots on far trees while flying in early spring (2026-12-23, with this branch in his test copy).
With the leaves part out, the far view dropped them in small square cells picked at random, a pixel or two wide from far off, so a leafy crown was dotted with holes and twig pixels.
They now go in soft-edged clumps about a metre across, with smaller clumps inside that fade out where they would be under a few pixels, so a crown thins in patches with its branches showing between them.
Seen on lavapipe only so far.

## Black specks on a real graphics card

Kyle's screenshots (2026-12-24, Radeon RX 5600 XT, Direct3D 12) still showed near-black specks over far crowns with the leaves part down; lavapipe never drew them.
The shader read the bare atlas inside the per-pixel "has this clump fallen" branch, and a texture read in a branch that differs between neighbouring pixels has no defined mip level, so a card may return anything along the clumps' edges.
That this is the cause is an inference from the code and from where the specks sit, not something measured on his card.
The two reads now happen before the branch, for every pixel of a leaf-dropping tree's far view.
The bake tools also give the bare atlases' clear pixels the mean colour of the frame's wood (`fill_clear`), so filtering and mipmaps don't mix black into twig edges.
