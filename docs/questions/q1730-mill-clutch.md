# Questions 1730 to 1739: the mill's power output, the clutch, the saw mill and the bellows

Raised while building the mill's power output and the clutch (Block, question 1473, 2026-12-21), wooden shafts and gears with stone tools and their power limit (question 1524), and the faster mills and machines (questions 1472 and 1527); design `docs/design/mechanical-power.md`, branch `claude/project-thread-roeg1z`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1730. **Where does the clutch go?** Built: a clutch is a drive piece laid in a shaft run like a shaft (a shaft in two halves with dogs on their ends, a collar slid by a lever); E throws its lever in or out, hold E picks it up.
      Thrown in right beside a mill it lifts the millstones out of gear, so all the mill's power goes down the shaft; thrown out there, the stones grind and the shaft stands.
      Anywhere else in a run it simply joins or parts the run, so one machine can be stopped while the others work.
      Options: (a) **a clutch piece laid in the run, the one beside a mill working its stones** (recommended, as built); (b) a lever fitted to the mill itself (right-click a clutch onto the mill), and a plain shaft clutch for runs; (c) only on the mill, no clutches in runs.
      **Answered by Block (2026-12-21, on a card): (a), a clutch piece laid in the shaft run, as built.**
1731. **Should a mill with an empty hopper send its power down the shafts?** Built: yes; only a mill grinding grain keeps all its power, so a mill with nothing to grind drives the machines without any clutch.
      Options: (a) **yes, as built** (recommended: it is what a miller does with the stones lifted when there is no grain); (b) no, the millstones always take the power unless a clutch lifts them, so every mill driving machines needs a clutch.
      **Answered by Block (2026-12-21, on a card): (a), yes, as built: a mill with no grain drives the shafts without a clutch.**
1732. **How much faster should the mills and machines be?** Block asked for both to be faster (questions 1472 and 1527) without numbers. Built: grinding takes 80 kJ a kilogram instead of 200, so a 50 W wheel in a plain stream grinds about 75 portions an hour, three times a mortar; the stamp mill takes 15 kJ a kilogram (was 40) and runs from 15 W (was 60), the threshing drum 6 kJ (was 15) from 15 W (was 50), the rope walk 80 kJ a kilogram and 8 kJ a lay (was 200 and 20) from 10 W (was 20), so every machine turns on a stream's wheel.
      Options: (a) **keep these** until a playtest says otherwise (recommended); (b) faster still; (c) a little slower.
      **Answered by Block (2026-12-21, on a card): (a), keep these numbers until a playtest.**
1733. **How much can wooden and metal shafts carry?** Block decided metal shafts and gears carry more (question 1524). Built: every wooden shaft, gear box, pulley and clutch carries at most 3 kW (about four horsepower), and a network carries no more than its weakest piece; a mill below a dam's fall can give more than that. Metal pieces would carry 15 kW (`metal_carries_w`), but none can be made yet.
      Options: (a) **these numbers, metal shafts and gears with iron working** (recommended); (b) metal pieces sooner, in cast copper or bronze; (c) other numbers.
      **Answered by Block (2026-12-21, on a card): (b), metal shafts and gears sooner, in cast copper or bronze, before iron.** Built on branch `claude/project-thread-roeg1z`: `copper_shaft` and `copper_gear_box` carry 15 kW (question 1737).
1734. **How many planks should the saw mill cut from a piece of raw timber?** Built: 4, twice what splitting with wedges gives (2), at 40 kJ a kilogram of timber, so a 500 W share saws a piece in about four minutes; it works with 30 W to 1.5 kW (Block, question 1473: a water-powered saw for planks).
      Options: (a) **4, as built** (recommended: a thin blade wastes far less wood than splitting); (b) 3; (c) more, with the timber's size counting.
      **Answered by Block (2026-12-22, on a card): (a) 4, as built.**
1735. **Should sawn planks be their own item?** Built: the saw makes the same plank as splitting (still named "Split plank"), of the timber's wood and condition.
      Options: (a) **the same item** (recommended for now: every recipe that takes planks takes them); (b) a "sawn plank" item, smoother and better in quality, that recipes accept as well; (c) rename the plank "Plank" so the name fits both.
      **Answered by Block (2026-12-22, on a card): (a) the same item, for now.**
1736. **What should the saw's blade be made of?** Built: its recipe hammers one copper ingot out into the blade, and like the other machines its first step needs a copper edge.
      Options: (a) **copper, as built** (recommended until bronze and iron are in); (b) a blade that wears and is swapped like a tool, copper first and better metals later; (c) the saw waits for bronze or iron.
      **Answered by Block (2026-12-22, on a card): (a) copper, as built.**
1737. **How should copper shafts and gear boxes be made, and how much should they carry?** Built (Block, question 1733 (b)): a copper drive shaft takes 6 copper ingots and a copper gear box 4 with 5 planks, cast in a "sand mould" step of their recipes (the recipe doesn't ask for a crucible or fire), and both carry 15 kW, five times a wooden piece. Clutches and pulleys stay wooden, so a run with one carries 3 kW.
      Options: (a) **as built** (recommended for now); (b) cast them properly, through the crucible and a new shaft or gear mould; (c) other numbers or more ingots; (d) copper clutches and pulleys too.
      **Answered by Block (2026-12-22, on a card): (d) copper clutches and pulleys too, so a whole run can carry 15 kW.** Built on branch `claude/project-thread-roeg1z` (2026-12-22): `copper_clutch` (4 copper ingots) and `copper_belt_pulley` (3 ingots) carry 15 kW like the copper shafts, so a run of copper pieces carries 15 kW end to end; Block approved their look from `previews/power/copper_clutch_pulley_v1.png` ("that looks good for now").
1738. **What fires should the mill bellows blow into?** Built (Block, question 1473: bellows for furnaces): any fire on the block in front of their nozzles, a plain fire pit as well as a bowl or shaft furnace; with a tuyere the blast counts for more, as with hand bellows.
      Options: (a) **any fire, as built** (recommended: the same as hand bellows); (b) only a furnace with a tuyere; (c) only a furnace.
      **Answered by Block (2026-12-22, on a card): (a) any fire, as built.**
1739. **How hard should the mill bellows blow, and what should they take?** Built: while at least 20 W reaches them (up to 250 W) they keep the fire's blast up to 0.32 game hours ahead, as far as four pumps by hand, so the blast is the same as steady hand pumping and never more; they take power only while the fire in front of them burns.
      Options: (a) **as built** (recommended until a playtest); (b) a stronger blast than hand pumping, hotter or faster, for later metals; (c) other power numbers.
      **Answered by Block (2026-12-22, on a card): (a) as built, like steady hand pumping.**
