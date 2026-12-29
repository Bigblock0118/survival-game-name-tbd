# M8: Copper bridge

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **M8** (moved from the status table in `ROADMAP.md`, 2026-12-18): Pottery and pit firing (asked for by Block, 2026-12-17): first draft built (PR 160, merged). Panning and the charcoal clamp (asked for by Block, 2026-12-18): first draft on main (PR 167). Mining and crushing (antler pick, stone maul, fire-setting, cave-ins and beam frames, crushing, the plank sluice back; Block's questions 600 to 604): first draft on main (PR 239); soil roofs and frames taken down (questions 603 and 604) on main (PR 233). Block answered questions 284 to 288 (2026-12-18): M8 keeps geology, pottery, fireclay and charcoal; smelting moved to M9. His pottery, charcoal and stone answers (questions 240 to 244, 285 to 287, 163, in a box-model look): first draft on main (PR 191). The rest: planned
- **M9** (moved from the status table in `ROADMAP.md`, 2026-12-18): Bellows, furnaces, crucible smelting and casting (listed in the M8 section, marked (M9)).
  First draft built on main (asked for by Block, 2026-12-18): cold-hammered native copper, crucible smelting in a charcoal fire, bellows, stone and clay moulds, casting, and the first cast copper tools (flat axe, chisel, knife, hoe).
  Then (branch `claude/project-thread-al5pth`, after PR 239): the copper pick, adze and copper-jawed tongs (Block's tool order, step 3), pouring with tongs (question 657), the bowl furnace and the shaft furnace (question 690).
  Block answered questions 654 to 656, 658, 691 and 692 (2026-12-18): annealing is its own fire action, the pick head takes one lot, worn linings and shafts are mended with fireclay; built on the same branch.
  Next: bronze and later metals (the bead necklace, question 656, is a first draft on main, pull request 1189).
  End-to-end check of the copper path (asked for by Block, 2026-12-18; branch `claude/project-thread-eqc44i`): the path from ore to a hafted copper axe runs through the real game as smoke step `smoke_copper_path`; fixed smelted copper coming out at quality 0 and the fireclay guide page; Block answered questions 680 to 682 the same day, built there: fired pots and bowls break into potsherds for grog, charcoal mounds give about 6 times as much and charcoal stacks to 96, and the hints, goals and thoughts go on through the copper age.
  Copper path polish (asked for by Block, 2026-12-18; branch `claude/project-thread-h1iv2b`): crushed ore, picked ore and fireclay lie on the ground as voxel models; item pages, the inventory details and the craft panel's "Leads to" line name uses out in the world (smelting, washing, casting, pit firing, grinding, furnaces) through `WorldUses`; "Best materials" lists only materials the item can really be.

## Plan

**Split by Block (2026-12-18, question 284):** M8 keeps geology, prospecting, pottery, fireclay and charcoal.
Bellows, furnaces, smelting, casting and the first cast copper tools move to **M9, Copper smelting**; they are still listed below, marked **(M9)**, so the chain reads in one place.

Each step is here because a later one needs it: pottery gives grog for fireclay, fireclay lines the furnace and makes the crucible, hides make the bellows, and charcoal and the bellows together reach smelting heat.

- **Pottery and pit firing.** Late Stone Age work, so the bridge starts before any metal.
  Fired pottery is needed for grog, and so for fireclay.
  Pots also make boiling direct, bigger and more durable (see "Boiling" under M4 Fire).
  - **Started now (asked for by Block, 2026-12-17),** ahead of the rest of M8, as Stone Age work.
  - **Shaping (decided by Block, 2026-12-17): hands-on coiling rows,** not ordered steps or a carving outline.
    A coil recipe is the pot's wall seen from the side; the pot is built from the base up, laying each row's coil out to a cell (left click) and smoothing it into the one below (right click); since 2026-12-20 it is built where the clay lies, not in the crafting panel (Block, question 781).
    Coils off the outline, or set too far out over the coil below, are mistakes; too many and the wall slumps back into clay.
    A coil never smoothed in is a weak seam.
  - **Built (first draft, branch `claude/project-thread-5ti2dd`):**
    - `Coiling` (recipe kind `coil`, sent as `request_craft_weave`, whose left click lays and right click smooths) and `Pottery` (temper, burnishing, drying, pit firing; numbers in `data/fire.json` "pottery").
      Its own skill, Pottery.
    - Coiled pot (3 clay), bowl (2) and storage jar (5) as greenware (`unfired_pot`, `unfired_bowl`, `unfired_jar`; items with `greenware`).
    - Temper: the best carried is kneaded in with the first coil: grog, a mussel shell (crushed), sand, then cut grass; untempered clay cracks twice as often.
      A hammerstone carried burnishes the finished pot, so it seeps a quarter as much.
    - Drying: 20 to 40 game hours carried or set down; three times as fast beside a burning fire, with drying stress that raises the crack chance.
    - Pit firing: dry greenware set in a bare fire pit (up to 4), packed with cut grass (Block's "packing that keeps pottery from breaking"), a fire burned over it for 2 game hours, then 2 hours to cool before E lifts it out.
      Crack chance from temper, dampness, weak seams, drying stress, packing and quality; cracked pieces give potsherds, which grind in the mortar into grog.
    - Fired pottery: the clay pot (2 l, `fireproof`) boils over flames as well as embers and never burns, and boiled dry loses only the food; it seeps slowly unless burnished or sealed with pitch.
      The clay bowl is a bowl.
      The clay storage jar is lidded placed storage (food x0.6, sealed x0.35, raiders x0.15).
    - Art: icons for all 8 items and turned meshes (`PotModels`) on the ground, in the firing pit, on the fire and as the placed jar.
  - **Block's answers of 2026-12-18 (questions 240 to 244), built (first draft, branch `claude/project-thread-c6touw`):**
    - Burnishing both ways (Q240): the light burnish on finishing stays; a hammerstone (a smooth river stone) right-clicked a few times onto greenware lying on the ground while it is leather-hard (dry 30 to 70%) gives a fine burnish (`burnished_fine`: seeps 8% as much, fires 5% better).
      Too wet, the stone smears; too dry, it scratches.
    - Rain and water (Q241): greenware lying in water slumps back into its clay at once; out in the rain it soaks (`soak`, from `Weather.dry_share`) and slumps after 1.5 game hours of steady rain, drying off again slowly (`Pottery.slumps`, `dry_item`).
    - Firing heat (Q242): each piece in the pit adds up the fire's heat level (its wood's heat value over the reference: species and dryness, charcoal hottest).
      Below 0.6 the pots come out soft-fired (quality x0.75, seep 2.5 times as much); from 0.75 hard-fired (x1.08, seep 0.6 as much).
      Any seasoned wood, spruce too, fires hard (Block, question 443); green or damp wood soft.
    - Fired pots never break (Q243), as built.
    - The next pottery batch (Q244): a clay lamp (holds 4.5 game hours of fat), a clay tube hive (5 combs, laid on its side), a pot lid (right-clicked onto a pot on the fire: 0.7 of the time to boil, 0.3 of the boil-off; E takes it off first), a water jar (6 l, carried, for water and mead), spindle whorls (4 from a clay) and loom weights (2 from a clay) for cloth weaving later (question 332; their recipes are held until then, Block, question 447).
      Each is coil-built and pit-fired.
      Art in a chunky box ("voxel") look after Block's reference sheet of 2026-12-18 (decided by Block): box models (`PotModels.BOXES`) on the ground, in the hand and as the tube hive, and icons drawn from the same boxes (`pottery_icons_voxel.py`, also the malachite powder, green paint and shale slab icons).
      The older pots, bowls, jars, potsherds and grog now have the box look too (Block, question 448).
    - Block's follow-up answers (questions 440 to 448, 2026-12-18), built on the same branch: hammerstone kept for burnishing, a shale hearth counts 1.3 times toward a closed room's warmth, shale paving raises room insulation by up to 0.1, any seasoned wood (spruce too) fires pots hard, carried greenware slumps in water 1 m deep, a pot lid closes and seals a water jar or storage jar, the clay lamp as built, whorl and loom weight recipes held for question 332, and the older pot, bowl, storage jar, potsherd and grog in the box look with voxel icons.
  - **Fireclay and the crucible (asked for by Block, 2026-12-18; the rest of question 244), built (first draft, branch `claude/project-thread-1l6fxd`):** fireclay is kneaded from a fixed 2 clay to 1 grog (Block, question 282), shown in the recipe name, and makes 2 lumps.
    A crucible is coil-built from 1 fireclay (a small thick cup with a pouring lip), needs no other temper, dries and pit-fires like any pot, and slumps back into fireclay when soaked.
    It waits for M9 smelting; questions 630 to 633 are answered (Block, 2026-12-18).
  - **Bigger grog measure, fireclay cooking pot and fireclay bricks (Block, questions 630 and 633), built on `claude/project-thread-ogicun`:** two potsherds grind into one measure of grog (0.6 kg), so 2 clay : 1 grog is about a third grog by weight.
    A fireclay cooking pot (3 fireclay, coiled) boils over the flames like a clay pot but lasts four times as long; clay pots now crack after about 150 game hours over open flames (first-draft numbers).
    Fireclay bricks (3 fireclay, kneaded and squared, then pit-fired) lay flat as a brick hearth: a hearth like shale paving whose embers last longer still and which fires pots hotter with fewer cracks.
    Next: the updraft kiln (question 331) built from the bricks, which also settles brick walls (Block, question 671); Block kept the pot wear numbers until a playtest (question 670).
    The kiln and brick walls in lime mortar are built on `claude/project-thread-1kuph0` (Block, questions 2030 and 2031; see "Updraft kiln" below).
  - **Mead souring (question 445), built (first draft, branch `claude/project-thread-yr8xip`):** mead and birch wine sour into vinegar in an open-mouthed container, and a lidded jar or a stoppered skin keeps them (Block, question 610; Block kept the timings, question 613).
  - **Lifting the lid to drink and pickling in vinegar (answered by Block, 2026-12-18, questions 611 and 612), built on `claude/project-thread-ogicun`:** a lidded jar must have its lid lifted off (E with the jar in hand, aiming at nothing) to drink, fill or pour, and is open, and souring, until the lid goes back on.
    Vinegar poured into a placed storage jar pickles the food in it while the lid is on and there is enough vinegar to cover it: it keeps far longer in the jar, and pickled food keeps about three times as long anywhere.
  - **Next:** spinning and weaving with the whorls and loom weights (question 332: first draft on `claude/project-thread-ojkr31`, which brings their recipes back; see [later ages](later-ages.md)).
- **Leather** (from Stone Age hide work) for the bellows bags.
- **A charcoal pit.** Needed because wood alone doesn't burn hot enough to smelt.
  - **Called a "charcoal mound" in the game (decided by Block, 2026-12-18),** wherever the player reads it (hints, the field guide, the journal); the code and data keep their `charcoal_clamp` ids so saves still load.
  Wood is stacked in a pit, covered with earth and lit from outside.
  The batch size scales with the pit.
  How much charcoal you get, and how good it is, depends strongly on the wood type and its dryness (the same species and conditions as the M4 fuel table).
  - **Charcoal is the fuel for hard-firing clay and for smelting (Block, 2026-12-18).** How it changes pottery firing is question 242.
  - **A clamp fails only when it's made wrong (decided by Block, 2026-12-18; question 283).** No chance failures.
  - **Built (first draft, branch `claude/project-thread-zwp05b`): the charcoal clamp** (`Charcoal`, numbers in `data/fire.json` "charcoal_clamp").
    A woodpile is the stack.
    Right-click loose dirt or sand (1 load each) or a dirt or sod block (4 loads) onto it until it holds one load per 3 kg of wood (at least 2).
    A pile in a pit 1 m deep on three sides needs half the earth and gives a tenth more.
    Light it through the earth with a carried ember (used up) or a lit torch.
    It chars for 12 game hours plus 0.6 per kg (green wood takes 1.5 times as long), smoking under its mound, then cools for 6 hours before E opens it.
    You get charcoal of 22% of the wood's weight, scaled by species (oak best, spruce least) and condition (green 0.75, punky 0.5), with quality from the same.
    Lit with too little earth, it burns through in 40% of the time and leaves only wood ash: the one way it fails.
    Until it's lit, E takes the top load of earth back; once earth is on, no wood goes on.
    Checks in `tests/smoke_copper_charcoal.gd`.
  - **Block's answers of 2026-12-18, built (first draft, branch `claude/project-thread-c6touw`):**
    - A wider pit (Q286): woodpiles within 1.6 m of each other in a pit that closes them in on three sides (counting each other as walls) are one clamp (`Charcoal.group`).
      Earth heaped on any goes on the least-covered pile and counts for all; they need earth for their total weight, light, char and cool together (`clamp_ids`), and one E opens them all.
    - Lit by a fire against the mound (Q285): a fire burning within 1.5 m of a covered pile lights the whole clamp after half a game hour (`Charcoal.fire_beside`, from `Fires.step_all`), as well as an ember or lit torch.
    - Charcoal as fuel (Q287): charcoal is a fuel piece (the `charcoal` material: heat value 115, burn rate 22, so hotter and longer per kg than wood), put on a fire by the handful (6).
      A fire's `coal` share cuts its smoke: a fire mostly on charcoal doesn't smoke a room or food on a rack.
      In a pottery pit it fires pots hard (Q242).
- **Fireclay:** clay plus grog.
  Grog is crushed fired clay, from broken or spare pottery.
  Needed for the furnace lining and the crucible, which plain clay can't survive.
  - **Built (first draft):** fireclay (2 clay : 1 grog, Block, question 282) and the fireclay crucible; see "Pottery and pit firing" above. The furnace lining waits for M9.
- **(M9)** **Bellows,** made from leather and wood (hides for the bags), which work in bursts.
  - **Copper needs no added air (decided by Block, 2026-12-18; question 650):** no blowpipe; a crucible deep in a charcoal fire melts copper slowly on its own, and bellows only speed it up for copper, while later metals will need them.
  - **Built (first draft, branch `claude/project-thread-al5pth`):** leather bellows (1 leather, 2 planks, 2 cordage, a stick); each right-click on a fire blasts it hotter for a few game minutes (up to four pumps ahead) and burns its fuel twice as fast.
  Lower quality means more frequent bursts are needed; intermittent pumping is enough.
  Needed to push enough air into the fire for smelting heat.
  More air means higher heat and a faster burn; iron needs a tighter balance (see Iron under "Later ages").
- Geological prospecting from surface signs. Panning, a sluice and a sieve.
  - **Copper is fairly common (decided by Block, 2026-12-18; question 281):** easy to find in the Stone Age, while still following logical geology.
    The world generation thread builds this (mineral veins through any rock, more ore near the surface, loose ore over veins; branch `claude/worldgen-copper`).
  - **Native copper (decided by Block, 2026-12-18; question 280):** panning turns up native copper nuggets now and then, and breaking copper ore rock sometimes frees one (`quarried` on `native_copper`, 8%).
    Cold-hammering them into awls, hooks and beads comes with cold-hammering (below).
  - **Panning now, the sluice later (decided by Block, 2026-12-18; question 280).**
  - **Built (first draft, branch `claude/project-thread-zwp05b`): panning** (`Panning`, numbers in `data/metal.json` "placer" and "panning").
    A panning dish is carved from raw timber.
    Right-click stream water where the bed is sand or gravel, at most 1.5 m deep: five right-clicks swirl a panful, which gives malachite grains (and now and then a native copper nugget) as rich as the bed, and always tells you what showed in the tail of the pan, from "nothing but grey sand" to "a thick green streak".
    A bed's richness follows the current upstream for up to 200 m and counts copper ore just under the generated surface along the way, nearer ore counting more, so you can follow the colour upstream to the source.
    Still ponds give a third as much.
    Each panful works a 4 m patch of bed poorer.
    The dish wears with use.
    On the test seed about 40% of flowing stream beds show some colour and 8% are rich.
    Checks in `tests/smoke_copper_charcoal.gd`.
  - **The plank sluice is back with mining and crushing (Block: after mining and crushing, question 280),** built (first draft, branch `claude/project-thread-rro2xr`): a trough of planks with stick riffles set in running water, fed loads of gravel, sand or crushed ore, washing them over game hours (faster in a stronger current, by `WaterPower`) into a catch behind the riffles.
- **Fully procedural world generation probably begins here (decided by Block):** ore and rock placed by geology, so prospecting reads real surface signs.
  See "Fully procedural world generation" under world generation phase 1.
- **Copper necklace (656, first draft on main, pull request 1189).** String three beads on cordage for a visible mark of skill with no bonuses.
- **Copper tool order (decided by Block, 2026-12-18; question 289):** first cold-hammered native copper awls, fishhooks, beads and small blades before smelting; then cast tools from open one-piece moulds (flat axe, chisel, knife, flat hoe blade), hafted like the stone ones, edge cold-hammered and ground; then a copper pick, adze and copper-jawed tongs.
  Copper heads go through the tool-form system as a new edge material.
- **Early mining tools (decided by Block, 2026-12-18; question 289):** antler picks, a grooved stone maul hafted with a withy, and fire-setting mine copper ore before copper picks exist.
  - **Built (first draft, branch `claude/project-thread-rro2xr`; asked for by Block, 2026-12-18):** the antler pick breaks rock up to a toughness limit (shale, sandstone, copper ore and limestone, or harder rock once fire-cracked); the grooved stone maul (a hammerstone pecked with a groove and 3 withies) breaks any rock faster than a hammerstone and crushes ore.
  - **Fire-setting (Block, question 602: fire, then water helps):** a strong fire against rock cracks the stone near it as it dies down, by how long it burned; water thrown on the hot rock soon after cracks it deeper.
    Cracked rock is softer and spans less unsupported.
  - **Crushing (Block, question 601: crush, sort, then wash):** copper ore is crushed with the maul (a hammerstone works, at half speed), then picked over by hand: 4 ore give 3 crushed ore and 1 picked ore (kept for smelting, question 605).
    **On a crushing stone (decided by Block, question 1485, 2026-12-21):** the ore goes on a knapped sandstone crushing stone set down on the ground instead of a recipe on a stone surface; the same stone crushes bones into bone meal, shells into shell grit and rubble into gravel (built, branch `claude/project-thread-hzui8u`; `docs/design/pounding.md`; open questions 1486 to 1489).
    Crushed ore washes into malachite grains in the panning dish in any water, or in the plank sluice.
  - Next: caves (world generation phase 3).
- **Mining and cave-ins (decided by Block):** mining for copper ore brings cave-ins. Beams from M5 building, placed as supports, prevent them.
  - **What counts as supported (decided by Block, 2026-12-16; answers question 12):** beams run from floor to ceiling on at least two sides, with a cross-beam between them that also touches the ceiling.
    That frame holds up 2 to 8 blocks forward and back and 1 to 4 blocks to either side; the exact reach comes from the wood's species, quality and condition, by realistic strength (stronger, better-conditioned wood reaches further).
  - **When a roof falls (decided by Block, 2026-12-18; question 600): by rock strength.**
    Built (first draft, branch `claude/project-thread-rro2xr`): digging a cell out under natural rock measures the open width under that roof; each rock spans a set width (granite 4 m, limestone and chert 3 m, sandstone 2 m, shale and copper ore 1.5 m, cracked rock 0.6 of that), and wider, the roof creaks and drops grit, then a few game minutes later falls as rubble, hurting anyone under it.
    A level beam run that bears on posts or the rock walls and touches the roof is the frame; its reach comes from its span limit (species, condition, quality).
    Natural soil spans about half a metre and falls as loose dirt after the same warning, so a tunnel in earth needs a frame (decided by Block, question 603).
    Taking a beam frame down checks the roof it held, so a wide roof creaks and falls after the warning (decided by Block, question 604).
- **(M9)** Smelting: a pit or bowl furnace, a fireclay crucible, then a simple furnace.
  - **One step (decided by Block, 2026-12-18; question 651):** malachite with charcoal melts straight down to pourable copper in the crucible.
  - **What goes in (decided by Block, 2026-12-18; question 653, mining's 605):** malachite grains and picked ore smelt, native copper melts down too, and crushed ore is washed first.
  - **Built (first draft, branch `claude/project-thread-al5pth`; `Smelting`, numbers in `data/metal.json` "smelting"):** a fired crucible right-clicked onto a fire beds down in it, and charge items right-clicked onto the fire go into it (up to 2.5 kg of copper).
    The crucible's heat moves toward the fire's: wood tops out short of copper's melting point, a fire mostly of charcoal just past it (a few game hours), and bellows far past it (under an hour and a half).
    Ore gives up its copper only in a fire mostly of charcoal; native copper simply melts.
    Inspecting the fire reads the crucible's glow by colour, and since question 3535 its heat in degrees beside it (`FireHeat.words`).
    A mould held and right-clicked onto the fire pours its piece when enough copper is molten; what is left stays in the crucible, and goes with it when it is lifted out cold.
  - **Crucible size and lots (decided by Block, 2026-12-18; question 631):** general tools take about 0.5 kg of copper, with exceptions for larger pieces if needed; a crucible holds 2.5 kg of melted copper at most; smelting works in 0.5 kg lots so the player is never left with an odd, unusable amount.
    Built: the flat axe, chisel, knife and hoe moulds each take one 0.5 kg lot; a malachite grain gives 0.01 kg of copper, a piece of picked ore 0.075 kg and a native nugget 0.03 kg (about 50 grains, 7 or 8 picked ore or 17 nuggets a lot).
    Smelted copper joins the pourable melt only in whole lots; the rest waits in the crucible as smelted copper (shown as a share of the next lot) until more charge makes up the lot.
  - **Soft-fired crucibles (decided by Block, 2026-12-18; question 632):** they work, but crack more often than hard-fired ones.
    Built: a crucible may crack the first time it reaches melting heat after it is set in a fire (soft-fired 20%, ordinary 6%, hard-fired 3%), spilling what it held into the ashes.
  - **Pouring needs tongs (decided by Block, 2026-12-18; question 657):** wooden tongs work but wear fast in the heat; copper-jawed tongs hardly wear.
    Built: tongs carried anywhere in the inventory lift the crucible to pour; each pour takes 8 durability from wooden tongs and 1 from copper-jawed ones.
  - **Furnaces (decided by Block, 2026-12-18; question 690): both, the bowl furnace first.**
    Built (first draft, `Furnace`): a fired fireclay lining (4 fireclay, 2 cut grass) set into a cold fire pit makes a bowl furnace, which runs a crucible hotter and sooner on slower-burning charcoal (copper melts in about half the time); a fired fireclay tuyere through its side makes the bellows blow far harder; each firing wears the lining.
    Built (first draft, `ShaftFurnace`): a fired fireclay shaft (8 fireclay, 4 cut grass) stacked on a bowl furnace with a tuyere takes ore and native copper straight in with the charcoal, no crucible, up to 5 kg of copper; the packed shaft reaches smelting heat only while the bellows are worked; copper runs down into copper cakes, one 0.5 kg lot each (question 631), broken out with E once cool and melted down in a crucible to cast.
  - **Pick head (decided by Block, question 691):** one 0.5 kg lot, like the other tools.
  - **Mending (decided by Block, 2026-12-18; question 692):** a worn lining or shaft is mended with fresh fireclay rather than remade: a lump right-clicked onto a cold furnace gives back 10 firings to the more worn of the two.
  - **Slag (decided by Block, question 658):** no slag item; the waste is skimmed off unseen.
- **Cold-hammering:** harden or shape cast copper edges with a hammerstone.
  - **Built (first draft, branch `claude/project-thread-al5pth`; `ColdWork`):** native copper nuggets hammered on a stone with a hammerstone into an awl, two fishhooks (tied on a line as a copper hook and line, which catches half again as much as a gorge), three beads, or from two nuggets a small blade.
    Every hammer blow hardens the copper; too many blows since the last anneal make it brittle (weaker, wears sooner).
    **Annealing is its own action (decided by Block, 2026-12-18; question 654):** right-click a copper piece or tool onto a burning fire and it comes out soft, its hammer count cleared, ready to be hammered again; recipes no longer have annealing steps.
    The blows are kept on a tool, so re-edging without annealing adds up; copper is a new `metal` material with conditions native, as cast, annealed, work-hardened and brittle.
    Charcoal for reducing ore comes from the fire around the crucible (decided by Block, question 655); copper beads string into a necklace worn in the Neck slot (decided by Block, question 656; first draft on main, pull request 1189); no slag item (decided by Block, question 658).
  It also re-edges worn copper tools, and over-hammering makes copper brittle until it's annealed (heated to soften it again) (decided by Block).
- **(M9)** **First copper tools (Stage 3):** hafted copper-edged axes, adzes, knives, chisels, hoes and basic picks; better scrapers and leather tools; the first metal tongs.
  - **Built (first draft, branch `claude/project-thread-al5pth`):** the copper pick (breaks rock up to chert, faster than an antler pick; sound granite still needs fire-setting), the copper adze (hews faster than a ground stone one) and copper-jawed tongs, each cast from one 0.5 kg lot in a stone or clay mould, then hammered and hafted; the pick and adze are re-edged like the other copper tools.
  Stone and wooden hammers still do most of the work (the hammerstone for metal, wooden mallets for woodwork and driving chisels), and cold-hammering with a hammerstone hardens or shapes the copper edges.
  These are the first practical full-block tools for hard material, and bulk tools.
  Copper hoes and cutting tools mean larger plots and faster clearing.
- **(M9)** Casting comes first; forging waits for metal hammers (bronze).
  - **Moulds of carved stone and fired clay (decided by Block, 2026-12-18; question 652):** open one-piece moulds pecked into a sandstone slab last many pours; clay moulds shaped by hand and pit-fired can crack; the mould's quality feeds the casting.
  - **Built (first draft, branch `claude/project-thread-al5pth`):** stone and clay moulds for a flat axe, a chisel, a knife blade and a flat hoe blade; castings come out soft ("as cast"), and their recipes hammer the edge hard and grind it before hafting: the copper flat axe, copper chisel, copper knife and copper hoe (tills harder than a wooden hoe), each re-edged by hammering.
    A stone mould wears 1 a pour; a clay one cracks 15% of the time.
- **Uses of grass (decided by Block):** packing that keeps pottery from breaking; quick-burning fuel for pit firing; straw-tempered linings for furnaces (see "Tall grass" under M4).

**Suggested additions (Vintage Story and TerraFirmaCraft comparison, added as a suggestion at Block's request, 2026-12-18; not decided; question 331).** Copper mining tools are proposed separately (questions 280 and up).

- **Salt:** rare salt springs in world generation, and brine boiled in clay pots into salt, as in Neolithic salt boiling.
  Salted meat and fish keep far longer, and salt cures hides.
  With the pottery follow-ups (TerraFirmaCraft salts and brines food).
  - **Chosen by Block (2026-12-22)** as the next system to build, from the ranked list of missing survival systems.
  - **Decided by Block (2026-12-22, questions 2010 to 2012):** salt springs are very rare, about one region in four or five, none in the first map, so one is worth a journey; brine is boiled down in fired clay pots on a fire; meat, fish and hides are salted by rubbing dry salt in, and spring brine in a lidded storage jar also salts the meat and fish in it.
  - **First draft on main (pull request 449, branch `claude/project-thread-4lwzjr`):** all of the above (`docs/design/salt.md`).
    Block approved the salt crust and salt icon previews (2026-12-22), and the pull request merged.
    Question 2014 answered (Block, 2026-12-23): the crust gives a little salt before pottery.
    First draft on main (pull request 604): scrape the crust with a flake or knife, with one portion per spring per game day; next step the playtest.
    Decided by Block (2026-12-23): grazing animals within a few hundred metres sometimes drift to a salt spring (question 2015); first draft on main (pull request 773): red and roe deer, goats and sheep walk to a spring now and then and lick on its crust, and spawns near a spring come to it (`SaltLicks`); Block chose both ways of showing visits (question 5030 (c), 2026-12-24); questions 5031 and 5032 open (`docs/questions/q5030-salt-licks.md`).
    Decided by Block (2026-12-23): salted food is a little more filling or healing, with no salt need (question 2016); first draft on main (pull request 704): a salted portion gives 10% more kcal and a little health when eaten, and roasting or boiling keeps the salt (Block's answers to questions 4020 to 4023, 2026-12-24; `docs/questions/q4020-salted-food.md`).
    Also decided by Block (2026-12-23), as built: brine can't be drunk (question 2013), and brine doesn't dry into salt in the sun (question 2017); every salt question is answered (`docs/questions/q2010-salt.md`).
- **Casting moulds:** casting comes first, but no mould is planned.
  Open moulds carved in sandstone, then clay moulds fired in the pit; the mould's quality feeds the cast head's quality (both games cast into fired clay moulds).
  Built with M9 smelting (carved sandstone and pit-fired clay moulds, Block, question 652; see [copper working](../design/copper-working.md)).
- **Native copper, cold-worked:** panned native copper hammered with a hammerstone and annealed in a fire into awls, fishhooks and small points, before charcoal or a furnace.
  This was the earliest real use of copper.
  Built (`ColdWork`, Block, questions 289 and 654; see [copper working](../design/copper-working.md)).
- **Readable fire heat:** fires and hot metal show heat stages by colour on inspect, needed before smelting and annealing ("every hidden value can be read"; both games show heat by colour).
  - **Both colour and a number (decided by Block, 2026-12-23, question 3535):** colour and shimmer in the world, and a number in degrees in the target box, through `Units`.
  - **First draft on main (pull request 656; `FireHeat`, numbers in `data/fire.json` "fire_heat"):** a lit fire's heat in degrees (tinder, wood, charcoal, bellows, embers, banked embers; the same heat a crucible in it moves toward) is shown in the target box with its colour words, a crucible's and a shaft furnace's heat get their number beside their glow, the flames, coals and firelight are coloured by the heat, and the air shimmers over a hot fire while Bloom is on (question 3740).
    Decided by Block (2026-12-29, on cards): a fire's heat, and a crucible's, follow the wood's heat value (question 3741), and the heat shimmer gets its own option (question 3740); neither is built yet.
    Next step: Block's playtest look at the colours and shimmer; annealing and hot forging still read their glow from the recipe text, not a heat of the piece.
- **Streak test:** rub a stone on an unglazed potsherd to tell ores apart (malachite streaks green, ochre red), in place of Vintage Story's prospecting pick readings.
- **Updraft kiln:** clay and stone, for fewer cracks and the heat to fire crucibles. It can also burn limestone.
  - **First draft on main (pull request 454; picked by Block, 2026-12-22):** built brick by brick round a cold fire pit, which stays its firebox (decided by Block, question 2030): 12 fireclay bricks and 2 fireclay to seal it.
    Its chamber holds 10 pots or lumps of limestone; pots fire hotter and crack about a third as often as in a pit, and limestone burns into quicklime in a hot fire.
    Design in `docs/design/kiln-and-lime.md`; questions 2034 to 2037 (`docs/questions/q2030-kiln-and-lime.md`) answered by Block (2026-12-22, on cards): quicklime stays as built, the first-draft numbers and 8 bricks a block stay until a playtest.
    Limewash is also to go onto clay-packed dry stone and cob cells (decided by Block, 2026-12-22, question 2036; first draft on main (pull request 606)).
    Block OK'd the art previews (2026-12-22).
    Block couldn't light one (2026-12-24): rain put the firebox's fire out before its wood caught, though the dome covers it.
    A sealed kiln keeps the rain off its fire like the clay oven (decided by Block, 2026-12-24, question 4310), and the target box says to lay tinder first and warns when rain falls on an open fire (first draft on main (pull request 750), `docs/questions/q4310-kiln-lighting.md`); Block kept the rain warning as built (question 4311).
- **Lime:** limestone burned in the kiln into quicklime, for lime plaster, limewash and dehairing hides (TerraFirmaCraft's limewater).
  - **First draft on main (pull request 454):** quicklime slakes in water into lime putty, which makes lime mortar, lime plaster and limewash.
    Plaster seals daubed wattle and packed log walls, and a closed room walled mostly in limewash keeps food a little longer and draws fewer raiders (decided by Block, question 2032).
    Hides dehair both ways: soaked in a tub or trough of limewater, or rolled up in lime paste (decided by Block, question 2033).
  - **Brick walls in lime mortar (decided by Block, question 2031, settling question 671), built on the same branch:** with C, a fired brick is laid with one lime mortar as a 0.5 m cell of brick wall that breaks like stone into loose bricks.

## Timber house (the copper age building landmark)

Asked for by Block (2026-12-28), after finding the copper and bronze ages had no landmarks of their own: "pegged frames, plank floors and hinged doors, cut with copper tools".
**Decided (Block, 2026-12-28):** only the new framed walls need copper (a copper chisel); plank floors and doors are made as before, and the house goal asks for a door hung on strap hinges.
**First draft on main (pull request 1074):** three framed wall blocks, the room check, its goal, journal line and guide page ([timber house](../design/timber-house.md); questions 107401 and 107402, [q107400](../questions/q107400-timber-house.md)).
Next: a playtest of the numbers.

