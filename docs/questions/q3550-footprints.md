# Questions 3550 to 3559: footprints and animal tracks

Nothing here waits on an answer; issue #1233 is closed.

Raised while building footprints and tracks (Block, questions 78 and 2214; picked to build by Kyle, 2026-12-23).
The design is `docs/design/footprints.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3550. **How long should prints last?**
      Built as a first draft: 36 game hours in snow, 24 in mud and 10 in sand (`life_h` in `data/animals.json` "footprints").
      Options: (a) **keep these and judge them in the playtest** (recommended); (b) longer, so yesterday's tracks still show on sand; (c) shorter.
      **Answered by Block (2026-12-24, on a card): (a), keep 36, 24 and 10 game hours and judge them in the playtest.** As built.
3551. **Should animals that have just appeared leave a trail behind them?**
      Animals only live near players, so tracks start where one appeared, not where it would have come from.
      Options: (a) **lay some hours-old tracks leading to where an animal appears, in snow, mud and sand** (recommended: following old tracks to a living animal is the point of tracking); (b) keep only the tracks really walked.
      **Answered by Block (2026-12-26, on a card): (a), lay hours-old tracks leading to where an animal appears, in snow, mud and sand. First draft on main (pull request 962).**
      **Answered by Block (2026-12-24, on a card): (b), keep only the tracks an animal really walked.** As built.
3552. **Should rain wash prints out of sand and mud?**
      Built: each hour of heavy rain in the open takes time off a print's time left, for good (`heavy_rain_age`); new snow buries prints in snow and a thaw melts them.
      Options: (a) **heavy rain cuts the time left of prints in the open** (recommended); (b) time only.
      **Answered by Block (2026-12-24, on a card): (a), heavy rain cuts the time left of prints in the open.** First draft on main (pull request 799), carrying on from Copilot's draft pull request 767: each hour of heavy rain in the open takes `heavy_rain_age` hours (1) off a print's time left, and the cut stays when the rain stops.
3553. **Should everyone read tracks equally well?**
      Built: the crosshair names the animal, the age and the heading for every player.
      Options: (a) **keep it so** (recommended: readable, no new skill); (b) an animal is named only once you have seen or hunted it, "unknown tracks" before; (c) the hunter class reads more than others.
      **Answered by Block (2026-12-24, on a card): (c), the hunter class reads tracks more than others.** First draft on main (pull request 1039).
