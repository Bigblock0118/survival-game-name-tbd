# Questions 120101 to 120199

Raised by building a current in dug channels (decided by Block, question 116203, 2026-12-29; pull request 1201, `docs/design/dug-channels.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

120101. **How fast does a dug channel run?**
      Built: 0.25 m/s with barely any fall up to 0.9 m/s, a river's pace, from a fall of 1 in 10 (`min_mps`, `max_mps`, `full_slope` in `data/survival.json` "water" "races"); an undershot mill needs about 0.55 m/s, a fall of about 1 in 45.
      **As built until a playtest (Block's rule, 2026-12-24).**

120102. **How soon does a channel start and stop?**
      Built: 1 game minute after the last block changed in or beside its water (`check_minutes`).
      **As built until a playtest (Block's rule, 2026-12-24).**

120103. **How big may a channel be?**
      Built: up to 1,500 joined columns (`max_cols`); more dug water than that counts as a lake and stands still.
      **As built until a playtest (Block's rule, 2026-12-24).**

120104. **How wide a cut into a pond is still a channel?**
      Built: up to 3 blocks (`max_mouths`): the pond stands at its floor and the stream leaves down it; a wider cut empties the pond to the cut's floor, as a gap in the dam does.
      **As built until a playtest (Block's rule, 2026-12-24).**
