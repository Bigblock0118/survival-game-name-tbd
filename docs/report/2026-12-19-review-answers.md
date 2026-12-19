# Block's answers to the second code review's questions (2026-12-19)

Block answered questions 730 to 734 on cards; this branch (`claude/review-answers`) builds the three that need code.
Questions 731 (keep the separate "fire nearby" meanings) and 734 (accept save wipes for now, with the clearer message) need none.

## Question 730: predator and scavenger ranges

- With `EntityManager.near()` fixed, wolves and foxes would have hunted from 45 and 25 m; Block chose to go back toward what playtests had (about 12 m).
- `data/animals.json`: the fox's prey `sense_m` is 12 m, the wolf's 16 m (just past its 12 m rush, so it still stalks before rushing), `scavenge.look_m` and `walk_ins.look_m` are 12 m. The guard dog's 12 m stays.

## Question 732: big grass fires without a hitch

- `FireSpread.step_all` now clears spent fires and queues the burning ones; `FireSpread.work` (called each frame from `GameAuthority.tick`) rolls them for up to `BUDGET_US` (1.5 ms) a frame, starting the frame after the minute.
- The rolls are the same seeded rolls in the same order, and the next minute or a save (`SaveSystem.snapshot`) finishes what is left first, so the outcome is the same as rolling it all at once; Kyle's `max_burning` of 300 stays.
  A smoke check burns the same grass fire both ways (same fire ids) and compares every burning spot after each of 4 minutes.
- Re-measuring the 300-spot fire found two more costs in the minute's fire step, cut without changing what happens:
  - `EntityManager.near()` checks the few entities of a rare type directly (`NEAR_FEW_TYPED`, 32); the woodpile search beside every burning spot (`Charcoal.fire_beside`) read every fire around it, about 17 µs a spot.
  - `Mining.fire_set` skips grass fires: burning grass (0.1 h) never lasts the 0.5 h fire-setting needs, and its rock search cost about 30 µs for each new spot.
- Result (4-core cloud machine, headless): a 300-spot grass fire cost about 100 ms in one frame each game minute; now about 7 ms on the minute's frame and up to about 3 ms a frame over the next ~30 frames.
  The 7 ms left is stepping 300 fire entities (`Fires.step` and the per-fire hooks).

## Question 733: kept animals far from every player

- `Animals.step_all`: a kept animal more than 64 m (`FAR_KEPT_M`) from every player banks its frame time and steps 0.2 s (`FAR_STEP_S`) at a time, so five times a second instead of every frame, staggered by id.
  A step is never longer than a slow frame's step already is (`MAX_DT`), so pens hold it as before; hunger, breeding and pens run hourly from curing as before.
- At 60 fps that is 5 steps a second instead of 60 for each far kept animal (about 27 µs a step).

## Tests

- New step `smoke_review_answers` (`tests/smoke_review_answers.gd`): the ranges, a wolf finding a deer 12.7 m away but not 21 m, `near()` answers the same for rare and common types, spread over frames equals spread at once, a save finishes a pending minute, far kept animals bank time without losing any and walk as far as near ones.
