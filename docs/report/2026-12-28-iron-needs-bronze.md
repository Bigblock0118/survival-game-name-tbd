# Iron needs bronze (2026-12-28)

Asked for by Block (2026-12-28) after "it feels like we put a lot into stonage touched on copper and jumped to iron with no real landmarks for bronze age".
Plan: `docs/roadmap/bronze-landmarks.md`; questions 107101 to 107103.

## What changed

- Hematite, limonite and bog iron break only under a bronze or iron pick, cracked by fire or not (`IronGate`, called first by `Mining.refuse`).
  The target box says "needs a bronze pick".
- Bog iron is now a hard crust (harvest `stone`, "Bog iron crust"), not soft ground for a spade.
- No loose hematite or limonite lies on the ground.
- Beating a bloom into a bar or an iron anvil takes a bronze or iron hammer; the recipe pages say so by themselves.
- A mill's trip hammer still beats blooms with no bronze hammer (question 107102), and iron ore brought down by a cave-in still falls loose (question 107103), both decided by Block.
- Guide pages for iron ore, bog iron, the bloomery and the forge say all this.

## Iron somebody already has

Ore, blooms, bars and tools keep working, and an iron bar still forges under a copper hammer, so nobody with iron is locked out of the iron hammer and pick.

## Save version

Taking the loose lumps off the ground changes what the seed makes, so this takes main's next save version in its last merge of main, and `tests/golden/generation.txt` is written again.

## Checks

`tests/smoke_iron_gate.gd` (new).
Changed on purpose: `smoke_bloomery` beats its bloom with a bronze hammer, `smoke_bog_iron` expects the crust, `smoke_marker_stones` allows the two iron ores to leave no lumps.
