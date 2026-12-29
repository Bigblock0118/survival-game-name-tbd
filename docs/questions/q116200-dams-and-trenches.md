# Questions 116201 to 116299

Unanswered questions here are open as issue #1219: answer there.

Raised by making dams and trenches work however they are built (asked for by Block, 2026-12-28; pull request 1162, `docs/design/water-power-and-dams.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

116201. **How big a hollow does a rising pond fill before it counts as a way out?**
      Built: 600 blocks (`max_hollow_blocks` in `data/survival.json`), about a dip 14 blocks across and 3 deep, so a pit or a low corner of the bank fills and a whole side valley doesn't.
      **As built until a playtest (Block's rule, 2026-12-24).**

116202. **How far does water fall from one step of a dug trench to the next?**
      Built: 4 blocks (`WaterFlow.POUR_MAX`); below a deeper step the trench stays dry.
      **As built until a playtest (Block's rule, 2026-12-24).**

116203. **Should water run with a current along a channel you dig?**
      When asked, a dug channel filled and stood still, so a wheel or sluice needed the stream itself or a dam's spill.
      Block said on 2026-12-21 (question 1474) that races with a current still wait.
      Options: (a) **yes, build it next, in its own pull request** (recommended: with dams and trenches holding, it is the last gap for mills); (b) keep waiting.
      **Answered by Block (2026-12-29, on a card): (a), yes, build it next.** A channel dug off a stream or pond to lower ground runs, so a wheel or sluice can stand beside it.
      Its plan is in `docs/roadmap/mills.md` ("Channels with a current"), approved by Block the same day and built in pull request 1201; its numbers are questions 120101 to 120104.
