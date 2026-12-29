# Questions 3450 to 3459

Raised by the bug test of main Kyle asked for (2026-12-23; report `docs/report/2026-12-23-bug-test.md`).
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3450. **The land builder is slower than a sprint: what should give?** A 512 m region made at once takes 7 to 10 s on a 4-core machine with no graphics card (it took 2.3 s when background building was first built), and 10 to 25 s in the background.
      A sprinting player reaches the "make it at once" line (`keep_m` + 128 m) 28 s after a region is queued (`keep_m` + 320 m), and often three regions come into reach together, so a region is still unfinished now and then and the game freezes while it is finished: about 1.7 s once or twice in 2 km after a minute at the start, and 18 to 19 s in all for a player who sets off in the first seconds of a new world.
      Options: (a) **queue further ahead (for example `keep_m` + 512 m) and make at once only at `keep_m` itself, so the builder has about twice the lead** (recommended: two numbers, no new code, costs some memory for land made earlier); (b) give the builder more of each frame while land ahead is unfinished (smoother, but lowers the frame rate while walking); (c) find what made a region four times dearer and cut it (the real fix, a larger job); (d) leave it: real PCs are faster than the test machine.
      **Answered by Block (2026-12-23): (a), queue further ahead and make at once only at keep_m.** First draft on main (pull request 1140): queued `keep_m` + 512 m ahead; made at once only within 96 m since 2026-12-23.

3451. **Should the world keep making land while the character creator is open?** A new solo world waits (paused) behind the creator, so none of the ring of land queued at the start is made until Start; a player who then sets off at once walks into unmade land (the 18 s above).
      Options: (a) **keep the background builder running behind the creator** (recommended: the wait is free time, and the clock and the meters still stand still); (b) leave it.
      **Answered by Block (2026-12-23): (a), keep the background builder running behind the creator.** First draft on main (pull request 691, Codex).

3452. **One tree in about 65,000 tree cells ignores the tree line and the plains.** `GenPlacement._place_trees` skips a cell when its roll is above the chance (`hash > p * share`); a roll of exactly 0 passes even when the chance is 0, so a lone stunted spruce stood at 181 m, 42 m above the tree line, in one of nine regions looked at.
      Fixing it (`>=`) changes what the seed generates, so it needs a save version bump and the generation golden written again.
      Options: (a) **fix it with the next branch that bumps the save version for generation anyway** (recommended: harmless meanwhile); (b) fix it now in a branch of its own; (c) leave it: a lone tree above the line is no harm.
      **Answered by Block (2026-12-23): (a), fix it with the next branch that bumps the save version for generation anyway.** First draft on main (pull request 1135).

3453. **Two smoke checks fail whenever the machine is busy.** Run as four shards side by side on a 4-core machine (as a developer does locally), shard 4 fails "worst-case (heavily dug) chunk remesh avg" (66 to 85 ms against a 50 ms limit) and "trees ahead of the camera are built a few a frame, 300 of 300 left" (`tests/smoke_low_trims.gd`: `EntityViews._rebuild_near_trees` has used its time budget before the first tree ahead, so none is built in that call); both pass run alone, and CI's shards each have a machine to themselves.
      The second is the failure seen on the combined build of every open pull request.
      Options: (a) **build at least one tree ahead in `_rebuild_near_trees` as `_step_warm_trees` already does, and judge the remesh by its median** (recommended: the checks then say the same on a busy machine); (b) leave them: CI is the gate.
      **Answered by Block (2026-12-23): (a), build a tree ahead in `_rebuild_near_trees` and judge the remesh by its median.**
      Built: the tree ahead came with pull request 613 (`_rebuild_near_trees` always builds the nearest one), and the remesh check is judged by the median of its 200 samples on branch `claude/project-thread-qu827n` (`Benchmark.edit_test` gives a `median` beside the average; report `docs/report/2026-12-24-busy-machine-checks.md`).
