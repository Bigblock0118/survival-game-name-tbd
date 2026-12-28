# Grindstones (2026-12-28)

Asked for by Block (question 100807 (a), "All six, in order"; sharpening by hand, question 101917; art "grindsone good", 2026-12-28).
Automation step 3, slice 1; plan in [`docs/roadmap/automation.md`](../roadmap/automation.md), design in [`docs/design/grindstones.md`](../design/grindstones.md).

- Two new placed pieces: the treadle grindstone (stone tools, worked with a foot, no drive) and the powered grindstone (copper axle, leather drive belt, belted from a shaft stub that joins a drive network as a machine).
- Select a worn tool, aim at the stone and hold right click: each stroke gives back part of the edge and takes a little quality, less than the whetstone takes.
  The powered stone is faster and draws power from its drive only for the moment of a stroke.
- It grinds ground stone axes and adzes, bronze and wrought iron; copper keeps its hammered re-edge and knapped edges are refused (Claude's reading of question 101906 against question 3466, marked so in the plan until Block has seen it).
- Code: `scripts/gameplay/grindstones.gd` (new, registered in `Systems._list()`), `scripts/ui/target_hints/grind_hints.gd` (new), a consumer case in `DriveTrain`, a grindstone look in `DriveViews`, `request_grind` in the authority with its co-op forward, and the hold-right-click stroke in `player.gd`.
- Data: `data/items/grindstone.json`, `data/textures/grindstone.json`, `data/guide/grindstone.json` (page "Grindstones", listed in `data/guide_layout.json`), two recipes in `data/recipes.json`, numbers under "power" "grindstone" in `data/survival.json`.
- Art: models, ground models and icons from `tools/items/grindstone_art.py`; provenance in `docs/release/provenance/2026-12-28-grindstones.md`.
- No save format change and no generation change, so no `SaveSystem.VERSION` bump.
- Tests: `tests/smoke_grindstone.gd` (data, refusals, treadle strokes to keen, the powered stone on a treadwheel's drive, views); the target-hints golden and `data/ground_spots.json` take the new pieces.
- Open: the tuning numbers, recorded as built until a playtest in this pull request's questions file.
