# Questions 1470 to 1479: waterwheels and windmills

Raised while building the simple waterwheel mill and post windmill (asked for by Block, 2026-12-21; `docs/roadmap/mills.md`, branch `claude/project-thread-mcc1mf`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1470. **When should players be able to build the mills?** Answered by Block (2026-12-21): **(c), after copper tools.**
      The waterwheel mill's axle and the post windmill's post are hewn with a copper adze or axe (a recipe stage's `"edge": "metal"`), so both mills come in the copper age already in the game, not the bronze age question 350 named.
      The other options were (a) now, from wood and stone, and (b) the bronze age, as in question 350.
1471. **Should a post mill turn itself into the wind?** Built: it turns itself once the wind veers 20 degrees away, and its body swings round slowly.
      Options: (a) **it turns itself** (recommended for a first draft); (b) the miller pushes the tail pole round (hold E on it), and a mill facing the wrong way gives little or nothing; (c) by hand now, turning itself later with a fantail.
      **Answered by Block (2026-12-21, on a card): (a), it turns itself.**
1472. **How fast should a mill grind?** Built: 200 kJ of work a kilogram (a hand quern's figure), so a 50 W wheel grinds about 30 portions of grain an hour (a mortar pounded by hand is about 25), at most 2.5 kW at the stones.
      A wheel in a plain stream gives about 15 to 70 W, one below a dam's spill a few kilowatts, and the windmill about 0.3 to 1 kW in a fresh breeze.
      Options: (a) **keep these** until a playtest says otherwise (recommended); (b) faster, so a wheel in a stream clearly beats the mortar; (c) slower.
      **Answered by Block (2026-12-21, on a card): (b), faster, so a wheel in a plain stream clearly beats the mortar.** Not built yet: needs a tuning change (how much faster is not decided; the wheel in a stream now grinds about as fast as a mortar), sent to the coordinator.
1473. **What should mill power drive after grinding?** Not built: the mills only grind.
      Options: (a) **grinding only for now** (recommended); (b) a water-powered saw for planks; (c) bellows for furnaces (the later ages plan powered blowers); (d) a trip hammer for crushing ore.
      **Answered by Block (2026-12-21, in the thread): all three: (b) a water-powered saw for planks, (c) bellows for furnaces and (d) a trip hammer for crushing ore.**
      Block added a rule: a mill has a rotational power output for shafts, gears or ropes, so it can power any other machinery.
      While it is milling it uses all of its power itself, so a clutch is needed to disconnect the grinding from the output.
      Not built yet: needs code, sent to the coordinator; it builds on the mechanical power system (`docs/design/mechanical-power.md`), which today carries the mill's power to the stamp mill, thresher and rope walk, and has no clutch.
1474. **Should overshot wheels come next?** Not built: an overshot wheel needs water led to its top along a dug race, and water let into a race has no current yet (`docs/design/water-power-and-dams.md`).
      Options: (a) **later, with races** (recommended); (b) now, fed only from a dam's spill.
      **Answered by Block (2026-12-21, on a card): (b), overshot wheels now, fed only from a dam's spill.** Not built yet: needs code and a wheel model (art preview first), sent to the coordinator; races with a current still wait.
