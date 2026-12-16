# Roadmap

This file holds the full plan: the vision, the tool stages, every milestone (built so far and planned), the features waiting for a milestone, and the decisions still open. `REPORT.md` covers only the current milestone. `CLAUDE.md` describes the current design and lists the few things that must not change.

When a milestone ends or a decision is made, update this file in the same branch. `CLAUDE.md` tells every Claude Code session to plan from this file, to ask about the open questions instead of answering them, to record here every plan and direction that anyone working on the game gives, and to change the plan only in a reviewed pull request.

## Vision

A hardcore, realism-focused survival crafting game. You start with nothing in an early-spring wilderness and work your way from the Stone Age through copper, bronze and iron to early industry. It draws on Vintage Story, TerraFirmaCraft and Create.

Pillars:

- **A world you can take apart.** 1 m voxel blocks split into 2×2×2 cells of 0.5 m. Digging takes two steps: loosen or break the ground, then scoop it up. Loose material slumps. Trees are felled by technique.
- **Materials matter.** Every item has a material, a condition (green or seasoned, fresh or retted, sound or flawed) and a quality. Quality flows from the parts into what you make, and better tools work faster and last longer.
  - Wood species fall into groups (hardwood and softwood), and wood comes in four conditions: green, seasoned, deadwood and punky. Group and condition affect tool durability, flexibility, fire behaviour, charcoal yield and quality, and structural strength. The groups and conditions are built (M1, as trait multipliers in `data/materials.json`); fire (M4), charcoal (M8) and beams (supports in M5 buildings and M8 mines) will use them.
  - Poor materials work for most purposes, with clear penalties.
- **Quality comes from the parts and the process (built in M1, extended in M3 and M3.1).** A crafted item's quality is the weighted mean of its parts, capped at the weakest part + 20. Process modifiers stack and are clamped to 0.6–1.1: the work surface, mistakes, flaws left inside the outline (M3.1), the tool's quality, the crafter's skill (M3.1), and the crafter's fatigue, cold, thirst and hunger (M3). Material enters through the parts, and the tool stage sets the ceiling (40 / 70 / 100).
- **Every hidden value can be read.** Moisture, dryness, quality, cleanliness and any other hidden value must have a way for the player to observe it.
- **Survival is physical.** Cold, hunger, thirst and fatigue push you to build fire and shelter, and to plan ahead.
- **Progress through technology, not levels.** Each age unlocks through processes: firing, smelting, alloying, airflow and, later, mechanical power.
- **Solo first, co-op ready.** Every change goes through one authority, so co-op can be added without a rewrite.

Rules for tools, across every stage (see "Tool stages" below):

- Most early tools work at the 0.5 m cell scale. The exception is the wooden spade, which cuts whole blocks of soft soil (sod and dirt). Whole blocks of hard material and fast bulk removal come with metal tools.
- Material quality (species, moisture, processing) and crafting care affect durability and performance at every stage. Poor materials still work, but worse.
- Wooden tools stay useful in niches after metal arrives.
- Each stage eases survival enough to try the next scale of project, but never removes the underlying needs.

Platform: Godot 4.8 stable, pure GDScript. Minimum spec: an RTX 2060 with 16 GB RAM.

## Tool stages

The plan for how tools grow from the first stick to iron. Stages 0 to 2 are the game's quality stages: Improvised (quality up to 40), Basic (up to 70) and Refined (up to 100). Stages 3 to 5 come with the copper bridge (M8) and the later ages. The conflicts between this plan and the rest of the roadmap are all decided, and recorded here.

**Decided by Block:** the wooden spade keeps cutting whole sod and dirt blocks, as built in M0.2. This list was brainstormed before the spade was built, and the built game wins.

**Decided by Block:** sharp flakes stay as built. They are struck from a chert nodule with a hammerstone; there are no naturally sharp stones to pick up. Striking a flake is quick and teaches knapping in the first hour.

**Decided by Block:** hammers keep the plan, plus cold-hammering. Stage 3 (early copper, M8) has no metal hammers: stone and wooden hammers do the work, the hammerstone for metal and wooden mallets for woodwork and driving chisels. Casting comes first. New in Stage 3 is cold-hammering: copper edges can be hardened or shaped by hammering them with a hammerstone. Metal hammers, and real forging, still come with bronze (Stage 4).

### Stage 0: Improvised (from the start, quality up to 40)

- **Tools:** sticks and branches (a digging stick, a club); unmodified stones (a hammerstone); a sharp flake struck from a nodule and used in the hand; basic cordage (withies, grass or cattail-leaf twine).
- **How they're made:** by hand or on the ground, with little shaping. They break often, work slowly and waste material.
- **What they open up:** gathering, shelter framing, slow soil loosening, and the first night if fire and cover come first.
- **Pressure:** broken tools and slow work make any long job costly.

### Stage 1: Basic worked (first day or two, quality up to 70)

- **Tools:** a whittled digging stick and spear (pointed, bark off), knapped flakes, simple scrapers and choppers, better cordage (nettle fibre, inner-bark cord, spruce-root lashing).
- **How they're made:** on a simple surface (a log, a flat rock) by whittling and knapping. Tool quality starts to matter: speed, durability, waste.
- **What they open up:** faster digging and woodwork; first hunting, butchery, hide scraping and rawhide (see "Hide work" below); better temporary shelters; the base for hafting; the first farming (see "Farming and husbandry" below).
- **Pressure eased:** the player moves from constant tool worry to short-term stability.

### Stage 2: Refined (late Stone Age, quality up to 100)

- **Tools:** shaped digging sticks and spears, early wooden hoes, refined blades, points and scrapers, hafted tools (a stone head, a wooden handle, cordage or resin), sinew and rawhide cordage, better wooden mallets.
- **How they're made:** multi-step shaping, careful knapping and hafting. Material choice and condition (dry or green, species) matter a lot. Fire hardens some wooden pieces.
- **What they open up:** efficient early tools, tanned leather, better containers, solid semi-permanent shelters, ground cleared with a wooden hoe. Cell-by-cell harvesting stays the default.
- **Leads to:** pottery and fireclay.

### Stage 3: Early copper (M8)

- **Tools:** hafted copper-edged axes, adzes, knives, chisels, hoes and basic picks; better scrapers and leather tools; the first metal tongs. Stone and wooden hammers still do most of the work: the hammerstone for metal, wooden mallets for woodwork and driving chisels. Cold-hammering with a hammerstone hardens or shapes copper edges.
- **Needs:** charcoal (a pit), fireclay crucibles, basic bellows (leather and wood), ore concentration (panning, a sluice) and smelting (a pit or a crucible). Casting comes first; real forging waits for metal hammers. Intermittent pumping is enough.
- **What it opens up:** the first practical full-block tools for hard material, and bulk tools; faster woodwork, leather work and building, longer tool life, larger shelters, larger plots and faster clearing, surplus and winter preparation.

### Stage 4: Improved copper and early bronze (Later ages: Bronze)

- **Tools:** alloy edges, specialised harvesting tools, better hoes, metal hammers (forging becomes practical), better tongs and bellows, early belt-driven blowers, finer cutting tools.
- **Needs:** more controlled smelting, and the first forging.
- **What it opens up:** efficient bulk collection, better clothing, containers and structures, steady metal production, simple mechanisms.

### Stage 5: Iron and beyond (Later ages: Iron)

