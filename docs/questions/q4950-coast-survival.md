# Questions 4950 to 4959: coast and shore survival

Unanswered questions here are open as issue #1259: answer there.

Kyle picked eight coast features on 2026-12-24 (salt making, driftwood and flotsam, shell tools and beads, sea caves and tide pools, tides that cut you off, sea fog, fishing from canoes, bird cliffs) and left out shell middens.
Questions 4950 to 4957 were put to him with a recommendation each, and he answered "all recommended" (2026-12-24).
The numbers built for them are this branch's first draft and may change after a playtest.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4950. **What does a gale throw up on the beach?** Answered by Kyle, 2026-12-24 (recommended).
      Driftwood that comes in wet and dries like other wood, sticks, branches, now and then a whole log, heaps of wrack (bladderwrack and kelp, for the fields) and sometimes bones.
      No amber: it belongs to Block's sand dune and beach biome (`docs/roadmap/biomes.md`).
      First draft on branch `claude/project-thread-e62qbz` (pull request 781) (`Flotsam`).
4951. **How is salt made from sea water?** Answered by Kyle, 2026-12-24 (recommended).
      A wide, shallow fired clay salt pan on a fire: more brine than a pot, boiled off faster.
      In summer, sea water set out in it in the sun dries very slowly into salt, as fits a cold northern climate.
      First draft on branch `claude/project-thread-e62qbz` (pull request 781) (`SaltPans`, `boil_off_mult`).
4952. **Which shell tools?** Answered by Kyle, 2026-12-24 (recommended).
      A shell fishhook ground on sandstone, catching better than a gorge line and worse than a bone hook; shell beads strung on cord, valued by the bands in trade, giving no stats when worn.
      First draft on branch `claude/project-thread-e62qbz` (pull request 781); wearing them waits on question 4958.
4953. **How do the tides cut you off?** Answered by Kyle, 2026-12-24 (recommended).
      Shoal sandbanks lie bare at every low tide, not only at spring tides, and the status line says when the tide turns, so you are warned before it comes back in.
      Tide-turn warning first draft on main (pull request 937, `TideWatch`); the shoals are on main (pull request 627).
4954. **What is sea fog like?** Answered by Kyle, 2026-12-24 (recommended).
      Fog banks over the cold sea on calm spring and early summer mornings, drifting up to about 300 m inland, with about 40 m of sight inside one.
      First draft on main (pull request 789, `SeaFog`).
4955. **How do you fish from a canoe?** Answered by Kyle, 2026-12-24 (recommended).
      A hook and line from the canoe out in deep water, for cod and flounder; fish spears already strike through the water; nets can be set from the canoe.
      Block chose the same for the canoe (question 3565 (b)).
      First draft on main (pull request 793) (`HandLines`); the shell hook line is a hand line too.
      The strike and the fight, and the same line from the bank: first draft on main (pull request FPRNUM, `docs/design/line-fishing.md`; Block, 2026-12-29).
4956. **What are bird cliffs?** Answered by Kyle, 2026-12-24 (recommended).
      Nest ledges on sea cliffs and sea stacks, reached by rope ladder, with the normal fall damage if you slip.
      First draft on main (pull request 1135): nest ledges with gull nests part way down some high sea cliffs, reached by a rope ladder from the top (`TidePools.ledge`); sea stacks keep their nests on top; the numbers are questions 113500 to 113502.
4957. **What are tide pools and sea caves?** Answered by Kyle, 2026-12-24 ("all recommended", with the rocky shores group).
      Tide pools on rock shelves with small shore life, and sea caves in sea cliffs whose mouths the high tide floods.
      Tide pools: first draft on main (pull request 810), about 30% of the low coast bare rock with pools that keep their sea water at low tide, holding bladderwrack, shore crabs and sea lettuce.
      Sea caves: first draft on main (pull request 810), cut into the low sea cliffs at high water.
4958. **Should shell beads be worn?** Open: built to the recommendation (a) for now, not yet confirmed by Kyle.
      There is no neck slot, so the string of beads is a trade good only for now.
      Options:
      (a) Leave them as trade goods until a jewellery slot is wanted for copper beads too (recommended: one slot for every ornament, added once).
      (b) Add a neck slot now, with the string drawn round the player's neck and no stats.
      Planned for later (not built): one jewellery slot for every ornament, shell and copper beads alike, recorded in `docs/roadmap/hud-and-equipment.md`.
4959. **Are the beachcombing and salt pan numbers right?** Open.
      As built: a gale is an hour with Weather's wind at 0.8 or more, about one every six game days; each 128 m of shore gets one wash per gale within three game days of it ending, of three to six driftwood, one to three sticks, two to four heaps of bladderwrack, one to three of kelp, a bone one time in three and a log three times in ten.
      A salt pan holds 4 l and boils off twice as fast as a pot; the sun takes 0.02 l a game hour from it in the open above 10 degrees, so a full pan of sea water takes about eight summer days and gives two portions of salt.
      Options:
      (a) Keep them until a playtest (recommended).
      (b) Change some now (say which).
      **As built until a playtest (Block's rule, 2026-12-24).**
