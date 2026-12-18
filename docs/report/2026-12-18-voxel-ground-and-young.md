# Voxel ground items, young animals and the smooth-model audit (2026-12-18)

Asked for by Block on 2026-12-18, after an audit of art that still needed work; branch `claude/project-thread-wjeas5`.

- Audit: every `.glb` under `assets/models` was measured for the share of its surface that is flat box faces.
  Only item sheets 15 and 16 (30 models) are fully blocky; the other 175 model files are smooth (list and previews in the project files, `previews/art-audit/`).
  Block decided every model and texture is blocky voxel; question 580 asks how the smooth ones change.
- Items whose approved voxel icon had no model (pottery extras, hides, husbandry, paints, rain capes, racks, woodwork) and Block's sheet 11 reference items (pottery, potsherd, grog, bark box and water container, maps, cattail roots) lie on the ground as box models (`VoxelItems`, 53 items) in crisp square pixels (`voxel_pixel.gdshader`).
- Young animals have their own look: down-covered ducklings and goslings, striped tuskless piglets, hornless lambs, kids with horn buds, big-headed pups.
- Tests: `tests/smoke_voxel_look.gd` (every voxel item has a centred model, a ground item near the camera draws through it, the young looks).
- The 32 pack tools are hand-built voxel models (question 580), drawn in the hand (`HeldModels.pack_model`) and lying flat on the ground (`VoxelItems.lie`); racks on the ground are empty frames, since a placed rack draws only what is on it.
- Left: the other smooth packs.
