# Questions 3410 to 3419: code review of 2026-12-23

Raised by the code review of main (asked for by Block, 2026-12-23; report `docs/report/2026-12-23-code-review.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3410. **Beaver pond banks get raised water slabs in a fresh world, and every load takes them away: how should it be fixed?**
      Reproduced: about 6 game minutes after a world starts, water flow fills the open upper half of bank half blocks one level above the stream, beside generated beaver dams, with no dam broken (Block's "raised slabs" of 2026-12-23).
      `WaterFlow.drain_stranded`, run on every load, takes them away again, because beaver pond water is stamped after generation and doesn't count as the world's own water; so a save no longer loads back exactly, and the slabs come back on the next ticks.
      The load-time drain was added for worlds played before the dam slab fix, which save version 50 and later refuse anyway.
      Options: (a) find why the beaver ponds feed those half blocks and stop it in water flow or `BeaverDams`, and drop the load-time drain (recommended: it fixes the slabs at their source and makes loads exact again); (b) keep the drain but count a beaver pond's stamped water as the world's own, so slabs it feeds stay (they would then show in play); (c) leave both as they are.
      Open pull request 572 (spike pass) changes `water_flow.gd` and `beaver_dams.gd`, so the fix should follow it.
3411. **Should the whole smoke test also run in one process somewhere, to catch steps that break later steps?**
      CI runs the suite as 4 shards, and each passes; run as one process, 4 checks fail (finding 5 of the report), one of them from question 3410's bug, the rest test leftovers.
      Options: (a) no: the rule stays that each step passes alone and in its shard, and reviews run the full one-process suite now and then (recommended: CI time stays as it is); (b) a nightly or weekly CI job runs the suite in one process and reports failures without blocking merges; (c) make the one-process run a required check.
