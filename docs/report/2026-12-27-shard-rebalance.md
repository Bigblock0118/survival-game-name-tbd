# Smoke shards rebalanced (2026-12-27)

Smoke shard 2 hit its 25 minute cap (exit 124) on a push to main (the run for the PR 968 merge).
The same code had finished the run before in about 17 minutes, so a slower runner was enough to tip it over.
Step times from that earlier run (`smoke_sea`, `smoke_islands` and `smoke_seabirds` took 143, 145 and 186 s) added up to 420, 871, 434 and 397 s of steps for shards 1 to 4.
`SHARD_STARTS` now cuts at `smoke_sea_waves`, `smoke_storm_surge` and `smoke_moor`, which gives about 560, 560, 490 and 500 s with the found steps.
The shard count and the workflow matrix are unchanged, so the required check names stay the same.
`smoke_step_list` passes: the four shards run the same 458 steps, each once.
A push to main of a docs-only change still runs every Godot job, because only pull requests are checked for being docs-only; that is left as it is.
