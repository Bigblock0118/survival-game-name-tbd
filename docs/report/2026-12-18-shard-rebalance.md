# Smoke test shards rebalanced again

Asked for by Block, 2026-12-18.

The four CI shards had drifted apart again as new steps landed.
On main's last three runs (0d0345d, 0b67229, 7970db6) their step time averaged 127, 180, 128 and 198 s, so the slowest shard set how long every pull request waited.
`SHARD_STARTS` is now `smoke_regions`, `test_save_load`, `smoke_crucible`, chosen as the split that makes the slowest shard as short as possible by those mean times: about 150, 164, 161 and 158 s.
Shard 2 is now just the region steps (`smoke_regions` to `smoke_streaming`), since `smoke_basins` and `smoke_region_jobs` alone take about two minutes.

The rest of each job is the shared setup (about 50 to 95 s depending on which CPU the runner gets) and downloading and importing Godot (about 25 s), which no split can change.
A fifth shard would bring the slowest down to about 137 s of steps, at the cost of one more setup per run; not done.

## Tested

- Each shard run alone in a 4-core cloud container, one after another: 0 failed in all four (1,586, 130, 1,124 and 985 passed), with 173, 159, 148 and 149 s of step time.
