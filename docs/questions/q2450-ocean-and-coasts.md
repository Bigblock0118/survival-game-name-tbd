# Questions 2450 to 2459: the ocean and coasts

Raised by Kyle's ask for rivers that lead to the ocean (2026-12-23); the plan is in `docs/roadmap/ocean-and-coasts.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2450. **Where does the ocean lie?** There is no sea yet, and the map stops about 8 km from the start on every side.
      Latitude runs north to south, so a coast to the east or west keeps every climate, and one to the north or south takes the place of the coldest or warmest land.
      Options: (a) **one coast, a sea along one side of the land about 3 km from the start** (recommended: a river can be followed to it in one trip, and it changes the least); (b) sea all round, so the land is an island with its shore near today's map edge; (c) seas and bays placed by the seed.
      **Answered by Kyle (2026-12-23, on a card): (c), seas and bays placed by the seed,** so each world has its own coastline.

2451. **Do closed lakes stay once rivers reach the sea?** Block answered question 640 (2026-12-18) with "keep closed lakes": about a third of lakes have no way out.
      Its option (b) was "every lake drains somewhere, ending at a sea or the map's edge later".
      Kyle's view (2026-12-23, "most drain"): most chains of lakes run on to the sea and a few lakes far inland stay closed.
      Block's recorded decision stands until both agree.
      Options: (a) keep question 640 as it is: only the chains that happen to reach the coast run into the sea; (b) **most drain, a few inland lakes stay closed** (Kyle's view; recommended); (c) every lake drains to the sea.
      **Answered by Block (2026-12-23, on a card): (b), most drain and a few inland lakes stay closed, agreeing with Kyle; this replaces Block's answer to question 640.**
      Built (2026-12-28, pull request 1083): about nine lakes in ten now drain to the sea, and a few far inland stay closed.

2452. **What is the sea in its first stage?**
      Options: (a) only a coast and river mouths, the water like lake water; (b) **a coast with beaches, widening river mouths, and salt water that can't be drunk and boils down to salt** (recommended: it gives the sea a use through the salt already built); (c) (b) plus sea fish and shore food at once.
      Tides, waves and boats would be later stages either way.
      **Answered by Kyle (2026-12-23): (b), a coast with beaches, widening river mouths and salt water that can't be drunk and boils down to salt;** sea fish, tides and boats come as later stages.

2453. **How common is the sea, and how near the start?** Built as a first draft: about a sixth of the 2 km basins are sea, in groups several basins wide, never the start basin or the eight round it, and one basin two out from the start (2 to 5 km away, its direction from the seed) is always sea, so every world has a coast within a long walk.
      Options: (a) **keep it** (recommended, and tune after a playtest); (b) rarer seas, with the one near the start kept; (c) no sea promised near the start; (d) more sea, so the land is broken into large islands.
      **Answered by Block (2026-12-23, on a card): (a), keep it, and tune after a playtest.**
      **Changed by Kyle after playing (2026-12-28): the ocean takes up more of the map, about 35% ("we need to make the ocean take up more of the map", "lets try 35%"; it was "very hard to find the ocean").**
      Kyle passed on that Block agrees with this work ("block said we work on this what ever we want").
      Built as joined-up seas with bays (pull request 1083); the start basin is never sea and the coast nearest the start is still always there.

2454. **How salty is sea water?** Built as a first draft: a container filled from the sea holds the same liquid as a salt spring's brine but weaker (35 g of salt a litre against 80), so a pot of it leaves less than half the salt; it pickles in a brine jar as spring brine does.
      Options: (a) **keep it** (recommended: the coast is a sure source of salt, a spring a richer one); (b) the same strength as a spring; (c) sea water as a liquid of its own that can't go in a brine jar.
      **Answered by Block (2026-12-23, on a card): (a), keep it: sea water is weaker brine (35 g a litre against a spring's 80) and pickles like spring brine.**

2455. **Does the sea freeze in winter?** Still water freezes over in the cold, and nothing yet tells the sea from a pond, so it freezes like a lake.
      Options: (a) the sea never freezes; (b) **only in the far north, and only near the shore** (recommended, built with the climate biomes); (c) leave it freezing like a lake.
      Found in Kyle's first try of the test build (2026-12-23): a new world starts in early spring, the whole sea was frozen and could be walked on ("the sea is solid, I can't swim in it").
      **Answered by Kyle (2026-12-23, on a card): (b), only in the far north, by the shore.**
      Kyle added (2026-12-23): the open sea must never freeze right over, and where sea ice forms it uses salt water's real freezing point (about -1.9 degrees), slowly just below it and faster the colder it gets (`Snow`'s `sea_ice`, `data/climate.json` winter `sea_freeze_c`).
      Kyle again (2026-12-23): "only a chance for parts to freeze in the winter": built as winter only, and only patches of the far north's shore strip.
      Built: open sea everywhere but within 40 m of the shore from 15 degrees north (`Sea.open_at_dist`; `data/climate.json` winter `sea_ice_lat_deg`, `sea_ice_shore_m`); no ice holds or is drawn on open sea.

2456. **How are tides built, and when?** Kyle answered question 2505 (2026-12-23): tides in the simple form, the sea one surface that rises and falls on the game clock, tied to the moon's cycle (`SkyLight.moon_phase` already runs one cycle a month).
      The sea's water is blocks filled to one level by the generator, and wading, swimming, wetness, drinking, fishing and the mesher all read those blocks, so a moving level is not only a look.
      Options: (a) **a stage of its own after the first sea merges: the level worked out from the clock and the moon (the same for every player), the generator's sea filled to low tide, and the band between low and high tide drawn and counted as water by the systems that read water** (recommended: the coast is laid out so the level can move, and the first sea is not held up); (b) in the first pull request; (c) look only (wet sand and a foam line), which is option (b) of question 2505.
      How far the tide rises (a block, or half a block at neap tides) is part of this.
      Kyle (2026-12-23): "let's go with tides, Block said we can go with tides", so tides are the next stage of the sea.
      **How far, answered by Kyle (2026-12-23, on a card): about 1 m between low and high water at full and new moon, about half that at half moon, twice a day.** First draft built: `Sea.tide_m` (`docs/design/sea.md`).
      **Changed by Kyle (2026-12-26, on a card and in words: "lets make the tide move 2 blocks now"): 2 m at full and new moon, 1 m at half moon.**
2457. **What else should follow the tide?** The first draft moves the sea's drawn surface and what swimming, wading, wetness and breath read; the water's blocks stay at high water.
      So at low water you can still fill a pot or set a fish trap on the bared sand, and items there float.
      Options: (a) **filling, drinking, traps and floating items follow the tide next, shellfish beds on the bared flats with the shore biomes** (recommended); (b) leave it as it is; (c) move the water's blocks themselves with the tide (much heavier: every coastal chunk is rebuilt several times a day).
      **Answered by Block (2026-12-23, on a card): (a), filling, drinking, traps and floating items follow the tide next, with shellfish beds on the bared flats when the shore biomes come.**
      Kyle added (2026-12-23, after trying it): sea animals must not stay on the bared flats, and seaweed left by the tide lies down.
      Built on the sea life branch (pull request 547): animals and seaweed, and aiming, so filling and drinking, follow the tide; no water is drawn on the dry flats.
      First draft on main (pull request 1065): sea fish traps, gorge lines and nets stop catching when the ebb leaves them dry and show as stranded in their target hint, and authority-side filling and drinking refuse tide-bared sea cells; beach shellfish (pull request 682), stone tidal weirs (pull request 937) and floating items bobbing on waves (pull request 1000) are already on main.
2458. **How should mountains meet the sea?** Block's mountains (questions 3220 to 3224) say the sea stays as it is, and as merged the sea is laid over them: a range beside a sea comes down to the shore over the coast's 160 m, which can be steep.
  Options: keep that (sea cliffs where a range meets the water); or keep the mountains back from the shore the way they keep back from a river (`Mountains.gap`), so every coast stays gentle (suggested if steep coasts look wrong in play).
  **Answered by Block (2026-12-23, on a card): keep it as merged, with sea cliffs where a range meets the water.**
2459. **How murky should the sea be?** Kyle (2026-12-24): "the ocean is way too clean looking and easy to see through"; shown before and after pictures, he answered "I like this darkness".
  First draft on main (pull request 683): grey-green shallows, the bed gone within a few metres, dark over deep water; lakes and rivers keep their look.
  **The darkness is decided by Kyle (2026-12-24).**
  Still open: whether the colour should lean greener or browner near river mouths and after storms, and whether lakes and ponds get murk of their own (they are Block's look; not touched here).
  Kyle (2026-12-24, on a card): the sea's surface always keeps moving, a gentle swell even in calm weather; built in the same pull request (`sea_calm`).
