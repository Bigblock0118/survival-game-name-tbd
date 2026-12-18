# Questions 680 to 689

Raised by the end-to-end check of the copper path before the copper playtest (asked for by Block, 2026-12-18; report in `docs/report/2026-12-18-copper-path-check.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

680. **Where grog comes from:** answered by Block (2026-12-18): **yes, break pots with a hammerstone.** Built: a fired clay pot (3 sherds) or bowl (2) laid on a stone breaks up with a hammerstone (`break_clay_pot`, `break_clay_bowl`), and the pottery and fireclay guide pages say so.
     The question as asked: grog (for fireclay, so for every crucible and, with PR 242, every furnace lining) comes only from potsherds, and potsherds only from a pot that cracks in its firing.
     A careful potter (tempered, dry, packed with grass) cracks only 2 to 5% of pieces, so may never get any; nothing tells the player to spoil a pot on purpose.
     The M8 plan says "pottery gives grog for fireclay", which reads as any fired pottery.
     Options: (a) keep it: only failed firings give sherds; (b) a fired pot, bowl or jar laid on a stone can be broken with a hammerstone into potsherds; (c) (b), and the field guide's fireclay page says so.
     Branch `claude/project-thread-ogicun` (question 630) makes a grog take 2 potsherds, and its clay pots wear out over flames; if worn-out pots break into sherds, that is a second source.
     Recommended: (c), since real grog was crushed broken pottery.
681. **How much charcoal and ore one copper tool costs:** answered by Block (2026-12-18): **charcoal mounds give about 6 times as much.** Built: `yield_per_kg` 0.22 to 1.32, so 24 oak firewood char into about 160 charcoal, two lots' worth; charcoal also stacks to 96 (was 32; Block asked that it stop filling the pack). Ore per tool is unchanged.
     The question as asked: measured on main, one 0.5 kg lot takes about 13 lumps of copper ore (one and a half blocks) and about 76 charcoal, nearly three charcoal mounds of 24 oak firewood (27 charcoal each, 16 game hours to char and 6 to cool), fed a handful every 20 game minutes for 4.3 game hours (12 right-clicks over 9 real minutes).
     Panning alone needs about 50 grains, roughly 50 panfuls of 5 swirls each from a rich bed.
     Options: (a) keep it, the hardcore pace; (b) charcoal burns twice as long in the crucible fire (about 40 charcoal a lot); (c) a mound yields about twice the charcoal; (d) wait for the bowl furnace (PR 242), which makes charcoal last longer, then measure again.
     Recommended: (d), then decide between (a) and (b).
682. **Hints past the shelter:** answered by Block (2026-12-18): **yes, hints for copper as well; improve the guide and hints all the way through copper.** Built: the hint ladder goes on past the shelter (pottery, find copper, charcoal, crucible, mould, casting), four copper goals follow the shelter, eight new inspect thoughts (copper ore, malachite, native copper, charcoal, potsherds, breaking a pot, the crucible, cast heads), and the field guide's tool stages page lays out the copper road.
     The question as asked: the next-step hints and the Current goals stop at the shelter, no inspect thoughts mention copper ore, malachite, potsherds, the crucible or moulds, and the journal's "Next, perhaps" follows recipes only, so it goes quiet once a crucible or mould is made.
     The copper path is found only through the field guide (Panning, Mining, Fireclay, Charcoal mound, Smelting).
     Options: (a) keep it: the guide carries the copper age; (b) add a copper stage to the hints and goals (find copper, a panning dish, a charcoal mound, fireclay and a crucible, a mould, a first casting) and thoughts on copper ore, malachite grains, potsherds and the crucible; (c) only the thoughts.
     Recommended: (b).
