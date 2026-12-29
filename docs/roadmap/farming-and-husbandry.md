# Farming and husbandry (decided by Block)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Farming and husbandry begin in the Stone Age, start simple, and grow with technology as the player advances.

- **At every stage:** soil varies in hardness and base nutrients; each crop has its own water needs; weather and season affect crops (first draft of both built: see "Seasons and weather, built" under world generation phase 2).
- **Seasons (decided by Block):** crops grow all year for now, but the farming code has a hook that seasons can use later.
  **Built with seasons (first draft):** crops grow at the season's pace (`Climate.growing_hours`, `data/climate.json` "plants" growth: spring 1, summer 1.1, autumn 0.5, winter 0), so nothing grows in winter.
  Whether crops should ripen only once a season stays open (question 127).
  **Winter grains (Block, question 205; first draft, branch `claude/project-thread-u1gq4v-winter-grain`):** einkorn and barley sown in autumn grow only to a green tuft (`overwinter.cap` in each species' `crop` in `data/plants.json`, 40%), wait through winter (`wintering`) and finish over `spring_days` of growing time, so they ripen early the next summer; every other crop dies when the air at its plot falls below `frost_kill_c` (`data/soil.json` "farming", -1 °C; `Farming.frost_kills`, `overwinter_growth`).
  Tests run in a fixed climate, where frost never kills.
- **Crop hydration (decided by Block):** it belongs to crops, not to the Iron Age.
  Each crop has its own water needs from the first Stone Age plots on.
  Irrigation stays with Iron, as a way to water larger fields.
  Soil moisture depends on the nearest water source and the soil type, and carried water and rain water crops too.
  Aqueducts and pipes come later.
- **Soil fertility (decided by Block):** crops use up soil fertility; fertilizer puts it back. Leaving a plot fallow and rotating crops are real choices.
  **Crop rotation and weeds (decided by Block, question 2211, 2026-12-22: three nutrients plus weeds):** a plot's one nutrient number becomes three soil nutrients, after Vintage Story.
  Each crop draws mostly on one of them; fallow and manure put them back, and peas or other legumes restore one when they come.
  Weeds sprout on a sown plot over days, seeded from wild ground nearby, and slow the crop until pulled by hand or hoed.
  First draft built (PR 494, merged 2026-12-22): see "Three soil nutrients, crop rotation and weeds" below and `docs/design/farming.md`.
  **Wild grains domesticated by saving seed (decided by Block, question 2215, 2026-12-22: over generations):** seed kept from the best-grown plots carries a line value that rises a little with each sowing.
  As it rises, fewer ears fall off and yields go up; past a threshold the seed becomes the domestic crop (wild einkorn to emmer, wild barley to domestic barley).
  First draft on main (pull request 1024; `Domestication`, `docs/design/farming.md`, questions 102400 to 102402).
- **Stages 1–2 (Stone Age):**
  - Tend and replant wild patches: roots, tubers and seed from foraged plants. This builds on M4 foraging and regrowth.
  - Clear and loosen ground with a digging stick, then an early wooden hoe.
  - Crops grow over game days.
  - Simple soil traits: moisture and fertility.
  - **Simple fertilizer (decided by Block):** ash cleared from fire pits with the wooden spade (see "Fire pit and ash" under M4); manure once husbandry exists; compost that breaks down over game time, like retting.
  - Simple pens of stakes and withies.
- **Soil traits (decided by Block, 2026-12-16, from his features document):** soil is not uniform.
  Quality, nutrients and moisture matter, and the player can improve them at a cost.
  - Base soil quality varies across the world. Some ground is too hard to till well; some is too poor in nutrients for good yields without amendment.
  - Fertilizer (ash, compost, manure and the like) raises yields but runs down over time on every soil tier. It is never a permanent upgrade.
  - Each crop has its own hydration needs. Soil moisture is tracked, and weather, watering and drainage change it.
  - Moisture and fertility can be read by inspecting the plot, so the player can see why it does well or badly ("every hidden value can be read").
  - Tilling, fertilizing and watering are player actions, not push-button crafts.
  - The soil data shape should be defined early, even though full farming comes later.
    Block decided (2026-12-17) that world generation writes the soil traits per column now (question 54).
    Built (first draft): the generator records each column's top soil block, depth and hill share (`VoxelWorld.soil_ground`, regenerated, never saved), and `Soil.traits(world, x, z)` gives hardness, nutrients, moisture, drainage and a 0–1 quality from the base values per ground in `data/soil.json`, made damper by water, poorer and better drained in the hills, poorer on thin soil, richer under tree crowns, with a smooth variation.
    Next step: M5 farming reads it and lets the player improve it.
  - Builds on the world and loose-material systems, the survival food loop and the material and condition data pattern.
- **Stone Age farming, first draft built on `claude/m5-farming` (M5 leftovers):** crops chosen by Block (2026-12-17): **wild plants plus wild cereals** (wild einkorn and wild barley grow in thin stands on the meadows; their ears are threshed into grain, and the grain is sown or ground into flour; domestic crops such as emmer, peas and flax come later).
  How it works (`Farming`, numbers in `data/soil.json` "farming", each crop's needs under "crop" in its `data/plants.json` species):
  - **Tilling:** right-click the top of grass or dirt with a digging stick (a few strokes) or the new wooden hoe (carved from raw timber, about twice as fast); hard ground takes more strokes.
    The block becomes **tilled soil**, a plot.
  - **The plot** keeps its own record: moisture is the column's soil moisture plus water poured on it from a container (it dries over a day or two); fertility is the soil's nutrients plus wood ash worked in (it fades over weeks, never a permanent upgrade).
    Each harvest draws nutrients down.
    E on a plot, or the target panel, reads both.
  - **Sowing:** right-click seed onto a plot: nettle seed (from flowering nettles), dandelion seed (from seeding dandelions), a ramp bulb, or 2 einkorn or barley grains.
    The crop grows over game days at a rate set by how well the plot suits it (moisture near the crop's need, fertility), and seasons have a hook (`Farming.season_mult`) that returns 1 until they exist.
  - **Harvest:** E on a ripe crop takes the whole stand: its yield scales 0.5x to 1.5x by how well it grew, with seed back for nettles and dandelions.
    A crop dies if its plot is dug away, and trampling restarts it.
  - **Compost and manure, first draft, on main (PR 184) (Block's answers to questions 128 and 138, 2026-12-18):** a **compost bin** (4 stakes, 10 withies; `Compost`, entity type `compost`, numbers in `data/soil.json` "compost") set on the ground takes green waste (cut grass, leaf litter, nettle tops, rotten food, hide scraps, manure, wood ash), up to 48 units; each load rots over 12 game days (slower below 5 °C) and every 4 units become one **compost**, dug out with E.
    **Winter heaps and pen grass (Block, 422 and 423).** First draft on main (pull request 820). Larger heaps rot faster in the cold and grass spreads faster on dunged ground.
    **Manure** drops from kept animals in their pen, and the grass or dirt under a kept animal gains dung (per-block data `dung`, up to 0.4) that goes into the plot's nutrients when tilled, so a moved pen leaves rich ground.
    Fertilizers can now each fade at their own pace (`data/soil.json` "fertilizers": a number, or `add` and `half_h`): wood ash adds 0.15 fading by half in 20 game days, manure 0.25 in 50, compost 0.2 in 40; a plot keeps the mix (`fert_half`).
    Rain waters open plots (asked for by Block, 2026-12-28): first draft on main (`RainWater`; `docs/design/farming.md`).
    Open: questions 127, 422 and 423.
  - **Three soil nutrients, crop rotation and weeds, first draft built (Block, question 2211, 2026-12-22: three nutrients plus weeds), PR 494, merged 2026-12-22:** a plot keeps nitrogen, phosphorus and potassium (shown as leaf, root and ash strength); each crop feeds mostly on one (grain and nettles nitrogen, flax and dandelions potassium, ramps phosphorus) and its harvest takes most from that one; they come back toward the soil's own level, fastest while the plot lies fallow; fertilizers feed them in their own mix (wood ash potassium, manure nitrogen, bone meal phosphorus, compost all three).
    Weeds come up on a sown plot over days, faster with wild grass round it, slow the crop, and are pulled with E or hoed with a till tool.
    Design: `docs/design/farming.md` (`SoilNutrients`, `Weeds`).
    Legumes give a nutrient back through a `fixes` hook: peas and lentils do (pull request 1068).
    Answered: questions 2240 to 2245 (`docs/questions/q2240-soil-nutrients-weeds.md`).
    The player sees the three by folk names, leaf strength (nitrogen, `n`), root strength (phosphorus, `p`) and ash strength (potassium, `k`) (decided by Block, question 2240 (b)); pulled or hoed weeds give a weeds item for the compost or goats and sheep (decided by Block, question 2242 (a)); an unsown plot weeds over at half a sown plot's pace and, untended for a season with no crop, goes back to grass (decided by Block, question 2245 (a)): first draft on main (pull request 706); the weeds icon approved by Block (2026-12-24).
    Weed tufts drawn on a weedy plot (decided by Block, question 2243 (a)): first draft on main (pull request 783), its look approved by Block after a preview (2026-12-24).
    A fallow plot regains its strengths at the first draft's pace, half the loss back every 20 game days (asked for by Block, 2026-12-23; speed decided by Block, question 4010 (a)), and weeds over at half a sown plot's pace (decided by Block, question 4011 (a)) (`docs/questions/q4010-fallow-plots.md`).
- **Peas, lentils and farm flax (asked for by Block, 2026-12-28: crops first, then animals raiding open fields as its own change):** peas and lentils give nitrogen back to their plot, so rotating crops pays; farm flax improves on wild flax through the saved seed lines of pull request 1024.
  The first pea and lentil seed comes from both wild stands and band camps (decided by Block, question 106800): wild stands in the Stone Age tamed by saving seed, with camps selling ready field seed.
  The art was looked at and approved by Block (2026-12-28).
  First draft on main (pull request 1068); questions 106801 open (`docs/questions/q106800-peas-lentils.md`); animals raiding open fields is the next change, not built.
- **Animals raiding open fields (asked for by Block, 2026-12-28; plan and open questions 129301 to 129306 in [q129300-crop-raiders.md](../questions/q129300-crop-raiders.md), not built):** unfenced plots near woodland or scrub draw wild deer and boar out of cover after dark, giving field fences, hurdles, ditches, farm dogs and night watches a job once a farm grows past a watched camp patch.
  Farm and herd work by hand (sowing, binding sheaves, milking, plucking wool) follows it (Block, 2026-12-29; [hand-work.md](hand-work.md)).
  - **Historical grounding:** red and roe deer slip out from forest and scrub edges between dusk and dawn to browse tender cereal shoots and milky ears (`wild_einkorn`, `emmer`, `wild_barley`, `barley`), pea and lentil haulms and pods (`wild_pea`, `pea`, `wild_lentil`, `lentil`), young flax tops (`wild_flax`, `flax`) and soft greens (`nettle`, `dandelion`), venturing tens to a couple of hundred metres from cover while it is dark.
    Wild boar range out from woodland and thickets at night to root up bulbs, roots and tubers (`ramps`, and later root crops), strip low ripening pulses and grain, and turn soft `tilled_soil` back over for grubs and roots.
    Early farmers answered them with stake-and-brush dead-hedges (`drive_fence`), woven wattle hurdles (`pen_hurdle`), wattle or stone walls with shut gates, steep ditch-and-bank edges, farm dogs sleeping by the plots, night fires or watches at ripening time, and simple rag-and-pole scarecrows.
  - **When, where and how much:** raids roll only during the raiders' dark and twilight active hours (`red_deer`, `roe_deer` and `boar` in `data/animals.json`) on unfenced farm clusters within cover range of woodland or scrub, scaled by the 256 m square's regional `WildStocks` (`deer` and `boar` levels; [wild-stocks.md](../design/wild-stocks.md)).
    A raid hits only one to a few exposed plots at a time rather than wiping a whole field in a single hour (starting numbers: question 129306).
    How deer damage differs from boar damage (deer browsing crop growth `g` back to an earlier `PlantGrowth` stage versus boar uprooting the stand and churning `tilled_soil` back to bare dirt, and whether hares join on young greens: question 129301), how raids behave while every player is days away travelling (question 129303), and how raids couple to `WildStocks` (question 129304) are open choices for Block.
  - **Enclosures and deterrents:** field protection reuses the barrier and enclosure checks already built in `scripts/gameplay/husbandry.gd` and `scripts/gameplay/herding.gd` (`Animals.fenced_off`, `Husbandry.barrier`, `Herding.fenced_round` and `Husbandry.pen_of`, with a field-sized cell cap alongside pen checks): solid walls, wattle or bark panels, shut hurdle or plank doors (`VoxelDefs.seals`; an open gate leaves the field open), `pen_hurdle` and `drive_fence` lines, and ditches or banks too steep for `Animals.land_spot`.
    Whether any closed `Husbandry.pen_of` line of hurdles or brush fences stops both deer and boar, or whether light brush fences only cut odds, boar push through unbacked hurdles or red deer jump low single-block barriers, is open for Block (question 129302).
    Unfenced or open-gated plots still get the same local deterrents as `Raiders` and `HiveRaiders` (`scripts/gameplay/raiders.gd`): an awake player within `player_m` (never a sleeping one), a fed dog on duty within `guard_m` (`Husbandry.dog_near`), and burning fires within `fire_m` (`Fires.light_within`), with an open choice on adding a craftable scarecrow and whether unguarded raiders get used to it over nights (question 129305; radii in question 129306).
  - **What the player sees:** a night raid leaves fresh `Footprints` (`red_deer`, `roe_deer` or `boar` tracks via `Footprints.lay` on damp, snow, sand or soft plot-edge ground) beside the raided plots so the crosshair and hunter tracking show what came and which way it went.
    A browsed crop drops visibly to an earlier `PlantGrowth` stage and says what browsed it in `Farming.crop_info` and `Farming.reading`, while a boar-rooted plot shows turned earth (or a rooted note) so a loss never looks like a bug.
    The `"farming"` ("Fields and crops") field guide page (`data/guide.json`) gains a short note on fencing fields and night raiders, and `FirstTips` (`data/tips/`) shows a one-line tip the first time a player meets or reads a raided plot.
  - **Keeping simulation lightweight:** following `.claude/rules/frame-time.md` and `Raiders.step`, unseen raids never spawn or tick off-screen animals and never scan voxel volumes every frame.
    Adjacent plots in a curing cell share one farm-cluster check during the host's hourly curing and crop catch-up pass (`Gathering.cure_cell` / `Farming.step`), reusing the per-pass `Husbandry.pen_of` memo (`PEN_PASS_META`, cleared only on `world.edit_count`), reading woodland cover from generator column data (`VoxelWorld.column`) or cached plot metadata without force-filling unloaded or stowed `FarLand` (`VoxelWorld.filled`), and rolling each night hour deterministically with `WorldGenerator.hash3` from the cluster key and game hour (plus optional live `WalkIns` only when an already-spawned deer or boar idles within `look_m` of an open plot near a player).
- **Threshing and winnowing (decided by Block, question 1480, 2026-12-21: beat, then winnow):** ears are beaten on a threshing floor (packed earth, rock, or a hide or mat lying on the ground) with a stick, club or mallet into husked grain and straw, and the husked grain is tossed in a winnowing basket, best in a breeze, into clean grain and chaff; ears no longer grind in the mortar.
  Built on main (`Pounding`; `docs/design/pounding.md`); open questions 1481 to 1484 and 1487 to 1489 (`docs/questions/q1480-threshing-and-crushing.md`).
  Art (icons, ground models, the voxel floors and crushing stone) looked at and approved by Block (2026-12-21) for the next playtest.
  Next: juicing on its own branch (Block, question 1495: mash, then strain); the mechanical power thread's drum thresher works floors through `Pounding.work_step`.
  Follow-ups from Block's answers to questions 1483, 1484 and 1486 to 1488: `docs/roadmap/threshing-follow-ups.md`.
- **Husbandry** starts once animals exist: capturing and penning small animals, after fish and small game.
  It needs animal AI.
  Its long-term reason is a sustainable supply of leather, dairy, eggs, wool and fat, where wild game runs out.
  Enclosure quality, feed and care matter.
  - **How it works (decided by Block, 2026-12-16, from his features document):** husbandry is available fairly early but gives little until the player has the tools and structures to do it properly.
    Without proper enclosures, feed and tools, returns are low and animals are hard to keep.
  - With suitable pens and the right tools, livestock is kept for a purpose: dairy, meat, eggs, wool or fat.
    - **Dairy and wool (question 333, answered by Block 2026-12-18: wild goats or sheep in the hills first, aurochs tamed later; Block chose both goats and sheep):** first draft on main (PR 184).
      **Wild goats** (herds of 2 to 5) and **wild sheep** (mouflon, 3 to 6) live on hill ground (`habitat: hills`, the generator's hill share at least `spawn.hill_share`), with kids and lambs beside them to grab with E.
      Kept, a goat or ewe that has given birth in your pen is in milk for 90 game days (1.5 or 1 l a day while fed; right-click an empty container or one of milk onto it; the liquid `milk`, drinkable, 650 kcal a litre).
      Sheep moult in spring and summer: E on a kept adult plucks 4 raw wool, once every 60 days.
      Raw wool stuffs fur clothing (a stage `alt` with flag `wool`: warmer than grass, keeps most of it wet).
      Goats give a hide tanned like deer (leather, rawhide); sheep give a sheepskin tanned fleece-on into tanned sheepskin (cloak, foot wraps, mitts, hat) with 2 raw wool pulled off while scraping.
      **Cattle from aurochs (asked for by Block, 2026-12-28, on a card: "Cattle first"; question 333):** the first animals that carry and pull are cattle, bred from the wildwood's aurochs, in four steps.
      Step one, first draft on main (pull request 1064; `Cattle`; `docs/design/cattle.md`): aurochs can be fed, driven into pens and pits (Block, question 1323 (c)) and bred, and a kept herd grows tamer each generation until it is cattle, which give milk.
      Feeding by hand tames an animal part way and its calves start where the parents got to (decided by Block, question 106401 (a), 2026-12-28).
      Step two, first draft on main (pull request 1101; `Leading`, `Draft`; `docs/design/draft-animals.md`): a halter and a yoke, leading an animal, and an ox that pulls the plank sledge.
      An animal tied up on its halter stays put outside a pen, and goats and sheep take the halter once hand fed a little (decided by Block, questions 110101 (a) and 110102 (a), 2026-12-28).
      The rope halter is made in the Stone Age and leads animals early; the carved yoke, and so pulling, needs copper tools (decided by Block, question 106403 (a), 2026-12-28).
      The yoke is made so the animal-powered whim (question 100805), a cart and a plough can use it later.
      Step three, first draft on main (pull request 1112; `Packs`; `docs/design/draft-animals.md`): a pack saddle with two baskets, so a led cow carries goods over rough ground where a sledge drags badly; after the sledge and before carts (decided by Block, question 106404 (a), 2026-12-28).
      Step four, first draft on main (pull request 1112; `Carts`; `docs/design/draft-animals.md`): carts pulled by oxen, a bronze age landmark, "so roads become worth building" (decided by Block, 2026-12-28; `later-ages.md`).
      **Driving grown goats and sheep (Block, question 421, 2026-12-18; first draft, branch `claude/project-thread-d7t0ds`):** drive fences now turn goats and sheep; a wild grown one shut in a closed pen (6 or more cells, 6 or more fence, hurdle or wall pieces round it) becomes your kept animal, and so does the rest of its herd in there; a pit with two fence arms meeting at it can catch one, and E hauls it out alive (`Herding`).
      **A pit takes one or two herd members, not a whole herd (Block, question 1324, 2026-12-21; branch `claude/project-thread-6kltav`):** `pit_take` [1, 2], and E hauls them all out alive.
      **Milk keeping (Block, question 420 (a), 2026-12-18): milk sours over a day or two into soured milk, then curds and cheese keep it.**
      First draft on main (pull request 446; `Dairy`; `docs/design/dairy.md`): milk sours by temperature (a lid doesn't stop it, a pit or cellar slows it), soured milk brought to the boil splits into curds and whey, a cloth or grass basket strains out fresh curds, four curds press into young cheese, which ages on the rack into hard cheese or smokes.
      Curds: soured milk warmed, then strained (decided by Block, question 2050 (a), 2026-12-22); curds pressed into young cheese, then aged on the rack or smoked (decided by Block, question 2051 (a), 2026-12-22); salt is needed before cheese hardens (question 2052), a first draft on main (pull request 600) (`docs/questions/q2050-milk-and-cheese.md`).
      Salt is needed for hard cheese: young cheese must be salted before it can harden on the rack (decided by Block, 2026-12-22, question 2052; first draft on main (pull request 600), next the playtest); the first-draft numbers stay until a playtest (question 2053).
  - Animals have needs (food, water, shelter). Meeting them improves health and output; neglect loses animals.
  - It becomes the reliable source of leather, hides and other animal materials, instead of hunting alone.
  - Quality and condition rules apply to the animals and to what is taken from them.
  - Builds on M4.1's animals, hunting and butchery, M5's pens, farming (feed) and the material and quality system.
    Species and products follow the real order (decided by Block, 2026-12-17; question 55).
- **Copper and bronze (Stages 3–4):** better hoes and cutting tools, larger plots, faster clearing.
- **Iron and later (Stage 5 on):** an ard or plough (with draft animals), fertilizing at scale, irrigation, larger-scale farming.

Where they go: Stone Age farming and husbandry come in M5, after M4's foraging and regrowth and M4.1's animals (placed by Block, 2026-12-16).
Copper hoes are among M8's first copper tools.
The bronze and iron steps are under "Later ages".
