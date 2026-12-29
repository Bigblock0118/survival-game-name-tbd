# The ocean and coasts: rivers that lead to the sea (asked for by Kyle, 2026-12-23)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Kyle asked (2026-12-23): "can we work on a big project to make the lakes lead to the ocean", then "rivers lead to the ocean I mean".
Stage 1 and the tides are first drafts on main (pull request 519); the questions in `docs/questions/q2450-ocean-and-coasts.md` are answered.
Agent: Claude Code, branch `claude/project-thread-ntstqf`.

## Where the game stands (main, 2026-12-23)

- There was no ocean, sea or coast in the generator, the data or the plan before this work.
- Past the first 1024 m the land is drainage basins 2 km across, each with a lake that its rivers and streams run into (`Basins`, `docs/design/world.md`).
- (Until pull request 1083:) a lake spills into a lower side neighbour through an outflow river, and each chain of lakes ends in a closed lake at level 16 (`Basins.SINK_LEVEL`); about a third of lakes are closed (decided by Block, question 640).
- The start basin's lake neither spills nor receives (decided by Block, question 642).
- The map opens about 8 km on every side of the start and then stops (`WorldGenerator.SPAN_REGIONS`); pull request 910 takes that to about 65 km, 65,536 blocks (Block, 2026-12-26, `docs/roadmap/far-world.md`).

## What Kyle asked for

