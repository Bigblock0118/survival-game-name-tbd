# Flint look (2026-12-22)

Block: "flint textures need to be fixed".
Branch `claude/project-thread-5gxk5w`.

## What was wrong

- Tools knapped from flint were drawn by scaling the chert tool's colours to flint's look colour (`[92, 88, 94]`), a flat cold blue-grey.
  In the game's midday light it read as slate, and the tools lost the light and shade of their facets.
- The flint nodule's broken face and the flint core used the same cold grey, so the stone did not look like flint either.

## What changed

Block chose "black glass, facets kept" from four looks (`/mnt/project-files/previews/flint/flint_options_icons_v1.png`); it agrees with Kyle's PR 436, which asked for black flint the same day.

- `data/materials.json`: flint's look is near-black (`[38, 35, 36]`) with a `ramp` of dark, middle and light tones.
- `StoneLooks.tone`: a stone with a `ramp` is drawn along it, by how bright each chert cell or icon pixel is, instead of its colour times that brightness; stones without one draw as before.
  Flint tools keep their facets: black glass whose ridges catch the light grey-brown.
- Flint nodule and core: new icons and ground models (art generator `knap_stones_voxel.py`, near-black inside with grey-brown flake scars, and ripple rings of a conchoidal break on the nodule's broken end); `data/items.json` flint colours and `knap` palettes match, so the knapping piece looks like the stone.
- Field guide: the knapping stones picture (`tools/guide/guide_art8.py`) and the flint line in `data/guide.json`.
- Only flint changed: every other stone's icons and models regenerate identically.

## Tests

- `tests/smoke_knap_stones.gd`: flint tools keep their light and shade along the ramp, are dark and not blue, a stone without a ramp keeps its plain colour, and the flint nodule's broken face is near-black.

## Open

Questions 1940 (ripple rings on chert too) and 1941 (pale stones look blue in sky light), `docs/questions/q1940-flint-look.md`.