- **Tools:** iron and steel tools that hold an edge far longer; specialised tools for mining, forestry, farming and building. Metal hammers are needed for proper forging. Powered blowers (metal bearings, better power transfer).
- **Needs:** a bloomery first, then larger furnaces, with tighter airflow and heat balance.
- **What it opens up:** large-scale building, land clearing, larger-scale farming (an ard or plough with draft animals, fertilizing at scale, irrigation) and industrial precursors. Metal makes kinetics and automation worth building. Later come machine tools and steam, on the same material-quality and hands-on rules.

### Cordage (decided by Block)

Cordage comes in several realistic forms. Some need more tooling, and they serve different purposes.

- **One item for general binding.** "Cordage" stays one item, with a material part: nettle, inner bark, withy, grass, sinew or rawhide. Each is scored on the binding role by the existing material and quality rules, so recipes such as the hafted axe accept any cordage.
- **A separate item only where a use needs a specific kind,** for example a bowstring, a net, or root lashing for stitching bark.

The forms, by tool stage:

- **Stage 0, by hand:**
  - **Withies:** twisted green willow or hazel shoots. Heavy, stiff shelter lashing.
  - **Grass or cattail-leaf twine:** quick to make, weak, and rots fast.
- **Stage 1:**
  - **Nettle fibre** (as built: by hand, after retting): general binding, fishing line and nets.
  - **Inner-bark cord:** basswood (linden) or willow bark, stripped with a sharp flake, then soaked or retted. Strong rope and baskets.
  - **Spruce-root lashing:** dug up and split with a flake. Stitching bark containers.
- **With hunting and hide work:**
  - **Sinew** (Stage 2): needs butchery and a scraper; it shrinks tight as it dries. Hafting and bowstrings.
  - **Rawhide thong** (Stages 1–2): cut from a scraped and dried hide (see "Hide work" below). Heavy lashing and hafting.

- **Plant fibres added by Block:** dogbane or milkweed (Stages 1–2), the strongest plant cordage; wild flax (Stages 1–2), retted like nettle, which later gives linen (see "More wild plants" under M4).

Where they go: grass twine comes in M4 with tall grass (asked for by Block). Withies, cattail-leaf twine and inner-bark cord are on the Stone Age "not yet placed" list. Spruce-root lashing comes in M4, to stitch birch-bark water containers (decided by Block). Sinew and rawhide go with fish and small game and their hide work, in M4.1.

### Farming and husbandry (decided by Block)

Farming and husbandry begin in the Stone Age, start simple, and grow with technology as the player advances.

- **At every stage:** soil varies in hardness and base nutrients; each crop has its own water needs; weather and season affect crops (weather and seasons are deferred; see "Deferred features").
- **Seasons (decided by Block):** crops grow all year for now, but the farming code has a hook that seasons can use later.
- **Crop hydration (decided by Block):** it belongs to crops, not to the Iron Age. Each crop has its own water needs from the first Stone Age plots on. Irrigation stays with Iron, as a way to water larger fields. Soil moisture depends on the nearest water source and the soil type, and carried water and rain water crops too. Aqueducts and pipes come later.
- **Soil fertility (decided by Block):** crops use up soil fertility; fertilizer puts it back. Leaving a plot fallow and rotating crops are real choices.
- **Stages 1–2 (Stone Age):**
  - Tend and replant wild patches: roots, tubers and seed from foraged plants. This builds on M4 foraging and regrowth.
  - Clear and loosen ground with a digging stick, then an early wooden hoe.
  - Crops grow over game days.
  - Simple soil traits: moisture and fertility.
  - **Simple fertilizer (decided by Block):** ash cleared from fire pits with the wooden spade (see "Fire pit and ash" under M4); manure once husbandry exists; compost that breaks down over game time, like retting.
  - Simple pens of stakes and withies.
- **Husbandry** starts once animals exist: capturing and penning small animals, after fish and small game. It needs animal AI. Its long-term reason is a sustainable supply of leather, dairy, eggs, wool and fat, where wild game runs out. Enclosure quality, feed and care matter.
- **Copper and bronze (Stages 3–4):** better hoes and cutting tools, larger plots, faster clearing.
- **Iron and later (Stage 5 on):** an ard or plough (with draft animals), fertilizing at scale, irrigation, larger-scale farming.

