# Automation step 2: drive parts

Asked for by Block (2026-12-28): "we need more machines and mechanical components to add automation".
Plan: `docs/roadmap/automation.md`; Block chose the parts on cards (questions 100805 (a) and 100806 (a)); the leather belt is question 1525 (c); design: `docs/design/drive-parts.md`.

## Built (pull request 1019)

- Crown gear and upright shaft (`DriveParts`, `DriveTrain` kinds `crown` and `upright`): a level run turns a crown gear, upright shafts stood on it carry the drive up through floors, a crown gear on top turns it level again.
- Flywheel (kind `flywheel`): its network runs on the mean of its sources' power over the last few minutes, so a wind lull doesn't stall the machines.
- Full-bin trip (kind `trip`): a clutch whose weighted lever lies under a store beside it, throwing out when the store fills and back in when it has room.
- Leather drive belt: strung like rope, loses 2% where rope loses 5%.
- Treadwheel (`Treadwheels`, a registered placed system, entity type `tread`): a player steps in with E and walks it for 90 W (half when tired), tiring like sprinting; Space steps out (`request_tread`, forwarded for co-op).
- Drive pieces now have a curing step (`DriveParts.step`) for the trip and the flywheel; `smoke_systems` checks it.
- Art and models from `tools/items/drive_parts_art.py` (Block: "art looks good"), provenance in `docs/release/provenance/2026-12-28-drive-parts.md`.
- Field guide page "Upright shafts, flywheels and the treadwheel" in the Mills and machines chapter (`data/guide/drive_parts.json`).
- Smoke step `smoke_drive_parts`.
- Tuning numbers recorded as built in `docs/questions/q101900-drive-parts.md` (101901 to 101905).

## Save version

Takes main's next number at its last merge of main before it is marked ready: saves now hold `tread` entities (with `walker` and the player's `tread`) and the `upright`, `crown`, `flywheel` and `trip` drive kinds (a trip with its `board`), which an older build doesn't know.