- **Rivers lead to the ocean (asked for by Kyle, 2026-12-23):** following a river downstream should end at the sea, so the water system joins up.
- **Most lakes drain, a few stay closed (Kyle's view, 2026-12-23: "most drain"):** most chains of lakes run on to the sea, and a few lakes far inland stay closed.
  Block agreed (question 2451, 2026-12-23), replacing his answer to question 640 (keep closed lakes, about a third of them); first draft on main (pull request 1083).
- **Longer rivers and a bigger ocean (asked for by Kyle, 2026-12-28, who passed on that Block agrees), first draft on main (pull request 1083):**
  most rivers lead to the ocean, the first lake's too (question 642); the ocean takes about 35% of the map (question 2453); rivers are long and like real ones, small in the hills, joining, bending in the lowlands and widening to the sea.
  "The rivers that lead to the sea should always flow towards where it's connected to the ocean": the current runs downstream everywhere, lakes included.
- **River mouths (picked by Kyle, 2026-12-28), first draft on main (pull request 1083):** wide, muddy deltas with reeds, birds and lots of fish (`docs/design/deltas.md`).
- **Nothing on land stands in the sea (Kyle's report, 2026-12-28), fixed in pull request 1083:** a hot spring stood on a stone pillar in the sea; springs, ponds and river sources keep to the land.

- **Where the sea lies (decided by Kyle, 2026-12-23, question 2450):** seas and bays placed by the seed, so each world has its own coastline.
- **The sea's first stage (decided by Kyle, 2026-12-23, question 2452):** a coast with beaches, river mouths that widen into the sea, and salt water that can't be drunk and boils down to salt.
  Sea fish, tides and boats come as later stages.

- **Sea ice (decided by Kyle, 2026-12-23, question 2455):** the sea stays open in the cold, and freezes only in the far north, by the shore.
  Where it freezes it does so at salt water's freezing point, slowly just under it and faster the colder it gets (asked for by Kyle, 2026-12-23).
- **Deeps (asked for by Kyle, 2026-12-23):** the sea is deeper in some spots, up to 12 m (the most the world's floor allows with the sea at level 14).
- **Bigger waves in storms in the deep sea (asked for by Kyle, 2026-12-23):** "can we add bigger waves in storms in the deep seas".
  Boats come later and must be able to use them (Kyle, 2026-12-23: "keep in mind we have to add boats later"), so the waves are something game code can read at any spot, not only a look.
- **Tides (decided by Kyle, 2026-12-23, question 2505):** the sea is one surface that rises and falls on the game clock, tied to the moon's cycle as in real life.
  Range (decided by Kyle, 2026-12-26: "lets make the tide move 2 blocks now", in place of his 1 m of 2026-12-23; after seeing it on his PC: "2 block tide is great"): about 2 m at full and new moon, 1 m at half moon, twice a day, first draft on main (pull request 875); Block agreed to tides as passed on by Kyle. First draft on main (pull request 519): the surface drawn and what swimming, wading and breath read follow the tide; the rest still reads the sea at high water (question 2457).
  Kyle (2026-12-23, after trying it): sea animals must not stay on the bared flats, and seaweed the tide leaves lies down, like real life (Kyle then asked that it droop rather than tip over, and said of the droop "looks way better"); first draft on main (pull request 547), with aiming following the tide and no water drawn on the dry flats (`docs/design/sea-life.md`, "At low water").
  Kyle (2026-12-25): the sea must "rise and lower slowly instead of snapping to the next tide"; first draft on main (pull request 875), and Kyle saw it on his graphics card (2026-12-26: "i like how the tide flows to the next step now"): after a time skip the surface moves to its new height over up to about 40 seconds (`Sea.eased`, `docs/design/sea.md`).
  Block's recommendation there was no tides and he had not answered; how and when it is built is open question 2456.

## Stages

1. **A sea and a coast, river mouths and salt water: first draft on main (pull request 519).**
   Sea basins placed by the seed, the land coming down to a beach, lakes beside the sea spilling into it, rivers widening into it, sea water too salty to drink and boiling down to salt.
   How it works is in `docs/design/sea.md`; what was built and measured is in `docs/report/2026-12-23-the-sea.md`.
   Its numbers are drafts: how common and how near is kept until a playtest (Block, question 2453, 2026-12-23), and sea water stays weaker brine (Block, question 2454, 2026-12-23).
2. **More lakes drain (decided by Block and Kyle, question 2451; not built yet).** The drainage potential falls toward the coast, so most chains end in the sea.
3. **Tides (Kyle, question 2505; question 2456).**
4. **Sea life (asked for by Kyle, 2026-12-23): first draft on main (pull request 547), built on stage 1.**
   Kyle asked for sea fish, crabs and lobsters, edible seaweed, plants that aren't food, and fish that school swimming in schools, and chose the recommended list ("all recommended"): cod, herring in schools, flounder, shore crabs, edible crab and lobster, dulse, sea lettuce and kelp, with eelgrass and bladderwrack as the plants that aren't food.
   How it works is in `docs/design/sea-life.md`; open questions 3040 to 3043 in `docs/questions/q3040-sea-life.md` (how common, a creel of its own, mackerel, seals and shellfish beds left to Block's shore biomes).
   Kyle looked at the first pictures (2026-12-23): "sea life looks good", asked for more work on the crabs and for growth stages on the sea plants ("we should add dif stages to the sea plant life"); both built, and Kyle OK'd them ("that is way better for the crabs").
   Kyle tried it in the game on his graphics card (2026-12-23) and the low-tide fixes followed; next: questions 3040 to 3043.
   Starfish, cockles, razor clams and shells on the beach (asked for by Kyle, 2026-12-24: "we need to add star fish ad clams", "also shells around maybe one can be made into a knife for carving"): Kyle chose starfish, cockles and razor clams on a card, and that a razor shell is a small carving knife; first draft on main (pull request 682); Kyle tried it in the game ("looks good", 2026-12-24).
   This adds cockles to every coast now, where Block's shore biomes plan (`docs/roadmap/biomes.md`) put them in the salt marsh; oysters, limpets, sea mussels and seals still wait for those biomes (questions 3043 and 4110).
   Kyle (2026-12-24): "the plants should stay at the top of the water not past it": seaweed stands no higher than the water at any tide, the rest lying along the surface; first draft on main (pull request 665); Kyle saw it on his graphics card ("looks good", 2026-12-24).
   Fish habits (asked for by Kyle, 2026-12-24: "move the cod deeper", "check the rest of the sea fish", "the fish is swimming where there is barely any water", "we should have all the fish behave like their real life counterparts"): each fish keeps its own depth with the tide, bed and height in the water, adult cod in deep water; first draft on main (pull request 687); Kyle tried it in the game ("looks good", 2026-12-24); open questions 3850 to 3853.
   Sea biomes (asked for by Kyle, 2026-12-24: "can we add dif sea biomes lie kelp forests in deep water"; kelp forests, seagrass meadows and mussel beds first, chosen for Kyle from his ask for several): rocky reefs of bare rock on the sea bed with kelp forests on them, seagrass meadows on sheltered sand, sea mussel beds on the low-water rocks; with more shellfish to eat in clusters (asked for by Kyle, 2026-12-24: "lets add more shell fish you can eat", "clams", "clusters"; he OK'd the pictures, "build it"): oyster clusters, periwinkles, whelks, queen scallops and soft-shell clams; first draft on main (pull request 772), waiting on Kyle's look in the game; open questions 93711 to 93716.
   Shellfish farming (asked for by Kyle, 2026-12-24: "maybe add the ability to farm some type of shellfish like muscle farms"; mussel poles and oyster beds, question 93716): first draft on main (pull request 787); next: Kyle tries it in a new world.
   Squid, octopus and the eels' run (part 4 of Kyle's sea animals, asked for by Kyle, 2026-12-24: "Squid and octopus: in deeper rocky water, with ink and meat", "Eels: move between the rivers and the sea, and are a classic food for trapping"): the veined squid and curled octopus, ink clouds and squid ink paint, the eels' autumn run on dark nights; first draft on main (pull request 809); next: Kyle looks at the pictures and tries it in the game.
   How it works is in `docs/design/squid-octopus-eels.md`; open questions 5120 to 5125 in `docs/questions/q5120-squid-octopus-eels.md`.
   Shellfish farming (asked for by Kyle, 2026-12-24: "maybe add the ability to farm some type of shellfish like muscle farms"): not built, its own pull request after the sea biomes; question 93716.
   Sea food that poisons you (part 5 of Kyle's sea animals, asked for by Kyle, 2026-12-24: "can we add stuff you can eat in the ocean that is poison"): shellfish from a coast in a bloom, poisoned through cooking, and acid weed on the reefs; built on the sea biomes above; first draft on main (pull request 813); next: Kyle looks at the picture and tries it in the game.
   How it works is in `docs/design/sea-poisons.md`; open questions 5130 to 5134 in `docs/questions/q5130-sea-poisons.md`; seal liver waits for the seals (pull request 797).
   Fish frames and the beach seine (Kyle's picks 6 and 7 of the ocean list, 2026-12-24: "fish drying racks and smoking to keep a big catch through winter", "beach seine nets: two players drag a net through the shallows together"): first draft on main (pull request 791).
   Kyle chose the recommended plan (2026-12-24): a pole frame for many fish that smokes by a fire, stockfish dried in cold dry wind just above freezing that keeps for months, fish split with a blade to dry faster, and a seine of twine, floats and sinkers that two players haul ashore by its ends (one alone stakes an end), its catch by the water swept and the local stock, snagging and wearing on rock.
   Kyle also chose (2026-12-24, "All four ideas", then "Build it" on the pictures): raw fish keep their species and show it on the frame, fish vary in size and angle, three frame sizes (one, two and three bars for 20, 40 and 60 fish), and small fish hang in strings of four.
   How it works is in `docs/design/fish-frames-and-seines.md`; open questions 93701 to 93706 in `docs/questions/q93700-fish-frames-seines.md`.
   Next: CI, and Kyle's look in the game on his graphics card.
5. **Waves on the deep sea (asked for by Kyle, 2026-12-23): first draft on main (pull request 643).**
   Much bigger in bad weather (asked for by Kyle, 2026-12-26: "bigger waves and swells in the deep sea with bad weather"): crests up to 3 m in a gale and about 2 m in a thunderstorm, twice as long from crest to crest; first draft on main (pull request 875).
   Low swell in calm weather growing into a storm sea with the wind, only over deep water; swimmers ride it.
   Made so boats can ride it later: game code can ask the water's height at any spot (`SeaWaves.height`).
   Dugout canoes rise, fall and lean with the waves (asked for by Kyle, 2026-12-23: "make them rise with the waves"), and a big wave from the side throws the paddler out (decided by Kyle, 2026-12-23: "if the waves are too big and they are sideways to them they can flip off the canoe"); on the same branch.
   Rough seas carry swimmers downwind and cost them more energy (3801, first draft on main, pull request 966).
   See [swimming in rough seas](../questions/q96600-rough-swimming.md) for the playtest values.
   Floating items ride the waves without moving their pickup points (3804, Block, first draft on main (pull request 1000, carrying 969)).
   Open: bigger boats in a storm (3802).
   Block kept, on cards, 2026-12-24: the sea lies flat along the beach and on fresh water (3803), the waves follow the last 3 game hours of wind (3805) and the canoe tips as built (3806).
6. **Islands (asked for by Kyle, 2026-12-23: "add islands", "i want there to be a reason the use boats later on"): first draft on main (pull request 627).**
   Most sea basins hold islands out in the open sea, each a level beach with a low top climbing behind it; how it works is in `docs/design/sea.md`.
   A mix of larger and smaller islands (decided by Block, 2026-12-24, question 3511: "we need more larger and smaller islands"): a large island about 300 to 400 m across in about half the sea basins, more medium ones and small ones 60 to 100 m across, about three a basin; first draft on main (pull request 732), the largest stays about 400 m across until a playtest (decided by Block, 2026-12-24, question 4210).
   The beach lies level like the mainland's (decided by Kyle, 2026-12-23, after zigzag bands of shadow on a sloping island beach at low sun: half-block steps each throwing one).
   Next: Kyle's look at a picture and in the game, then Block's review.
   What makes islands worth a boat (decided by Kyle, 2026-12-23, question 3510): both seabird colonies (nesting seabirds with eggs, feathers and down in spring, only on islands), built first, and untouched game and old sites (full game stocks, a likelier old camp or work site).
   The seabirds are the common eider, the herring gull and the puffin (decided by Kyle, 2026-12-23, on a card): first draft on main (pull request 638); Block chose their own calls (3514) and the butchery as drafted (3515), on cards, 2026-12-24.
   Untouched game and old sites: first draft on the same branch: more game on islands, deer and boar only on the larger islands (decided by Kyle, 2026-12-23: "lets keep it for larger islands"), and an old camp on most bigger islands.
   Some islands are to be close enough to wade to at low tide (3512, not built), and island plants stay as the mainland's until the shore biomes (3513; both Block, on cards, 2026-12-24); the size mix is questions 4210 and 4211 (`docs/questions/q3510-islands.md`).
   Shoals (asked for by Kyle, 2026-12-23: "shoals on the beach that have smaller islands that would be a cool base spot", "shoals beaches as well"): first draft on the same branch, a wade-deep sandbank from the mainland's beach out to one to three small sandy islets; how common they are stays as drafted until a playtest (Block, on a card, 2026-12-24, question 3517).
7. **Sea terrain (asked for by Kyle, 2026-12-23: "can we add diff sea terrain like the shoals").**
   Skerries and sea stacks first (Kyle chose them on a card): first draft on main (pull request 659), bare rock islets in clusters on a reef a metre under the sea, a hazard for boats later, and tall rock pillars close to the shore; Block kept their counts and the local rock (3810, 3812, on cards, 2026-12-24).
   Seabird nests on the islands, skerries and stacks (the art of pull request 679, Kyle, 2026-12-24): eggs only in the nesting season, empty nests the rest of the year (question 3813, decided on the recommendation; may change after a playtest).
   Planned, not built (Kyle: "keep the rest for plans"): rock shelves with tide pools left at low tide, holding crabs, shellfish and seaweed; sea cliffs with caves at their foot and flint in the face; salt marsh and mudflats where rivers meet the sea.
   The last two overlap the shore biomes in `docs/roadmap/biomes.md` (Block's list); build them with that plan.
8. **Later:** boats (islands are their first reason), the shore biomes of `docs/roadmap/biomes.md`.
7. **Sea animals (asked for by Kyle, 2026-12-24), in five pull requests; built on stage 4.**
   Kyle picked all eight from a list: seals, otters, porpoises and dolphins, whales (washing up too), basking sharks, jellyfish, squid and octopus, eels between rivers and the sea; then sea animals that can hurt you and sea food that can poison you.
   Building to four defaults put to Kyle (2026-12-24) until he says otherwise, open as questions 4705 to 4708: the Eurasian otter on the coast, not the sea otter of the North Pacific; whales never hunted from the shore, only found washed up; orcas never attack swimmers but can tip a canoe; a lion's mane sting hurts but doesn't kill.
   Whales wash up most often after a storm (asked for by Kyle, 2026-12-24, through the harpoons thread).
   1. Out at sea: harbour porpoises and white-beaked dolphins that rise to breathe, the basking shark in summer, whales seen far out and washed up dead on beaches, blubber and shark liver: first draft on main (pull request 776); next: Kyle looks at the pictures and tries it on his graphics card.
   2. Seals (grey and harbour) hauled out on rocks and beaches, the walrus in the far north, the Eurasian otter: not started.
   3. Animals that hurt you (jellyfish, weever, stingray, conger eel, orca): not started.
   4. Squid, octopus and the eels' runs between the rivers and the sea: not started.
   5. Sea food that poisons you (shellfish in a bloom, seal liver, raw shark meat, acid weed): not started.
   How it works is in `docs/design/sea-animals.md`; open questions 4700 to 4709 in `docs/questions/q4700-sea-animals.md`.
   2. Seals (grey and harbour) hauled out on rocks and beaches, the walrus in the far north, the Eurasian otter: first draft on main (pull request 797), built on pull request 776 for its blubber, with seal liver that poisons (part 5); next: Kyle looks at the pictures and tries it on his graphics card.
      They haul out on the coast and hump into the sea when someone comes near, swim out and come back later; grey seal bulls bite in the autumn pupping season and walrus defend their beach all year; seal skin, walrus hide and tusks and otter pelt go through the hide work like the other pelts.
      Kyle asked for seals now (2026-12-24), so question 3043's seals are on every coast rather than waiting for Block's shore biomes; when the rocky shore biome comes, seals can be drawn to it.
   How it works is in `docs/design/sea-animals.md`; open questions 4700 to 4709 in `docs/questions/q4700-sea-animals.md` and 93731 to 93736 in `docs/questions/q93730-seals.md`.
   3. Animals that hurt you (jellyfish, weever, stingray, conger eel, orca): first draft on main (pull request 807), built on pull request 776 for the orca's surfacing; next: Kyle looks at the pictures and tries it on his graphics card.
      Jellyfish made hard to see from above and kept under the falling tide (asked for by Kyle, 2026-12-28): first draft on main (pull request 1137, carrying Kyle's pull request 1109).
      How it works is in `docs/design/sea-dangers.md`; open questions 5110 to 5114 in `docs/questions/q5110-sea-dangers.md`.
7. **Cold water shock (asked for by Kyle, 2026-12-24): first draft on main (pull request 784).**
   The sea's and fresh water's temperature follows the season and latitude, cold shock cuts your breath in the first moments, a long cold swim numbs your arms so you can't climb a bank, and wet clothes keep a little warmth but drag.
   Built to the recommended answers of questions 93721 to 93724 (`docs/questions/q93720-cold-water.md`), open until Kyle answers; how it works is in `docs/design/cold-water.md`.
8. **Storm surges (asked for by Kyle, 2026-12-24): first draft on main (pull request 790).**
9. **Later:** boats (islands are their first reason), the shore biomes of `docs/roadmap/biomes.md`.
   Onshore gales raise the sea over high tide, real water comes up over low shores and drains after, fires under it go out and loose things wash off, and a warning comes an hour ahead.
   Built to the recommended answers of questions 4810 to 4812 (`docs/questions/q4810-storm-surges.md`), open until Kyle answers; how it works is in `docs/design/storm-surge.md`.
7. **More sea biomes: fishing banks, boulder reefs and lagoons (asked for by Kyle, 2026-12-28).**
   Kyle said the sea "feels empty" and picked three from the coordinator's list: "Fishing banks: shallow spots far out with huge fish shoals, diving seabirds, porpoises and seals", "Boulder reefs: big rocks covered in anemones, sponges and sea fans, with lobsters and conger eels", "Lagoons: calm warm water behind a pebble bar, with young fish and swans".
   First draft on main (pull request 1045), new worlds only: the three places, what lives and grows on them, the birds and the shoal at a bank, F6 buttons to jump to each and a field guide page (`docs/design/sea-places.md`).
   This answers question 93711 for now (Kyle chose these three as the next biomes) and puts sea fans and sponges on boulder reefs near the shore; the bare reefs past 24 m (question 93715) stay as they are.
   Crab numbers are left to Kyle's thread on sea fish, crabs and seaweed.
   Open questions 108311 to 108314 in `docs/questions/q108310-sea-places.md`.
   Next: Kyle looks at all three on his graphics card, then the save version bump and the full test run before it is marked ready.
7. **Later:** bigger boats (islands are their first reason), the shore biomes of `docs/roadmap/biomes.md`.
8. **Coast survival (asked for by Kyle, 2026-12-24).**
   Kyle picked eight coast features from the coordinator's list: salt making from sea water, driftwood and flotsam after storms, shell tools and beads, sea caves and tide pools, tides that cut you off, sea fog, fishing from canoes, and bird cliffs with eggs; he left out shell middens.
   He answered "all recommended" to questions 4950 to 4957 (`docs/questions/q4950-coast-survival.md`), which says how each works.
   Already there before it: sea water boiling to salt (main), seabird nests and eggs on islands and stacks (pull request 659), shoals bared at a low spring tide (pull request 627), shell tools (pull request 682).
   Built in four pull requests, each from main unless it says otherwise:
   - **Beachcombing and salt:** first draft on main (pull request 781): what a gale throws up along the tide line (`Flotsam`, `docs/design/beachcombing.md`), shell fishhooks and shell beads, and the salt pan (`SaltPans`, `docs/design/salt.md`); open questions 4958 (wearing beads) and 4959 (the numbers).
   - **Sea fog and the tide cutting you off** (questions 4953, 4954): first draft on main (pull request 789); Kyle hasn't looked at it on his graphics card yet.
   - **Fishing from the canoe** (question 4955): first draft on main (pull request 793), a hand line let down from the canoe (`HandLines`), the shell hook line too; the strike and fight come with [fishing with a line](../design/line-fishing.md) (pull request FPRNUM).
   - **Rocky shores: tide pools, low sea cliffs and sea caves** (question 4957): first draft on main (pull request 810).
   - **Bird cliffs** (question 4956): first draft on main (pull request 1135): nest ledges with gull nests part way down some high sea cliffs, reached by a rope ladder.
7. **Bigger boats and finding the way at sea (asked for by Kyle, 2026-12-24): first draft on main (pull request 786, built on pull request 643).**
   Kyle picked "a log raft first, then a hide-covered boat that carries more and handles rougher water" and "finding your way at sea by landmarks and stars, with islands marked on maps" from the ocean list.
   The six first-draft choices are Claude's recommended picks, taken for Kyle by the project's coordinator, to be changed after a playtest if he wants (question 4900); Kyle approved the pictures of both boats ("Looks good", 2026-12-24).
   Built: the log raft (four to six logs lashed with rope, two aboard, never rolls, washed over in a storm), the hide boat (rawhide over bent rods, three aboard, rides storm waves better, greased again with fat), seats for a crew who paddle with the steerer, the still star and the Plough and W turning round it read with I, and coasts and islands seen from a boat drawn on the live map.
   How it works is in `docs/design/rafts-and-hide-boats.md` and `docs/design/finding-the-way.md`; open questions 4900 to 4908 in `docs/questions/q4900-boats-and-navigation.md`.
   **River travel (asked for by Kyle, 2026-12-28, picking "River travel: the current carries your raft or canoe downstream, all the way to the sea"):** first draft on main (pull request 1086).
   A drifting boat swings bow first, glides over small still pools, rides down rapids, and is rolled by them when it lies across the current; a waterfall is heard first and throws you and your load out (`RiverRuns`, `docs/design/canoes.md`).
   Next: Kyle tries a long trip once the longer rivers that reach the sea (pull request 1083) are on main; open questions 108601 to 108603 (`docs/questions/q108600-river-travel.md`).
   Kyle's first try in the game (2026-12-26): dragging a boat goes on Shift+E with no panel open, since the panel kept him from walking ("should be hold shift and e to drag it"; decided by Kyle); the hide boat was "very slow" and its turns "very snapy", so it paddles faster and swings into turns, and the boat you steer is drawn at your own heading each frame (built).
   Next: Kyle tries those fixes, then islands on old bark maps once pull request 627 is on main.
7. **A deep open sea (asked for by Kyle, 2026-12-23: "make the open sea way deeper"): first draft on main (pull request 952, carrying Kyle's pull request 663; merged on Block's word, 2026-12-27).**
   The sea was 14 blocks over the world's floor, so it could be 12 m deep at most.
   Kyle chose "about 75 m deep (lift the world 64)" on a card: every height the world is made at stands 64 blocks higher (`Basins.LIFT`), the open sea falls to about 50 m past the shelf and its deeps reach 74 m.
   Block raised the ceiling to 384 for it (question 3830, 2026-12-26), so the peaks keep about 100 m of headroom.
   New worlds only (the save version changes).
   Open questions 3831 to 3833 in `docs/questions/q3830-deep-sea.md`.
   Block looked at graphics card pictures before it merged; how deep water looks from above and under it is question 3832, open for Kyle.
8. **Small life of the beaches and tide pools (asked for by Kyle, 2026-12-28: "can we add small fish to the beaches minnows and stuff like that", "also hemit crabs in the tide pools"): first draft on main (pull request 1103).**
   Shoals of sand eels and sticklebacks and single sand gobies in the shallows off the beaches, and hermit crabs in the tide pools.
   Minnows themselves are fresh-water fish and already live in the streams, so these are the shore fish that fill their place.
   How it works is in `docs/design/shore-life.md`.

## What it costs

- Generation changes, so `SaveSystem.VERSION` goes up and worlds made before it are refused; `tests/golden/generation.txt` is written again.
- Maps, the water shader, swimming, currents, ambience and the field guide each need a look for the sea.
- The sea is a large flat area of water: its meshing and the walk test on Low need measuring before it merges.

## Status

- Stage 1 and the tides are first drafts on main (pull request 519): the smoke test passes, and Kyle saw the sea and the tide on his graphics card (2026-12-23: the sea is water, "the tide looked good").
  Next step: a look at the coast in the game on Kyle's PC, then Block's review.
- Rivers into the sea come down to its level before the shore, and the tide runs up that last reach, so river and sea meet level at any tide (asked for by Kyle, 2026-12-23, who found rivers standing two and three blocks above the sea behind walls, and a wall at the shore line at low tide): first draft on main (pull request 626), save version 76; Kyle saw it on his graphics card ("they looked better").
- Murky sea water (asked for by Kyle, 2026-12-24: "the ocean is way too clean looking and easy to see through"; he chose the darkness shown in before and after pictures): grey-green shallows, the bed gone within a few metres, dark over deep water, lakes and rivers unchanged; first draft on main (pull request 683), with a gentle swell on a calm sea (decided by Kyle); Kyle saw it on his graphics card ("looks good", "trees look better and so does water").
- Where a mountain range meets the sea it comes down to the shore as sea cliffs, as merged (decided by Block, question 2458, 2026-12-23).
- Rock shelves with tide pools (asked for by Kyle, 2026-12-24, question 4957): about 30% of the low coast is bare rock with pools of sea water that keep their water at low tide, holding weed and shore crabs; first draft on main (pull request 810) (`TidePools`, `docs/design/sea.md`).
  They stay full at every low tide, also after a fast trip or beside a cliff, where they were drawn empty (asked for by Kyle, 2026-12-28): first draft on main (pull request 1046), seen on Kyle's graphics card and passed (2026-12-28).
  Low sea cliffs on part of the rocky shore, with sea caves at high-water level that the tide floods (question 4957; the low cliffs were the coordinator's pick for Kyle while he slept, 2026-12-24, not yet seen by Kyle): first draft in the same pull request.
  Nest ledges for bird cliffs (question 4956): first draft on main (pull request 1135).
- Next for the tides (decided by Block, question 2457, 2026-12-23; not built): filling, drinking, traps and floating items follow the tide, with shellfish beds on the bared flats when the shore biomes come.
- Most lakes drain to the sea and a few inland lakes stay closed (Kyle's view, agreed by Block, question 2451, 2026-12-23); not built yet.
- Waves on the deep sea (Kyle, 2026-12-23): first draft on main (pull request 643); its new smoke checks pass; not yet seen on a graphics card.
  Next step: Kyle looks at the bigger storm sea (2026-12-26) on his PC, then checks questions 3802 to 3805 (`docs/questions/q3800-sea-waves.md`).

## Under water (asked for by Kyle, 2026-12-28)

- **Under water has to look like you are under water (asked for by Kyle, 2026-12-28: "under water needs to look like you are under water").**
  Before, the view with your head under was the same clear air as above, with a dark lid for the surface.
  First draft on main (pull request 1049): murky water by kind and depth, the surface seen from below, light rippling over the bed, shafts of sun, drifting specks and bubbles, in rivers, ponds and the sea alike (`docs/design/underwater-view.md`).
  After the first pictures Kyle asked for murky water in lakes and ponds, blue water in the ocean, and a look of their own for rivers "with flowing water"; built that way.
  Tried on his graphics card and approved (Kyle, 2026-12-28: "under water looks good").
  In a river the lines in the water lie along the flow and stay put in the world when you turn your head (asked for by Kyle, 2026-12-28: "when i spin the lines in teh water spin as well they should follow the flow of the water").
  How far you see and how fast it darkens are tuning numbers, question 104901.

## Better sea life models (asked for by Kyle, 2026-12-28)

- **Better models for the sea's animals (asked for by Kyle, 2026-12-28: "we need better models for a lot of the sea life").**
  Eighteen animals are now small-voxel models in the real animal's shape and markings (`docs/design/textures-and-models.md`), first draft on main (pull request 1108).
  Kyle saw before and after pictures ("way better" on the squid, "better" on the whales, seals and otter) and asked for more work on the white-beaked dolphin, the basking shark ("work on this a lot"), both seals and the walrus, which were worked over again (Kyle on the grey seal: "10/10").
  The whales surfacing offshore, a plain grey cone before (Kyle: "the model is horrible"), are the new minke whale and a new fin whale.
- **All shellfish and shells bigger (asked for by Kyle, 2026-12-28: "make all the shellfish and shells bigger").**
  About twice the size, with fewer to a bed; the food they give is unchanged (`docs/design/sea-life.md`; Kyle on the pictures: "both are nice"), first draft on main (pull request 1108).
- Next step: Kyle looks at both in the game on his PC.
