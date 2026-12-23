# Questions 3300 to 3309: building the granite moor

Raised while building the granite moor (`docs/roadmap/biomes.md`, `docs/design/granite-moor.md`; pull request 535, Kyle, 2026-12-23).
These were the builder's suggestions; Kyle answered all six on 2026-12-23 ("all recommended").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3300. **How thick should the heather grow?**
      The first draft places about 5,000 heather stands on a dome (roughly a tenth of its ground), each one an entity like other wild plants; the hand-shaped preview Kyle approved had about half the ground under heather.
      Options:
      (a) Keep it at about a tenth, with the heath ground texture carrying the rest (recommended until it has been measured on Low).
      (b) Draw heather as a ground cover of its own, the way tall grass is drawn (swaths, no entity each), so it can cover half the ground and more; a larger piece of work.
      (c) More entity stands (about a quarter of the ground), accepting 12,000 or more entities in a dome's region.
      **Answered: (a)** (decided by Kyle, 2026-12-23): heather stays at about a tenth of the ground until it has been measured on Low.
3301. **Do the moor's peat hollows count as bog ground?**
      Block decided bog ground slows and tires you and refuses buildings (question 2504 (a)), for the fen and bog biome.
      Options:
      (a) Yes, the moor's peat is the same soft ground once bog ground is built.
      (b) No, the moor's peat is firm; only the fen and bog biome is soft (recommended: the hollows are small).
      **Answered: (b)** (decided by Kyle, 2026-12-23): the moor's peat is firm ground; Block's bog ground (question 2504 (a)) stays the fen and bog biome's.
3302. **Should wind-bent birch and rowan grow in the moor's gullies?**
      The plan mentions them; the first draft has no trees on heath or peat at all.
      Options:
      (a) Later, with a rowan tree model in a tree pass (recommended).
      (b) A few of today's birches now, small, in the hollows' rims.
      **Answered: (a)** (decided by Kyle, 2026-12-23): later, with a rowan model in a tree pass; not built.
3303. **Should the moor be a named biome for weather, animals and the wind?**
      `WorldGenerator.biome_at` still names a dome's ground by the noise under it (forest, plains or hills), so wind, weather and animal habitats treat it as that.
      Options:
      (a) Name it "moor" and treat it as open hill ground: more wind, hill game (goats, sheep, grouse) (recommended).
      (b) Leave it as it is.
      **Answered: (a)** (decided by Kyle, 2026-12-23), built in pull request 535: `biome_at` names a dome's heath "moor" ("Granite moor" on the Surroundings panel), the wind treats it as open ground, and wild goats and sheep (habitat `hills`) live on it.
      Grouse keep their forest habitat: no animal's own habitat was changed.
3304. **Should streams be made to rise on the dome?**
      The plan says the basins' streams start on its high ground; the first draft leaves the stream network as the basins lay it, so a dome may have a stream crossing it or none near it.
      Stream tin (question 2511) needs a stream below the dome.
      Options:
      (a) Give each dome a stream of its own that rises near a peat hollow and runs off it to the nearest channel, built with stream tin (recommended).
      (b) Put tin grains in whatever channels pass within reach of the dome.
      The first draft works like (b), since it needed no new stream: tin shows where the basin's own water crosses the dome's vein band, which both seeds tried have; (a) would guarantee it for every seed.
      **Answered: (a)** (decided by Kyle, 2026-12-23), built in pull request 535: `Basins._add_dome_streams` gives each dome a stream that rises by its wettest hollow and runs to the basin's nearest river or stream, unless water already crosses the dome's middle.
3305. **What is cotton grass for?**
      Block's plan names a use for the other four moor plants but not for cotton grass.
      The first draft lets two heads rub into a tinder bundle, so the plant gives something.
      Options:
      (a) Tinder, as built (recommended: its down was used as tinder and wick, and the moor has little else to light a fire with).
      (b) Tinder now and stuffing or lamp wick later.
      (c) Nothing: it only marks wet peat.
      **Answered: (a)** (decided by Kyle, 2026-12-23): tinder, as built.
