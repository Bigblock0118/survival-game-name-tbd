# Old work sites (2026-12-23)

Asked for by Block (question 2212, 2026-12-22: all four kinds; "Let's add old work sites now", 2026-12-23).
Branch `claude/project-thread-iccgwc`.

## What the player sees

- Four rare kinds of place left by earlier people, found by walking: a fallen-in charcoal mound (a ring of earth round a burnt hollow with charcoal), a fire-set adit (a tunnel into a rocky hillside, a cold fire at its mouth and a worn-out antler pick inside), a slag heap (dark rubble by an old hearth with broken crucible pieces) and the ruins of a kiln (the first courses still standing on the pit, bricks and pots lying about).
- Walking up to one says what was done there and writes a line in the journal with a link to the guide page about the step; the guide has a new "Old work sites" page.
- The test world's first 1024 m (four regions) has six sites, at least one of each kind.

## How it works

- `docs/design/old-work-sites.md`: `OldSites` (`scripts/world/old_sites.gd`), numbers and texts in `data/discovery.json` "old_sites".
- No new items or blocks: the sites are made of existing blocks (dirt, basalt rubble, air cut out of rock) and items (charcoal, wood ash, potsherds, fireclay bricks, an antler pick), and the ruined kiln is a fire pit with the kiln's own stage-one state, so no new art was needed.
- Save version 51; `tests/golden/generation.txt` written again.

## Tested

- `tests/smoke_old_sites.gd` (new step `smoke_old_sites`).
- Smoke test in CI's four shards (2064, 708, 2112 and 3337 checks, 0 failed), the boot test and both walk tests (High, and Low on 2 threads) all pass locally.
- A full unsharded smoke run also fails four checks in `test_save_load` and the spinning wheel step; each passes alone and in its CI shard, so it is an order effect between shards, not the sites (not checked on `main`).

## Left

- Block's answers to questions 3400 to 3406 (`docs/questions/q3400-old-work-sites.md`): how common, whether finding one also changes the hints, loot, pictures for the guide page (need previews first).
