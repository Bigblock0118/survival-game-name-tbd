# Chert and flint told apart (2026-12-22)

Block: "chert stone and flint need different models".
Branch `claude/project-thread-nlgilh`.

## What was wrong

- The chert stone and the flint nodule were the same knobbly nodule shape with almost the same cream rind; only the small broken end differed (grey for chert, black for flint).
  On the ground and in the inventory they read as the same stone.
- The chert core was a cool blue-grey, unlike the warm chert of the tools knapped from it.

## What changed

- Chert stone: a flat, angular block broken out of a chert bed (about 23 x 10 x 17 cm), tan weathered skin on its top and bottom with flecks of limestone crust, waxy warm grey-brown broken sides in darker bands along the bedding, and one corner knocked off as a fresh flake scar.
  New shape `bed` in the art generator's `knap_stones_voxel.py`.
- Chert core: the same faceted core, now in the warm grey-brown of chert tools with the bedding bands and a patch of tan skin.
- `data/items.json`: the chert stone's `knap` palettes (so the knapping piece matches the stone) and the chert stone and core colours.
- Field guide: the chert line on the knapping stones page says how to tell it from flint.
- Flint is unchanged (Block approved it the same day); flakes and tools already differed (warm chert, black flint).
- Only `chert_nodule` and `chert_core` changed in `assets/models/voxel_items.json` and their icons.

## Tests

- `tests/smoke_knap_stones.gd`: a chert stone's skin is tan, not flint's cream; chert is warm grey-brown inside; the chert stone is a flat block lower than a flint nodule; chert and flint cores have their own models.
