# Sphagnum moss as a moss cushion (2026-12-20)

Asked for by Kyle (2026-12-20): "sphagnum moss looks like long grass it should have its own model".
Branch `claude/project-thread-4vn1u5`.

## What changed

- Sphagnum was a crossed sprite, the same shape as the grasses, reeds and rushes around the ponds.
- Within 40 m of the camera it is now a low voxel moss cushion (`plant.sphagnum_mature` in `data/textures.json` models, cells in `assets/models/voxel_items_extra.json` from `tools/items/items_voxel_extra.py`), drawn the way the wild einkorn and barley models are; the sprite still shows beyond.
- Two looks, picked per patch: a green and yellow-green cushion, and one mixing wine-red and rose heads with green, as real bog hummocks do; both about half a metre across and up to the plant's 0.15 m height, with brown stems and peat at the foot.
- A plant species with no growth stages that has a model (only sphagnum) is drawn at its height now, so a picked cushion sits low until it grows back, as its sprite did.

## How it was tested

- New smoke check in `smoke_voxel_look`: both cushion models build, stand on the ground, centred, about half a metre across and 0.1 to 0.22 m high.
- Rendered against the old sprite (`docs/previews/sphagnum/`).
