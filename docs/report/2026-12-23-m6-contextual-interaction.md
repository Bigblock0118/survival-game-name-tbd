# M6 contextual interaction follow-up (Block, 2026-12-23)

First draft on `codex/m6-contextual-interaction`; not on main.
Checked the open pull requests before work and before changing the plan: the moor/tin branches add a debug action in main.gd, not the target box; the bee branch changes its own target fixtures, and this branch leaves those fixtures unchanged.
Q still sets one item down loose, Ctrl+Q still sets the carried matching stock down, RMB still uses the held item in context, and E still interacts with the aimed thing.
The live target box adds a Q line for stock and containers where this distinction matters, reports an actual no-room or reach refusal using GroundSpots' own fit check, and reports a workpiece's actual lay refusal; the existing dispatch and per-system target golden are unchanged.
No input, placement rule, capacity, balance, save or generation change.

Tests: Godot 4.8 `--only=smoke_ground_spots,smoke_first_day,smoke_target_hints`: 117 passed, 0 failed.
New checks distinguish a loose basket from placed storage, verify E pickup, and check the loose-workpiece distinction and a crowded workpiece refusal.
Full smoke shards and boot/walk gate still need to be green before merge.

Next: observe Q/RMB/E use in the uncoached Stone Age playtest, particularly stock piles, clay, tinder/firewood and baskets, and whether players can act on refusal text.
