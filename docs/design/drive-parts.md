# Drive parts: crown gears, upright shafts, the flywheel, the full-bin trip, leather belts and the treadwheel

Step 2 of automation (asked for by Block, 2026-12-28: "we need more machines and mechanical components to add automation"; plan in `docs/roadmap/automation.md`).
Block chose the parts on cards: question 100806 (a), all three drive parts (upright shafts with crown gears, a flywheel, a full-bin trip), and question 100805 (a), a treadwheel now and a horse whim once draft animals exist; the leather belt is question 1525 (c), rope belts first and leather belts later that lose less.
Code: `DriveParts` (`scripts/gameplay/drive_parts.gd`) for what is new about the four drive pieces, which stay `DriveTrain` pieces (entity type `drive`); `Treadwheels` (`scripts/gameplay/treadwheels.gd`), its own placed system (entity type `tread`), with `TreadHints`; both drawn by `DriveViews`.
Art and models: `tools/items/drive_parts_art.py` (preview `drive_parts_v1.png`, OK'd by Block, 2026-12-28; the built models are `drive_parts_v2.png`), parts in `assets/models/power_models_drive_parts.json`, ground kits in `assets/models/voxel_items_drive_parts.json`.
Numbers: `data/survival.json` under `power`: `parts`, `tread`, and `belt.loss_by_item`.
Smoke step: `tests/smoke_drive_parts.gd`.

## Pieces

- **Crown gear** (`crown_gear`, kind `crown`): a pegged crown wheel lying flat over a lantern pinion, in an open frame.
  It has no axis: level ports on all four sides, like a gear box, and vertical ports up and down (`DriveParts.vports`).
  It loses `loss_gear`, like a gear box.
- **Upright shaft** (`upright_shaft`, kind `upright`): a block-tall shaft in a post frame with two bearing collars.
  It has no level ports, only up and down.
  Right-clicked onto a crown gear or another upright shaft, an upright shaft or crown gear stands on top of it, a block higher (`DriveParts.goes_on_top`); a level piece can't be stood on one, and a run can't be carried on from one by its end.
  So a level run turns a crown gear, upright shafts carry the drive up through a floor, and a crown gear on top turns it level again.
- **Flywheel** (`flywheel`, kind `flywheel`): a heavy plank wheel with stones in its rim, laid in a run like a shaft.
  A network with flywheels runs on the mean of its sources' power over the last `smooth_h` hours for each flywheel (at most `max_flywheels`), read at `smooth_samples` points (`DriveParts.smoothed_w`).
  A source's power is a function of the game time (the wind, the water), so nothing is stored between steps and a save loads the same: this is a moving average, not stored energy.
  It carries the drive through a wind lull and runs a little on after the wind drops; it does nothing for a treadwheel, whose power is whether someone walks it now.
  The network's smoothed power is noted on its first flywheel (`w`), which `DriveTrain.power_now` and the target box read.
- **Full-bin trip** (`bin_trip`, kind `trip`): a clutch worked by a long weighted lever whose board lies on the block beside it (`board`, the side away from the player setting it down).
  A store (`storage` entity: basket, chest, pit) on that block weighs on it: when the store's fill (each slot's count against its stack limit, averaged) reaches `full_share`, the trip throws out and the run beyond it parts like a thrown-out clutch; when it is down to `resume_share`, it throws back in (`DriveParts.step`, from the curing pass through the drive hooks' `step`).
  It is never thrown by hand: E takes it up like a shaft.
  It loses `loss_clutch`, like a clutch.
- **Leather drive belt** (`leather_drive_belt`): goes onto two pulleys like rope (one for every `m_per_item` metres round the wheels) and loses `loss_by_item.leather_drive_belt` (0.02) where rope and cordage lose `loss` (0.05) (`DriveParts.belt_keep`).

## The treadwheel

- **Treadwheel** (`treadwheel`, entity type `tread`): a 3 m wheel a person walks inside, its axle in two A-frames, a pegged cog on the axle turning a lantern on a short drive shaft at shaft height.
  It is set down on level ground, its axle along the way the player faces, and needs `height_m` of air in its own column and the columns to either side, with no drive pieces beside it.
  It is a source of the drive networks (`DriveTrain.NODE_TYPES`): its ports are its axle's two ends, so a shaft laid at either end takes the drive.
- E steps in: the entity's `walker` and the player's `tread` name each other, and the player is held on the treads (`player.gd`, `_tread_hold`); Space steps out (`request_tread(false)`, forwarded for co-op clients); stepping in only goes by E.
- While someone walks it, it gives `walk_w` (90 W, a steady day's work for a person), `tired_share` of that once they are too tired to sprint, and walking it counts as the `activity` named (sprint) for the survival meters (`PlayerSurvival.move_activity`).
- A treadwheel always feeds its network (it has no millstones), and it can't be taken up while someone walks it.
- The horse whim waits for draft animals (question 100805 (a)).
