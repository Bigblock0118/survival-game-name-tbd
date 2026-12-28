# Questions 2500 to 2509: more biomes

Raised by the biome brainstorm (asked for by Block, 2026-12-23; `docs/roadmap/biomes.md`).
Nothing in that file is decided until these are answered.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2500. **Which new biome should be designed first?**
      The ranked list is in `docs/roadmap/biomes.md`.
      Options:
      (a) Granite moor and heath with tin in the streams (recommended: bronze has no tin source yet, and panning and sluices already find ore in stream gravel).
      (b) Fen and bog: peat fuel, bog iron ore for the iron age, soft wet ground.
      (c) Shores along Kyle's coast: dunes, salt marsh, flint cliffs, rocky shore (waits on Kyle's sea).
      (d) Northern forests by latitude: mixed forest, then taiga (the cheapest, mostly data, and fixes oak forest in a very cold north).
      (e) Another from the list.
      **Answered by Block (2026-12-23): (a) granite moor and heath with tin in the streams.**
      Its design pass is in `docs/roadmap/biomes.md` ("Granite moor: design draft"), with questions 2510 to 2519.
2501. **How should biomes be laid out?**
      Options:
      (a) Climate biomes by latitude and wetness (taiga and tundra north, broadleaf, scrub and steppe south), with local biomes inside any climate chosen by the ground and water (fen on basin floors, moor on high granite, shores on the coast) (recommended: walking north or south changes the land the way the climate numbers already say it should).
      (b) Keep a noise patchwork at every latitude, as now, and add the new biomes as more patches.
      (c) Latitude only: one band of biome per latitude band.
      **Answered by Block (2026-12-23): (a) climate biomes by latitude and wetness, local biomes by ground and water.**
2502. **Should the first 1024 m map keep the biomes it has?**
      Options:
      (a) Yes: the start map stays lowland forest, plains and conifer hills, and new biomes appear only beyond it (recommended: the start stays as tuned and tested, and new land rewards travel).
      (b) Let local biomes (small fens, a patch of moor) appear inside it too.
      **Answered by Block (2026-12-23): (a) yes: the first 1024 m map keeps its biomes, and new biomes appear only beyond it.**
2503. **What should heat do in the warm south?**
      The body heat meter only runs cold today, so a hot biome would feel no different from a mild one.
      Options:
      (a) Let body heat run hot too: heavy clothes, sun and work in the heat overheat you and you get thirsty faster; shade and water cool you (recommended: no new meter, and it gives the south a reason to dress and travel differently).
      (b) No heat effects: the warm south changes only what grows and lives there.
      (c) Leave the warm south biomes (scrub, steppe, semi-desert) for later.
      **Answered by Block (2026-12-23, on a card): (a), body heat runs hot too; no new meter.**
      Block widened it to any hot summer weather, not only the warm south (question 3630 (c), 2026-12-23); first draft on main (pull request 652; `docs/design/summer-heat.md`).
2504. **What should soft bog ground do?**
      Options:
      (a) Slow and tire you, refuse buildings on it, and let you lay a trackway of hurdles or planks across it; no sinking (recommended).
      (b) Also let you sink and get stuck in the deepest spots, so you can drown if you don't get out.
      (c) Look only.
      **Answered by Block (2026-12-23, on a card): (a), bog slows and tires you, refuses buildings, and takes a trackway of hurdles or planks; no sinking.**
2505. **Should the coast have tides?** (with Kyle, whose sea it is)
      Options:
      (a) No tides: the sea stands at one level (recommended: cheap, and water that rises and falls would touch every water system).
      (b) Tides in the look only: wet sand and a foam line move with the clock, the water stays put.
      (c) Real tides: the water rises and falls twice a day and uncovers mudflats and shellfish beds.
      **Answered by Kyle (2026-12-23): tides, in the simple form: the sea is one surface that rises and falls on the game clock, tied to the moon's cycle as in real life** (higher tides round the full and new moon).
      This differs from the recommendation (a); Block had not answered, so it is Kyle's decision, and Block can raise it again.
      Kyle (2026-12-23, later): "Block said we can go with tides"; that is Block's agreement as passed on by Kyle, not yet written here by Block.
      First draft on main (pull request 937): tides move the sea surface with the moon (`Sea.tide_m`, `docs/design/sea.md`); how the water is moved is question 2456 (`docs/questions/q2450-ocean-and-coasts.md`).
2506. **How rare should tin be?**
      Options:
      (a) One or two moor areas within the 8 km each way, none in the first map (recommended: worth an expedition, and a reason to trade later).
      (b) Tin in the streams of every granite upland.
      (c) Very rare: mostly got by trade once settlements exist.
      **Answered by Block (2026-12-23): (a) one or two moor areas within the 8 km each way, none in the first map.**
2507. **When do the new animals come?**
      Lynx, elk and aurochs are already decided; the biomes would add reindeer, horse, bison, seal, otter, crane and others.
      Options:
      (a) Each biome brings only the animals it needs, built with it (recommended).
      (b) Build the already-decided lynx, elk and aurochs first, in an animal pass, before any new biome.
      **Answered by Block (2026-12-23, on a card): (a), each biome brings only the animals it needs, built with it.**
2508. **How sharp should biome edges be?**
      Options:
      (a) Blended over tens of metres with noise, trees and plants mixing across the edge (recommended).
      (b) Sharp edges, so each biome reads clearly on the map.
      **Answered by Block (2026-12-23, on a card): (a), edges blended over tens of metres with noise.**
