# The intended path from spawn to bronze

Part of the plan in `ROADMAP.md` (asked for by Block, 2026-12-24, from a review of the repository; owner: Block).
This page names the road a player is meant to walk from a new world to a bronze tool, step by step.
For each step it points at the recipes, data and code that make the step work, and says whether the game tells the player about it: a next-step hint, a goal in the Tab panel, a field guide page, a "where it comes from" line, an inspect thought or a journal entry.
A step the game never mentions is marked **No hint**, **No guide page** or **No source** so a playtest can check it first.

It describes how `main` works at commit `a62edbec` (2026-12-24), read from `data/*.json`, the progression scripts and the design files; nothing here was played.
It is a map of what exists, not a decision: the road is one way through the game (the field guide's "Your first day" says the same of its own list), and other orders work where the game allows them.
A gap listed here is a finding, not an approved change: closing one is new scope for Block or Kyle to choose (see "Gaps", last section).
Use it as the base for the playtest check sheets: each phase ends with what a tester can see when it is done.

## How to read it

- **Do:** what the player does, in game words.
- **Made with:** recipe ids (`data/recipes.json`), items (`data/items.json`) and the code or design file that holds the numbers.
- **Told by:** what the game says.
  - *Hint* is a line in the top-right tips box from `ProgressHints` (`scripts/ui/progress_hints.gd`; H hides it).
    The ladder's steps, in order: sticks, digging stick, hammerstone, chert, edge, tinder, drill, fire, timber, hafted, shelter, pottery, copper, charcoal, crucible, mould, casting, tin, furnace, bronze, bronze tools, iron ore, iron bloom, iron tools.
    The hint is for the step after the furthest one reached, and the ladder stops after forged wrought iron.
  - *Goal* is a line under "Current goals" in the Tab panel (`ProgressGoals`): make a stone tool, make a hafted tool, light a fire, keep a fire through the night, build an enclosed shelter, build a Solid shelter, make a water container, make a snare for food, wear warm clothes, fire a clay pot, find copper, make charcoal, cast a copper tool, find tin on a granite moor, smelt tin in a shaft furnace, cast a bronze tool, pull an iron bloom, forge an iron bar or tool.
  - *Guide* is a page in the field guide (G), by its entry id in `data/guide.json`.
  - *Source* is the "where it comes from" line on an item's page (`sources` in `data/guide.json`); an item made by a recipe has that recipe's page instead.
  - *Thought* is what the character remarks on when inspecting something (`data/discovery.json` "thoughts").
  - *Journal* is a line the game writes for the player (`data/discovery.json` "journal").
- **See it done:** what a tester can check.
- **Gap:** what the game doesn't say.

## 0. Spawn

- **Do:** start with nothing but rough fibre clothes; the first day is dry (`Weather.dry_start_share`).
  The old test kit is on the F6 panel and is not part of the road.
- **Told by:** the start tips, a numbered plan for the first night (`StartTips`, Options → Gameplay "Tips at the start"; Block, 2026-12-25) and the guide's "Your first day" (`first_day`), which lists eight steps and a camp storage note.
  The lowest ladder hint (sticks) shows at once.
- **See it done:** the tips box shows the tips, then the sticks hint.

## 1. The first hour: water, sticks, stones, first edges

- **Do:** drink at the stream (hold E), pick up sticks, make a rough digging stick by hand, find a hard cobble (granite, quartzite or basalt) on a bank and strike it on solid rock into a hammerstone (Block, 2026-12-25), find a chert stone, knap sharp flakes and a hand axe, carve a fitted digging stick and an axe haft, peel birch bark.
- **Made with:** `improvised_digging_stick`, `strike_hammerstone`, `sharp_flakes`, `hand_axe`, `basic_digging_stick`, `haft`, `tinder_from_bark`; chert and hammerstone placement in world generation (`WorldGenerator.OUTCROPS`, `BANK_CHERT`; the smoke test checks both are findable); knapping in `docs/design/crafting.md`.
- **Told by:**
  - Hint: sticks, digging_stick, hammerstone, chert (no compass direction, Block question 750), edge.
  - Goal: make a stone tool.
  - Guide: `first_day` (steps 1 to 4), `finding`, `pattern_work`, `knapping_stones`, `tool_forms`, `water`; sources for `round_stone`, `hammerstone`, `chert_nodule`.
  - The craft pick list shows a "Leads to" line under each recipe (`GuideBook.leads_to`).
- **See it done:** the goal "Make a stone tool" ticks; the hint moves on to tinder.
- **Gap:** none found on the page.

## 2. Fire and the first night

- **Do:** peel bark and shred it into tinder, carve a fire drill from two dry sticks, light a fire before dusk, feed it dry wood from dead fallen logs, then cut dry raw timber for a fire that lasts; at night stay by the fire, load it with a whole stack (Shift+right-click), bank the embers once a wooden spade is carried, and sleep beside it on leaf litter or with Z.
- **Made with:** `tinder_from_bark` (and mullein, cotton grass or grass tinder), `fire_drill_sticks`, `fire_drill`; fire numbers in `data/fire.json` and `docs/design/fire.md`; wood burns twice as long, embers last and can be banked, the fire shows its fuel (PR 495, `docs/roadmap/m6-early-game-easing.md`); `Fires.hours_left`.
- **Told by:**
  - Hint: tinder, drill, fire (these say "Before dark" from 15:00), timber, then `night_back`, `night_load` and `night_sleep` from 18:00 to 07:00 once a fire has been lit, and post-shelter `night_shelter_back` / `night_shelter_load` once a shelter is built (at most once a night per line, hidden by H; pull request 1077).
  - Goal: light a fire; keep a fire going through the night.
  - Guide: `first_day` step 8, `fire`, `fire_keeping`, `woodpile`, `day_night`, `temperature`, `fatigue`.
  - Thoughts: `stick_drill`, `tinder`, `tinder_drill`, `drill`, `fire`, `fire_resin`, `fire_stick`.
  - Journal: "First fire".
- **See it done:** the goals "Light a fire" and "Keep a fire going through the night" tick; the journal has "First fire".
- **Gap:** none (post-shelter night lines added in pull request 1077).

## 3. Cordage and the first hafted tool

- **Do:** gather nettle stalks and leave them a day to ret, twist cordage, knap a stone axe head, carve a haft, bind them into a hafted stone axe; fold a bark basket.
- **Made with:** `cordage` (4 nettle stalks; `grass_twine` is quicker but weaker), `axe_head`, `haft`, `hafted_stone_axe`, `bark_basket`; retting times in `docs/design/drying-and-curing.md`; hafting in `docs/roadmap/tool-heads-materials-hafting.md`.
- **Told by:**
  - Hint: `hafted` in four parts (cordage, head, haft, binding), each hidden with H on its own; it is not skipped by a shelter or a fired pot first (night-3 path review, 2026-12-24).
  - Goal: make a hafted tool.
  - Guide: `first_day` steps 5 and 6, `cordage`, `tool_forms`; source for `nettle_stalks`.
- **See it done:** the goal "Make a hafted tool" ticks.
- **Gap:** none found on the page. Whether a player starts the nettles early enough (the guide says "start the nettles early") is a playtest question.

## 4. Shelter

- **Do:** cut poles and withies, weave a wattle panel, stand it, cover it (boughs, thatch tied with rushes, bark), close every side with a hurdle door, gather leaf litter to sleep on.
- **Made with:** `wattle_panel`, `pole_upright`, `thatch_bundle` and its variants, `hurdle_door`, `bark_panel`, boughs (`Boughs`), `brush_wall`; room evaluation and shelter classes in `docs/design/shelters-cellars-smokehouses.md`; the simplified building steps in `docs/roadmap/building-simplification.md`.
- **Told by:**
  - Hint: `shelter` in four parts (poles, wattle, covering, close the room).
  - Goal: build an enclosed shelter.
  - Guide: `first_shelters`, `building`, `walls`, `roofs`, `shelter`; source for `leaf_litter`.
  - Journal: "First time in a real shelter".
- **See it done:** the goal "Build an enclosed shelter" ticks; the Tab panel's Surroundings reads a closed room.
- **Gap:** the night-3 success criterion (a hafted tool, a fire that keeps going and an enclosed shelter by night 3) has not been played through uncoached; STATUS.md lists it as proposed (Codex's open question 3024).
  The smoke test plays it by script from an empty inventory (`tests/smoke_night3_run.gd`, pull request 880), which shows the road works but not that a new player finds it.
  A second step plays it with hunger, thirst, cold and the weather on, to nightfall on day 3 (`tests/smoke_night3_survive.gd`, pull request 892; Block, question 88001).

## 5. Food, water and carrying

- **Do:** pick greens and dig roots, gather shellfish and eggs, set a snare, cook on the fire, make a bark water container and a lidded bark box, keep stock in order.
- **Made with:** `snare`, `bark_container`, `bark_box`, `bark_bowl`, `bark_basket`; food values in `data/survival.json`; spoilage in `docs/design/spoilage-and-health.md`; camp storage in `docs/roadmap/storage-and-carrying.md`.
- **Told by:** Guide `first_day` step 7 and "Camp storage", `wild_plants`, `wild_foods`, `traps`, `food`, `spoilage`, `storage`, `boiling`; survival warnings and the single recovery reminder (PR 551 and 559, per STATUS.md); crosshair box lines for storage (`StorageHints`).
- **See it done:** the hunger and thirst meters recover; a tester can say what they would do next without being told.
- **No hint:** food and water have no step on the ladder and no goal; they are carried by the guide and the survival warnings only.

## 6. Hides and clothing

- **Do:** skin a kill, scrape the pelt, dry it into rawhide or brain-tan and smoke it, make clothes when the cold badge shows.
- **Made with:** `scraper`, the `brain_tan_*` recipes, `rawhide_bag`, drying racks, hare cloak and other clothes (`docs/design/hide-work-and-clothing.md`); the soaking jar for oak-bark tanning (`docs/design/soaking-jars.md`).
- **Told by:**
  - Hint: `pelt_hint` once a fire is lit (scrape, tan or dry, smoke; each hidden with H), `cold_hint` once a shelter is built and the Losing heat badge shows with no warm clothes worn (Block, questions 4531 and 4532).
  - Guide: `hide_work`, `clothing`, `butchery`, `soaking_jars`; sources for `brains` and `leather`.
  - Thought: `carcass`.
- **See it done:** a worn piece of fur or leather clothing; the cold badge goes.
- **No goal:** hides and clothes are not on the goals list.

## 7. Pottery

- **Do:** dig clay with a good digging stick, lay it with Shift+right-click, coil and smooth a pot, let it dry out of the rain, pit-fire it under a fire, let the pit cool before lifting it out.
- **Made with:** `unfired_pot`, `unfired_bowl`, `unfired_jar` (kind `coil`); numbers in `data/fire.json` "pottery"; `docs/design/pottery.md` and `docs/roadmap/m8-copper-bridge.md` ("Pottery and pit firing").
- **Told by:**
  - Hint: `pottery` (comes after the shelter; done by carrying any fired pot, bowl, jar, lid, lamp, potsherd, grog, fireclay, crucible greenware or fireclay pot).
  - Goal: fire a clay pot.
  - Guide: `pottery`, `fireclay`; source for `clay` ("Loosen clay with a good digging stick") and `clay_pot`.
  - Thoughts: `clay_block`, `clay_pot_sherds`, `potsherd`.
- **See it done:** the goal "Fire a clay pot" ticks.
- **Gap:** none (the pottery hint names pond and stream beds as the clay source since pull request 1077).

## 8. Charcoal, grog, fireclay and the crucible

- **Do:** stack a woodpile, heap earth on it, light it, open it after it cools; grind potsherds into grog in a mortar; knead 2 clay with 1 grog into fireclay; coil a crucible, dry it and pit-fire it.
- **Made with:** `Charcoal` (`data/fire.json` "charcoal_clamp"; a mound fails only when made wrong, Block question 283), `mortar_stone`, `break_clay_pot` (potsherds), `fireclay`, `unfired_crucible`; `docs/design/copper-working.md`.
- **Told by:**
  - Hint: `charcoal`, then `crucible` (it first asks for potsherds, grog or fireclay).
  - Goal: make charcoal.
  - Guide: `charcoal_clamp`, `fireclay`, `pottery`; sources for `charcoal`, `grog`, `potsherd`, `crucible`, `mortar_stone`.
  - Thoughts: `charcoal`, `crucible`.
  - Journal: "Lit a charcoal mound".
  - Old work sites: a fallen-in charcoal mound and a ruined kiln can be found and are written in the journal with a link to the guide page.
- **See it done:** the goal "Make charcoal" ticks; a fired crucible is in the pack.

## 9. Finding and preparing copper

- **Do:** carve a panning dish and pan stream gravel for green grains (or find native copper), follow the colour upstream, mine copper ore with an antler pick or a stone maul, crush it on a crushing stone, pick out and wash the grains, optionally cold-hammer native copper.
- **Made with:** `panning_dish`, `antler_pick`, `stone_maul`, `crushing_stone`, `Panning` and `Sluices` (`data/metal.json` "placer" and "panning"); mining in `docs/design/mining.md`; copper is fairly common (Block question 281).
- **Told by:**
  - Hint: `copper` (a panning dish hint, then a pan-and-follow-upstream hint).
  - Goal: find copper.
  - Guide: `panning`, `mining`, `cold_hammering`, `wider_land`; sources for `malachite_grains`, `copper_ore`, `crushed_ore`, `picked_ore`, `native_copper`.
  - Thoughts: `copper_ore`, `malachite`, `native_copper`.
- **See it done:** the goal "Find copper" ticks; ore or grains in the pack.

## 10. Smelting and the first copper casting

- **Do:** set the crucible in a deep bed of charcoal, load ore or native copper, watch its glow, carve a mould from a sandstone slab (or shape one in clay and fire it), carry tongs, pour, then hammer the edge hard, grind and haft.
- **Made with:** `Smelting` (`data/metal.json` "smelting"), moulds `axe_mould`, `chisel_mould`, `knife_mould`, `hoe_mould`, `pick_mould`, `adze_mould`, `tong_jaws_mould` and their clay forms, `copper_axe`, `copper_chisel`, `copper_knife`, `copper_hoe`, `copper_pick`, `copper_adze`, `copper_tongs`, `leather_bellows` (optional: they only speed copper up, Block question 650), `tongs` (wooden tongs char fast); the end-to-end check is smoke step `smoke_copper_path`.
- **Told by:**
  - Hint: `mould`, then `casting` (moves on to `tin`).
  - Goal: cast a copper tool.
  - Guide: `smelting`, `furnaces`, `cold_hammering`; sources for `cast_axe_head`, `cast_chisel`, `cast_knife_blade`, `cast_hoe_blade`, `cast_pick_head`.
  - Thought: `cast_head`.
  - Journal: "Poured a first casting" (pull request 840).
  - The crosshair box gives the crucible's glow and the fire's degrees (`FireHeat`).
- **See it done:** the goal "Cast a copper tool" ticks; a hafted copper axe is in the pack.

## 11. The updraft kiln (a side branch, not needed for bronze)

- **Do:** build a kiln from 12 fireclay bricks round a cold fire pit, daub the joints, load pots or limestone, fire it, let it cool.
- **Made with:** `unfired_fireclay_brick`, `Kiln`, `docs/design/kiln-and-lime.md`; the kiln fires pots hard with fewer cracks and burns limestone into lime.
- **Told by:** Guide `kiln`, `fireclay`; journal "Built an updraft kiln"; an old kiln ring found in the world.
- **No hint:** and no goal, which is fine for a side branch; nothing on the road to bronze needs it.

## 12. Tin

- **Do:** travel to a granite moor (one or two in the whole land, none near the first camp), pan the streams that cross it for heavy black tin sand or set a sluice, carry two handfuls of tin sand and swirl the dish in any water to wash it down to tin stone, build the bowl and shaft furnace, smelt the tin stone in it with charcoal and the bellows, and break out the tin ingots.
- **Made with:** the moor (`docs/design/granite-moor.md`, `Geology.domes`); `Panning` tin (`data/metal.json` panning "tin": `tin_sand`, two handfuls wash down to one `tin_stone`), `unfired_furnace_lining`, `unfired_tuyere`, `unfired_furnace_shaft` (each pit-fired), `leather_bellows` or `pot_bellows` (the shaft only reaches heat while the bellows work), `ShaftFurnace` (`data/metal.json` "shaft_furnace" "tin": five stones make one 0.5 kg `tin_cake`); a shaft holds one metal at a time; tin is kept only for bronze (Block question 2516).
  Checks: smoke steps `smoke_tin_smelting` and `smoke_moor_gives`.
- **Told by:**
  - Hint: `tin` (granite moor, panning black sand; changes once `tin_sand` is carried), `furnace` (changes once lining, tuyere and shaft are carried; pull request 840).
  - Goal: find tin on a granite moor; smelt tin in a shaft furnace (pull request 840).
  - Guide: `granite_moor` (its Tin paragraph), `panning`, `furnaces` (the bowl furnace, tuyere, shaft furnace, opening it, and Tin), `smelting`, plus pointers from `finding`, `wider_land` and `progression` (pull request 840).
  - Sources: `tin_sand`, `tin_stone`, `tin_cake`, `furnace_lining`, `furnace_shaft`, `tuyere`.
  - Thoughts: `heather`, `tin_sand`, `tin_stone`, `furnace_parts`, `tin_ingot` (pull request 840).
  - Journal: "Smelted tin in a shaft furnace" (pull request 840).
  - Crosshair box: the sluice line "Wash a panful of black tin sand" (`SluiceHints`), and the furnace's inspect text (`Furnace.describe`, `ShaftFurnace.describe`).
- **See it done:** `tin_cake` in the pack.

## 13. Bronze

- **Do:** bake a large crucible if casting more than a little, melt copper and tin together (best near 1 part tin to 9 of copper, which is nine copper ingots to one tin ingot or a piece of tin to every two copper ingots), read the crucible's description of the mix, pour at a good heat and cast with any copper mould.
- **Made with:** `Smelting` alloy (`data/metal.json` smelting `alloy`, `tin_q` curve best from 8 to 12% tin, `q_mult` 1.1), `tin_pieces` (cut an ingot into five with a blade), `unfired_large_crucible` (holds 5 kg), the existing moulds; every copper mould casts bronze and keeps its item, named by `by_material` ("Bronze flat axe", "Bronze-jawed tongs"); a bronze pick breaks sound granite (Block question 3462).
  Checks: smoke steps `smoke_bronze` and `smoke_bronze_chain`.
- **Told by:**
  - Hint: `bronze` (1 part tin to 9 of copper; pull request 840).
  - Goal: cast a bronze tool (pull request 840).
  - Guide: `furnaces` (its Bronze paragraph), `smelting` (the pick line), `progression` ("Tin and bronze"); the crucible's own inspect text names the mix; tin's source lines.
  - Thoughts: `tin_ingot`, `large_crucible` (pull request 840).
  - Journal: "Poured the first bronze" (pull request 840).

## 14. The bronze toolset

- **Do:** (in the order Block asked for, 2026-12-23 and 2026-12-24)
  1. Cast a metal hammer head in `hammer_mould`, harden its face, grind and haft it; forge ingots into bars, sheet and wire hot on a stone anvil beside a fire; whet bronze edges with a sandstone whetstone held in the off hand.
  2. Pour bronze into the `ingot_mould`; cast the sickle blade in `sickle_mould` and make the bronze sickle; cut a bronze sheet into a saw.
  3. Make a two-piece socketed-axe mould, bake clay cores (one is used up each pour), carve a knee haft and lash the cast head to it.
  4. Make pot bellows (hold E to pump; a steadier and hotter blast than hand bellows).
  5. Forge riveted smith's tongs, which halve the blows of a hot forging stage and lift the large crucible; control the pour heat and skim the dross.
- **Made with:** `copper_hammer`, `forge_copper_bar`, `forge_copper_sheet`, `forge_copper_wire`, `whetstone`, `ingot_mould`, `bronze_sickle`, `bronze_saw`, `socket_axe_mould`, `unfired_clay_core`, `knee_haft`, `socketed_axe`, `pot_bellows`, `smith_tongs`; `MetalHammer`, `Whetting`, `PotBellows`, `SmithTongs`, `MeltControl`, `HoeEdge` (the bronze hoe tills faster and wears slower); design in `docs/design/copper-working.md`, plan in `docs/roadmap/m8-copper-bridge.md`.
- **Told by:**
  - Hint: `bronze_tools` (metal hammer, anvil forging, whetstone, sickle, saw and socketed axe; pull request 840).
  - Guide: `bronze_working`, `bronze_stock_tools`, `socketed_axes`, `pot_bellows`, `careful_pour`, `progression` ("Tin and bronze"); item sources for `cast_hammer_head`, `cast_sickle_blade`, `clay_core`, `cast_socketed_axe_head`, `copper_bar`, `copper_sheet`, `copper_rivets`; recipe pages for the rest.
- **Open:** the hand-cranked wooden fan moved to the iron age and pot bellows stand in for it (Block, question 3970).
- **See it done:** a bronze socketed axe or sickle in the pack.

## 15. Iron

- **Do:** (after bronze; Block, 2026-12-28) gather iron ore — bog iron under wet peat in a fen, or hematite or limonite from the ironstone bed in shale and slate — optionally roast it in an open fire, build a clay bloomery with straw-tempered clay and a fired tuyere, dry it, smelt ore on charcoal with the bellows and air band set right, break the front open and pull out the iron bloom, then build a raised stone or brick forge hearth with a blower and an anvil, and beat the bloom hot into iron bars and iron tools.
- **Made with:** `bog_iron_ore`, `hematite_ore`, `limonite_ore`, `roasted_bog_iron`, `roasted_hematite`, `roasted_limonite`, `straw_clay`, `iron_bloom`, `consolidate_bloom`, `forge_iron_*`, `iron_hinge_straps`, `iron_anvil`, `stone_anvil`, `fan_blower`, `iron_fan`; `Bloomery`, `OreRoasting`, `Forge`, `Anvils`, `IronHeat`, `Machines` (kind `fan`, trip hammer on iron); iron stock and tools reuse copper item ids with material `wrought_iron` (`by_material`).
  Design in `docs/design/bloomery.md` and `docs/design/forge.md`; checks in `smoke_bloomery`, `smoke_iron_hints`.
- **Told by:**
  - Hint: `iron_ore` (shale/slate beds and bog iron in fens), `iron_bloom` (clay bloomery, charcoal and roasting; changes once roasted ore is carried), `iron_tools` (anvil beside a blown forge for iron bars and tools).
  - Goal: pull an iron bloom; forge an iron bar or tool.
  - Guide: `bog_iron`, `slate_and_iron_ore`, `bloomery`, `forge`, `progression` ("Iron"); item sources for `bog_iron_ore`, `roasted_bog_iron`, `hematite_ore`, `limonite_ore`, `roasted_hematite`, `roasted_limonite`, `straw_clay`, `iron_bloom`.
  - Thoughts: `hematite_ore`, `limonite_ore`, `bog_iron_ore`.
  - Journal: "Built a bloomery", "Pulled the first iron bloom", "Built a forge hearth".
- **See it done:** an iron bloom pulled, then a wrought iron bar or tool forged (not a copper or bronze one sharing the same item id); both iron goals tick.
- **Gap:** `iron_bloom`, roasted ores and worked wrought iron items have no inspect thoughts yet (not added here while pull request 1023 edits `data/discovery.json`).
  The bronze-to-iron gate itself is still being designed separately (Block, 2026-12-28).

## Gaps

These are what the page found; each is a proposal until Block or Kyle choose it.
They come from reading the code and data, and none was seen in a playtest.

Status (2026-12-28): gaps 1 to 4 are built on main (pull request 840): the ladder goes on to tin, the shaft furnace, bronze and the smith's tools, the goals list gains the bronze goals, tin and the furnace parts have inspect thoughts, the journal notes the first casting, first tin and first bronze, and the guide points to the moor from `finding`, `wider_land` and `progression`.
Gap 5 is built for goals only (a water container, a snare, warm clothes), with no new hint line.
Phase notes 12 to 14 above were updated to match `main`, and phase 15 (Iron) adds the iron hints, goals and `progression` guide paragraph (T-0231).

1. **The ladder and goals end at the first copper casting.**
   Nothing hints at tin, the moor, the shaft furnace, bronze or the bronze tools, and the goals list has nothing after "Cast a copper tool".
   `ProgressHints.next_step` returns an empty string once `casting` is done.
2. **Nothing sends the player to the granite moor.**
   There is no hint, inspect thought, journal line or `finding` / `wider_land` / `progression` text pointing at it, and the moor is far from the start.
   Tin is a gate: without it there is no bronze.
3. **No inspect thoughts past copper.**
   `data/discovery.json` has thoughts for copper ore, malachite, native copper, charcoal, the crucible and cast heads, and none for tin sand, tin stone, tin ingots, the furnace parts, bronze or the smith's tools.
4. **No journal lines for the later steps.**
   The journal has "Lit a charcoal mound" and "Built an updraft kiln", but none for a first casting, first tin or first bronze.
5. **Food, water and hides have no ladder step and no goal.**
   They rely on the guide, the first-day tips and the survival warnings; the pelt and cold-clothes hints are the only hide lines.
6. **The pottery hint doesn't say where clay is.**
   Built in pull request 1077: the hint now says clay is dug at a pond or stream bed.
7. **The night lines end when a shelter is built.**
   Built in pull request 1077: post-shelter `night_shelter_back` and `night_shelter_load` show at most once a night per line, hidden by H.
8. **The night-3 criterion hasn't been played uncoached.**
   It is a proposed checkpoint in STATUS.md, with Codex's question 3024.
   A scripted run in the smoke test now plays it from nothing (pull request 880); the uncoached playtest is still to be held.
9. **No inspect thoughts for roasted iron ores, the iron bloom or worked iron items.**
   `data/discovery.json` has thoughts for `hematite_ore`, `limonite_ore` and `bog_iron_ore`, and none for `roasted_hematite`, `roasted_limonite`, `roasted_bog_iron`, `iron_bloom` or worked wrought iron items.
   Skipped while pull request 1023 edits `data/discovery.json`.

What a playtest of this path should record, per phase: the time it took, whether the tester knew the next step without being told, which hint or guide page they used, and where they stopped.
Phases 1 to 4 are the night-3 criterion; phases 7 to 10 are the existing copper end-to-end check run by hand; phases 12 to 14 have never been walked by a player from a fresh seed, and phase 12 needs the moor to exist near enough to reach.

## Keeping this page true

- When a hint, goal, guide page or recipe on the path changes, change its line here in the same pull request.
- Status words follow `CLAUDE.md`: this page says "on `main`" only for what has merged.
- It records no decisions; those stay in the plan files it links to.
