# Grindstones

Automation step 3's first machine (Block, questions 100807 (a), 101906 and 101917, 2026-12-28; plan in [`docs/roadmap/automation.md`](../roadmap/automation.md)).
The art was shown first (`previews/automation/grindstone_v1.png`): "grindsone good" (Block, 2026-12-28).
Code: `Grindstones` (`scripts/gameplay/grindstones.gd`), its target box `GrindHints`, its look in `DriveViews`; numbers in `data/survival.json` "power" "grindstone".

## The two grindstones

- **Treadle grindstone** (item `treadle_grindstone`, stone tools): a 60 cm sandstone wheel on a wooden axle over a water trough, in a four-legged frame, with a foot treadle and a hand crank.
  It takes no drive: whoever grinds works the treadle with a foot.
- **Powered grindstone** (item `grindstone`, a copper edge for its axle, and a leather drive belt): an 84 cm wheel in a heavy frame, belted up from a shaft stub at one side.
  The stub is its one port (`Grindstones.ports`), so it joins a drive network like a machine and a mill, windmill or treadwheel turns it.
  Set down beside a drive piece, it turns its stub to that piece; otherwise the stone's face looks toward whoever set it down and the stub is on its right.

## Grinding

- Sharpening stays in the player's hands (question 101917): select the worn tool, aim at the stone and hold right click (`request_grind`, one stroke each `stroke_s`; the player's hold-right-click loop in `player.gd`).
  Nothing feeds it from a hopper.
- Each stroke gives back `share` of the tool's full edge (its wear) and takes `q_loss` quality points for a whole edge, pro rata, never below whetting's `min_q`.
  A tool's full wear falls a little with its quality, so a stroke reads the full wear after the quality comes off.
  The whetstone takes 1 point a whole edge in one 3 s stroke; the treadle 0.5 points over ten 0.6 s strokes, the powered stone 0.4 points over five 0.4 s strokes at full power.
- The powered stone asks its drive for `min_w` to `max_w` only for the moment a stroke reads its share (`busy`), and refuses while less than `min_w` reaches it; with less than `max_w` its share falls, to half at most.
  So it takes nothing from the drive's other machines between strokes.
- It regrinds the ground stone tools named in `ground_stone` (the ground stone axe and adze) and grinds the edge metals in `metals` (bronze and wrought iron).
  Copper is refused with a pointer to the hammer, since Block's question 3466 keeps copper's anneal-and-hammer re-edge (`Whetting`, `ColdWork`); a knapped edge is refused too, since the wheel would only blunt it.
  This reading of question 101906 against question 3466 is Claude's, in `docs/roadmap/automation.md`, until Block has seen it.
- Nothing on a grindstone wears (question 101918: no upkeep).

## Entity and look

- `{"type": "grindstone", "kind" ("treadle" or "powered"), "pos", "yaw" (a quarter turn), "side" (the stub's block step), "stack", "w", "w_h"}`.
- `w` is the power that turned it at its last stroke (a fixed 60 W for the treadle, for the look); its `step` sets it back to 0 `stop_h` game hours after the last stroke, and the stone is drawn turning at `DriveViews.GRIND_RAD_S` while `w` is above 0.
- Parts: `grind.treadle.frame` and `.wheel`, `grind.powered.frame`, `.wheel` and `.stub` in `assets/models/power_models_grindstone.json` (merged into DriveViews' parts with the drive parts' file); ground models in `voxel_items_grindstone.json`; icons and all from `tools/items/grindstone_art.py`.

## Co-op

- `request_grind` is forwarded (`ReplicaAuthority.FORWARDED`) and other players see it as a gathering motion (`NetSession.ACTIONS`, `RemotePlayers`).
- Everything changes on the host; the entity carries all a client draws.
