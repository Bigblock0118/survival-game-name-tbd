# Questions 1890 to 1899

Raised by the walk check going red on main on 2026-12-22 (thread "Fix walk frame-time check on main"; `docs/report/2026-12-22-walk-check-stream-sort.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1890. **Make the walk check steadier on slow CI machines?** GitHub's shared machines differ: the same commit boots the game in about 26 to 35 s on most and in about 50 s on some, and the High walk had 0 to 3 frames over 100 ms on the fast ones and 9 to 13 on the slow ones before the fix in the same report.
      With the chunk queue sort made cheap, a slowed local run went from 20 frames over 100 ms to 2, so the limit (at most 6) has room again, but a slow machine still sits closer to it than a fast one.
      Options: (a) **keep the limits as they are and watch a few days of runs** (recommended: the cause found was real game work, not noise, and loosening the check would hide the next one); (b) scale the 100 ms line by how fast the machine is (measured at the start of the run); (c) run the walk twice and fail only when both runs fail.
      **Answered (a) by Block, 2026-12-22:** the check stays as strict (no frame over 300 ms, at most 6 over 100 ms); if slow machines still fail it, look again.