Where they go: Stone Age farming and husbandry are on the Stone Age "not yet placed" list (farming after M4's foraging and regrowth; husbandry after fish and small game in M4.1). Copper hoes are among M8's first copper tools. The bronze and iron steps are under "Later ages".

### Hide work (decided by Block)

All hide work is Stone Age and comes with small game. Scraping, rawhide and leather all arrive in the Stone Age; M8 only uses the leather for the bellows.

- **Scraping (fleshing), Stage 1:** clean a fresh hide with a stone scraper.
- **Rawhide, Stages 1–2:** dry the scraped hide. Stiff and strong; gives rawhide thong cordage.
- **Leather, Stage 2:** soften and tan the hide (for example brain tanning and smoking over a fire), for soft, airtight leather.
- **Hide containers** for hot-stone boiling (and hide-lined pits; see "Boiling" under M4 Fire).
- **Basic hide and fur clothing (decided by Block):** a few items, such as a fur cloak, hide foot wraps and mitts. Each lowers the comfortable temperature through M3's existing comfort hook (`Survival.comfort_c`, which wetness and sleep already adjust). The full clothing system stays deferred (see "Clothing" under "Deferred features").
  - **Wear slots (decided by Block):** hat, face or scarf, shirt, jacket or cloak, belt, pants, gloves, shoes or boots, and the backpack (the container worn on the back, as now). Mitts go in the gloves slot.
  - **Making it (decided by Block):** quality depends on the materials. Most cordage works for tying or lacing it, and proper stitching is ideal.
  - **Wet fur (decided by Block):** untreated fur keeps you less warm when it's wet. It dries fastest hung by a fire, slower worn by a fire, and slowest worn with no fire. Fur is treated to shed water with realistic methods such as wax or oils; getting those needs another mechanic, which is still open (see "Open questions").

Where it goes, basic hide and fur clothing included: with fish and small game, in M4.1 (decided by Block). It needs animals, and smoking needs fire.

### Spoilage and preservation (decided by Block)

Simple spoilage comes in the Stone Age, with preservation right after it.

- **Spoilage:** food spoils over game days.
  - **Rate (decided by Block):** warmth and direct sunlight both make food spoil faster; cold slows it.
  - **Stacks (decided by Block):** food of close freshness stacks on its own; bigger differences go in separate stacks, but you can still stack them by hand. Combining always averages the spoil times.
  - **Spoiled food (decided by Block):** it becomes a rotten item, which can go into compost; other uses may come later. Boiling makes partly spoiled food usable, at lower quality (see "Boiling" under M4 Fire).
- **Preservation, in the same stretch:**
  - A drying rack (moved here from the "not yet placed" list).
  - Smoking food over a campfire, with racks and suitable fuel (moved here from the deferred "Storage and preservation" entry). It needs M4 fire.
- **Later:** cellars come with M5 building (see "M5: Building"). Cleanliness and dedicated smokehouses stay deferred (see "Deferred features").

Where it goes (decided by Block): spoilage comes with food, so it arrives with M4 foraging, before M5's cellars, which need it. Preservation follows right after it.

## Status

| Milestone | What | Status |
|---|---|---|
| M0 – M0.2.1 | Voxel technical spike | First draft built |
| M1 – M1.2 | Data foundation, inventory, durability, HUD | First draft built |
| M2 | Gathering, crafting framework, tool stages, curing | First draft built |
| M3 | Survival meters, wetness, death and respawn | First draft built |
| M3.1 | Crafting depth: flaws, outline placement, risk preview, salvage, staged assembly, repair, skill | First draft built |
| M3.2 | Display units: metric or US (asked for by Kyle) | First draft built |
| M4 | Fire and foraging | Fire: first draft built. Tall grass (asked for by Block): first draft built (latest). The rest of fire, plant foraging and spoilage: planned |
| M4.1 | Fish and small game (decided by Block) | Planned |
| M5 | Building, with shelter, new block types and lighting (decided by Block) | Planned |
| M6 | Stone Age playtest and tuning | Planned |
| M7 | Co-op | Planned |
| M8 | Copper bridge | Planned |
| Later | Bronze, iron, kinetics, industry | Not started |
| Art | Block and item textures (decided by Block; see "Art and textures") | Every block, standing tree (bark, leaves and needles, varied natural shapes) and nettle textured, plus one item icon. Logs, stumps, items on the ground and the rest of the icons: planned |

"First draft built" means a basic version is in the game, not that it is finished. Every system built so far is a draft that will be updated as development continues.

Milestones M4 to M8 are a proposal: their order and grouping can still change.

## Built so far (first drafts)

These are basic first versions. Any of their mechanics may be updated as the game progresses. Only what would break the game or is certain to cause conflicts stays fixed (see "Leave alone" in `CLAUDE.md`).

- **M0, technical spike.** A custom sparse voxel world in GDScript (no voxel module): 256×64×256 blocks in 16³ chunks, threaded meshing, harvesting, trees as entities, saves and a benchmark. The go/no-go result was go.
- **M0.1, first playtest fixes.** 0.5 m cells (2×2×2 per block), per-cell hit damage with faster tool timings (this is how per-tool cell removal is built: each tool's damage per swing is tuned in `data/items.json`, against each material's toughness, which is still a table in code), placeholder swing, particles and sounds, technique tree felling (notch, then back cut), and a 1 m jump.
- **M0.2, two-step digging.** Loosen or break, then collect by hand or spade. Loose material slumps at about 45°. Digging cell by cell takes 1.05–1.13× as long as cutting the whole block. The worker threads no longer contend (static functions and packed arrays only).
- **M0.2.1, debugger finding.** The attached Godot debugger runs worker threads one at a time, so `run_without_debugger.bat` was added for real numbers.
- **M1, data foundation.** Materials, traits, conditions and roles in JSON. The quality rule: a weighted mean capped at the weakest part + 20, modifiers clamped to 0.6–1.1, stage ceilings 40 / 70 / 100, tiers Poor to Fine. Item definitions, a slot inventory, the inventory panel (I) and the debug spawn panel (F6).
- **M1.1, carrying.** Weight no longer caps what you carry; it only slows you. Container size is the main limit.
- **M1.2, hotbar and HUD.** A 6-slot hotbar plus a container worn on the back. Blocks stack to 16 and cells to 64. Tools wear with use, and durability scales with quality. A new, clearer HUD. `CLAUDE.md` and the smoke-test CI gate were added.
- **M2, gathering and crafting.** A new game starts empty-handed (the test kit is on F6).
  - Gathering: sticks under trees, hammerstones by streams, chert nodules on outcrops, nettle patches, birch bark, crown sticks from felled trees, and raw timber cut from logs (first built as "billets").
  - Raw timber (decided by Block after M3.1): it replaces the billet. Felling still leaves a log; cutting the log gives raw timber. Raw timber is worked into tools and crafting items (everything billets were used for), or split into firewood (M4; see "Firewood" under M4 Fire). The item ID stays `billet`, so recipes and saves don't break.
  - Crafting: lay stock on a stone, wood or ground surface and pick a recipe. Pattern recipes are knapped or carved cell by cell to an outline, with mistakes and fracture risk. Assembly jobs are timed steps.
  - Recipes: digging sticks (3 stages), sharp flakes, a hand axe, an axe head, a haft, a wooden spade, cordage, a hafted stone axe and a bark basket.
  - Curing in game time: green wood seasons in 48 hours, and fibre rets in 24 hours lying on the ground.
- **M2.1, first playtest fixes.** E on a workpiece opens the craft panel again, laying stock down says what to do next, the inventory moved to Tab, and F6 opens a debug menu (items, test kit, time skips, fly, back to spawn, saves, graphics, benchmark).
- **M2.2, clearer HUD and a field guide.** The crosshair box lists each possible action with its key, including greyed-out ones that say what's missing. The held item shows how to use it. **G** opens a field guide: written chapters on getting started, crafting mechanics, working the land and survival, plus a page per recipe and per item, generated from the game data. The survival chapter covers M3 as built, with its numbers read from `data/survival.json`; fire and shelter have pages marked as planned.
- **M3, survival meters.** All numbers in `data/survival.json`, stepped by the authority in fixed game-minute steps (deterministic).
  - Start: a new game begins at 08:00 in a temperate early spring. Air temperature follows the time of day: nights just above freezing (1.5 °C at 05:30), days up to 12 °C (14:30).
  - Body temperature with four hypothermia stages (speed, crafting, sprint), death at 28 °C. Work and walking make heat; shivering burns food.
  - Wetness (decided by Kyle in M3): how wet water gets you scales with its depth at your feet (100 at 1.3 m, chest height, or deeper; decided after the first playtest); you dry slowly in air; wet clothes raise the warmth you need by up to 10 °C.
  - Hydration: drink at water (hold E); death after 12 game hours at 0. Kept: that is secondary enough (decided by Block).
  - Nutrition by what the food is made of, not calories alone: kcal plus protein, fat, starch and greens, each with its own effect when low; a stomach limits eating; cooked food gives more than raw. Nine food items, F6 only until foraging arrives in M4.
  - Fatigue: hours awake lower crafting quality and speed; sleep with Z anywhere; time x10 while every player sleeps; the cold wakes you; collapse at 48 h, kept as a last resort (decided by Block).
  - Death and respawn (decided by Kyle in M3): everything carried is dropped where you died; you respawn at the spawn point.
  - Warmth hook (`GameAuthority.warmth_sources`) for fire and shelter; an F6 stand-in uses it until then.
- **M3.1, crafting depth.** Numbers in `data/recipes.json`.
  - Flaws: nodules have visible flaws (0-1 sound, 1-2 weathered, 2-4 flawed), fixed per workpiece. Before the first strike the outline can be moved, turned or flipped on the stock. A flaw on or next to a strike adds 40% fracture chance, and the break runs into it; each flaw left inside the finished outline costs x0.90.
  - Risk preview: strikeable cells are tinted amber or red by the chance a fracture costs part of the outline; hovering a cell gives the numbers; "If finished now" breaks the quality down by cause.
  - Salvage: a ruined knap leaves 1 sharp flake per 8 cells struck (up to 3) and a chert core if 16 cells are left; a core gives 2 more flakes.
  - Staged assembly: steps recipes are ordered steps, each with its own tool, swings and parts (taken when that step is done). Hafting: carve a socket, seat the head, bind with cordage.
  - Repair: a worn stone edge or wooden point can be re-edged on a surface: full durability, quality x0.90 each time.
  - Skill: knapping, carving and assembly, 0-100 from practice (fewer fractures, cheaper mistakes, up to x1.05 quality, never above the stage limit). Kept through death.
  - Recipes still describe only the target shape and steps, ready for action-based crafting.
- **M3.2, display units (asked for by Kyle).** Esc menu → **Units** switches every number the player reads between metric (°C, kg, m, cm) and US customary (°F, lb, ft, in): HUD, inventory, item and tree text, and the field guide (guide text writes `{c:37}`, `{dc:10}`, `{m:5}` for numbers with units). It is a player setting kept in `user://settings.cfg`, not in the save; metric is the default. The game still computes in metric and the data files stay metric.
- **M4 fire, first draft** (started by Kyle, finished from his draft). All numbers in `data/fire.json`; the rules are in `Fires` (`scripts/gameplay/fires.gd`), reached through the authority.
  - Lay a fire: right-click a tinder bundle (made from birch bark) onto the ground, then add sticks (kindling) and raw timber (fuel), up to 16 pieces.
  - Light it by holding LMB on it with a fire drill or bow drill. Stages: laid → tinder → kindling → fuel → embers → out.
  - Only dry wood (seasoned or deadwood) catches from tinder or kindling. Once the fire is on fuel, anything catches, green wood too, at half the heat. Embers last 1 game hour, and dry wood put on them relights the fire without drilling.
  - Fuel table: burn time from the wood's weight and burn rate (oak lasts longest), heat from its heat value after condition, ease of lighting by condition (dry or not).
  - Heat: up to +14 °C within 1.5 m, fading to nothing at 5 m, through `GameAuthority.warmth_sources`. Wet clothes dry faster by a fire. Light radius by stage.
  - Roasting: up to 4 portions of raw food on a burning or glowing fire turn into their `cooks_into` item after 12 game minutes.
  - About 50 dead fallen logs (deadwood or punky) lie near trees. Fires are saved as entities and stepped with the meters, minute by minute. Save version 7.

## Planned

### M4: Fire and foraging

Fire and foraging come together: foraged food is what you cook, and acorns need water and time before they are worth eating.

**Fire** (first draft built; see "Built so far". Still to come: firewood, kindling, the fire pit and ash, water containers, boiling and drying. Rain comes with weather.)

- Ignition with a fire drill or bow drill. Tinder dryness matters. (Built.)
- **The drills (decided by Kyle, built):** a fire drill is a stick (the spindle) plus raw timber (the hearth board). A bow drill adds a second stick and cordage. Both need dry wood: green wood can't make a drill.
- **Lighting never fails by chance (decided by Kyle, built):** damp tinder, a poor drill, or cold or tired hands only add strokes.
- **Dry wood on day 1 (decided by Kyle, built):** dead fallen logs lie near trees, so dry raw timber exists from the start.
- **Fuel until firewood exists (decided by Kyle, built):** raw timber (item ID `billet`) stands in as fuel. The firewood item goes into `data/fire.json` (`pieces`) as fuel once splitting is built; firewood scraps can become a tinder item with a dryness entry there.
- A fire registers in `GameAuthority.warmth_sources` (built in M3) to warm nearby players, and dries wet clothes faster (drying already scales with felt warmth). (Built.)
- Cooking methods: roasting first, which turns food into its `cooks_into` item (the cooked items exist since M3). Drying depends on racks (the drying rack comes with spoilage; see "Spoilage and preservation" under "Tool stages"). (Roasting is built; drying is not.)
- **Boiling (decided by Block):** both Stone Age methods, with pottery (M8) later making boiling direct and bigger. Not built yet.
  - **Bark pot on embers:** a watertight birch-bark container of water set on coals (not open flame). Simple, small and fragile; it burns if it boils dry. Comes with M4 fire, once a watertight bark container exists.
  - **Hot-stone boiling:** stones heated in the fire, dropped into water in a watertight bark or hide container (or a hide-lined pit). Slower and more work, but bigger batches. Bark containers come with fire; hide containers with hide work.
  - **Pottery (M8):** direct boiling, bigger and more durable.
  - **Water containers (decided by Block):** birch bark stitched with spruce-root lashing, so the lashing comes into M4 too. They come in M4, before boiling, which needs them.
  - **What boiling is for (decided by Block):** cooking, and making partly spoiled food usable again, at lower quality. Crafting uses are added as crafting ideas come, each mirroring a real-world use.
  - **Heating stones (decided by Block):** every heating can crack a stone, and the chance grows with each use. Each stone type's heating quality reflects how well it stands up to heat. The ranking was worked out from published heating studies, at Block's request:
    - **Granite, best of the game's stones:** it survives many heatings but weakens a little each time. Its quartz expands suddenly at 573 °C and its minerals expand at different rates, so cracks grow with every heating.
    - **Limestone, fair for a few uses:** in a hot fire (around 900 °C) it starts turning to quicklime and crumbles, and it falls apart in water.
    - **Chert, worst:** boiling stones work best above about 500 °C, but chert crazes and fractures when heated too hot or too fast (above about 450 °C), and it can burst.
    - Weathered or flawed stones crack sooner: heat mainly widens the cracks a stone already has.
    - If soapstone is ever added, it is the best: it doesn't break when heated and holds heat better than other materials, which is why it was prized for cooking stones and pots.
  - **Batch sizes and times (decided by Block):** start with reasonable numbers when boiling is built, then tune them from playtests.
- Fire stages: tinder → kindling → fuel. (Built, with embers and out after them.)
- **Fire pit and ash (decided by Block):** a burned-out fire leaves its base, a fire pit, so it's easy to relight. Burning builds up ash, and with too much ash the fire won't burn. The wooden spade clears the ash, which can be collected as fertilizer. Using the spade when no ash is left removes the fire pit. (Built so far: a burned-out fire stays as cold ashes that take new tinder. Ash build-up and the spade are not built.)
- A fuel table by wood species and condition, covering burn time, heat and ease of lighting. (Built: burn time by species and weight, heat by species and condition, ease of lighting by condition only.)
- **Firewood (decided by Block):** raw timber is split into firewood.
  - Firewood keeps the timber's species and condition (green or seasoned), which feed the fuel table.
  - Split firewood seasons faster than whole raw timber. Green wood takes 48 game hours now; the firewood time is a tuning number for M4.
  - In M4 the axes split it: a hand axe or a hafted axe. Wedges and a mallet come with the next batch of tool additions, within the next few milestones (decided by Block).
  - **Yields (decided by Block):** wedges and a mallet give about 90% firewood, a hafted axe about 80%, and a hand axe about 60%, which makes the most scraps; the rest is scraps. Tool quality changes the total by about 5% either way.
  - Scraps (shavings, splinters and the like) are a usable item: dried, they serve at least as tinder or kindling, feeding the tinder → kindling → fuel stages and tinder dryness above, and other uses may come later. Larger offcuts count as kindling (decided by Block).
  - **Kindling (decided by Block):** shaving with a flake and splitting with an axe both turn firewood and sticks into kindling. Whole sticks still count as kindling, but less efficiently than processed pieces (the built fire counts them fully, so this changes when kindling is built).
- Heat and light radius, which feeds body temperature. (Built.)
- **Rain puts out fires (decided by Block).** It comes with weather, which is deferred. Fire spread is deferred too.

**Tools that need fire** (see "Tool stages")

- Fire-hardening wooden tools, starting with a fire-hardened spear (moved here from the unplaced list).
- Resin or birch tar as a hafting binder: a step added to hafting (M3.1 hafting is carve a socket, seat the head, bind with cordage).

**Foraging** (the food items and eating exist since M3; this puts them in the world)

- **Plants gathered with E:** ramps, dandelion greens and nettle tops, in the damp valley and the meadows. They work like the existing nettle patches. Nettle patches give fibre today; their tops become food too.
- **Cattail roots at the stream edge.** They need digging, and wading in gets you wet under the M3 wetness rules.
- **Acorns gathered under oaks,** then leached in water over game time (like retting) into the existing acorn meal.
- **Regrowth:** picked patches come back over game days. Nettle patches don't regrow yet either; they will. Stone Age farming (tending and replanting wild patches) builds on this; see "Farming and husbandry" under "Tool stages".
- **Spoilage** comes with foraging (decided by Block; see "Spoilage and preservation" under "Tool stages").
- **Fish and small game** moved to their own milestone, M4.1 (decided by Block).

**Tall grass (asked for by Block)**

Growing grass on top of grass blocks, harvested as a crafting resource. First draft built on its own branch (numbers in `data/plants.json`, rules in `TallGrass`); every choice below that Block hasn't confirmed is provisional and listed under "Open questions".

- **Where it grows (asked for by Block):** on top of grass blocks. As built, on every exposed grass block except a seeded share of bare turf (70% carry it). Not entities: only pulled stands are saved. Digging the grass top away removes the stand.
- **Harvesting (asked for by Block):** E on the grass block pulls the stand by hand and gives fresh **cut grass** (3 from a full stand). The grass block stays.
- **Growing back:** a pulled stand grows back over game time (provisionally 3 game days), drawn shorter while it does; it can be pulled again once half grown, for fewer handfuls. This is the first built case of the foraging "Regrowth" bullet above.
- **What it crafts into (asked for by Block: a crafting resource):**
  - **Grass twine:** the Stage 0 "grass or cattail-leaf twine" from "Cordage", moved here from the not-yet-placed list. It is cordage with a grass part: weak and quick to rot (low tensile and decay resistance), so nettle cordage beats it.
  - **Tinder bundle from grass (decided by Block):** dried grass is good tinder, fresh grass poor (dryness in `data/fire.json`).
  - Fresh grass dries ("retted and dried", the built fibre rule) lying on the ground for a game day, like nettle stalks.
  - **Wrapping food for cooking (decided by Block):** grass around food roasted on embers or in a pit. Comes with M4's fire cooking. Not built.
- **Every use of cut grass, by milestone (decided by Block, from a brainstorm with Claude).** Each is also listed in its milestone. How each one works is still open, and is decided when it is built.
  - **M4:** grass twine (built), tinder (built), wrapping food for cooking.
  - **M4.1:** stuffing for clothing and footwear (insulation); a grass broom or brush for cleaning hides; green grass for smudge fires that smoke hides and fish and keep insects off.
  - **M5:** thatch bundles for roofs; grass bedding; woven grass mats for floors, doorways and windbreak panels; chopped grass as temper in mudbrick, cob and daub.
  - **Stone Age, not yet placed:** coiled or woven grass baskets; mulch, compost, animal feed and hay for farming and husbandry.
  - **M8:** packing for pottery; quick fuel for pit firing; straw-tempered linings for furnaces.
  - **Later ages:** straw-tempered bloomery linings (Iron); paper-like grass fibre (Industry).
- **Art:** clumps of blade triangles in the texture style guide's olive, drawn near the player. The textures thread may replace them with textured cards.

**More wild plants (decided by Block, from a brainstorm with Claude)**

All of these are to be built, each in the milestone below and each tied to a system that is already planned. How each one works is decided when it is built. The plants the roadmap already had (nettle, ramps, dandelion, cattail, acorns, and willow, hazel and basswood for cordage) are unchanged.

- **M4, foraging food:** wild berries (raspberry, blackberry, elderberry) at forest edges, ripening by season once seasons exist and dried on the drying rack; hazelnuts and beechnuts, which keep well against spoilage; wild onion, wild garlic and burdock root, dug with a digging stick like cattail roots; cattail pollen and shoots as more uses of cattail; pine needle tea, brewed by boiling, for the greens nutrient.
- **M4, fire:** horse-hoof fungus (amadou) from birches, an ember-catching tinder that can also carry an ember to a new fire; milkweed fluff, mullein leaves and shredded cedar or juniper bark as tinder, like birch bark; spruce and pine resin mixed with charcoal and grass into pitch, to waterproof bark containers (resin glue is already in "Tools that need fire").
- **Cordage, Stages 1–2:** dogbane or milkweed stem fibre, the strongest plant cordage, a step up from nettle; wild flax, retted like nettle, which later leads to linen for the deferred clothing system (see "Cordage").
- **M4.1, hide work:** oak galls and oak bark tannin for tanning leather, beside brain tanning.
- **M5, building:** reeds and rushes at the stream, with grass, for thatch, mats and baskets; sphagnum moss to chink gaps between logs in walls; clubmoss and bracken fern as bedding and thatch; mullein stalks dipped in fat or resin as torches, and rush lights (rush pith soaked in fat), for M5 lighting.
- **Farming:** bracken ash as fertilizer, beside wood ash.
- **Needs a health system (not yet placed):** willow bark against pain; yarrow, plantain and sphagnum moss to dress wounds; poisonous look-alikes for realism, such as water hemlock beside wild carrot and death camas beside wild onion, told apart through the field guide or a skill.

### M4.1: Fish and small game (decided by Block)

Split out of M4 and numbered like M3.1, so no other milestone moves. Much bigger than plant foraging: it needs the first animals and their AI.

- Fish and small game, caught with a spear (the fire-hardened spear from M4's "Tools that need fire") or traps. The raw and cooked fish and meat items exist since M3.
- The first butchery and all hide work: scraping, rawhide, and leather softened, tanned and smoked over a fire (see "Hide work" under "Tool stages").
- Hide containers for hot-stone boiling, and basic hide and fur clothing with its wear slots (see "Hide work").
- Sinew and rawhide cordage (see "Cordage").
- Husbandry (capturing and penning small animals) comes after it and needs its animal AI.
- **Tanning with oak (decided by Block):** oak galls and oak bark tannin, beside brain tanning (see "More wild plants" under M4).
- **Uses of grass (decided by Block):** grass stuffed into clothing and footwear for insulation; a grass broom or brush for cleaning hides; green grass on a fire as a smudge, to smoke hides and fish and keep insects off (see "Tall grass" under M4).

### M5: Building (decided by Block)

M5 is the building update, replacing "Shelter". It is modelled on Vintage Story–style building and includes shelter, because shelter can't work without building.

- **Placing processed materials:** logs, cut timber, sod, packed earth and rough stone, placed as full blocks or as 0.5 m cells. Processed blocks are made by crafting; otherwise a placed cell stays the harvested form (loose dirt, rubble, cut sod), as it does now.
- **Shelter parts (decided by Block):** poles, bark slabs, bough or thatch bundles and leaf-litter bedding stay as building materials.
- **Wild plants for building (decided by Block):** reeds and rushes for thatch, mats and baskets; sphagnum moss to chink log walls; clubmoss and bracken as bedding and thatch; mullein-stalk torches and rush lights for lighting (see "More wild plants" under M4).
- **Uses of grass (decided by Block):** thatch bundles of cut grass for roofs; grass bedding beside leaf-litter bedding; woven grass mats for floors, doorways and windbreak panels; chopped grass as temper in mudbrick, cob and daub, so they crack less as they dry (see "Tall grass" under M4).
- **Oriented pieces:** slabs, stairs and logs, placed facing a chosen way.
- **New block types (decided by Block):** a good portion of the new block types come with the building mechanics, from Block's planned block list under "Blocks and materials". Which ones is decided while working on M4 and M5 (decided by Block), and the block storage has to grow for them (see "Block data" under "Open questions").
- **Lighting (decided by Block):** comes at the same time as building. Torches first, since they are the only light that fits the current mechanics and items. A lit torch can light fires. Details are still open (see "Open questions").
- **Enclosure and room detection:** a flood-fill check of enclosure, roof coverage, openings and insulation. Shelter classes: windbreak, lean-to, partial and enclosed (or none). Each warms players through `GameAuthority.warmth_sources` (built in M3).
- **Support rule (decided by Block, kept from the shelter plan):** placed parts need support, and each material can only span so far. Beams can be that support, but they aren't required (see "Beams" below).
- **Cellars** (moved here from "Deferred features"): player-built, earth-cooled cellars slow spoilage. Spoilage comes with food, before M5 (see "Spoilage and preservation" under "Tool stages").
- **Materials progress** from wood and earth to stone and metal.
- **Beams (decided by Block):** for looks and for roof building, where you set the roof's angle and peak. They can support structures, but they are never the only way to: other parts can carry a span too. Underground they are mining supports that prevent cave-ins (M8). Build them in M5 so they can work as mine supports later without being reworked: for example, each beam keeps its position, span, wood species and condition.
- Still open: whether beams and roofs are entities placed at any angle or cells on the grid, and which roof angles and peaks are allowed (see "Open questions").

Chiseling is a later goal, not part of M5 (see "Deferred features").

### M6: Stone Age playtest and tuning

- Success criteria: by night 3 a player can have a hafted tool, a fire that keeps going and an enclosed shelter. Night 1 is dangerous but fair.
- A friction budget: find the steps that are tedious rather than interesting, and cut or speed them up.
- **Settled in the playtest (decided by Block):** curing times (1 game day to ret, 2 to season), mistake tolerance (each mistake ×0.92, 2–3 allowed per recipe) and the crafting-depth numbers (a flaw next to a strike adds 40% fracture chance and one left inside costs ×0.90; re-edging costs ×0.90 quality; skill reaches 50 after about 200 strikes).

### M7: Co-op

Comes once all core systems have been tested and the game works solo (after the M6 Stone Age playtest and tuning; decided by Block). Until then, every system stays co-op ready (the Architecture rules in `CLAUDE.md`), so adding co-op later needs no rewrite.

- 2–8 players. A listen server first, then a dedicated headless server.
- Chunk sync. Every edit goes through the authority, which is already in place.
- Autosave every 5 minutes.
- Any player can continue any workpiece.

### M8: Copper bridge

Each step is here because a later one needs it: pottery gives grog for fireclay, fireclay lines the furnace and makes the crucible, hides make the bellows, and charcoal and the bellows together reach smelting heat.

- **Pottery and pit firing.** Late Stone Age work, so the bridge starts before any metal. Fired pottery is needed for grog, and so for fireclay. Pots also make boiling direct, bigger and more durable (see "Boiling" under M4 Fire).
- **Leather** (from Stone Age hide work) for the bellows bags.
- **A charcoal pit.** Needed because wood alone doesn't burn hot enough to smelt. Wood is stacked in a pit, covered with earth and lit from outside. The batch size scales with the pit. How much charcoal you get, and how good it is, depends strongly on the wood type and its dryness (the same species and conditions as the M4 fuel table).
- **Fireclay:** clay plus grog. Grog is crushed fired clay, from broken or spare pottery. Needed for the furnace lining and the crucible, which plain clay can't survive.
- **Bellows,** made from leather and wood (hides for the bags), which work in bursts. Lower quality means more frequent bursts are needed; intermittent pumping is enough. Needed to push enough air into the fire for smelting heat. More air means higher heat and a faster burn; iron needs a tighter balance (see Iron under "Later ages").
- Geological prospecting from surface signs. Panning, a sluice and a sieve.
- **Mining and cave-ins (decided by Block):** mining for copper ore brings cave-ins. Beams from M5 building, placed as supports, prevent them. What counts as supported is still open (see "Open questions").
- Smelting: a pit or bowl furnace, a fireclay crucible, then a simple furnace.
- **Cold-hammering:** harden or shape cast copper edges with a hammerstone. It also re-edges worn copper tools, and over-hammering makes copper brittle until it's annealed (heated to soften it again) (decided by Block).
- **First copper tools (Stage 3):** hafted copper-edged axes, adzes, knives, chisels, hoes and basic picks; better scrapers and leather tools; the first metal tongs. Stone and wooden hammers still do most of the work (the hammerstone for metal, wooden mallets for woodwork and driving chisels), and cold-hammering with a hammerstone hardens or shapes the copper edges. These are the first practical full-block tools for hard material, and bulk tools. Copper hoes and cutting tools mean larger plots and faster clearing.
- Casting comes first; forging waits for metal hammers (bronze).
- **Uses of grass (decided by Block):** packing that keeps pottery from breaking; quick-burning fuel for pit firing; straw-tempered linings for furnaces (see "Tall grass" under M4).

### Later ages

- **Bronze (Stage 4):** alloying.
  - Tools: alloy edges, specialised harvesting tools, better hoes, metal hammers (forging becomes practical), better tongs and bellows, finer cutting tools.
  - Farming: larger plots and faster clearing.
  - More controlled smelting, and the first forging.
  - **Wooden blowers:** hand-cranked, then belt-driven.
- **Iron (Stage 5):** a bloomery, where the airflow has to be balanced: more air means higher heat, but the fuel also burns faster. Too little air never reaches the heat; too much wastes charcoal.
  - Tools: iron and steel tools that hold an edge far longer; specialised tools for mining, forestry, farming and building. Metal hammers are needed for proper forging.
  - Powered blowers (metal bearings, better power transfer).
  - Then larger furnaces, with tighter airflow and heat balance.
  - Farming: an ard or plough (with draft animals), fertilizing at scale, irrigation, larger-scale farming.
  - Straw-tempered bloomery linings (decided by Block; see "Tall grass" under M4).
- **Kinetics and automation** in the spirit of Create.
- **Lighting through the ages (decided by Block):** after M5's torches, candles, lanterns and other light sources used in history, changing with each age.
- **Industry** (19th–20th century).
  - Paper-like grass fibre (decided by Block; see "Tall grass" under M4).

## Stone Age slice features not yet placed in a milestone

- **Wildlife,** with a wolf as pressure at night: passive and hostile animals, different activity by day and night, early hazards, and tool quality affecting how safely you deal with them. Fish and small game (M4.1) need the first animals.
- A hafted knife.
- A club (Stage 0).
- Simple scrapers and choppers (Stage 1).
- Withies: twisted green willow or hazel shoots, for heavy shelter lashing (Stage 0 cordage).
- Cattail-leaf twine: quick, weak, rots fast (Stage 0 cordage). Grass twine moved to M4 with tall grass (asked for by Block).
- Inner-bark cord from basswood (linden) or willow, for strong rope and baskets (Stage 1 cordage).
- Refined blades and points (Stage 2).
- An early wooden hoe (Stage 2), for clearing and loosening farm ground.
- Stone Age farming (Stages 1–2; see "Farming and husbandry" under "Tool stages"): tending and replanting wild patches (roots, tubers, seed from foraged plants), ground cleared and loosened with a digging stick or wooden hoe, crops that grow over game days, soil moisture and fertility (crops use it up; ash, manure and compost put it back), and simple pens of stakes and withies. Builds on M4's foraging and regrowth.
- Husbandry: capturing and penning small animals. Comes after fish and small game (M4.1), and needs animal AI.
- A wooden mallet (Stage 2) and wedges, which together split raw timber into firewood: with the next batch of tool additions, within the next few milestones (decided by Block).
- Bedding (M3 sleep is on the bare ground, which needs 3 °C more warmth). Leaf-litter bedding and grass bedding are M5 building materials (grass bedding decided by Block).
- Coiled or woven grass baskets: lighter than bark baskets but less sturdy (decided by Block; see "Tall grass" under M4).
- Medicinal plants and poisonous look-alikes (decided by Block; they need a health system): see "More wild plants" under M4.
- Grass for farming and husbandry (decided by Block): mulch that holds soil moisture, compost that puts fertility back, and feed, hay and bedding for penned animals.

## Deferred features (wanted, no milestone yet)

- **Maps:** physical maps, carved or painted, whose precision depends on the tool.
- **Food preparation and cleanliness:** any flat surface works; washable boards or polished stone improve results and reduce the risk of spoilage. Spoilage itself is decided for the Stone Age (see "Spoilage and preservation" under "Tool stages").
- **Storage and preservation:** dedicated smokehouses take smoking further. Smoking over a campfire comes earlier, in the Stone Age (see "Spoilage and preservation" under "Tool stages"), and cellars moved to M5 building (decided by Block). Preservation stacks with container quality and preparation.
- **Clothing:** leather, fibre and cloth made into wearables. Insulation, durability and mobility come from material quality and crafting care. Clothing works with shelter and fire for body temperature. Includes rainproof or water-resistant layers that slow how fast rain wets you. Basic hide and fur clothing comes earlier, with hide work in M4.1, and its wear slots are decided (see "Hide work" under "Tool stages"); fibre and cloth, layers, mobility and durability stats, and rainproofing stay deferred.
- **Full seasons and latitude-based climates:** seasons change temperature, food availability and fuel needs. Climates get colder to the north, toward arctic, and hotter to the south, toward desert and tropics. These need a larger world with chunk streaming.
- **Weather.** Rain wets you slowly over time, not all at once like water (decided by Kyle after the M3 playtest); rainproof or water-resistant clothing slows it. Rain puts out fires (decided by Block).
- **Chiseling (decided by Block):** carving placed blocks into finer shapes. A goal, not needed now. It needs a finer grid than the 0.5 m cells, so it's a large rework: propose it before building it.

## Blocks and materials

**Room for many block types (decided by Block):** the game's planning leaves room for many block types to be added, each with multiple variants and properties. The block storage has to grow for this (see "Block data" under "Open questions").

**Scale (estimated by Block):** about 200 block types in early development and over 800 by the Iron Age; the full game may need more.

The list below is Block's planned blocks to add or improve, from the Stone Age to early copper (decided by Block). They are planned, not yet placed in a milestone, like the "Stone Age slice features not yet placed in a milestone" list. A good portion of these come with M5 building, and which ones is decided while working on M4 and M5 (both decided by Block). The notes in brackets say what is already built, or where a matching decision already sits.

- **Approach:**
  - Keep the 1 m block / 0.5 m cell structure. Most placed building pieces are processed or loose forms. Trees, raw logs, fires and workpieces stay entities.
  - Carry species, condition, moisture and processing as data on the item or block, rather than as dozens of separate block types, where possible (see "Block data" under "Open questions").
  - Furnaces, bloomeries and charcoal pits work better as structures (player-built assemblies with their own state) than as single block types.
- **Natural ground and rock** (built: grass and sod, dirt, sand, gravel, clay, granite, limestone, chert and water):
  - Topsoil, separate from the dirt beneath it, with more organic matter.
  - Packed earth or trampled dirt, from foot traffic or deliberate tamping (M5 places packed earth).
  - Mud (wet clay and dirt).
  - Peat or leaf-mould soil, in limited areas.
  - More rock for variety and later prospecting: sandstone, basalt or another volcanic rock, and a second knappable stone (flint or obsidian).
  - Ore-bearing rock later (copper-stained limestone or granite, native copper pockets), starting as visual variants of the existing rock (M8 prospecting).
  - Loose forms: loose dirt, sand, gravel and clay are built; topsoil piles are new.
- **Wood products** (trees and raw logs stay entities; these are crafted and placed):
  - Debarked log sections (full or half), split logs or half-rounds, and cut timber and beams of rectangular section (M5 places logs, cut timber and beams; whether beams are cells or entities is open).
  - Planks, rough split or sawn.
  - Wood chips and kindling piles, loose (M4 has firewood scraps and kindling).
  - Bark sheets, as a thin covering or stacked.
  - Charcoal, loose or as a block (M8 charcoal pit).
  - Ash piles (ash is a decided Stone Age fertilizer; M4's fire pits build up ash that the wooden spade clears).
  - Species and condition travel with the piece, so the same plank block can burn, bear load and rot differently.
- **Stone products:**
  - Rubble (built for granite, limestone and chert; extend it to new rocks).
  - Fieldstone or rough building stone, picked and lightly shaped (M5 places rough stone).
  - Cut stone blocks, once better tools exist.
  - Slabs and stairs from rough or cut stone (M5 has oriented slabs and stairs).
  - Cobbles or rounded river stones (hammerstones from the stream are items now).
  - Crushed stone or gravel, processed.
  - Blades and cores stay items; larger worked stone (querns, anvils) may be entities or special blocks.
- **Clay, ceramics and earth building:**
  - Raw clay (built) and prepared (wedged) clay.
  - Mudbrick or cob (clay with fibre or sand, dried).
  - Fired clay and pottery fragments, loose (M8 grog).
  - Fireclay, as blocks or special forms (M8).
  - Simple fired brick: an optional early-copper stretch goal.
  - Packed or rammed earth walls, made from dirt and effort (M5 places packed earth).
  - Sod blocks and cut sod (built).
  - Wattle (stake and withy panels, as thin blocks or entity assemblies) and daub (clay and fibre over the wattle). Withies are on the "not yet placed" list.
- **Early metal, for the copper bridge (M8) and just after:**
  - Copper ore in rock or as concentrated pieces, crushed ore or concentrates, and native copper chunks.
  - Copper ingots or cast blanks: items first; large pieces could be blocks.
  - Slag.
  - Fireclay crucibles and tuyeres (often entities or special blocks), and the charcoal pit's contents (a structure, with temporary blocks while it burns).
- **Farming and utility:**
  - Tilled or loosened soil that carries moisture and fertility (farming has these soil traits).
  - Fertilized or amended soil, enriched with ash or compost (fertilizer is decided).
  - Path or packed-trail blocks.
  - Simple stake or withy fence segments, thin or as entities (farming has pens of stakes and withies).
  - Bedding or leaf litter as thin ground cover ("Bedding" is on the "not yet placed" list).

## Art and textures

- **Resolution (decided by Block):** 64×64 textures, one per 1 m block face. A 0.5 m cell shows its quarter of the texture.
- **How they're drawn (decided by Block):** a texture array (one image per layer) sampled with world-position UVs, so cells and whole blocks line up seamlessly. It's still one material and one draw call per chunk. Blocks with no art keep their flat colour, so art can be added a few blocks at a time.
- **Style guide (written by Block):** `docs/texture_style.md` is the baseline for all block textures: clean stylized realism, flat neutral lighting, seamless tiling, variants that only rearrange detail, matching related faces, subdued olive grass and warm brown dirt.
- **Who makes it (decided by Block):** Block handed the texture work to Claude. The first set is generated procedurally (no licensing concerns) and approved by Block from preview sheets.
- **Order (asked for by Block):** first slice (built: grass top and side, dirt, granite, loose dirt, granite rubble, cut sod and cut dirt, and a chert item icon), then the rest of the blocks currently in the game (built and approved by Block: bedrock, limestone with a bedded side, chert, sand, gravel, clay and their loose and rubble forms; water stays as it is), then trees, plants and other objects in the world (built: bark for oak, birch, pine and spruce, pine and spruce crowns, and a cut-out nettle sprite; Block asked for them to be styled on the real species: grey fissured oak, papery silver birch, flaky Scots pine, scaly Norway spruce). Tall grass art belongs to the tall grass work.
- **Trees (decided by Block):** every tree is in leaf or needle (this replaces the bare early-spring oak and birch), and trees grow in natural ways, each one noticeably different. Built: species shapes (spruce spire of drooping tiers, Scots pine with a long bare trunk and flat-topped crown, oak with a short trunk, spreading limbs and broad crown, slender birch with a narrow crown, sometimes in a clump of stems), varied per tree by its id (limb count, proportions, lopsided crowns, forked oaks), and the tree's recorded lean (the one felling uses) now shows. Crowns are not solid shapes (Block: perfect spheres look wrong): leaf and needle clumps are cut-out leaf cards round a small dark core, and spruce whorls are rings of drooping branch cards.
- Open questions: see 18–20 under "Open questions".

## Code structure

- **Block storage that can grow:** Block decided that the plan leaves room for many block types with variants and properties (see "Blocks and materials"), so the world's block storage has to grow, in time for M5, where a good portion of the new block types arrive (decided by Block). How is open (see "Block data" under "Open questions").
- **Split up `game_authority.gd` (planned by Block, once a milestone stabilizes).** It is the central hub and is already over 1,150 lines, and continued growth makes parallel work and reviews harder. Extract focused helpers that the authority forwards to, the way it already forwards crafting to `Workpieces` and fire rules to `Fires`. Candidates: survival stepping (`survive_now` and the meters), fire integration, and the settling logic (granular slumping and items settling).
  - It is a large rewrite of a shared file, so both developers agree on when (see "Leave alone" in `CLAUDE.md`). Do it between milestones, when no other branch is changing the file.
  - Until then, new systems go in their own helper, not in `game_authority.gd`.

## Follow-ups from M2

- Move crafting from pattern-based to action-based once the core systems are fleshed out, as Block decided for M2.
- **Drying (decided by Block, not built):** wood must be stacked to dry, and bark placed on a rack, both in a dry place out of the rain. A roof keeps rain off but isn't required. This changes the built curing: today green wood seasons anywhere, even in your pack, and bark dries only lying on the ground. When it's built, carried wood stops drying, and the curing code and its tests change with it. Whether the bark rack is the food drying rack is still open (see "Open questions").
- Nettle patches should regrow.
- Breaking chert in the ground may yield knappable nodules (see the open questions).
- A workpiece resting on a log stays where it is if the log is cut up underneath it.
- Knapping and carving have no animation yet.
- When a planned system is built, fill in its field guide page in `data/guide.json`: remove its `status`, and describe how it really works.

## Follow-ups from M3.1

- Flaws exist only in stone. Wood has none yet (knots would be the equivalent).
- A ruined carving leaves nothing; offcuts could matter once fire arrives (M4).
- When crafting becomes action-based, the recipes stay as they are: only how a cell comes off changes.

## Follow-ups from M3

- Rain and weather as a source of wetness (weather is deferred): slow, gradual soaking, reduced by rain-resistant clothing.
- Clothing changes the comfortable temperature: first through basic hide and fur clothing, with hide work (see "Hide work" under "Tool stages"); the full clothing system is deferred.
- Eating and drinking from the inventory panel, not only the hotbar.
- Water safety (illness from stream water) is not modelled.

## Open questions

1. **Chert from the ground:** should breaking chert cells with a hammerstone yield nodules?
2. **Weight display:** kg, or a load bar only?
3. **Placing from the basket:** should right-click fall back to the basket when the hotbar has none of the item?
4. **Broken tools:** should they leave parts behind (a haft to reuse, a head to re-haft)?
5. **HUD precision:** answered by Kyle after the M3 playtest: **keep exact numbers.** The meters show °C, %, kcal and hours with the stage name beside each; clothes wetness now shows its % too.
6. **Start time:** answered by Kyle after the M3 playtest: **keep the 08:00 start** (about 3 °C, so an idle player shivers within the first hour).
7. **Death penalty:** answered by Kyle after the M3 playtest: **keep it for now** (respawn with 80% water, 1500 kcal and nutrients at 40, items left where you died). Revisit after the M6 playtest if needed.
8. **Field guide unlocks:** show every page from the start (as now), or unlock pages as things are found or made?
9. **Fur treatment:** fur is treated to shed water with wax or oils (decided by Block). How are they obtained? That needs another mechanic.
10. **Beams and roofs:** are beams and roofs entities placed at any angle, or cells on the grid? (Block's planned block list has cut timber and beams as blocks.)
11. **Roof angles and peaks:** which roof angles and peaks are allowed?
12. **Underground supports:** what counts as supported underground, such as how far apart beams can be, and do the wood species or condition matter?
13. **Block data:** decided by Block: the storage must hold many blocks efficiently, with variants and unique IDs, and leave room for many block types with properties. Today a placed block stores only a material number (one byte: about 250 kinds at most, with no variants or per-block data), and block properties are fixed tables in `voxel_defs.gd`, not data files. Block estimates about 200 block types in early development and over 800 by the Iron Age, so block numbers need at least two bytes (up to about 65,000 kinds). Making room means wider block numbers, block types defined in `data/` like items, and a per-block data layer for variants (species, condition, moisture, fertility), across the world, the save file and the threaded mesher. It has to be ready for M5, where a good portion of the new block types arrive (decided by Block). Still open: its design, which needs more brainstorming, and is a large rework to propose before building.
14. **Thin pieces:** the planned block list has bark sheets, wattle panels, fences and bedding as thin blocks, but the smallest voxel is a 0.5 m cell. Make them entities, or add thin shapes, as M5 adds slabs and stairs?
15. **Torches:** what is a torch made from (a stick with birch bark, resin or fat?), how long does it burn, and what puts it out (water, and rain once weather exists)? Mullein stalks dipped in fat or resin are one decided kind (decided by Block); the rest is still open.
16. **Drying racks:** is the rack that dries bark the same drying rack that's planned for food (M4)?

Raised by M3.1 (crafting depth):

17. **Abandoning half-assembled work:** parts a finished step used (a haft with its socket carved, cordage already wound) are lost if you abandon the piece. Give them back instead?

Raised by the texture work:

18. **Texture filtering:** smooth (linear with mipmaps, as built, which follows "not pure pixel art" in Block's style guide) or crisp nearest-neighbour? One line in `blocks.gdshader` switches it.
19. **Shader files:** the block textures need a `.gdshader` file (Godot's own shading language). It is not a plugin, module or extension, but the "pure GDScript" rule is under "Leave alone", so both developers should confirm it's fine.
20. **Where texture data lives:** `data/textures.json` maps block names to images for now. Should it fold into the block definitions when the "Block data" rework (13) moves block types into `data/`?

Raised by tall grass (asked for by Block; the first draft uses the provisional answer in brackets):

21. **Grass regrowth:** how fast does a pulled stand grow back, and from how short can it be pulled again? (3 game days; pullable at half grown, for fewer handfuls.) Should it ever not regrow, for example after trampling or heavy use, or spread to bare dirt and placed sod?
22. **Grass yield and tools:** how much does a stand give, and does a tool change it? (3 cut grass by hand; no tools.) A sharp flake could cut more or faster, or later a sickle.
23. **What grass crafts into:** answered by Block: every use from the brainstorm, each in its milestone (see "Tall grass" under M4). How each one works is decided when it is built.
24. **Where tall grass grows:** every exposed grass block except a 30% share of bare turf, or patchier meadows, less under trees, more in the valley? And should grass drying use the planned drying rules (a dry place, out of the rain) instead of the built "lying on the ground" fibre rule?
