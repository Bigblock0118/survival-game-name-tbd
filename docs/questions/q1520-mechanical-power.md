# Questions 1520 to 1529: mechanical power

Raised while building shafts, gears, belts and the machines they drive (asked for by Block, 2026-12-21; `docs/roadmap/mechanical-power.md`, branch `claude/project-thread-p1xh7i`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1520. **How should mill power reach the machines?** Answered by Block (2026-12-21): **(c) shafts, gears and rope belts.**
      Line shafts in straight runs, gear boxes to turn corners or split, and rope belts between pulleys to cross a gap or climb a floor.
      The other options were (a) line shafts and wooden gears only, and (b) machines set right beside the mill, no shafts.
1521. **What should the powered crusher be?** Answered by Block (2026-12-21): **(a) a stamp mill.**
      The other options were (b) an edge runner (a rolling stone that also crushes seeds and fruit) and (c) both.
1522. **How should the powered rope maker work?** Answered by Block (2026-12-21): **(a) a rope walk with a powered jack**, the walk's length setting how long a rope it lays.
      The other options were (b) a compact twisting machine with no walk and (c) a powered great wheel only, rope still laid by hand.
1523. **What should the powered thresher do?** Answered by Block (2026-12-21): **(a) a drum and a winnowing fan**, so clean grain comes out.
      The other options were (b) a beater drum only, winnowing still by hand, and (c) a cam-driven flail mill.
1524. **When can the shafts and machines be built?** Built: like the mills (question 1470), the first step of each recipe is hewn with a copper adze or axe.
      Options: (a) **with the mills, after copper tools** (recommended); (b) shafts and gears now from wood and stone, machines with copper; (c) later, the stamp mill with bronze or iron.
      **Answered by Block (2026-12-21, on a card): (b), shafts and gears now, made from wood and stone, with the machines still needing copper.** Not built yet: needs code (today every recipe's first step needs a copper adze or axe), sent to the coordinator.
      Block added (2026-12-21): metal shafts and gears can transmit more power than wooden ones, so the wood and stone parts come first and metal parts are the stronger tier (a power limit a piece, per material; the numbers are not chosen).
1525. **What can a belt be made of?** Built: rope, or cordage, one for every 4 m of rope round the two wheels.
      Options: (a) **rope or cordage** (recommended for a first draft); (b) rope only; (c) rope, and later leather belts that lose less.
      **Answered by Block (2026-12-21, on a card): (c), rope for now, and later leather belts that lose less.** Not built yet: leather belts later, sent to the coordinator.
1526. **How should the rope walk's length count?** Rope is one item of a fixed length (the spinning wheel thread's), so a walk lays as many at once as it has 4 m lengths, and each lay costs a fixed bit of work for walking the top down: a longer walk wastes less.
      Options: (a) **lays more at once** (recommended); (b) ropes carry their length (a new state on rope, so a long rope is one stack, which would change how rope stacks everywhere); (c) a fixed walk, its length only a minimum.
      **Answered by Block (2026-12-21, on a card): (a), a longer walk lays more ropes at once** (as built).
1527. **How fast should the machines work?** Built: the stamp mill 40 kJ a kilogram (about a horsepower stamping a ton and a half a day), 60 to 800 W; the threshing drum 15 kJ a kilogram of ears, 50 to 1500 W; the rope walk 200 kJ a kilogram plus 20 kJ a lay, 20 to 400 W; shafts lose 1% a metre, gear boxes 4%, pulleys 1%, belts 5%.
      Options: (a) **keep these** until a playtest says otherwise (recommended); (b) faster, so the machines clearly beat hand work even on a stream; (c) slower.
      **Answered by Block (2026-12-21, on a card): (b), faster, so the machines clearly beat hand work even on a stream.** Not built yet: needs a tuning change (how much faster is not decided), sent to the coordinator.
