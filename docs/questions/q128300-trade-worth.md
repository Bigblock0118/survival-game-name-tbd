# Questions 128301 to 128303

Raised by trade prices by wear and freshness (asked for by Block, 2026-12-28; pull request 1283, `docs/roadmap/code-review-fixes.md`).
See "Open questions" in `ROADMAP.md` for the rules.

128301. **How much is a worn-out tool still worth?**
      A tool's worth falls in step with the use it has left, down to a floor at the end of its life: half for metal, which can be cast again, and 15% for anything else (`data/trade.json` `condition.worn_out`).
      **As built until a playtest (Block's rule, 2026-12-24).**

128302. **How much is food that is about to spoil still worth?**
      Food goes from its full worth when fresh to 70% of it when it starts to spoil (`condition.turning` 0.7), then down to nothing when it is rotten, and the trade panel says so once a thing is under 80% of its new or fresh worth (`say_below` 0.8).
      **As built until a playtest (Block's rule, 2026-12-24).**

128303. **How well do bands keep their own food?**
      A band's own food ages at 0.7 of the usual speed (`condition.keep_mult`), looked at every game hour (`step_h`), since they dry, smoke and store it with care.
      **As built until a playtest (Block's rule, 2026-12-24).**
