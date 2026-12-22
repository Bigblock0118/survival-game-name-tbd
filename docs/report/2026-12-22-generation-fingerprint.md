# The smoke test notices when world generation changes (2026-12-22)

Question 2201, decided by Block (2026-12-22: "all three, small PRs each"), from the outside review check (`docs/report/2026-12-22-outside-review-check.md`).

## Why

A save keeps generated chunks and entities as changes against what its seed makes.
A branch that changes generation without bumping `SaveSystem.VERSION` makes older saves load wrong: edits land on moved ground, and changes kept by entity id land on other entities.
Bumping the version is a "Leave alone" rule, and until now only people enforced it.

## What was built

- `tests/smoke_gen_fingerprint.gd` and the file it compares with, `tests/golden/generation.txt`.
- The shared setup takes a fingerprint of the smoke test's world right after it is generated (seed 20261215, the whole first 1024 m: 32,768 chunks and 34,269 generated entities), before the authority or any step touches it.
  It costs about 2 s of each run's setup; making a second world just for the check would have cost about 28 s.
- The fingerprint goes by name, not number.
  For every chunk: how many blocks of each block state name, where the first and last of each sit, and the cells of split blocks by name.
  For every generated entity: its id, type, item or species, and its place to the centimetre.
- The file holds the save version it was taken at, the two counts and a hash of each list.
- The step fails when the file's save version isn't `SaveSystem.VERSION`, or when a hash or count differs; the message names what changed and how to write the file again.

## What a branch does now

- **Changed generation on purpose:** bump `SaveSystem.VERSION` (with its line beside it), then run `godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_gen_fingerprint --write-generation-golden` and commit the file.
- **Bumped the save version for another reason:** write the file again the same way; only its version line changes.
- **Two branches both changed it:** git conflicts in the file; merge main and write it again.

## How it was checked

- The file was written from a world made on its own, then matched by the setup's world on later runs: on four threads, held to two threads (`taskset -c 0,1`), and again after merging main with pull request 484's new wall block states (the by-name fingerprint didn't move).
- One wild plant's density changed from 0.12 to 0.13 (`data/plants.json`, dandelion): failed, 34,269 entities became 34,413 and the entity hash changed; the blocks hash didn't.
- The river bank's dip changed from 0.5 to 1.0 (`WorldGenerator.BANK_DIP`): failed, the blocks hash and the entity hash both changed.
- Both changes were put back; neither is in this branch.

## Limits

- Only the first 1024 m is made, so a change that shows only farther out (far river steps, the land's tilt past the first map) isn't seen.
- Changes to what happens after generation (game trails, animals, plant growth) aren't generation and aren't in it.
- It fails only on Linux, where CI and the cloud sessions run.
  Other platforms' maths libraries can differ in a last digit, which could move a block at a threshold; there the step prints a note instead of failing.
  Whether Windows makes the same world bit for bit as Linux is not known: the first smoke run on Block's PC will say (a note beginning "note (not Linux" if it differs).
- This container and GitHub's runners have the same C library (glibc 2.39), so CI passing doesn't show the fingerprint survives a library update on the runners.
  If CI ever fails this step on a pull request that touched no generation code, that is the first thing to suspect.
