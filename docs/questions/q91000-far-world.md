# Questions 91000 to 91099

Raised by the far world work (asked for by Block, 2026-12-26: "8km is way to small i thought we set biom changes, southern, northern etc to start at 10k? it should take hours to run and feel infinite"; pull request 910, `docs/roadmap/far-world.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

91000. **How far the climate stays as at the start, and whether the map has an edge** (changes Block's own answers to questions 160 and 164).
     Options: (a) no edge; the start stays temperate for 10 km each way (about 25 minutes' sprint), then grows colder to the north and warmer to the south over the next 10 km, and holds after that; (b) no edge; the climate changes slowly from the start and reaches its far ends at 10 km, today's 5 km stretched out; (c) an edge 50 km out each way (about two hours' sprint), the climate as in (a).
     Both (a) and (b) need the floating origin, and so does (c), so an edge saves little work.
     "No edge" in practice means one so far out nobody reaches it: positions lose a millimetre more of precision every time the distance doubles, so somewhere past a hundred kilometres the cap is set where walking still feels smooth.
     The southern wildwood and Kyle's taiga are placed by latitude, so they move out with the climate.
     Recommended: (a), which reads "start at 10k" as where the changes begin.
     **Answered by Block (2026-12-26, on a card): (a), no edge; the climate stays as at the start for 10 km each way, then changes over the next 10 km and holds.**
     First draft on main (pull request 910). Block asked for a plan before any change (2026-12-26), then agreed it and pull request 910 merged.
     The border itself is question 91001.
     **Changed by Block later the same day (2026-12-26): three bands north and south instead of one start band and one stretch of change.**
     His words: "the climate should be 3 bands of shift north and south temerate being the largest then the midlle clime north or south being a bit smaller and the extreme climates being the shortest bands".
     How deep each band is, and how one joins the next, is question 91005.
91001. **How the world reaches a border of 500 km or more** (Block, 2026-12-26: "500km seems like a better minimum world border ideally larger"; and of the floating origin first planned, "moving origin is bad for co-op and would make servers pointless").
     Godot's official builds keep positions in single precision, whose smallest step is 8 mm at 65 km, 31 mm from 262 km and 62 mm past 524 km (Godot's documentation, "Large world coordinates"), so 500 km out walking would snap whatever is done on screen.
     Options: (a) a double-precision build of the same Godot 4.8 stable source (`precision=double`), compiled by us for both developers' PCs, CI and the exports: nothing shifts, co-op keeps one set of coordinates, and the border is only a number; it changes the "Godot 4.8 stable only" rule under "Leave alone", host and players must run the same build, and its speed and memory cost is not yet measured; (b) the official build with a floating origin, a border of about 65 km; (c) the official build with every position stored as a region and an offset, a rewrite of every system that holds a position, every co-op message and the save; (d) talk it through with Kyle first.
     Recommended: (a), the only one that reaches 500 km without rewriting how every position is stored.
     **Answered by Block (2026-12-26): (b), the official build, with the border at its limit of about 65 km.**
     His words: "the update seems excessive for the minor issue i was seeing, after thinking about it the max limit of the current engine fits my climate zone distance withou extreme wasted space that the sixe i was thinking would", and "partially confusing 1k blocks with 1k km".
     So the 500 km border is dropped, the engine rule is unchanged and no double-precision build is planned.
91002. **How far out the border is,** given at least 500 km (Block).
     With a double-precision build the limit would no longer be precision: 500 km is about 20 hours of sprinting one way, 1,000 km about 43; on the official build 65 km is about 2 hours 40 minutes.
     Options: (a) about 1,000 km each way (2,048 regions); (b) about 500 km each way (1,024 regions); (c) another distance.
     Recommended: (a), since Block asked for larger where possible and it costs nothing until someone walks there.
     **Answered by Block (2026-12-26), with question 91001: the limit of the official build, 128 regions, 65,536 blocks, about 65 km each way.**
91003. **Whether the climate bands stretch with a world this size.**
     Block's question 91000 answer puts all the change between 10 and 20 km north and south of the start, which in a 500 km world leaves everything beyond as the far north or the far south, and no change at all going east or west.
     Options: (a) as answered, the change between 10 and 20 km; (b) the same 10 km of start climate, then a much longer run of change; (c) climate that also varies in large patches east and west.
     No recommendation yet: it is Block's and Kyle's to shape, and it touches Kyle's taiga draft (pull request 743).
     **Withdrawn (2026-12-26): it was asked only for a 500 km world.**
     Block dropped that size and said the engine's limit "fits my climate zone distance"; he then gave the three bands recorded under question 91000.
91004. **Whether tin moors repeat far from the start** (changes Block's question 2506 answer, made for an 8 km map: one or two in the whole world, 2 to 7 km from the start).
     In a world 65 km each way that leaves tin only near the start.
     Options: (a) as now, one or two near the start; (b) more of them, placed rarely across the whole world.
     Recommended: (a) until the far biomes exist.
     **Answered by Block (2026-12-27, on a card): (b), more tin moors, placed rarely across the whole world (changes his question 2506 answer for the larger world).** Implementation: first draft on main (pull request 996).
91005. **How deep each of Block's three climate bands is** (Block, 2026-12-26: temperate the largest, the middle climate a bit smaller, the extreme climates the shortest).
     First proposed, each way from the start with the border about 65,500 blocks out: temperate to 28,000 blocks, the middle band 22,000 deep, the extreme band about 15,500 deep.
     Block answered "smaller initial band", and was then offered a temperate band of 15,000, 20,000 or 10,000 blocks each way, with the other two filling the rest.
     **Answered by Block (2026-12-26, on a card): temperate 10,000 blocks each way, the middle band the next 30,000, the extreme band the last 25,500 or so, to the border.**
     The card said that this makes the first change 25 minutes' sprint from the start, as he first asked, and that the temperate band is then no longer the largest.
     The middle band sits where the wildwood (south) and Kyle's taiga (north, from 13,000 blocks; Block, question 4400) grow, and the sea ice begins with the extreme band; the far south has the hottest climate but no biome of its own yet.
91006. **How one band joins the next, and how many degrees each band is.**
     Built: inside a band the climate holds; the change to the next is spread evenly over the first 3,000 blocks of the band being entered (`WorldGenerator.BAND_BLEND_M`), so the temperate band is the start's climate for its whole 10,000 blocks and there is no hard line.
     The middle band is 10 degrees of latitude (`LAT_MIDDLE_DEG`) and the extreme band 25 (`LAT_FAR_DEG`, the far end the climate already had), so by the climate's own numbers (`data/climate.json`, `c_per_lat_deg`) the year's mean in the middle band is about 6 °C colder to the north or warmer to the south than at the start, and in the extreme band about 15 °C, with the winters harder still to the north.
     With those, the wildwood begins about 11,200 blocks south of the start, and the sea ice (15 degrees north) about 41,000 north.
     Since question 91007's answer the temperate band is not flat: it drifts to 6 degrees at its edges, the change into the middle band runs from 6 to 10 degrees over those 3,000 blocks, and the wildwood's start is 7.6 degrees to stay where it was.
     Kyle's northern forests (pull request 743) were placed from 5 degrees north (mixed forest) and 15 (taiga): 5 degrees is now 8,333 blocks north, inside the temperate band.
     Block decided where they go on the bands (question 4400, on a card, 2026-12-26): the mixed forest a belt from about 10,000 to 13,000 blocks north, the taiga from 13,000 blocks north to the border (`MIXED_FROM_DEG` 6.2, `TAIGA_FROM_DEG` 10).
     **As built until a playtest (Block's rule, 2026-12-24).**
91007. **Whether the temperate band keeps a little north-south change of its own.**
     Before, the first map itself ran from about 2.5 degrees south to 2.5 degrees north, so a walk of a few hundred blocks north of the start found a slightly harder winter: on the test seed a pond at 1.7 degrees north froze hard enough to walk on by day 17 of the first winter.
     With the temperate band flat (question 91000: "as at the start" for its whole 10,000 blocks) every place within 10,000 blocks has the start's winter: snow on 10 to 30 days, and the same pond read at the start's latitude never froze hard enough to walk on in three winters.
     So walkable ice, frozen traps and long snow are first met in the middle band north, about 25 minutes' sprint away.
     Options: (a) as built, a flat temperate band; (b) a slight drift inside it, from 2.5 degrees south at its southern end to 2.5 north at its northern end (1.5 °C either way), so the north of the band has short spells of walkable ice; (c) a colder winter at the start itself, for every band.
     Recommended: (a), which is what the bands were described as; (b) is a small change if winters near the start feel too mild in a playtest.
     **Answered by Block (2026-12-26): "the coldest part of winter should freeze ponds -5c +5-5 north or south befor next zone".**
     Read back to him and confirmed ("thats what i meant"): at the start the coldest part of winter is about -5 °C, so ponds freeze there; across the temperate band that drifts by up to 5 °C, colder to its north edge and warmer to its south edge, before the next band begins; ponds near the south edge may then not freeze.
     Built on pull request 910: the latitude rises evenly from 0 at the start to 6 degrees at the band's edges (`WorldGenerator.LAT_EDGE_DEG`), and the cold half of the year dips 5 °C further at midwinter (`data/climate.json` "temperature" `winter_dip_c`); how those two numbers were chosen is question 91009.
91008. **Whether land far behind every player is let go to keep memory flat on long trips.**
     Measured on pull request 910 (a scripted trip of 8,000 blocks through new land, headless, Medium): about 76 MB more memory for every 1,000 blocks, never given back until the world is loaded again; main does the same today, but with the border at 65,536 blocks a straight run to it would add about 5 GB, more than the Minimum tier's 8 GB machine has to spare.
     Options: (a) build it next, as its own pull request: a region further than a set distance from every player is let go whole, its columns and its list of generated things packed or written beside the save, and taken back when someone returns (step 5 of `docs/roadmap/memory-release.md`, taken further); (b) leave it until a playtest shows a long trip running short of memory; (c) a simpler stop-gap, a note in the game when memory runs high that saving and loading frees it.
     Recommended: (a), since "hours of running" is what the bigger world is for.
     **Answered by Block (2026-12-26, on a card): (a), build it next, as its own pull request in its own thread, after pull request 910.**
     Built as `FarLand`, first draft on main (pull request 930; `docs/roadmap/memory-release.md` step 6, questions 93001 and 93002).
91009. **How the colder winter and the drift across the temperate band are reached (numbers).**
     Block gave the result (question 91007): the coldest part of winter about -5 °C at the start, and 5 °C colder or warmer at the temperate band's edges.
     Built: the day's mean still follows the year's sine (10 °C, plus or minus 10), and the cold half of the year dips up to 5 °C further (`winter_dip_c`, times the square of the sine), so midwinter's mean is -5 °C while spring, summer and early autumn stay as they were: the first day of a new game is 0.5 °C colder, the first day of winter 2.6 °C colder.
     The other ways to reach -5 °C were a colder year (mean 5 °C: every season 5 °C colder, the first day included) or a wider swing (plus or minus 15: summers 5 °C hotter); both change the start of the game or the summer, which he did not ask for.
     The band's edge is 6 degrees of latitude because a degree north costs 0.6 °C on the year's mean and widens the swing by 0.25 °C: midwinter is 5.1 °C colder at the north edge (the year's mean 3.6 °C colder, midsummer 2.1 °C cooler) and as much warmer at the south edge.
     The middle band stays at 10 degrees and the far band at 25 (question 91006): midwinter's mean is about -13.5 °C in the middle band north and 3.5 °C in the middle band south.
     So that nothing placed by latitude moved, the wildwood's start went from 4 to 7.6 degrees south (still about 11,200 blocks south, past the band's edge) and the Surroundings panel's "Cool north" and "Mild south" names from 5 to 7 degrees (about 10,750 blocks out).
     Measured on the test seed, two winters each: at the start ponds hold a person on about 20 days of the 28-day winter (ice to 12 cm) and lake middles on 10, with snow lying 19 to 32 days and up to 50 cm deep; at the north edge ponds hold for about 30 days (21 cm); 5,000 blocks south for 3 to 5 days; at the south edge the ice reaches 1.5 to 3 cm and never holds.
     **As built until a playtest (Block's rule, 2026-12-24).**
