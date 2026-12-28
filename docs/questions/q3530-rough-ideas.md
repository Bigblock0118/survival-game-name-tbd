# Questions 3530 to 3535

Raised by a pass over the roadmap and `main` for rough ideas that need a clearer picture (asked for by Block, 2026-12-23, in the thread "Next open questions").
These are suggestions, not decisions: each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.

3530. **Which byproduct should come first?**
      `docs/roadmap/feature-expansion.md` lists secondary outputs from processing (sawdust and bark chips from woodworking, chaff and bran from grain, bones, sinew and fat from butchering, slag from ore), but none is a system yet.
      Options: (a) sawdust, bark chips and shavings from woodworking become tinder and fuel; (b) chaff and bran from threshing and milling become feed and bedding for penned animals; (c) bones, sinew and fat from butchering become thread, grease and tool parts.
      Claude's suggestion, not decided: (a), since fire is the early loop's bottleneck and the waste already exists at the bench.
      **Answered (a) by Block (2026-12-24, on a card): sawdust as tinder.** First draft on main (pull request 1017).

3531. **How is a dugout canoe moved?**
      The dugout canoe is decided (Block) for crossing water and fishing deeper, and it waits for larger bodies of water (`docs/roadmap/deferred-features.md`).
      Options: (a) paddled in deep water, carrying one player and a small load; (b) poled in shallow water only, never in deep water; (c) dragged along the bank like a sledge, and it never floats.
      Claude's suggestion, not decided: (a), since it is the decided purpose.
      **Answered by Block (2026-12-23): (a), paddled in deep water, carrying one player and a small load.** First draft on main (pull request 658); follow-up questions 3560 to 3566.
3532. **After a tree is felled, does its stump grow back?**
      The feature list asks for tree regeneration as regional state (`docs/roadmap/feature-expansion.md`), and hazel coppice already regrows as built.
      Options: (a) the stump sends up shoots after a few game seasons, and they can be cut again as coppice; (b) a sapling seeded by a nearby tree shows up after a while; (c) nothing: trees come back only through the world's seed, as built.
      Claude's suggestion, not decided: (a), since it reuses the coppice that is already built.
      **Answered by Block (2026-12-23): (a), after a few game seasons the stump sends up shoots that can be cut again, as coppice.** First draft on main (pull request 647); its own questions are 3590 to 3593.
3533. **Should summer heat do anything?**
      Summer heat is on the later list without a choice, and seasons are a first draft on main (`docs/roadmap/seasons-and-weather.md`).
      Options: (a) in midday summer, a player in the open without water or shade gains a heat level that shade and water lower; (b) summer only spoils food faster and dries wet things, using systems already built; (c) no summer heat, as built.
      Claude's suggestion, not decided: (b), since it adds no new meter.
      **Answered by Block (2026-12-23): (b), summer only spoils food faster and dries wet things, using systems already built.** First draft on main (pull request 652; `docs/design/summer-heat.md`, `SummerHeat`), questions 3630 to 3632.
3534. **How should soaking vessels be used first?**
      Later ages lists soaking vessels for oak-bark tanning, brining and lime, with barrels coming with metal tools (`docs/roadmap/later-ages.md`).
      Options: (a) a lined pit dug in the ground, the Stone Age form; (b) a lidded clay jar, which pickling already uses; (c) a log trough, which the water carriers already have.
      Claude's suggestion, not decided: (b), since the jar's lid and the pickling process already exist.
      **Answered by Block (2026-12-23): (b), a lidded clay jar, which pickling already uses.** First draft on main (pull request 672): the big lidded soaking jar for oak-bark tanning and limewater, brining staying in the storage jar (`docs/design/soaking-jars.md`, questions 3900 to 3909).
3535. **How should a fire's heat show to the player?**
      Readable heat for fires and hot metal is not built; only the crucible's glow colour is (`docs/roadmap/built-so-far.md`), and the pillars say every hidden value must be readable.
      Options: (a) the colour and shimmer of the fire and the metal show heat, with no number; (b) a number in degrees in the target box, shown through `Units`; (c) both: colour in the world and a number in the target box.
      Claude's suggestion, not decided: (c), so a player can see it at a glance and check it.
      **Answered by Block (2026-12-23): (c), both: colour and shimmer in the world, and a number in degrees in the target box, through `Units`.** First draft on main (pull request 656; `FireHeat`, `docs/design/fire.md`).
