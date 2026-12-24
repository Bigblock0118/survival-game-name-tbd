# Clay oven follow-ups: rain dome, roasts and flatbread, wall warmth (2026-12-23)

Pull request 653 (started by Grok Build, reviewed and finished by Claude Code), built from Block's answers to questions 2253, 2255 and 2256 (`docs/questions/q2250-clay-oven-bread.md`).

- **Rain (question 2253):** a complete clay oven's dome keeps rain off the fire inside, so the oven can be fired in the rain; a partial oven (rim or walls only) still takes the rain as an open fire does.
- **Roasts and flatbread (question 2255):** raw meat and fish (`roast_items` in `data/fire.json`) roast on the oven's floor in `roast_hours`, and flour or meal (a `cooks_into` ending in flatbread; bowl still needed, as on a fire) makes flatbread there in `flatbread_hours`.
Freshness carries over as cooking on a fire does, so spoiled meat stays spoiled.
Portions in the oven now carry a `kind` (`loaf`, `roast`, `flatbread`) with its own look, hints and take-out words.
- **Wall warmth (question 2256):** a hot oven's walls warm the air round them while they cool, after the fire is out (`Oven.warmth_at`; `warmth_c` at full heat over `warmth_radius_m`), and `Fires.warmth_at` counts whichever is warmer, flames or walls.

First-draft numbers are in `data/fire.json` "oven" until a bread playtest (question 2257).

Tested: `godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_oven` — 98 passed, 0 failed.
