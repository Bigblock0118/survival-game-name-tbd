# Primitive salt gathering (Block, question 2014)

First draft on branch `codex/primitive-salt` (pull request 604), separate from the salting and food preservation work.
Hold left mouse on the white crust round a salt spring with a sharp flake or knife; the target box shows the scrape action and when the spring will be ready again.
One successful scrape gives a 50 g salt portion before pottery; the first-draft numbers are one portion per spring every 24 game hours and a two-second swing at quality 50.
Dirty scraped salt uses the existing salt item for now, not a second item or purification recipe.
The ordinary authoritative swing path checks reach, tool, room, recovery and rate before giving salt and wearing the held edge.
The saved and co-op-synced authority work map holds one timestamp per spring region, shared by all cells and players, so no generation or save format changes are needed.
Boiling brine is unchanged and remains the productive salt source.
The field guide and item source explain the new early route.
Tests: `tests/smoke_salt.gd` extends the existing `smoke_salt_springs` step at an actual generated spring to check the shared cooldown, valid tools, reach, full inventory, wear, unchanged crust, target hints and restored authority state.
Godot 4.8 import succeeded; targeted `smoke_salt_springs,smoke_salt_brine,smoke_salting,smoke_guide`: 159 passed, 0 failed, exit 0.
Real-scene boot test: 0 failed, no script errors, exit 0.
Next: full CI smoke shards and review the first-draft tuning during Block's later playtest.
