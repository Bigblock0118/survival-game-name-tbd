# Walk check red on main: the chunk queue sort (2026-12-22)

Main's "walk frame times (High)" check failed at `d552935` (PR 418, docs only) with 9 frames over 100 ms against a limit of 6, and open pull requests failed the same way with unrelated changes.
Branch `claude/project-thread-t198nl`.

## Which merge?

None of them on its own.
The 68 High walk runs since 20:30 UTC on 2026-12-21 split by the machine GitHub gave them: runs that booted the game in about 26 to 35 s had 0 to 3 frames over 100 ms, and runs that booted in about 45 to 52 s had 2 to 5 before the 22:34 UTC merges and 9 to 13 after them (all four failures, on main and on branches, booted in 49 to 52 s).
The same tree as the failing `d552935` passed as `5a6db68` with 3.
Every failure named "chunk meshes (ChunkRenderer)" as the part with the worst frame (126 to 141 ms).

Timed frame by frame here, the slow frames were `ChunkRenderer.stream_around`: each time the player crosses into another 16 m chunk column, it queues the chunks that came into range and sorts the whole queue nearest first.
While sprinting the queue holds 4,000 to 7,500 chunks, and the sort's script comparator (two distance calls a comparison) took 40 to 70 ms of a 60 to 90 ms frame.
The same cost is there on `4c0d9c7`, before PR 408 and the merges after it, so it is old; the later merges only add a little load around it, which is enough to tip a slow machine over the limit.

## Fix

- `stream_around` works out each column's distance once (not once a chunk) and orders the queue with a packed sort of distance-and-index keys (`ChunkRenderer.nearest_first`); the queue's order is the same (nearest first, each chunk once, ties in queue order).
  On the cloud machine the step went from 40 to 125 ms to about 12 to 20 ms a crossing.
- `tests/walk_test.gd` now prints each frame over 100 ms with its four biggest parts, so a failure names what each slow frame spent its time on, not only each part's worst frame.
- Smoke check in `tests/smoke_streaming.gd`: walking on queues the new chunks nearest first, each once, and `nearest_first` keeps ties in order.

## Numbers (4-core cloud machine, High, 45 s sprint)

| Build | Boot | Walk avg | Frames over 100 ms | Worst |
|---|---|---|---|---|
| `main` (`d552935`), machine quiet | 43 s | 23.0 ms | 3 to 5 | 118 to 130 ms |
| `main`, machine slowed | 53 s | 33.2 ms | 20 | 166 ms |
| this branch, machine slowed | 56 to 59 s | 27.8 to 32.6 ms | 1 to 2 | 102 to 117 ms |

What is left in the slow frames on this branch is spread out: `EntityViews` tiles, regions joining (`tick: new land`) and the ground groups' uploads, each 40 to 60 ms at worst.
Question 1890 asked whether the check should allow for slow CI machines; Block chose to keep the limits and watch a few days of runs (2026-12-22).
