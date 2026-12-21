# Questions 1730 to 1739: the mill's power output and the clutch

Raised while building the mill's power output and the clutch (Block, question 1473, 2026-12-21), wooden shafts and gears with stone tools and their power limit (question 1524), and the faster mills and machines (questions 1472 and 1527); design `docs/design/mechanical-power.md`, branch `claude/project-thread-roeg1z`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1730. **Where does the clutch go?** Built: a clutch is a drive piece laid in a shaft run like a shaft (a shaft in two halves with dogs on their ends, a collar slid by a lever); E throws its lever in or out, hold E picks it up.
      Thrown in right beside a mill it lifts the millstones out of gear, so all the mill's power goes down the shaft; thrown out there, the stones grind and the shaft stands.
      Anywhere else in a run it simply joins or parts the run, so one machine can be stopped while the others work.
      Options: (a) **a clutch piece laid in the run, the one beside a mill working its stones** (recommended, as built); (b) a lever fitted to the mill itself (right-click a clutch onto the mill), and a plain shaft clutch for runs; (c) only on the mill, no clutches in runs.
1731. **Should a mill with an empty hopper send its power down the shafts?** Built: yes; only a mill grinding grain keeps all its power, so a mill with nothing to grind drives the machines without any clutch.
      Options: (a) **yes, as built** (recommended: it is what a miller does with the stones lifted when there is no grain); (b) no, the millstones always take the power unless a clutch lifts them, so every mill driving machines needs a clutch.
1732. **How much faster should the mills and machines be?** Block asked for both to be faster (questions 1472 and 1527) without numbers. Built: grinding takes 80 kJ a kilogram instead of 200, so a 50 W wheel in a plain stream grinds about 75 portions an hour, three times a mortar; the stamp mill takes 15 kJ a kilogram (was 40) and runs from 15 W (was 60), the threshing drum 6 kJ (was 15) from 15 W (was 50), the rope walk 80 kJ a kilogram and 8 kJ a lay (was 200 and 20) from 10 W (was 20), so every machine turns on a stream's wheel.
      Options: (a) **keep these** until a playtest says otherwise (recommended); (b) faster still; (c) a little slower.
1733. **How much can wooden and metal shafts carry?** Block decided metal shafts and gears carry more (question 1524). Built: every wooden shaft, gear box, pulley and clutch carries at most 3 kW (about four horsepower), and a network carries no more than its weakest piece; a mill below a dam's fall can give more than that. Metal pieces would carry 15 kW (`metal_carries_w`), but none can be made yet.
      Options: (a) **these numbers, metal shafts and gears with iron working** (recommended); (b) metal pieces sooner, in cast copper or bronze; (c) other numbers.
