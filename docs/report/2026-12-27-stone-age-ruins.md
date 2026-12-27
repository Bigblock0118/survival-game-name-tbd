# Stone Age ruins (2026-12-27)

Pull request 957, branch `claude/project-thread-j7wxtg`, thread "Add Stone Age ruins to find" (Owner: Block).

## What was built

- Standing stones, burial mounds and hut rings beyond the first map (Block, question 95506 (a)), placed per region from the seed by `Ruins` (`scripts/world/ruins.gd`), laid as generator output, noted in the journal and on carried maps; design in `docs/design/ruins.md`.
- I on a standing stone reads the solstice sunrise it marks (`request_study_ruin`, forwarded for co-op), and from then on I at the morning sun tells the season (`SkyReading.season_line`).
- Field guide page `entry:stone_age_ruins` (`data/guide/ruins.json`), listed in the Exploring chapter after old work sites.
- New map sign `ruin` ("Old stones"); provenance in `docs/release/provenance/2026-12-27-ruins-map-sign.md`.
- Band camps keep clear of a region's ruins as they do of its old work sites.
- Questions 95701 to 95704 (`docs/questions/q95700-stone-age-ruins.md`).

## Save version

Raised to the next number after main's (written in the last merge of main before the pull request is marked ready): ruins change what the seed generates beyond the first map, and a region built and saved before this would hold ruin blocks without their goods.
The generation fingerprint covers only the first 1024 m, which has no ruins, so only its version line changes.

## Measured

A probe over seed 20261215 rolled 59 of 756 region and kind rolls in 16 by 16 regions round the start (about one ruin in 13 regions); of 12 rolled regions built, 11 found a place.
Layout previews from that seed: `previews/ruins/ruins_layout_v1.png` in the project files (diagrams of the generated blocks, not in-game shots).

## Where to look in the test world

In seed 20261215 (the smoke and playtest seed), with the deep sea's lifted land (save version 95 on main), the nearest ruins to the start are: a burial mound at x -370, z 232; a hut ring at x -735, z 451; standing stones at x -1350, z 44, at x 67, z 1880 and at x -398, z 1978; a hut ring at x 1485, z 1577.
