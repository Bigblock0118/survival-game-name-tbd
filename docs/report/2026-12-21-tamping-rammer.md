# Tamping rammer (2026-12-21)

Asked for by Block (2026-12-21, answering question 1144: keep the current tamping, and build a purpose-made rammer, with previews first).
Branch `claude/project-thread-qritnm`, draft pull request.

- What it is: item `tamping_rammer`, a raw-timber stock about 80 cm long with a hewn foot, a worn neck and two stick handles lashed across it.
  Recipe: 1 raw timber, 2 sticks, 2 cordage (hew the foot, carve the neck, lash the handles), so it is made with the first-day tools.
- What it does: it is a tamper with a `tamp` entry of 0.6 power and a 1.0 s swing, so loose dirt packs in 2 swings, loose clay and gravel in 3 (pole: 4 and 6).
  `Tamping` reads the item data, so only the crosshair hint text changed in code.
- Art: icon and ground model in the chunky voxel style from `rammer_voxel.py` (in the art generator folder), shown to Block as `previews/tamping-rammer/tamping_rammer_v1.png` and approved before they went in.
  The ground model comes through `export_voxel_items.py`, and `data/ground_spots.json` has its footprint.
- Guide: the "Tamping" paragraph of "First shelters" mentions it.
- Tests: `tests/smoke_early_building.gd` (`_rammer`): recipe, icon, ground model, swing counts for dirt, clay and gravel.
- Left (questions 1360 to 1364): the numbers, weight, wear, handle style and a wider foot.
  No co-op change is needed: tamping already goes through `request_swing`.
