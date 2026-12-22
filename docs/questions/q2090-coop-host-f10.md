# Questions 2090 to 2092: the co-op host's F10 run

Raised by reading Block's F10 report from a co-op world he hosted with Kyle on 2026-12-22 (asked for by Block; `docs/report/2026-12-22-coop-host-f10-review.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2090. **Should F10 record co-op?** The report says nothing about co-op: not whether the game was a host, a client or alone, how many players were connected, what was sent, or what co-op cost in the frame.
      Co-op's work (`NetSession`, `NetSync`, `RemotePlayers`) runs in nodes F10 doesn't name, so a 43 ms hitch every 4 s showed only as unnamed `_process` time.
      Options: (a) **a header line (solo, host or client; players connected; each link's round trip; kilobytes a second sent and received during the sweep) and named parts in the frame breakdown (changes gathered, shared state checks, sending, positions and animals, other players' bodies)** (recommended: benchmark and timing code only, the game plays the same); (b) the header line only; (c) leave F10 as it is and compare co-op runs with solo runs by hand.
      **Answered by Block (2026-12-22, on a card): (a), a header line (solo, host or client; players connected; each link's round trip; kilobytes a second sent and received) and named co-op parts in the frame breakdown.** Not built yet.
2091. **How should the host's trails check stop costing a long frame every 4 seconds?** Every 4 s the host copies the whole trails state, hashes it and, when it changed, compares it with the last copy sent and copies it again (`NetSync.collect`, `Trails.to_save`, `StateDelta.diff`), whether or not anyone is connected.
      That work grows with every column of trail laid or walked (4.9 to 14.9 ms at 4,018 columns on this container's processor), and Block's long co-op world very likely spent about 43 ms on it each time.
      `CLAUDE.md`'s "keep every frame short" rule means it needs fixing; this asks how.
      Options: (a) **`Trails` notes which columns it changes as it changes them, and the host sends just those, with no whole copy, hash or comparison** (recommended: the cost then follows what changed, not the land covered; touches `Trails` and `NetSync`, with co-op smoke checks); (b) keep the whole comparison but do it a slice at a time over several frames under the shared `FrameBudget` (smaller change, but the work still grows with the land, and a change reaches clients a little later); (c) check trails less often, say every 15 s (fewest lines changed, but each hitch stays as long).
      **Answered by Block (2026-12-22, on a card): (a), `Trails` notes which columns it changes as it changes them, and the host sends just those, with no whole copy, hash or comparison.** Not built yet.
2092. **Should exported builds name their commit in the F10 report?** Block's co-op run used an exported build, so the report says only "not run from a git clone", and the build can be placed only by which F10 lines it has.
      Options: (a) **CI's Windows export writes the commit into a small text file packed with the build, and `BuildInfo` reads it when there is no clone** (recommended: a few lines in the export workflow and `BuildInfo`); (b) take benchmark runs only from a git clone; (c) leave it.
