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

Where they go: grass twine comes in M4 with tall grass (asked for by Block), withies and inner-bark cord in M4.1 (placed by Block, 2026-12-16). Spruce-root lashing comes in M4, to stitch birch-bark water containers (decided by Block). Sinew and rawhide go with fish and small game and their hide work, in M4.1.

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
- **Soil traits (decided by Block, 2026-12-16, from his features document):** soil is not uniform. Quality, nutrients and moisture matter, and the player can improve them at a cost.
  - Base soil quality varies across the world. Some ground is too hard to till well; some is too poor in nutrients for good yields without amendment.
  - Fertilizer (ash, compost, manure and the like) raises yields but runs down over time on every soil tier. It is never a permanent upgrade.
  - Each crop has its own hydration needs. Soil moisture is tracked, and weather, watering and drainage change it.
  - Moisture and fertility can be read by inspecting the plot, so the player can see why it does well or badly ("every hidden value can be read").
  - Tilling, fertilizing and watering are player actions, not push-button crafts.
  - The soil data shape should be defined early, even though full farming comes later. When, and where it lives, is open (question 54).
  - Builds on the world and loose-material systems, the survival food loop and the material and condition data pattern.
- **Husbandry** starts once animals exist: capturing and penning small animals, after fish and small game. It needs animal AI. Its long-term reason is a sustainable supply of leather, dairy, eggs, wool and fat, where wild game runs out. Enclosure quality, feed and care matter.
  - **How it works (decided by Block, 2026-12-16, from his features document):** husbandry is available fairly early but gives little until the player has the tools and structures to do it properly. Without proper enclosures, feed and tools, returns are low and animals are hard to keep.
  - With suitable pens and the right tools, livestock is kept for a purpose: dairy, meat, eggs, wool or fat.
  - Animals have needs (food, water, shelter). Meeting them improves health and output; neglect loses animals.
  - It becomes the reliable source of leather, hides and other animal materials, instead of hunting alone.
  - Quality and condition rules apply to the animals and to what is taken from them.
  - Builds on M4.1's animals, hunting and butchery, M5's pens, farming (feed) and the material and quality system. Which species, and which products come in the Stone Age, is open (question 55).
- **Copper and bronze (Stages 3–4):** better hoes and cutting tools, larger plots, faster clearing.
- **Iron and later (Stage 5 on):** an ard or plough (with draft animals), fertilizing at scale, irrigation, larger-scale farming.

Where they go: Stone Age farming and husbandry come in M5, after M4's foraging and regrowth and M4.1's animals (placed by Block, 2026-12-16). Copper hoes are among M8's first copper tools. The bronze and iron steps are under "Later ages".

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

### Hunting, trapping, fishing and butchering (decided by Block)

Block added these to the plan after a research write-up on historically accurate Stone Age tools (2026-12-16). Each one follows a real tool or find; the main sources are listed at the end of this section. The details are first-draft ideas, and the open choices are under "Open questions" (22–28).

**In M4.1, with fish and small game:**

- **Fire-hardened wooden spear** (Stage 1; already decided). Thrust at fish in shallow water and at trapped or cornered game, or thrown at short range. The Schöningen spears in Germany, found with the remains of more than 50 horses, are about 200,000 years old (redated in 2025). Whether fire-hardening should also make the point more brittle is open (question 22).
- **Throwing stick** (Stages 0–1): carved from a stick or split raw timber to a flat, slightly curved outline (a pattern recipe, like the haft). The first ranged weapon, for small game and ground birds; you walk over and pick it up. Hardwood hits harder; green wood warps. Double-pointed throwing sticks lie with the Schöningen spears.
- **Snare** (Stage 1): a cordage noose on a stake, optionally on a bent sapling. Set on animal paths and checked after game hours. The cordage material matters: sinew or nettle holds, grass twine breaks or rots. A placed snare is an entity stepped in game time, like a fire, in its own helper. Snares rarely survive; the best evidence is indirect (small, shy antelope at Panga ya Saidi, Kenya, back to about 78,000 years ago).
- **Deadfall** (Stage 1, optional): a stone or log propped on a carved stick trigger. Common in ethnography, but no dated Stone Age find, so it is plausible rather than proven.
- **Basket fish trap** (Stage 1): a funnel basket woven from withies and bound with root lashing (built in M4), set in the stream. The reliable passive fish supply; it catches unselectively. Danish traps go back to about 5900 BC.
- **Leister** (fish spear, Stages 1–2): a shaft with two or three carved prongs bound on with cordage (an assembly recipe); bone prongs later. Active fishing from the bank or wading (which wets you under the M3 rules). Danish leisters date from about 6000 BC.
- **Gorge on a line** (Stage 1): a pointed wood or bone sliver on a nettle-cordage line (nettle is already the fishing-line fibre under "Cordage"), baited. Cheap and low-yield, or set overnight. Bone hooks come later; the oldest known hooks are shell, about 23,000 years old, from Okinawa.
- **Butchery** (Stages 0–1): a new `butcher` action on the sharp flake and the hand axe. A carcass is an entity worked in ordered steps (skin, gut, joint), like assembly; the steps give raw meat, hide, sinew, bone and fat. Tool, quality and skill change time and yield, and carcasses spoil (see "Spoilage and preservation"). In a 2024 roe-deer experiment flake scrapers were fastest and cleanest, hand axes close behind and better on thick skin, but hand axes pierced the hide when scraping.
- **Scraper** (Stage 1, moved here from the "not yet placed" list): a knapped pattern recipe, the hide-fleshing tool of "Hide work". Scraping with a hand axe works but tears the hide (lower quality).
- **Bone awl** (Stage 1): pierces hide for lacing hide and fur clothing. Bone comes from butchery.
- **Club** (Stage 0, moved here from the "not yet placed" list): a plain branch for finishing trapped or wounded animals.
- **Marrow:** cracking long bones with the hammerstone gives a fat-rich marrow food (fat is one of the M3 nutrients).

**Later Stone Age (Stage 2), also in M4.1 (the weir in M5) (placed by Block, 2026-12-16):**

- **Stone-tipped spear:** knap a point, split the shaft for a socket, seat the point, glue it (spruce resin, later birch tar) and bind it with sinew or cordage. The same steps as M3.1 hafting plus the planned glue step. Better penetration on larger animals; the point can snap or come loose. Birch tar on flint flakes at Campitello, Italy, is at least 191,000 years old.
- **Stone knife** (a sharp flake with a handle; decided by Block, comes in M4 after spruce resin glue, see the "Stone knife" bullet under "Tools that need fire" in M4): Ötzi's dagger was a flint blade in an ash handle bound with sinew, in a lime-bast sheath.
- **Eyed bone needle,** for the "proper stitching" that hide clothing does best with (Eurasia, about 40,000–20,000 years ago).
- **Pressure flaker** (retoucher): a wooden stick with an antler tip, like Ötzi's. Better retouching of flakes and the tool for fine arrowheads: less quality lost and fewer fractures than the hammerstone.
- **Wattle fish weir:** stakes and hazel wattle set in a V or Z across a current, leading fish into basket traps. Needs upkeep and can be rebuilt for years (one Danish weir was used for at least 43 years). Traps come out for winter.
- **Fishing net:** much bast or nettle cordage knotted into mesh, with bark floats and stone sinkers; a separate net item (see "Cordage"). Big catches for a big fibre cost. The Antrea net (about 8540 BC) was willow bast, about 6 cm mesh and 27–30 m long.
- **Spear-thrower and darts:** a carved board with a hook. More range and power than a thrown spear, before the bow. The oldest known hook is reindeer antler from Combe-Saunière, France, about 19,000 years ago.
- **Bow and arrows:** a seasoned stave carved to an outline, a bowstring (sinew or strong fibre, a separate cordage item), straight shoots for shafts, knapped arrowheads, and fletching set with glue and binding. The best Stone Age ranged weapon. Comes with wildlife. The Holmegaard bows (Denmark, about 7000 BC) are elm; Ötzi carried a yew stave, arrow shafts of wayfaring tree and dogwood, and fletching fixed with birch tar.
- **Pit traps and drive fences,** for deer-sized game: dig a pit with the existing two-step digging, cover it with sticks and leaf litter, and steer herds with fences, as in the pit systems of Scandinavia.
- **Barbed antler points and harpoons,** once antler exists (the groove-and-splinter technique).
- **Birch tar ladder** (birch tar is already planned after spruce resin): the simplest method, condensing tar on a stone, needs about 40 times as much bark as a raised earth structure with a vessel, so a slow, bark-hungry method can come first and a better one later.

Sources: [Schöningen spears redated (Mainz, 2025)](https://press.uni-mainz.de/age-of-schoningen-spears-revised-to-200000-years/); [fire-hardening (Ennos and Chan 2016)](https://pmc.ncbi.nlm.nih.gov/articles/PMC4892246); [Obłazowa boomerang redated (2025)](https://archaeology.org/news/2025/06/30/new-dating-suggests-worlds-oldest-boomerang-was-made-40000-years-ago/); [birch tar (Schmidt et al. 2019)](https://pmc.ncbi.nlm.nih.gov/articles/PMC6825292); [Combe-Saunière spear-thrower hook](https://donsmaps.com/combesauniere.html); [Holmegaard bows](https://en.natmus.dk/historical-knowledge/denmark/prehistoric-period-until-1050-ad/the-mesolithic-period/the-stone-age-hunters-bow-and-arrow/the-worlds-oldest-bows/); [Ötzi's equipment](https://www.iceman.it/en/oetzi/equipment); [Panga ya Saidi trapping](https://www.gea.mpg.de/38631/panga-ya-saidi-small-game-traps); [Norwegian reindeer trapping](https://resolve.cambridge.org/core/journals/antiquity/article/trapping-reindeer-in-south-norway/A231F9EA47AC3A66724A44E83C80623A); [Danish fish traps, weirs and leisters (Syltholm, 2024)](https://www.cambridge.org/core/product/5A369D414D231A844450162B300CD53D); [Sakitari Cave hooks](https://www.smithsonianmag.com/smart-news/worlds-oldest-fish-hooks-discovered-okinawa-180960529/); [Antrea net](https://en.wikipedia.org/wiki/Antrea_Net); [butchery experiment (2024)](https://link.springer.com/article/10.1007/s41982-024-00172-4); [Palaeolithic eyed needles](https://archaeology.org/issues/september-october-2024/artifacts/paleolithic-eyed-needles/); [Old Copper complex](https://en.wikipedia.org/wiki/Old_Copper_complex).

### Tool heads, materials and hafting (decided by Block)

A framework so that metal tools slot in later without new tool code. History supports it: Ötzi's copper axe (about 3300 BC) was a copper blade in a forked yew haft, glued with birch tar and bound with leather, the same steps as stone hafting; native copper was hammered into hooks, awls, knives and points (the Old Copper complex of the Great Lakes, from about 6500 BC); bronze and iron changed the hafting itself (flanged axes and palstaves, then socketed heads, then shaft-hole axes that need no binding).

- **Form and material are separate.** One head item per form (axe head, knife blade, spear point, arrowhead, scraper, fish hook, adze head), with its material in the `cutting_edge` part, as today. Chert is knapped, bone carved, copper cast or hammered, but each makes the same form, so a recipe such as "haft a spear" takes any point. The same idea as one cordage item with a material part.
- **Actions belong to the form, scaled by the material.** A small table in `data/` says what each form does (a knife butchers and carves; an axe chops and splits). The material's traits (hardness, toughness and a new edge-retention trait) scale speed and durability, so copper, bronze and iron are new rows in `materials.json`, not new tools.
- **The hafting method is data.** Each form lists the methods it allows: lashed (socket and binding), glued (adds the resin or tar step), socketed and shaft-hole (metal only; no binding). A method adds or skips steps in the assembly recipe and caps durability. Stone and early copper are lashed or glued; bronze adds socketed; iron adds shaft-hole.
- **Heads and hafts wear separately.** The head loses its edge; the haft can crack. This ties into open question 4 (broken tools leaving parts).
- **Repair follows the material.** Stone is re-knapped (×0.90, as built); copper is cold-hammered and ground (already decided for M8); bronze and iron are whetted with little quality loss.
- **Ammunition is its own category.** Arrows and darts stack (tools stack to 1), and a stack averages quality, like food.
- **Traps and carcasses are entities** stepped in game time by their own helper (like `Fires`), with outcomes rolled from the entity's stable ID and game time, so they stay deterministic for co-op.
- **Compatibility:** existing item IDs (`stone_axe_head`, `hafted_stone_axe`, `chert_flake`) are used by saves and recipes. Keep them and add a form field, rather than renaming them (see "Leave alone" in `CLAUDE.md`). When to make the change is open (question 26).
- **Built, first step (M4.1 batch 4, first draft; `data/tool_forms.json`):**
  - Every tool and head names its `form`: flake, scraper, hand axe, knife, axe, axe head, point, spear.
  - A form's `tool` block is shared by every item of that form, and an item's own block overrides it action by action (`ToolDefs.tool_data`).
  - A form's `edge_role` scales durability by that part's material: the new `edge_retention` trait divided by `edge_ref`, so chert is x1.0 (`ToolDefs.edge_mult`). Bone and metal heads only need materials rows.
  - The first new head is the **spear point** (knapped from a sharp flake; same item whatever its material). It hafts onto a pole as the **stone-tipped spear**: carve the split, seat the point, glue it (optional), then bind.
  - **Birch tar** (the slow first rung of Block's birch-tar ladder: 8 dry birch bark burned against a cold stone beside a fire) is the best glue, x1.15. Ochre pitch is x1.12 and spruce pitch x1.08. Every hafting glue step now tries it first.
  - Hafting methods are listed per form, but they don't yet add steps or cap durability.
  - Heads and hafts don't wear separately yet (question 4).
- **Built, second step (M4.1 batch 4, bone working, first draft):**
  - **Bone** is a material (category `bone`, `edge_retention` 35, so a bone edge lasts half as long as chert). The `cutting_edge` role also takes bone (a role's `also` list), so the **spear point** can be ground from a bone splinter: same item, bone material.
  - A hammerstone cracks a bone into 3 **bone splinters** (the burin and groove-and-splinter technique is not built yet: a sharp flake grooves and whittles for now). Splinters are whittled and ground on a stone into a **bone awl** and an **eyed bone needle** (new craft action `stitch`; the needle is faster). A whole bone makes a **pressure flaker** (new craft action `flake`; bone for now, the antler tip waits for deer, question 24).
  - **Pressure flaking** is an optional last step of the spear point and the scraper when a flaker is carried (x1.08). **Stitched seams** are an optional step of the fur cloak, foot wraps and mitts when an awl or needle is carried (x1.1). Optional steps that need a tool run only if the tool is already carried.
  - Not yet: fewer fractures when pressure flaking, and fishhooks and harpoon points from bone.
- **Built, third step (M4.1 batch 4, bows and spear-throwers, first draft):**
  - **Elm and yew trees** (question 26, Block: species added when an item needs them): elms along the lowland waters, the odd yew under the forest canopy and in the hills, with their own bark, crown, leaf-card and end-grain art and shapes (a vase-shaped elm, a low dark dome of yew). Felled, they give elm and yew raw timber. Every other tree kept its place.
  - **Bow staves** (question 30, Block: a pattern recipe with knots, like chert nodules): wedges split raw timber into 2 staves; any wood works, but the new `bow_limb` role scores yew best, then elm. A stave is carved to the bow's outline on a 16x4 grid; it shows 1 to 3 knots (a recipe's own `flaws` range), which can be kept out of the outline by moving it, and cost quality left inside. Then nocks are cut and a **bowstring** (3 sinew, or 3 cordage twisted together) strings it into a **bow**.
  - **Ammunition** is its own item category (`ammo`): arrows and darts stack and average their quality, have no durability, and carry their own `ammo.damage`. **Arrowheads** (a new head form) are knapped from a sharp flake (optional pressure flaking) or ground from a bone splinter. An **arrow** is a withy shaft, an arrowhead (optionally glued, birch tar best), feathers and sinew; a **dart** the same, made for the spear-thrower.
  - **Shooting** (`Hunting.shoot`): a launcher's `shoot` action names its ammunition, range, power and draw time. Right click shoots one carried arrow or dart along the aim: damage is the ammunition's times the launcher's power, moved by their mean quality; it lands where it stops (pick it up) or breaks (25% on a hit, 10% on a miss). The bow reaches 45 m, the **spear-thrower** (question 31: carved from a stick, with a hook) 32 m with harder-hitting darts; a thrown spear 12-14 m.
  - Not yet: fewer fractures from a pressure flaker, bow wax or fat (question 9), a quiver, and shooting arcs (shots fly straight for now).
- **Built, fourth step (M4.1 batch 4, net and pit trap, first draft):**
  - **Fishing net:** 12 cordage knotted into mesh, with 2 birch bark floats and 2 hammerstone sinkers. It is a water trap like the basket trap, but catches twice as often, and each catch brings in 1 to 3 trout (a trap kind's `count`).
  - **Pit trap:** a pit cover (a light lattice of 6 sticks under 2 leaf litter) laid over the floor of a pit dug at least 1.5 m deep and no wider than a block, so it lies level with the ground. For now it catches wolves and the odd hare; deer and boar join its catch with batch 5. Drive fences wait for the herds.
  - The bow and stone-tipped spear are marked two-handed, like the wooden spear and leister (Block's off-hand rule, question 50).
  - Placed art: the set net shows its float line, birch-bark floats, diamond mesh and stone sinkers; the pit cover a stick lattice under leaf litter. Not yet: stakes in the pit floor.

### Spoilage and preservation (decided by Block)

Simple spoilage comes in the Stone Age, with preservation right after it.

- **Spoilage:** food spoils over game days.
  - **Rate (decided by Block):** warmth and direct sunlight both make food spoil faster; cold slows it. Sunlight only affects food stored in the world, not food you carry (decided by Block).
  - **Stacks (decided by Block):** food of close freshness stacks on its own; bigger differences go in separate stacks, but you can still stack them by hand. Combining always averages the spoil times.
  - **How it shows (decided by Block):** fresh food shows its name and the time until it starts to spoil. Once it starts spoiling it shows as spoiled, with how far along it is (for example "Spoiled cattail root, 40%"), until it is completely spoiled.
  - **Spoiled food (decided by Block):** completely spoiled food becomes a rotten item, a separate item which can go into compost; other uses may come later. Boiling makes partly spoiled food usable, at lower quality (see "Boiling" under M4 Fire).
  - **Eating it unboiled (decided by Block):** eating partly spoiled food without boiling it lowers health and increases hunger.
  - **Health (decided by Block):** a new health meter from 0 to 100 comes with spoilage. Spoiled food lowers it now; animals, falls and injuries can later. It recovers slowly while you're fed, watered, warm and rested. At 0 you die, like the other meters.
  - **Built (first draft):** each food has a fresh life and a spoiling time in `data/items.json` (raw fish keeps 18 game hours, greens 36, cattail roots a week, leached acorn meal a month, at 10 °C). The rate doubles every 10 °C warmer and halves every 10 °C colder, almost stops at freezing, counts nearby fire as warmth, and is 1.5× in daylight under open sky for food lying in the world. Food merges on its own within 15% of a fresh life of each other. Eating spoiling food unboiled gives less food, costs up to 150 kcal and up to 40 health. Boiling it gives fresh boiled food at quality 100 minus up to 60, which scales its food value; roasting doesn't save it. Rotten food is a new "waste" item. Health recovers 1.5 an hour while fed, watered, warm and rested. All numbers are first-draft tuning in `data/survival.json` and `data/items.json`.
  - **Low-health stages (decided by Block):** health has stages: Unwell below 70, Sick below 40 and Gravely ill below 15. They lower crafting quality and, from Sick, movement speed. Gravely ill also stops sprinting.
- **Preservation, also in M4 (decided by Block):**
  - A drying rack (moved here from the "not yet placed" list). The same rack dries bark (decided by Block; see "Drying" under M4 Fire).
    - **Order (decided by Block):** the rack is built now for bark; drying food on it is added with spoilage, which gives it a purpose. (Rack built for bark; see "Drying" under M4 Fire.)
    - **Food drying built (first draft):** raw fish, raw meat, cattail roots and nettle tops hang on the rack one portion at a time and dry into dried fish, dried meat, dried cattail root and dried nettle (30, 36, 48 and 12 game hours; 1.5× faster in daylight under open sky and 1.5× by a fire). While drying they spoil at 0.35× the usual rate, and sunlight on a rack doesn't add to spoiling. Fresh food dries into fresh dried food; food already spoiling stays spoiled. Dried food keeps a month or more (dried cattail root about three months), weighs less, fills less and gives no water; it boils into the boiled version. Which foods dry, and all the numbers, are a first draft open to change.
  - Smoking food over a campfire, with racks and suitable fuel (moved here from the deferred "Storage and preservation" entry). It needs M4 fire.
    - **Built (first draft, `Smoking`):** a drying rack within 1.6 m of a burning or glowing fire smokes raw fish (16 game hours) and raw meat (24) into smoked fish and meat, which keep about two months (dried keeps one). Food spoils at 0.15x while in smoke. The fuel matters: the fire's last wood sets the quality, hardwood 100 and resinous softwood 75 (bitter, less food value). Other rack food still dries. Which foods smoke, the hours and the qualities are first-draft choices, open to change. Green-grass smudge smoke stays with M4.1 (grass uses).
- **Later:** cellars come with M5 building (see "M5: Building"), built as rooms that meet a cellar's criteria; smokehouses are built the same way (decided by Block, 2026-12-16). Cleanliness is designed (see "Food cleanliness") but not yet placed.

Where it goes (decided by Block): spoilage comes with food, so it arrives with M4 foraging, before M5's cellars, which need it. Preservation follows right after it, within M4 (decided by Block).

### Bowls and food storage (decided by Block)

Bowls and sealable food storage come in the Stone Age: in M4, with spoilage and preservation (decided by Block). Hide bags still wait for M4.1 and pottery jars for M8.

- **Bowls (Stage 1):** a bowl carved from raw timber (a carving pattern recipe, like the wooden spade) or a folded birch-bark bowl. Bowls hold meal and flour, mix dough for flatbread, and hold gruel to eat (see "What flour and meal are for" under M4 Foraging). A folded single-sheet birch-bark container from Friesack, Germany, about 8,950 years old, was watertight with no stitching ([Freie Universität Berlin](https://blogs.fu-berlin.de/interactionlab/2023/05/15/a-birch-bark-container-from-friesack/)).
- **Sealable storage (Stages 1–2):**
  - Bark containers with a fitted lid, the seams sealed with spruce resin or birch tar (the same glues planned for hafting). Neolithic potters used birch tar to fix cracks and leaks in their pots ([Archaeology magazine, 2025](https://archaeology.org/news/2025/10/16/neolithic-birch-bark-tar-analyzed/)).
  - Storage pits dug in the ground (with the existing digging) and lined with bark or grass, for bulk dry food such as roasted nuts and acorns. At Staosnaig, Colonsay, about 9,000 years ago, people roasted hundreds of thousands of hazelnuts in pits ([Dig It! Scotland](https://www.digitscotland.com/top-five-mesolithic-discoveries-in-scotland/)).
  - Hide bags come with hide work (M4.1), and pottery jars with M8.
- **What sealing does:** a sealed container slows spoilage and keeps out damp, in line with "preservation stacks with container quality" (see "Storage and preservation" under "Deferred features"). An open bowl or basket gives no protection. How much each container slows spoilage is first-draft tuning.
- **How they're used (decided by Block, 2026-12-16: "mix of both"):** bowls are carried; boxes and pits are set down as food stores.
  - **Built (first draft, `Bowls`; the box and pit now in `Storage`):** a wooden bowl (carved from raw timber) or a folded bark bowl, carried, is needed to put flour or meal on the fire as flatbread (mixing the dough) and to eat gruel. A lidded bark box (fold, pierce, stitch with root lashing, fit a lid, optional pitch seal) set on the ground is a 3 x 2 slot grid: food in it spoils at 0.8x, 0.5x once sealed, and is out of the sun. A storage pit is a hole at least half a block deep, walled in on all sides, lined on its floor with 4 birch bark (0.5x) or 8 cut grass (0.65x): it is a 4 x 3 grid and the ground keeps it 6 °C cooler. The sizes and rates are first-draft choices, open to change; whether a store should also keep out damp waits for weather.

### Storage and carrying containers (asked for by Block, 2026-12-16)

Block asked for proper item storage: early backpacks and placed storage such as baskets and chests, made the way each era made them, and asked for them and the systems needed to craft them to be built (2026-12-16). Design: [proposal](https://claude.ai/artifact/YTaR1eESKiYwuouYjUdsjq).

- **A slot grid like Minecraft and Vintage Story (decided by Block, 2026-12-16):** every container is a grid of slots, one stack per slot, with its shape in data (`container.grid: [columns, rows]`). Opening placed storage shows its grid above your backpack and hotbar; drag, split and shift-click work across them.
- **One system (first draft, `Storage`):** a placeable container is set down with right-click and becomes placed storage that keeps its contents; E opens it, right-click with an item puts the stack in, "Pick it up" in the panel takes it back. Small baskets are picked up full (`carry_full`); big storage must be emptied first. An empty container can be stored inside another; a full one can't. The M4 food stores (the lidded bark box and the lined storage pit) are part of it: each container has its own spoil rate (`container.spoil_mult`, `sealed_mult`; a pit's comes from its lining), food in any set-down container spoils at that rate out of the sun (default 1, the shade rate, for open baskets), and anything else in it cures as if carried. Placed storage, fires, racks, woodpiles, tubs and mortars can't share a spot.
- **Stone Age, built (first draft):** the bark basket (6 slots, 3 x 2, worn or set down), a woven grass basket (twined from cut grass and grass twine: 6 slots, 3 x 2, half the bark basket's weight; this places Block's "coiled or woven grass baskets") and a coiled grass storage basket (4 x 4, too big to wear).
- **Stone Age woodworking for storage, built (first draft; brought forward from M5 because Block asked for the containers and the systems to craft them, 2026-12-16):** wooden wedges (4 carved from raw timber) and a wooden mallet (carved from raw timber; a new "drive" crafting tool with its own Splitting skill). Split planks: lay raw timber down, tap a wedge into the end grain and drive it down with the mallet (the wedge is used up), then hew the faces: 2 planks, which keep the timber's species and condition and season in a woodpile. A split-plank box (6 planks, 4 cordage; 5 x 4, placed only) and the pack frame (a bent stick, 2 planks, 6 cordage, like Ötzi's; worn, 4 x 3). Neolithic people split oak planks with wedges for well linings and houses.
- **Container wear (decided by Block, Q44, first draft; may change later):** a worn basket or frame wears with game hours on your back, faster the fuller it is (`GearWear`, item `durability` in hours at quality 50: grass basket 120, bark basket 360, pack frame 1500; hide bags will sit between bark and wood). When it breaks, everything in it spills on the ground at your feet. Placed storage doesn't wear.
- **Stone Age, with later milestones (suggested, not yet decided):** a belt pouch (belt slot, small items) and hide bag with hide work in M4.1; a withy pack basket and large withy storage basket with M4.1's withies and weaving; a hide bag hung from a branch or tripod as the raised food cache. The pack frame's lashed load (one log or a stack of full blocks) waits for the sledge and travois.
- **Metal ages and later (suggested):** carved wooden chests with a lid (Copper and Bronze Age, chisel joints), leather satchels, iron-bound chests with a lock (Iron Age; the lock matters for co-op), and crates, barrels and a framed canvas knapsack (industrial). Pottery jars stay in M8.

### Maps (decided by Block, 2026-12-16)

From Block's features document. Maps are physical items the player makes and improves. They are never automatic or free.

- **Position arrow:** a simple directional arrow, in the map's art style, shows where the player is and which way they face, updating in real time. Each player's arrow has its own colour, and the system is ready to show every player's arrow once co-op exists.
- **Held in the off-hand:** a map works as a minimap only while held in the off-hand. That limits actions that need both hands and gives carried weight a purpose. The game has no off-hand yet; Block decided it gets one (2026-12-16, see question 50).
- **Updating:** a map held in the off-hand updates the arrow and its data in real time. A map that isn't held needs a short action (an animation) to update its area and the player's recorded position.
- **Coverage in real distances:** the test world is 512 × 512 m. The first one or two tiers cover less (for example 128–256 m on a side); good-quality higher Stone Age maps cover up to about 1024 × 1024 m; later tiers cover very large areas, so a few pages serve tens of thousands of blocks or long journeys.
- **Pages:** players can carry several maps. Early maps are switched by hand; later, better maps stack their pages and show the right one for where the player is. Regions can be named to keep them organised (optional).
- **What gets recorded:** the player doesn't have to mark every detail. Significant places visited or marked are recorded; higher quality fills in more useful information.
- **Materials and quality:** early maps are carved or painted on wood, bark or stone. Better tools, materials and crafting quality improve clarity, durability, precision and coverage. Maps are items: carried, dropped, stored, damaged or destroyed.
- **Stone Age tiers (decided by Block, 2026-12-16):**
  - **Crude stone** (pecked or scratched limestone or fieldstone): the least detail; can't be used in the off-hand.
  - **Birch bark:** simple scratched marks; cracks and fades over time; can't be used in the off-hand.
  - **Thin wooden slab:** clearer carved or ochre detail; the first practical portable minimap tier.
  - **Larger bound or multi-page wooden maps:** bigger coverage, but too large and heavy for the off-hand.
  - **Look (Block's concept art, 2026-12-16):** [`docs/concepts/map_tiers_stone_age.jpg`](docs/concepts/map_tiers_stone_age.jpg) shows the four tiers: a pecked stone slab, a curling bark sheet that rolls up, a wooden slab with a cord through a hole and ochre accents, and a book of wooden boards bound to a rod with cord. Map art follows it and `docs/texture_style.md`. The symbols on it (peaks, trees, rivers, a sun) suggest the map's own art style, which the position arrow matches.
- **Connections:** the quality, material condition and tool-stage rules; pigments and painting (M5); co-op player markers.
- **When (decided by Block, 2026-12-16):** now, before M5: Block asked for the four Stone Age tiers to be built straight away (closes question 49). Later tiers come with each later age.
- **The off-hand (decided by Block, 2026-12-16):** a real off-hand slot for general use, not only for maps. Any one-handed item can go in it; items marked `two_handed` can't. Two-handed work is **blocked** while the off-hand is full, not slowed (decided by Block, 2026-12-16); press F to put the off-hand item away. **Which work is two-handed (decided by Block, 2026-12-16, Q50):** realistic logic: using a digging stick, wooden spade, hafted axe, fire drill, bow drill, spear or leister, and any action that needs a braced stance or both hands on the tool. One-handed actions stay open with the off-hand full: eating, drinking, using a flake or knife, placing small items.
- **Coverage (decided by Block, 2026-12-16, Q70):** keep the Stone Age sizes: stone 96–160 m, bark 128–224 m, thin slab 192–320 m, bound 256–512 m per page (up to 4 pages). Future tiers follow the same pattern: each age roughly doubles useful coverage, while the early maps of an age stay smaller and less convenient.
- **Marking pace and sight (decided by Block, 2026-12-16, Q71):** strokes and update range scale with tier: low tiers see less and take more strokes, higher tiers see further in fewer. The range should be large enough that marking isn't tedious but within a believable visual distance for the era (roughly what a person could observe and remember from a vantage point).
- **Damage and fading (decided by Block, 2026-12-16, Q73):** lower tiers lose quality over time (fade, crack, blur); the player can touch them up to restore quality (a short action with fitting tools or pigments). Higher tiers don't fade from age alone; they lose quality only if the player dies carrying them. Optional later: wetness and fire can damage any map.
- **Off-hand use (decided by Block, 2026-12-16, Q74):** set by tier, size and weight: crude stone and birch bark are too heavy or brittle (two-handed, not in the off-hand); the thin slab is light and durable enough (off-hand); larger bound maps are too big and heavy (two-handed).
- **Built (first draft, 2026-12-16; branch `claude/project-thread-1apdpu`):** numbers in `data/maps.json`, rules in `Maps`, the off-hand in `Hands`. The sizes, sight scaling, wear rules and off-hand tiers were decided by Block (questions 50, 70, 71, 73, 74); the exact numbers are first-draft tuning.
  - **The off-hand slot:** `offhand:0` in every inventory, kept out of crafting's areas but weighed and dropped on death. F swaps the held hotbar item with it; it shows right of the hotbar and beside the Back slot on the Tab screen. Two-handed items (`two_handed` in `data/items.json`: digging sticks, the spade, the hafted axe, fire and bow drills, spears, the leister, the bow, and the stone, bark and bound maps) can't go in it. While it holds anything, using (swinging, throwing or shooting) a two-handed tool, knapping, hewing, driving wedges, weaving, felling or splitting with an axe, and marking or touching up a map are refused with a message (blocked, Block's answer to question 50). Carving with a flake or knife stays open (one-handed, per Block's answer); the bow was added to the two-handed list as a both-hands tool (`claude/maps-answers`).
  - **Making the four tiers:** crude stone map (a flat fieldstone rubbed flat and pecked with a hammerstone); birch bark map (one sheet trimmed and pressed); wooden slab map (a plank hewn thin and scraped, a cord through a corner hole, and an optional ochre step that adds quality and ochre accents); bound wooden map (four planks hewn to leaves and bound to a pole spine with three cordage, optional ochre).
  - **Marking (the update action):** hold R with a map in hand. After a few strokes it marks the ground within sight. Scaled by tier (Block, Q71; `claude/maps-answers`): stone 8 strokes and 24 m, bark 6 and 32 m, slab 5 and 48 m, bound 4 and 64 m onto the current page, and your arrow: where you stood, which way you faced, and when. It needs the off-hand free and a carried tool that can mark it: a hammerstone or a sharp edge for stone, a sharp edge for the others. Walking off mid-way starts it again.
  - **Pages and coverage:** a page is laid out centred where it is first marked, and keeps its size: the side grows with quality (stone 96 to 160 m, bark 128 to 224 m, slab 192 to 320 m, bound 256 to 512 m a page) over a grid of 12, 16, 24 or 32 squares a side. The bound map has four pages, turned by hand ([ and ] or buttons on the map screen); a good one covers about 1024 m. Off the page's edge, marking fails and says so. A page can be named.
  - **What each tier shows:** water and bare rock on every tier, hills (ground at or above `hill_y`) on every tier, forest from bark up, and your fires, storage, woodpiles and traps (marks) on the slab and bound maps. Lower quality draws symbols less exactly. Scratched bark fades: squares marked more than 20 game days ago drop out.
  - **Wear and touch-ups (Block, Q73; built on `claude/maps-answers`):** the stone and bark maps lose quality with age (`wear` in `data/maps.json`: stone 0.5 and bark 1.5 quality a game day, never below 10), drawn as blurred marks, pits on stone and cracks on bark. Hold Shift+R with one in hand (a few strokes, the off-hand free, a hammerstone or sharp edge for stone, a sharp edge for bark) to touch it up: back to the quality it was made at, and its still-visible bark squares count as freshly marked (faded ones are gone). The slab and bound maps don't age; dying while carrying one costs it 15 quality for good (`death_q_loss`; the touch-up can't undo it). Touch-ups use tools only so far: pigments wait for M5 painting.
  - **Reading it:** M opens the map in hand (or else in the off-hand) on the map screen (`MapPanel`, drawn by `MapCanvas` in each tier's look). The wooden slab held in the off-hand is live: it marks the ground every 4 m you walk without any action and shows as a minimap at the top right, with your arrow moving in real time. Other maps show your arrow where you last marked it.
  - **Arrows and co-op:** each page keeps every player's last arrow by player id, drawn in that player's colour (`player_colors` in `data/maps.json`).
  - **Art:** icons (generator `icons_maps.py`), held models for the main hand and the off-hand (`MapModels`, after Block's concept art), a look per tier on the map screen; on the ground they use the plain sheet shape for now. Preview: `previews/maps/maps_preview_v1.png` in the project files.
  - **Worn trails (Block, question 72; built on `claude/project-thread-1apdpu`):** the slab and bound maps also record trails (`trails` in their `records`). Marking sets each map square in sight from `Trails` wear: a square with at least `trail_cols` (2) columns walked bare shows a dashed trail, drawn heavier where they are packed earth, and squares in sight are set afresh so a grown-over trail drops off at the next marking. Merely trodden grass and a single worn spot aren't drawn. The live slab draws them on the minimap as you walk. Stone and bark maps record no trails.
  - **Not built yet:** wet or burned maps (optional later, Block), pages that turn themselves (later tiers), shared marks between players, painting with pigments (M5).

### Food cleanliness (decided by Block, 2026-12-16)

From Block's features document. Cleanliness is a value the player can read, and it affects food safety and the quality of prepared food.

- Food can be cut or prepared on any solid flat surface. A dirty or unsuitable surface works, but worse.
- A cutting board, a polished stone surface or, later, a washable metal surface gives cleaner results.
- Surfaces get dirtier with use and can be cleaned (washed with water, scraped and so on). Some materials are easier to keep clean than others.
- Poor cleanliness raises the chance of faster spoilage or lowers the quality of the finished food; good cleanliness keeps its quality.
- Cleanliness shows when inspecting the surface or the food ("every hidden value can be read").
- Builds on spoilage (`Spoilage`), cooking and preparation, and the material and quality rules. Where it goes is open (question 53).

## Status

| Milestone | What | Status |
|---|---|---|
| M0 – M0.2.1 | Voxel technical spike | First draft built |
| M1 – M1.2 | Data foundation, inventory, durability, HUD | First draft built |
| M2 | Gathering, crafting framework, tool stages, curing | First draft built |
| M3 | Survival meters, wetness, death and respawn | First draft built |
| M3.1 | Crafting depth: flaws, outline placement, risk preview, salvage, staged assembly, repair, skill | First draft built |
| M3.2 | Display units: metric or US (asked for by Kyle) | First draft built |
| M4 | Fire and foraging | Fire, firewood, kindling, woodpiles, boiling, drying rack for bark, fire-hardening, resin glue, stone knife, wild plants, cattail roots, spoilage and health, food drying, acorns, carried embers, pitch sealing, mortar and pestle, ochre glue, flint and pyrite sparks, heat-treating chert, smoking, bowls and food storage: first draft built. Tall grass (asked for by Block): first draft built. Textures for the new items: built (Block's rule: every current item textured first) |
| World gen 1 | A bigger world: biomes (forest, plains, hills), streams joining a river, ponds (decided by Block) | First draft built: 512 m map, biome layers, a river with 3 streams and ponds; generated entities saved as changes only |
| M4.1 | Fish, small game and wildlife: the first animals, hunting, trapping, fishing and butchering (decided by Block) | All five planned batches and weaving: first draft built, on main. Left over, not started: the items under "Not started" and "Waiting on other work" in "Where M4.1 stands" under M4.1 |
| Storage | Storage containers on a slot grid (asked for by Block; see "Storage and carrying containers") | Grid storage, set-down baskets, woven grass basket, coiled storage basket, wedges, mallet, split planks, plank box and pack frame: first draft built |
| Block storage | Block storage rework: 16-bit block states from `data/blocks.json`, chunk palettes, per-block data, shapes (decided by Block; see "Code structure") | Step 1 (states, palettes, per-block data, saves by name): first draft built. Step 2, shapes (posts and bedding, support and falling): first draft built. Sloped faces (roofs), facing and the other shapes: planned |
| M5 | Building, with shelter, new block types and lighting (decided by Block) | In progress: PRs 1 to 3 (walls and openings; rooms, shelter classes and warmth; beams and rafters) are on main. PR 4, roofs (sloped faces, thatch, bark and sod coverings on rafters, ridge caps), first draft built on `claude/m5-roofs`. Next: cellars, smokehouses and the chimney (see "How M5 is built" under M5) |
| M6 | Stone Age playtest and tuning, with a minimal co-op for 2–4 players (co-op part asked for by Block, 2026-12-16) | Co-op playtest (listen server, join by address, remote players, world and entity sync, rejoin): first draft on main (PR 85); other players' held tools, swings and work sounds on `claude/project-thread-ld30io`. Tuning: planned |
| M8 | Copper bridge | Planned |
| Later | Bronze, iron, kinetics, industry | Not started |
| Art | Block and item textures (decided by Block; see "Art and textures") | Every block, standing tree (bark, leaves and needles, varied natural shapes), fallen log, stump (bark and end grain), built piece (fire pit, rack, woodpile, vessel, workpiece), item on the ground, held item, every wild plant and the batch 1 wildlife (hare, grouse, trout, wolf) textured, and every current item has an icon. Tall grass art: with the tall grass work. Plant growth stages: two looks per stage for every plant, four tall grass clump shapes (asked for by Block) |
| HUD and equipment | A tighter HUD, and a Tab equipment screen with the player model wearing clothes, bags and belts (asked for by Block, 2026-12-16) | HUD pass, player model, wear slots, equipment screen, clothing totals, belts with hang points and quick-draw, HUD size, structure class on the HUD and a Surroundings panel: first draft built, all on main. Still to do: the Surroundings panel and HUD structure line read real weather, seasons, regions and M5 room evaluation once those exist |
| Maps | Stone Age maps and the off-hand slot (decided by Block, 2026-12-16; see "Maps") | Four tiers (crude stone, birch bark, wooden slab, bound wooden map), marking with R, live slab minimap in the off-hand, hand-turned pages: first draft on main (PR 74). Block's answers to questions 50, 70, 71, 73 and 74 (sight scaling, wear and touch-ups, death damage, carving one-handed, bow two-handed) built on `claude/project-thread-1apdpu` (PR 81); question 72 (what each tier records) still open |
| Co-op | Full co-op, last: after the metal ages and industry (moved from M7; decided by Block). A minimal listen-server co-op came forward into M6 for the Stone Age playtest (decided by Block, 2026-12-16) | Full co-op (dedicated server, 2–8 players, streaming): planned |

"First draft built" means a basic version is in the game, not that it is finished. Every system built so far is a draft that will be updated as development continues.

Milestones M4 to M8 are a proposal: their order and grouping can still change. Co-op was M7; Block moved it to the end of the plan, after the metal ages (developed first) and industry. It keeps no number for now, and M8 keeps its number so the references to it stay valid. On 2026-12-16 Block brought a minimal co-op (a listen server for 2–4 players) forward into M6, so the Stone Age playtest can be played together; the rest of co-op stays at the end.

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
- **M4 firewood, kindling and woodpiles, first draft.** Rules in `Firewood` and `Woodpiles`, numbers in `data/fire.json`. Swing an axe at raw timber on the ground to split it into firewood plus kindling and scraps (hand axe 60%, hafted axe 80% firewood); swing an axe or flake at firewood or a stick for kindling. Wood seasons only in a woodpile (raw timber 48 game hours, firewood 24, kindling and scraps 12). Dry scraps are tinder; whole sticks are half as good as split kindling. Save version 8.

## Planned

### M4: Fire and foraging

Fire and foraging come together: foraged food is what you cook, and acorns need water and time before they are worth eating.

**Who builds what (decided by Block):** who takes each part of M4, and the order beyond the dependencies below, is decided as the work goes.

**Fire** (first draft built; see "Built so far". Firewood, kindling, woodpile drying, the fire pit with ash, bark water containers and boiling in a bark pot are built too. Hot-stone boiling with tongs in a bark tub and drying bark on a rack are built too. Rain comes with weather.)

- Ignition with a fire drill or bow drill. Tinder dryness matters. (Built.)
- **The drills (decided by Kyle, built):** a fire drill is a stick (the spindle) plus raw timber (the hearth board). A bow drill adds a second stick and cordage. Both need dry wood: green wood can't make a drill.
- **Lighting never fails by chance (decided by Kyle, built):** damp tinder, a poor drill, or cold or tired hands only add strokes.
- **Dry wood on day 1 (decided by Kyle, built):** dead fallen logs lie near trees, so dry raw timber exists from the start.
- **Fuel until firewood exists (decided by Kyle, built):** raw timber (item ID `billet`) stood in as fuel. Firewood is now in `data/fire.json` (`pieces`) as fuel, and raw timber still burns too. Wood scraps are a tinder item with dryness entries there (built).
- A fire registers in `GameAuthority.warmth_sources` (built in M3) to warm nearby players, and dries wet clothes faster (drying already scales with felt warmth). (Built.)
- Cooking methods: roasting first, which turns food into its `cooks_into` item (the cooked items exist since M3). Drying depends on racks (the drying rack comes with spoilage; see "Spoilage and preservation" under "Tool stages"). (Roasting is built; drying is not.)
- **Boiling (decided by Block):** both Stone Age methods, with pottery (M8) later making boiling direct and bigger. Not built yet.
  - **Bark pot on embers:** a watertight birch-bark container of water set on coals (not open flame). Simple, small and fragile; it burns if it boils dry. Comes with M4 fire, once a watertight bark container exists.
    - **Built (first draft):** right-click a filled bark container onto a fire's embers (refused on a burning fire). A litre takes 20 game minutes to boil, only on embers; raw food right-clicked onto the fire then goes into the pot (2 portions per litre) and boils in 15 minutes, while 0.6 litre an hour steams away. If the fire flares up under it, or it boils dry, the bark burns with what's in it. E takes the boiled food, then the pot. The numbers are first-draft tuning in `data/fire.json`.
  - **Hot-stone boiling:** stones heated in the fire, dropped into water in a watertight bark or hide container (or a hide-lined pit). Slower and more work, but bigger batches. Bark containers come with fire; hide containers with hide work.
    - **The bark container for it (decided by Block):** a new, bigger bark tub (3 litres) that works both ways: set down on the ground for hot stones, or set on embers as a bigger pot.
    - **Built (first draft):** the bark tub is a steps recipe (4 sheets of birch bark, 4 root lashing) and the tongs one too (split a stick partway with a flake, bend the arms). Right-click a hammerstone or chert nodule onto a burning or glowing fire to heat it (up to 6 stones); it's hot after 30 game minutes. Each heating can crack it: about 3% for sound granite, 12% for limestone and 30% for chert at first, rising with every heating, and 1.6× for weathered or 2.5× for flawed stones; a cracked stone is lost. Right-click a filled tub onto the ground to set it down and raw food into it (2 portions per litre). With tongs, hold the left mouse button on the fire to lift out a hot stone (it stays hot 10 minutes) and on the tub to drop it in. A litre needs 1.5 stones' heat to boil; each stone from then on keeps a litre boiling 10 minutes, and between stones the water cools. Spent stones are lifted out with the tongs and reheated; the tub is picked up with E once the food and stones are out. Stones in a dead fire cool and come back by hand. All numbers are first-draft tuning in `data/fire.json`.
  - **Pottery (M8):** direct boiling, bigger and more durable.
  - **Water containers (decided by Block):** birch bark stitched with spruce-root lashing, so the lashing comes into M4 too. They come in M4, before boiling, which needs them.
  - **Drinking from them (decided by Block):** you can drink from a filled container anywhere, not only at the stream. A container holds about a litre to start, tuned in playtests.
  - **Built (first draft):** spruce roots are dug up by loosening dirt or grass within 3 m of a standing spruce (up to 4 per tree), and split into 2 root lashing with a flake (a steps recipe). The bark water container is a steps recipe: fold 2 sheets of birch bark, pierce stitch holes, stitch with 2 root lashing. Right-click water with it to fill it (1 litre); right-click anywhere else to drink a sip (0.25 litre, the same +10 water as a sip at the stream, so 4 sips). The water adds its weight. How roots are found, the recipe amounts and the sip size are first-draft choices, open to change. Bark containers wearing out isn't modelled.
  - **Sealing with pitch (decided by Block: unsealed ones slowly leak):** stitched bark seams leak; spruce pitch worked into them stops it. **Built (first draft):** the bark container and bark tub recipes end with an optional step, "seal the seams with spruce pitch" (1 pitch for the container, 2 for the tub), skipped when you have none. **Leaking depends on how a container is made (decided by Block, from real examples; replaces "every primitive container leaks"):** stitched birch bark and most woven baskets leak until sealed with pitch; folded single-sheet birch bark, rawhide, paunch and hide bags, wooden bowls carved from one piece, and gourds hold water as made (hide seeps a little); low-fired pottery (M8) seeps slowly unless burnished or coated with pitch or fat. Each container's rate is its own data (`leak_l_per_hour`, 0 for watertight ones). Both built containers are stitched bark, so they leak: an unsealed one loses 0.1 l an hour (the tub 0.15) of game time, carried, lying on the ground, set down as a tub or on the fire as a pot, and its label says it leaks; a sealed one holds water indefinitely (`Sealing`; rates in `data/items.json`). **A container can be sealed at any time (decided by Block):** right-click with spruce pitch selected seals the tub or pot you aim at, otherwise the first unsealed container you carry (1 pitch for a container, 2 for a tub).
  - **Boiled foods (decided by Block):** boiling makes a boiled version of each existing food. Stews that combine several ingredients come later. (Built: boiled cattail root, ramps, dandelion greens, fish and meat, each about as filling as the roasted version, wetter, with greens losing a little. Acorn meal is already leached and cooked; acorn leaching comes with foraging.)
  - **What boiling is for (decided by Block):** cooking, and making partly spoiled food usable again, at lower quality. Crafting uses are added as crafting ideas come, each mirroring a real-world use.
  - **Heating stones (decided by Block):** every heating can crack a stone, and the chance grows with each use. Each stone type's heating quality reflects how well it stands up to heat. The ranking was worked out from published heating studies, at Block's request:
    - **Granite, best of the game's stones:** it survives many heatings but weakens a little each time. Its quartz expands suddenly at 573 °C and its minerals expand at different rates, so cracks grow with every heating.
    - **Limestone, fair for a few uses:** in a hot fire (around 900 °C) it starts turning to quicklime and crumbles, and it falls apart in water.
    - **Chert, worst:** boiling stones work best above about 500 °C, but chert crazes and fractures when heated too hot or too fast (above about 450 °C), and it can burst.
    - Weathered or flawed stones crack sooner: heat mainly widens the cracks a stone already has.
    - If soapstone is ever added, it is the best: it doesn't break when heated and holds heat better than other materials, which is why it was prized for cooking stones and pots.
    - **Which stones (decided by Block):** the stones along the stream (picked up today as hammerstones, granite or limestone) and chert nodules all work as heating stones, as long as they meet the quality and cracking rules above. There's no separate heating-stone item.
  - **Tongs (decided by Block):** hot stones are moved with tongs made from green sticks, not by hand.
  - **Batch sizes and times (decided by Block):** start with reasonable numbers when boiling is built, then tune them from playtests.
- Fire stages: tinder → kindling → fuel. (Built, with embers and out after them.)
- **Fire pit and ash (decided by Block):** a burned-out fire leaves its base, a fire pit, so it's easy to relight. Burning builds up ash, and with too much ash the fire won't burn. The wooden spade clears the ash, which can be collected as fertilizer. Using the spade when no ash is left removes the fire pit. (Built, first draft: a burned-out fire stays as a fire pit that takes new tinder. Every piece that burns leaves 5% of its weight as ash; at 2 kg the fire is choked (nothing new catches and it can't be lit). A wooden spade swung at a cold pit scoops out 0.25 kg per swing as a wood ash item, and fills the pit in once no ash is left. The amounts are first-draft tuning in `data/fire.json`; ash as fertilizer comes with farming.)
- A fuel table by wood species and condition, covering burn time, heat and ease of lighting. (Built: burn time by species and weight, heat by species and condition, ease of lighting by condition only.)
- **Firewood (decided by Block):** raw timber is split into firewood.
  - Firewood keeps the timber's species and condition (green or seasoned), which feed the fuel table.
  - Split firewood seasons faster than whole raw timber. Green wood takes 48 game hours now; the firewood time is a tuning number for M4.
  - In M4 the axes split it: a hand axe or a hafted axe. Wedges and a mallet come with the next batch of tool additions, within the next few milestones (decided by Block).
  - **Splitting is a swing (decided by Block):** you swing the axe at raw timber lying on the ground, the way bark is stripped, not a recipe in the craft panel.
  - **Yields (decided by Block):** wedges and a mallet give about 90% firewood, a hafted axe about 80%, and a hand axe about 60%, which makes the most scraps; the rest is scraps. Tool quality changes the total by about 5% either way.
  - Scraps (shavings, splinters and the like) are a usable item: dried, they serve at least as tinder or kindling, feeding the tinder → kindling → fuel stages and tinder dryness above, and other uses may come later. Larger offcuts count as kindling (decided by Block).
  - **Kindling (decided by Block):** shaving with a flake and splitting with an axe both turn firewood and sticks into kindling. Both are swings at the piece lying on the ground, like splitting firewood (decided by Block). Whole sticks still count as kindling, but less efficiently than processed pieces.
  - **Built (first draft):** splitting, kindling, scraps and the yields above, in the `Firewood` helper. One raw timber is 8 pieces' worth by weight; at average quality a hand axe gives 5 firewood and a hafted axe 6, and each piece that isn't firewood comes out as one kindling and one wood scraps. Dry scraps are tinder (green scraps won't take a spark) and count as kindling on a fire that already has tinder. Whole sticks get fuel going half as fast as split kindling (12 minutes instead of 6). Firewood seasons in 24 game hours, kindling and scraps in 12. These numbers are first-draft tuning, in `data/fire.json` and `data/items.json`.
- **Drying (decided by Block, moved into M4 from "Follow-ups from M2" by Block):** wood dries only when stacked in a woodpile, and bark only on a rack (the same rack that dries food; decided by Block), both in a dry place out of the rain. A roof keeps rain off but isn't required. The rain check comes with weather.
  - **Built for wood (first draft):** wood seasons only stacked in a woodpile (the `Woodpiles` helper). Carried wood, loose wood on the ground and logs no longer season. Right-click firewood onto the ground to start a pile (raw timber and sticks are craft stock, so right-click lays them as a workpiece); any wood can then be stacked on it, up to 36 kg; E takes back the driest piece. How a pile is started, its size and the take-back order are first-draft choices, open to change.
  - **Built for bark (first draft):** the drying rack is a steps recipe (4 sticks set up as an A-frame with a crossbar, 2 root lashing). Right-click it onto the ground to set it up; right-click birch bark onto it to hang it (up to 12 pieces). Bark dries in 24 game hours, only on a rack: it no longer rets on the ground or in the pack (nettle still rets on the ground). E takes back the driest piece, then the empty rack. Dry bark makes better tinder (95% dry against 75% fresh); fresh bark is still what containers are made from. The recipe, size and drying time are first-draft choices, open to change. Food drying joins the rack with spoilage (decided by Block).
- Heat and light radius, which feeds body temperature. (Built.)
- **Rain puts out fires (decided by Block).** It comes with weather, which is deferred. Fire spread is deferred too.
- **Flint and pyrite sparks (decided by Block, 2026-12-16):** strike a flint or chert edge against pyrite to throw sparks into tinder or amadou. Faster than a drill but needs pyrite, a rarer find (a new stone, found in outcrops). It pairs with the amadou ember-catcher (tall grass, PR 19). Neanderthals made fire this way about 50,000 years ago: flint hand axes from French sites carry the wear of striking pyrite ([Leiden University](https://www.universiteitleiden.nl/en/news/2018/07/neanderthals-could-make-fire)).
  - **Built (first draft, `Sparks`):** pyrite nodules lie at the grassy foot of the limestone hill, rarer than ochre, dug with a digging stick (1 nodule; another shows after 30 game days). Hold the nodule on the hotbar and hold LMB on laid tinder, carrying a flint or chert striker (sharp flake, nodule, core or hand axe). Without amadou, only tinder at least 90% dry catches (dried birch bark or grass): 11 strikes on dry bark, about 4 s against 12 s for a fire drill. Carrying amadou, the sparks catch on it first: any tinder, half the strikes, one amadou used. The numbers and which items strike are first-draft choices, open to change. Still open: whether the striker wears too (now only the pyrite does), and whether sparks onto amadou should also make smouldering amadou to carry.

- **Carrying embers with amadou (from the wild plants Block decided on; see PR #19's "More wild plants"):** horse-hoof fungus grows on birches, mostly dead fallen ones. E knocks a bracket off by hand; it doesn't grow back. A flake and pounding turn one into 2 amadou. Right-click amadou onto a burning or glowing fire and it catches an ember that keeps for 4 game hours in the pack. Right-click that onto laid tinder to light the fire without a drill; after its hours it burns out. (Built, first draft; numbers in `data/items.json`, rules in `Embers`.) Still open: whether water or rain puts a carried ember out, and whether amadou should also be tinder on its own.

**Tools that need fire** (see "Tool stages")

- **Fire-hardening (decided by Block):** stays in M4, for wooden tools such as digging sticks: a harder, longer-lasting point. The fire-hardened spear moved to M4.1, where it's first used, and reuses it (decided by Block).
  - **How (decided by Block):** lay the point on a fire's embers and take it off in time, like cooking; left too long it chars.
  - **Built (first draft, `FireHardening`):** right-click a digging stick onto embers (refused on an open flame; 2 at a time). After 10 game minutes the point is hardened: +5 quality (up to its stage ceiling) and 1.5× the durability, and the label says "fire-hardened". Past 25 minutes it chars and loses a quarter of its quality. If the fire flares up it heats 3× as fast. E takes it off; taking it off early keeps the progress. Re-edging carves the hardened wood away. The numbers are first-draft tuning in `data/fire.json`.
- **Hafting glue (decided by Block):** spruce resin first; birch tar later (see "Stone Age slice features not yet placed in a milestone"). Gluing is an optional step added to hafting (M3.1 hafting is carve a socket, seat the head, bind with cordage): a properly glued head raises the tool's quality.
  - **Making the glue (decided by Block):** resin scraped off spruces, warmed with wood ash on embers into pitch.
  - **Built (first draft, `Resin`):** hold LMB with a sharp flake on a standing spruce to scrape a lump of resin (4 swings; 3 lumps a tree, and a scraped tree weeps one more every 48 game hours). Spruce pitch is a steps recipe on the resin: warm 2 resin by the embers, then stir in 1 wood ash, both needing a burning fire or embers within 2 m of the workpiece (a new `fire` stage flag); it makes 2 pitch. The hafted axe has a new optional step between seating and binding: glue the head with 1 pitch, a x1.08 quality modifier. Optional steps (a new `optional` stage flag) are skipped when you don't have what they use. The amounts, regrowth and bonus are first-draft choices, open to change.
  - **Ochre in the glue (decided by Block).** **Built (first draft):** red ochre seams lie at the grassy foot of the limestone hill. They are dug like roots: 2 lumps, and the seam shows more after 20 game days. Pound the lumps to ochre powder in the mortar. Ochre pitch is spruce resin warmed by the embers with ochre powder stirred in, and it makes 2. A gluing step uses ochre pitch first when you carry some, for a x1.12 quality modifier against x1.08 for plain pitch (a new stage key, `alt`). The amounts and bonus are first-draft choices, open to change.
- **Stone knife (decided by Block, placed in M4 right after the resin glue by Block):** a sharp flake given a handle. Carve a short handle from a stick, cut a slot, seat the flake, glue it if you like, bind it with cordage (sinew later). It cuts, carves and (later) butchers faster than a bare flake and lasts longer, and a worn flake can be retouched in the handle or swapped for a new one.
  - **Built (first draft):** a steps recipe on a stick: carve the handle, cut the slot (both with a cutting tool), seat a sharp flake, the optional pitch glue step, bind with cordage. The blade keeps the flake's quality (parts: blade 0.6, handle 0.25, binding 0.15). It carves 1.3× as fast as a flake (the flake is 1.0), peels bark and shaves kindling in fewer swings, and has 150 uses at quality 50 (a flake has 60). A worn knife is laid down like any worn tool: retouch the flake with a hammerstone (a repair, -10% quality), or swap in a new sharp flake (a repair with a new `replace_part` key: the blade takes the new flake's quality, durability is full, and the old glue is lost). The speeds and uses are first-draft choices, open to change.
- **Heat-treating chert (placed by Block, 2026-12-16):** bury nodules under a fire pit, burn a hot fire over them, and dig them out the next day. Treated stone flakes more easily (fewer fractures, higher knapping quality) and turns glossy and red. Builds on the fire pit and knapping. Silcrete was heat-treated this way at Pinnacle Point, South Africa, about 164,000 years ago ([ASU](https://news.asu.edu/content/early-modern-humans-use-fire-engineer-tools)).
  - **Built (first draft, `HeatTreating`):** right-click chert nodules or cores onto a bare fire pit to bury them (up to 4). A fire over them for 3 game hours treats them (embers count half); after 8 hours with no fire, E on the bare pit digs them out. Treated chert has a new `heat_treated` condition: fracture x1.1 (fewer knapping fractures, better edge), toughness x0.9; 10% craze and come out flawed. Glossy red appearance waits for item textures. The numbers are first-draft choices, open to change.
- **Ochre in hafting glue (decided by Block, 2026-12-16):** red ochre, dug from deposits and ground in the mortar, mixed into the resin pitch gives a stronger glue that is less brittle and holds up in damp (a higher quality bonus than plain pitch). Ochre in plant gum made such glue on tools from Sibudu Cave, South Africa, about 70,000 years ago ([Wadley et al. 2009](https://pmc.ncbi.nlm.nih.gov/articles/PMC2700998)). Pigments and painting come in M5.

**Foraging** (the food items and eating exist since M3; this puts them in the world)

- **Plants gathered with E:** ramps, dandelion greens and nettle tops, in the damp valley and the meadows. They work like the existing nettle patches. Nettle patches give fibre today; their tops become food too.
- **Cattail roots at the stream edge.** They need digging, and wading in gets you wet under the M3 wetness rules.
  - **Built (first draft):** cattail stands grow in the shallows at the stream's edge, rooted in the bed under about a block of water, so reaching them means wading in. E can't pull them: hold LMB with a digging stick (any tool that loosens) to dig out 2 roots (4 swings with an improvised stick). A dug stand grows back in 5 game days. Any species in `data/plants.json` with `"dig"` works the same way, so other root plants plug in as data.
- **Acorns gathered under oaks,** then leached in water over game time (like retting) into the existing acorn meal. **Leaching (decided by Block):** in a container set in the stream, or faster by boiling.
  - **Built (first draft):** acorns lie under oaks (a plant species `oak_acorns`, `where: under_oak`, within 3 blocks of an oak). E gathers 6, and more fall after 10 game days (seasons aren't modelled yet). Raw acorns are refused as too bitter. To leach them in the stream, right-click the water with a full bark tub: it is set on the bed in the shallows, and acorns in it become acorn meal after 36 game hours. A tub in the stream takes only acorns. Boiling them in a pot or tub works in 60 game minutes of boiling (a new per-item `boil_minutes`). Acorns keep about three months. The counts and times are first-draft choices, open to change.
- **Mortar and pestle (decided by Block: an early mortar in M4 foraging that grinds acorns and dried cattail roots).**
  - **Built (first draft, `Mortars`):** a stone mortar is a steps recipe on a hammerstone: peck a hollow with another hammerstone, then grind it smooth. Right-click it onto the ground to set it down, put up to 4 portions of acorns or dried cattail roots in the hollow, and hold LMB with a hammerstone as the pestle (it wears). Every 6 pounds (acorns) or 5 (cattail) grind one portion. Acorns become ground acorns, which leach in 12 game hours in the stream or 30 minutes of boiling, against 36 hours and 60 minutes for whole acorns. Dried cattail roots become cattail flour, which keeps about three months. Following Block's list of what flour and meal are for, cattail flour and acorn meal bake into flatbread on a fire and boil into gruel. Mixing dough with water waits for bowls. Grinding counts, times and food values are first-draft choices, open to change.
  - **Built (first draft):** wild plants are data in `data/plants.json` ("species": name, where it grows, density, regrow days, what E gives), so more species plug in as entries. Ramps grow in the damp valley among the nettles (3 per patch), dandelions in the open meadows (3 greens), and nettle patches now give 2 nettle tops with their 4 stalks. Raw nettle tops sting and must be boiled (new item key `eat_refuse`). Counts and densities are first-draft choices, open to change.
- **Regrowth:** picked patches come back over game days. Nettle patches don't regrow yet either; they will.
  - **Built (first draft):** a picked patch stays in the world, low and dull, and grows back after its species' regrow days (nettle 4, ramps 3, dandelion 2), checked with curing. What didn't fit in the pack stays on the plant. Stone Age farming (tending and replanting wild patches) builds on this; see "Farming and husbandry" under "Tool stages".
- **Spoilage** comes with foraging (decided by Block; see "Spoilage and preservation" under "Tool stages").
- **Fish and small game** moved to their own milestone, M4.1 (decided by Block).
- **An early mortar and pestle (Stone Age, decided by Block; in M4 with foraging, decided by Block).** A hollowed stone or a flat grinding stone with a hand-held pounding or rubbing stone, picked to shape or pecked with the hammerstone; a wooden mortar from a hollowed log is another Stone Age form. It grinds foraged food into meal or flour, such as acorns (before leaching into the existing acorn meal) and dried cattail roots. Grinding stones from Bilancino II (Italy), Kostenki 16 (Russia) and Pavlov VI (Czech Republic), about 30,000 years old, carry starch mainly from cattails and ferns ground into flour ([Revedin et al. 2010, PNAS](https://pubmed.ncbi.nlm.nih.gov/20956317/); [CBS News summary](https://www.cbsnews.com/news/stone-age-menu-featured-flour-from-wild-grains)). Dried flour stores longer than fresh roots, which ties into spoilage. What else it grinds (pigments, salt, crushed grog for M8 fireclay), is still open.
  - **What flour and meal are for (decided by Block),** each after a real use:
    - **Flatbread:** flour and water make dough, baked on embers or a hot stone. The oldest known bread, from Shubayqa 1 in Jordan, is about 14,400 years old, older than farming: wild barley, einkorn and oat ground, sieved and kneaded before cooking ([UCL](https://www.ucl.ac.uk/news/2018/jul/bread-predates-agriculture-4000-years)).
    - **Gruel, porridge or mush:** meal boiled in the bark pot or by hot-stone boiling. Filling, wet and starchy (the carbs nutrient). California peoples made coast live oak acorns into gruel ([Bay Nature](https://baynature.org/article/traditional-modern-methods-acorn-preparation/)).
    - **Acorn bread and pancakes:** acorns cracked with the hammerstone, leached of their bitter tannins (the leaching already decided under Foraging), then pounded to flour in the mortar. Valley oak acorns went into bread and pancakes (same source).
    - **Storage food:** dried flour and whole acorns spoil slowly, so they are winter food. Ground cattail and fern roots made a dried flour that could be stored and cooked later, about 30,000 years ago, and stored acorns kept for up to a decade because their tannins preserve them.
    - **Later, with stews:** meal thickens stews (stews already come later; see "Boiled foods" under M4 Fire). Mesolithic pots show plant foods cooked together with fish ([University of York, 2026](https://www.york.ac.uk/archaeology/about/news/2026/bioarchaeological-research-mesolithic-cuisine/)).
- **Grass or cattail-leaf twine** (Stage 0 cordage; placed in M4 by Block, 2026-12-16): quick, weak, rots fast. (Tall grass, PR 19, makes the first grass twine.)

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

**Plant growth stages and natural spread (asked for by Block, 2026-12-16)**

Block asked for grass and the other plants to have several looks and growth stages, and to be spread out the way they grow in nature, for a livelier, more realistic world; and for cattails to grow 2 to 3 m tall and flower only once they pass 2 m. First draft built (rules in `PlantGrowth` and `PlantPlacement`, numbers in `data/plants.json`); the numbers and stage lists are first-draft choices, open to change.

- **Growth stages:** every wild plant patch grows over game time from when it was picked (or sown young by world generation) through its stages: nettle, ramps, reeds and rushes young, grown, flowering; dandelion young, grown, flowering, seeding; cattail shoot, young, grown, flowering; hazel and willow coppice cut, young, grown. It grows taller as it goes. It can be gathered once grown, so regrow times are unchanged. Sphagnum, acorns, ochre and pyrite have looks but no stages.
- **Until seasons exist:** a grown patch goes round its later stages (flowering, seeding, back to plain leaf) every couple of weeks of game time (`cycle`); seasons will drive this later (see question 66).
- **A new world** starts with a mix: about a fifth of patches young (not yet ready to gather), the rest grown and at different points of their cycle.
- **Cattails (decided by Block):** each stand grows to its own height between 2 and 3 m, and flowers (the brown spike) only once it is past 2 m. Its roots can be dug once it is grown, before it reaches full height (about two thirds of it).
- **Looks (decided by Block: several models):** two look variants per stage for every plant (sprites `plant.<species>_<stage>` in `data/textures.json`, generator `plants_stages.py`), with size and tint varying per stand. Tall grass has four clump shapes (meadow, fine, tussock, short turf), each growing in its own patches, and seed heads on a share of full stands.
- **Natural spread at generation (decided by Block):** plants grow in colonies and clumps instead of one per 7-block cell: a smooth patch field per species says where its colonies are (`patch_m`, `patch_cover`), and each patch brings a clump of stands around it (`cluster`). Nettles and ramps grow in colonies, cattails, reeds and rushes in dense stands with gaps, dandelions scattered in small groups. The total number of patches stays about the same. Tall grass grows in swaths: about 70% of grass blocks on average, thick in some places and thin in others, with short turf where it's thin (this answers the patchiness part of question 24).
- **Spreading during play (decided by Block, 2026-12-16; first draft, `PlantSpread`):** every 6 game hours, grown patches within 96 m of a player may seed a new young stand nearby (each species' `spread`: chance per game day, reach, and a crowding limit), on the same kind of ground as the parent (grass, clay, or the shallows a block deep for cattails, at about the same distance from water for shore plants). Nettles, cattails and reeds spread fastest; ramps, rushes, sphagnum and willow slower; hazel very slowly; acorns, ochre and pyrite don't spread. At most 1,500 spread-born stands exist, so saves stay small. Bare dirt the player opened up next to grass turns back into grass (a quarter chance per game day), and laid cut sod roots into grass after 3 game days; tall grass then grows in from nothing. Only ground the player has edited is watched, so the generated world doesn't change by itself. The numbers are first-draft tuning in `data/plants.json`.
- **Status for whoever picks this up:** done and tested (smoke checks under "plant growth stages"): stages (merged in PR 63), cattail heights, look variants, clumped placement, grass swaths and clump shapes. Spreading during play is built too, in the follow-up pull request after PR 63 (smoke checks "grown plants near the player seed new stands" and "bare dirt beside grass turns to grass"). Not done: the answers to questions 66 and 67, and an in-game screenshot check of the new looks (only the sprite sheet and layout map were previewed). Art is redrawn with `plants_stages.py` from the project's texture generator folder (Block has it).

**Trails from packed ground (asked for by Block, 2026-12-16)**

Block asked for ground that packs down into trails where the player or animals pass again and again. **Block's rule (2026-12-16): wearing a trail is a very slow mechanic; the first couple of stages come relatively quickly, and each later stage takes far longer (exponentially slower).** First draft, `Trails` (numbers in the `trails` section of `data/plants.json`, all open: question 75):

- **Wear:** each time a walker steps onto another block whose top is soil (grass, dirt, cut dirt or cut sod) with open air above, that column gains the walker's wear: the player 1, a wolf 0.4, a hare 0.1, a grouse 0.05 (fish none). Jumps, swimming and steps on stone, sand, gravel or placed pieces leave nothing. Wear fades by 1 a game day and stops at 300, so a path walked once a day holds its stage.
- **Stages, each about seven times the walking of the one before:**
  - **Trodden (3 passes; the trampling part of question 21):** the tall grass on the column is trodden flat (its stand starts regrowing from nothing) and kept short while the path is used; grass doesn't creep back onto bare dirt there either (`PlantSpread` asks `Trails.holds`).
  - **Bare (20 passes):** the grass is worn off and the top block becomes dirt.
  - **Packed (150 passes):** the top becomes **packed earth**, a new block: harder to loosen than grass (toughness 1.6 against 1.2) and loosened into ordinary loose dirt; nothing roots on it, since plants spread only onto the same kind of ground. Texture: `packed_earth_1` and `_2` on top, dirt on the sides, made by `packed_earth.py` in the project's texture generator folder.
- **Fading:** checked at most once a game hour from `cure_now`. Packed earth whose wear falls below the bare stage loosens back into dirt; once wear is below the trodden stage, grass creeps back over the dirt from the edges as it does onto any bare ground. A trail walked to the cap takes about nine game months unused to lose its packed earth, and close to a year before grass starts creeping back.
- **State:** the authority's `trails` dict (`wear`: column to [wear, game hour], `fade_h`), saved (save version 18). The player's moves reach it through `update_player_position`, animals' through `Animals._move`.
- **Status for whoever picks this up:** built on branch `claude/project-thread-765j5h`, on top of the plant spread branch (PR 71), so PR 71 merges first. Smoke checks under "trails from packed ground". Not done: the answers to questions 75 to 78, and an in-game look at a real trail (only the texture sheet was previewed). Animals wander at random today, so they wear trails only where they happen to cross the same ground; game trails wait on question 76.

**More wild plants (decided by Block, from a brainstorm with Claude)**

All of these are to be built, each in the milestone below and each tied to a system that is already planned. How each one works is decided when it is built. The plants the roadmap already had (nettle, ramps, dandelion, cattail, acorns, and willow, hazel and basswood for cordage) are unchanged.

- **M4, foraging food:** wild berries (raspberry, blackberry, elderberry) at forest edges, ripening by season once seasons exist and dried on the drying rack; hazelnuts and beechnuts, which keep well against spoilage; wild onion, wild garlic and burdock root, dug with a digging stick like cattail roots; cattail pollen and shoots as more uses of cattail; pine needle tea, brewed by boiling, for the greens nutrient.
- **M4, fire:** horse-hoof fungus (amadou) from birches, an ember-catching tinder that can also carry an ember to a new fire; milkweed fluff, mullein leaves and shredded cedar or juniper bark as tinder, like birch bark; spruce and pine resin mixed with charcoal and grass into pitch, to waterproof bark containers (resin glue is already in "Tools that need fire").
- **Cordage, Stages 1–2:** dogbane or milkweed stem fibre, the strongest plant cordage, a step up from nettle; wild flax, retted like nettle, which later leads to linen for the deferred clothing system (see "Cordage").
- **M4.1, hide work:** oak galls and oak bark tannin for tanning leather, beside brain tanning.
- **M5, building:** reeds and rushes at the stream, with grass, for thatch, mats and baskets; sphagnum moss to chink gaps between logs in walls; clubmoss and bracken fern as bedding and thatch; mullein stalks dipped in fat or resin as torches, and rush lights (rush pith soaked in fat), for M5 lighting.
- **Farming:** bracken ash as fertilizer, beside wood ash.
- **Needs a health system (not yet placed):** willow bark against pain; yarrow, plantain and sphagnum moss to dress wounds; poisonous look-alikes for realism, such as water hemlock beside wild carrot and death camas beside wild onion, told apart through the field guide or a skill.

### World generation, phase 1 (decided by Block, 2026-12-16)

Comes after M4 and before M4.1 (decided by Block), so fish, traps and the first animals get real water and distinct habitats, and the dugout canoe gets larger water. The details below are a first-draft plan; the open choices are under "Open questions" (32–34).

- **Why now:** the world is a fixed 256 × 64 × 256 m map, fully in memory and generated at startup, with no chunk streaming. The generator is built around one valley: one stream, one limestone outcrop and one water level everywhere (`WATER_LEVEL`), and water never flows. The many new plants, trees and materials need more room and more kinds of place to grow.
- **Biome layers:** large-scale noise for moisture and elevation picks forest (oak and birch lowland, pine and spruce higher up), open plains and meadows, and hills, with a taller map for the hills. Plants, trees, stones and deadfall are placed by biome through the existing `where` rules in `data/plants.json`, extended with the new biomes.
- **Water:** several streams that join into a river, and ponds in hollows. Each river reach and pond has its own still water level; a river drops in steps (riffles, small falls) instead of using one global level. Moving water and swimming were added to this phase by Block (see below). Cattails, fish traps and leisters use the new shallows and pools.
- **Size:** about 512 × 512 m to start, still fully in memory (about 32 MB of blocks at one byte each), which suits the RTX 2060 / 16 GB target. The size is open (question 32).
- **Saves:** today every generated tree, plant and stick is saved in full, so saves grow with the map. Generated entities are rebuilt from the seed like chunks, and only changed or removed ones are saved. The save format changes, so `SaveSystem.VERSION` is bumped.
- **Uses today's blocks only.** New ground types (peat, mud, sandstone, river cobbles) wait for the block storage rework (question 13).
- **Built (first draft, asked for by Block, 2026-12-16):** the map is 512 × 128 × 512 blocks. Hills come from a low-frequency mask, with ridges, thinner soil, bare rock on the highest ridges and mostly pine and spruce; open plains keep only a few lone trees; lowland forest is oak and birch. A river crosses the map from north to south (about 10 m wide, up to 3 deep), dropping a block every 128 m; three streams run in from the map edges and join it, each rising upstream a block at a time where the ground allows, so water always runs downhill and small falls mark the steps. Ponds (seven on the test seed) sit in low hollows away from running water, with clay or sand beds. Valleys keep the ground at least a block above each water level, so still water never stands beside open air. There are four limestone outcrops with chert (the original one is unchanged). Hammerstones lie along the river and every stream, cattails grow in any water a block deep, and the plant `where` rules (valley, meadow, stream edge, forest) now measure distance to the nearest water of any kind (`VoxelWorld.water_dist`). Generated entities get ids 1..N from the generator; saves keep only the ones the player changed or removed (`GeneratedEntities`), save version 9. Sizes, widths and counts are first-draft choices, open to change; questions 32 and 33 stay open for tuning.
- **Moving water and swimming (asked for by Block, 2026-12-16; built, first draft):** numbers in the `water` section of `data/survival.json`.
  - **Currents:** the river and streams flow downhill (the generator stores a current per column, `VoxelWorld.water_flow`); ponds are still. The current carries a swimmer along, and a wader feels part of it. Ripples on the water surface drift with the current (`water.gdshader`, fed a flow map of the world).
  - **Swimming (`Swimming`):** in water deeper than your chest, or with nothing underfoot, you float with your chest at the surface and swim slower than you walk; Space swims up, Ctrl dives. Space while pushing against a bank, chest at the surface, pulls you out (also while wading at a bank too high to step up).
  - **Water fills holes (`WaterFlow`):** an empty block beside water or under it fills half a game minute later, so trenches from the river flood along their length and pits beside a pond fill. Water never rises above its level, only ground the player opened up fills (never natural air over a lower reach), and sources never run dry.
  - **Breath and drowning:** with your head under water, breath runs down over 20 game minutes (about 40 real seconds) and comes back in 3 in the air; with none left for 4 game minutes you drown. A Breath bar shows while it's short.
  - **Floating items (`FloatingItems`):** items made only of wood or fibre float up and drift with the current until a bank stops them; stone, earth and food sink.
  - **Block gravity (asked for by Block):** goes with M5 building and beam supports (handled there). Water fills any gap beside it that falling blocks leave, through the same edit hook.
  - All numbers are first-draft choices, open to change.
- **World details (asked for by Block, 2026-12-16; Block chose all five from Claude's list):**
  - **Cold water chills you (built, first draft):** in water you lose core heat for every degree your skin (33 °C) is above the water (8 °C), scaled by how deep you stand, on top of the air's cooling: about 3.8 °C an hour fully in before work and shivering, so a long swim brings on hypothermia within the hour. Wading ankle-deep costs little. Numbers in the `water` section of `data/survival.json` (`water_c`, `skin_c`, `cool_per_c_hour`).
  - **Fords and gravel bars (built, first draft):** three places along the river (away from its steps) where it runs knee-deep all the way across over a gravel bed, with dry gravel bars on both banks and cobbles (hammerstones) piled on them.
  - **Marsh edges around ponds (built, first draft):** reeds, rushes and sphagnum moss grow on the low wet grass or clay in a ring up to 6 m beyond every pond and spring pool, thicker close to the water; cattails also stand in the pond shallows. E gathers reeds and rushes (4 a stand) and sphagnum (2 a patch); they grow back over 6, 4 and 8 game days. They are new items with icons and plant sprites; their uses come with M5 building and the health system (see "More wild plants" under M4).
  - **Springs in the hills (built, first draft):** every stream starts at a spring, a small pool up in the hills, so clean water is close to the high ground.
  - **Unsafe water (decided by Block; built, first draft; question 37 answered by Block, 2026-12-16):** each sip of still pond water, straight from the pond or from a container filled there, has a small chance (3%) to upset your stomach for 6 game hours, costing health (about 30 in all, down to Unwell), water and food, and health doesn't recover meanwhile. Springs, the river and streams are safe, and water near running water counts as running. Boiling a pot or tub of pond water makes it safe; topping up pond water with clean water doesn't. Rules in `UnsafeWater`, numbers in `survival.json` `water.unsafe`.
- **Later phases (proposed, not yet placed; question 34):**
  - **Phase 2, chunk streaming:** generate, mesh and unload chunks around players, keeping edited ones, for maps of a kilometre or more and the deferred latitude-based climates. Brown bear, lynx, elk and aurochs come with it (see "Later wild animals" under M4.1; decided by Block). Built on the block storage rework, which lands first (decided by Block, 2026-12-16), since both change the chunk, save and mesher code; both before M5. Chunks stay 16³ with `Vector3i` keys, unmodified chunks are regenerated from the seed, and the generator keeps writing raw bytes per chunk column from static worker-thread code (agreed with the world generation plan).
  - **Seasons and latitude climates (decided by Block, 2026-12-16, from his features document):** they arrive with phase 2 (chunk streaming and latitude climates); the current build stays early spring only.
    - Seasons cycle spring, summer, autumn, winter. The start is a temperate region in early spring: nights above freezing but still cold enough to be dangerous.
    - Latitude matters: winters get colder going north, up to arctic conditions; going south gets hotter, up to desert or tropics.
    - Temperature, precipitation, day length, plant growth, animal activity and available resources all follow the season and the player's latitude.
    - The survival meters (body heat, wetness, food needs) are driven by these values, so shelter and fire matter more or less by season and region.
    - Builds on the survival meters, plant regrowth (and the plant cycles in question 66 of the plant growth work), animals, fire and fuel needs, and the world generation upgrades. Season length and whether weather comes with it are open (question 52).
  - **Phase 3, caves and mountains:** caves need light (M5 torches) and belong with M8 mining and cave-ins; true mountains need a taller world.
- **Fully procedural world generation (decided by Block, 2026-12-16; implementation probably begins with the metal ages, M8):** today's map is seeded but laid out by hand in code: one river along a fixed path, three streams from fixed edges, four outcrops at fixed points and one climate. The plan is a world built entirely from the seed: river networks found by drainage (water running downhill from springs and joining), lakes and ponds where water collects, biomes from temperature and moisture, mountains, ore bodies and rock types from geology (which M8 prospecting needs: surface signs of copper in the right rock). It builds on chunk streaming (phase 2) for a larger or endless map, and makes room for the deferred latitude-based climates. Still open: map size or endless, and how far geology goes (question 36).

### HUD and equipment screen (asked for by Block, 2026-12-16)

Block asked for a better HUD and a player inventory and equipment screen that shows the player model with its worn clothes, bags and belts. The plan below is a proposal in three steps; what Block hasn't confirmed is listed under "Open questions" (40–43).

- **HUD pass (first draft built).** Every exact number stays (Kyle, question 5). A meter at its normal stage fades back; one that reaches a stage lights up. Status badges under the meters show what is acting on you now (`HudStatus`): losing heat or warming up, each warmth source with its degrees, a heavy load, a low nutrient group, asleep. A day bar under the clock. The held item's name and use fade out a few seconds after it changes. Food in a slot shows a freshness bar. A repeated message stacks ("x3"). F1 help is split into pages by topic (F1 steps through them, then closes).
- **Wear slots and equipment screen (first draft built).** Block's nine wear slots (see "Hide work", `GameData.WEAR_SLOTS`) are a `worn` area of the inventory: eight slots in `Inventory.WORN_SLOTS` order (hat, face, shirt, jacket, belt, pants, gloves, shoes), addresses `worn:N`; the back slot stays `back:0` (save VERSION 16). Worn items are never counted, taken or auto-picked up for crafting (`worn` is not in `Inventory.AREAS`). A slot refuses an item whose `wear` is another slot; shift-click puts clothing on its empty slot and takes it off into the basket or hotbar. Survival passes the worn stacks to `Survival.comfort_c` through `Clothing.comfort_shift` (M4.1's fur cloak, foot wraps and mitts now keep you warmer when worn), and so do the HUD's "need" temperature and status badges. Tab shows a "Worn" column (`EquipmentView`): the slots around a turnable `PlayerModel` of what you wear, beside the basket grid and hotbar.
  - Starting clothes: `rough_fibre_tunic`, `rough_fibre_leggings`, `rough_fibre_wraps` (items with `"starting": {"q": 5}`, Poor quality, not craftable, Block's Q63, first numbered 47). They give a very small amount of warmth (Block, Q61: about 1 degree together at their Poor quality); `survival.json`'s `body.comfort_c` is now the comfort temperature with nothing on, raised by the same amount, so play in the starting clothes is unchanged. They never wear out.
  - Death (Block, Q60): worn clothes never drop; you respawn wearing them. Carried starting clothes go back on if their slot is free.
  - Clothing condition and mobility (Block, Q57, first draft, `GearWear` and `Clothing`): worn clothing with a `durability` counts game hours of wear at quality 50 (fur cloak 720, mitts 360, foot wraps 240); work, walking and being wet wear it faster. It keeps less warmth as it wears thin (down to half) and falls apart at 0. `clothing.mobility` slows you (fur cloak x0.97), multiplied into `speed_factor`. The equipment screen shows clothing warmth, the temperature you need and mobility under the body, and hovering a piece shows its warmth now, mobility and condition. Wetness protection beyond `wet_keep` waits for rain (Weather). Repairing clothing is not built.
  - Female body (Block, Q62): the body picker under the model chooses a male or female body (`players[pid].body`, `GameAuthority.request_set_body`, `PlayerModel.build(worn, mat, body)`). The female body is about 1.65 m with narrower shoulders, wider hips, a chest, long hair and a fibre bra worn under everything as well as the loincloth. Preview: /mnt/project-files/previews/player_female_v1.png.
  - Art: body and clothing surfaces come from `body.py`, the starting-clothes icons from `icons_clothes.py` (Python generators kept outside the repo, like the other art). New worn items need a `PlayerModel` builder for their slot (`MODELS`; the smoke test checks every back-wear item has one).
  - Belts (Block, Q41-42, first draft, `Belt`): a cord belt (2 loops, 1.5 kg) and a leather belt (3 loops, 2 kg) go in the belt wear slot; each loop holds one tool (`belt:N` inventory addresses, shown under the body on the Tab screen). X (quick-draw) swaps the held item with the next hung tool, or hangs what you hold when nothing is hung. Hung tools show on the player model at the hips, weigh as carried, drop on death (the belt stays on) and spill if the belt wears out. Belt pouches are still question 45. Icons from `icons_belts.py`.
  - HUD size (Block, Q43): the Esc menu's "HUD size" button steps through 75-150% (`UiScale`, saved in `user://settings.cfg` like units).
  - Structure status and Surroundings (Block's shelter decisions, "Player feedback", recorded with question 51): the HUD shows the structure class where you stand under the air temperature, and the Tab screen has a Surroundings panel with weather, temperature, day and time, season, region and biome, the structure class and what the next tier (and a cellar or smokehouse) needs. First draft, display only: `Shelters.evaluate` is a quick scan for a roof (within 12 m) and walls on each side, so it can tell open air, covered and partial apart; Shelter and Solid shelter need M5's sealed-room evaluation, which should replace `Shelters.evaluate` and keep its result keys. Weather is always clear, the season early spring and the region temperate lowlands (`Surroundings`) until world generation phase 2 brings seasons, weather and latitude; the biome is read from the generator's masks (`WorldGenerator.biome_at`). The class doesn't change warmth yet.
  - The off-hand slot (`offhand:0`, added by the maps work) shows beside the back slot in the inventory panel; worn clothes never drop on death, but the off-hand item does.
- **Equipment depth (decided by Block, 2026-12-16, from his features document):** clothing and equipment change the survival meters in clear, readable ways, with the same quality and condition rules as tools.
  - The Tab equipment screen shows the player model with worn items (Block's document lists hat, shirt, jacket or cloak, belt, pants, gloves, shoes or boots and backpack; the decided nine slots also have face or scarf, question 56).
  - Material, condition and quality of clothing change warmth, wetness protection and mobility. Untreated fur loses more warmth when wet; treated materials shed water better (as in "Wet fur" under "Hide work").
  - The effects show in the survival meters and when inspecting the clothing.
  - The weight slowdown and the container system stay as they are; the new layer is how worn items change the meters. Clothing condition (wear) and mobility come now, with the equipment screen (Block, question 57).
- **Player model (first draft built, decided by Block that this thread builds it).** `PlayerModel.build(worn)` builds a realistic adult of about 1.75 m from joined primitives in real metres, textured with `surface.skin`, `surface.hair` and `surface.hide`, with joint pivots (neck, shoulders, elbows, hips, knees) for posing later. It wears rough fibre starting clothes (decided by Block: not craftable, and lower quality than anything a player can make; they become worn items with the wear slots) and draws worn baskets, the pack frame and the worn belt with its hung tools. The M4.1 fur clothing ships with its own models in `PlayerModel` (Block's rule). Front, three-quarter and back previews went to Block first.

### M4.1: Fish and small game (decided by Block)

Split out of M4 and numbered like M3.1, so no other milestone moves. Much bigger than plant foraging: it needs the first animals and their AI.

- **How it's being built (agreed with Block, 2026-12-16):** five batches, each its own pull request to main. (1) animals and their AI, hunting with the club, throwing stick and spear, butchery and the scraper; (2) snares, deadfall, fish trap, leister, gorge, withies, inner-bark, sinew and rawhide cordage, weaving; (3) hide work, hide containers, fur clothing, grass uses; (4) the Stage 2 tools; (5) the rest of the species, food caches and raiders, rendering fat and marrow. Hand-gathered shore food and wild bees are built by the tall grass thread.
- **Trap catches (decided by Block, 2026-12-16; answers question 28):** snares and fish traps roll a catch each game hour from the animals and habitat nearby. Real animals walking into traps through the animal AI can come later.
- **Built, batch 1 (first draft, `Animals`, `Hunting`, `Butchery`, data in `data/animals.json`):** hares (open ground, active dusk to morning, run at 10 m), grouse (forest, sit tight until 4 m), brown trout (river, streams and ponds) and wolves (some nights from day 2; they close in and bite, keep out of firelight, and give up after two hits or half their health). Animals are kept near each player and leave the world when every player is far away. Left click strikes with a club, throwing stick or wooden spear; right click throws the throwing stick or spear, which lands on the ground (sure close in, chancier at range and at a running animal). Tool quality scales damage. A kill leaves a carcass, skinned, gutted and jointed with a butcher tool (sharp flake, stone knife, scraper, hand axe) into pelts, feathers, raw meat or fish, bone, sinew and fat; it spoils like raw meat. The spear can be fire-hardened like the digging sticks. Every number is a first draft.
- **Built, batch 2 (first draft, `Traps`, coppice in `data/plants.json`):** hazel coppice in the forest and willow shoots on stream and pond banks, cut with an axe or a sharp flake (hold left click), give green **poles** and **withies** and regrow in a few weeks (poles and species added by Block's answers to questions 26 and 39). The wooden spear is now carved from a pole. Traps: a **snare** (cord on a stake; its cord material sets how often it snaps on a catch, grass worst, sinew best), a **deadfall** (figure-4 trigger, needs a heavy stone kept with it), a **basket fish trap** (withies bound with root lashing, set in water at least half a metre deep) and a **gorge and line** (baited with raw meat, fish or fat; the bait goes with each catch). Each game hour a set trap may catch a species that lives there and is active then (Block's answer to question 28); E takes the catch as a carcass that has been spoiling since it was caught. The **leister** (pole split into three prongs and bound) strikes fish three times as hard. Withies twist into **inner-bark cord** (willow bast) and sinew into **sinew cord**. The fish trap is a steps recipe for now: the weaving pattern system Block placed in M4.1 will replace those steps (the recipe keeps its outputs). Rawhide cord waits for hide work (batch 3). Every number is a first draft.
- **Built, batch 3 (first draft, `Clothing`, `Smudge`, hide data in `data/materials.json` and `data/items.json`):** fresh pelts spoil and are fleshed with the stone scraper (a new `scrape` craft action), with an optional grass-brush step that raises quality (Block's grass broom or brush for cleaning hides). Scraped pelts dry on a rack into **rawhide**, which cuts into **rawhide thong** cordage and laces into a **rawhide boiling bag** for hot-stone boiling (the hide container). **Brain tanning:** the brains from jointing an animal are worked into a scraped pelt, then smoke beside a fire sets the tan (tanned fur); a dehaired wolf hide gives **leather** the same way. **Smudge:** green cut grass on a burning fire smokes racked hides and fish faster (insects to come). **Fur clothing:** fur cloak (jacket), fur foot wraps (shoes) and fur mitts (gloves), laced with any cordage (stitching waits for the bone needle in batch 4); wraps and mitts can be stuffed with grass. Each lowers the comfort temperature through `Survival.comfort_c` by its quality, and soaked untreated fur keeps less of its warmth. Clothing made by the player is always better than the rough-fibre starting clothes (decided by Block in the HUD thread: they are not craftable and their quality is below anything the player can make), which are the base of `comfort_c`. Wearing needs the wear slots from the equipment screen (HUD thread); worn models are drawn with its player model. Hide-lined boiling pits and the wet-fur drying rule (hung by a fire dries fastest) wait for the worn area too. Every number is a first draft.
- **Where M4.1 stands (for picking it up; keep this current):**
  - On main: batch 1 (animals, hunting, butchery), batch 2 (coppice, traps, cords), batch 3 (hide work and clothing) and weaving (`Weaving`, the woven fish trap).
  - Batch 4 is built in steps, each its own PR:
    - Step 1, tool forms, the stone-tipped spear and birch tar: on main (PR 68).
    - Step 2, bone working (bone material, awl, eyed needle for stitched clothing, pressure flaker): on main (PR 73).
    - Step 3, elm and yew, the bow (staves with knot flaws), arrows and darts (a stacking ammunition category), and the spear-thrower (question 31: added by Block): on main (PR 77).
    - Step 4, the net and pit traps: on main (PR 80). Batch 4 is complete.
  - Waiting on other work:
    - Wet fur drying while hung by a fire, and hide-lined boiling pits, are not built yet. The wear slots and equipment screen they waited on are on main (PR 67), and worn clothing already counts through `Clothing.comfort_shift`.
  - Batch 5: rendering fat, marrow, fur treatment, raiders and the raised food cache are on main (PR 84); the other ten species (pike, perch, eel, mallard, greylag goose, beaver, red and roe deer, boar, fox), their models, hides and trap catches are on main (PR 93). Batch 5 is complete: M4.1's planned species and batches are all built, with no M4.1 work left on a branch.
  - Not started:
    - Uses for the new furs in clothing, tusks, castoreum, down, beaver dams, drive fences and antler working (each listed above as not built).
    - Mats and withy baskets as woven items (the `weave` recipe kind is ready for them).

- Fish and small game, caught with a fire-hardened spear (moved here from M4, where it had nothing to hunt; decided by Block) or traps. The raw and cooked fish and meat items exist since M3.
- The first butchery and all hide work: scraping, rawhide, and leather softened, tanned and smoked over a fire (see "Hide work" under "Tool stages").
- Hide containers for hot-stone boiling, and basic hide and fur clothing with its wear slots (see "Hide work").
- Sinew and rawhide cordage (see "Cordage").
- **Hunting, trapping, fishing and butchering tools (decided by Block):** the fire-hardened spear, a throwing stick, snares (and maybe a deadfall), a basket fish trap, a leister, a gorge on a line, butchery with the flake and hand axe, a scraper, a bone awl, a club and marrow. See "Hunting, trapping, fishing and butchering" under "Tool stages". Bone comes from butchery here, and antler from red deer, which also arrive in M4.1 (see "Wild animals" below; question 27 answered).
- **Moved in from the "not yet placed" list (placed by Block, 2026-12-16):**
  - **Wildlife,** with a wolf as pressure at night: passive and hostile animals, different activity by day and night, early hazards, and tool quality affecting how safely you deal with them. This makes M4.1 the animal milestone, not only fish and small game.
  - The later Stone Age hunting, fishing and hide tools: a stone-tipped spear, refined blades and points (spear points, arrowheads), an eyed bone needle, a pressure flaker, a fishing net, a spear-thrower and darts, the bow and arrows, pit traps and drive fences, and barbed antler points (see "Hunting, trapping, fishing and butchering" under "Tool stages").
  - Simple choppers (Stage 1), for butchery and cracking bones.
  - Birch tar as a hafting glue, after spruce resin (decided by Block), with the better birch-tar methods.
  - Withies (Stage 0 cordage, twisted green willow or hazel shoots) and inner-bark cord (Stage 1, basswood or willow), for fish traps, snares and nets.
  - **Rendering fat (placed by Block, 2026-12-16):** boil bones and marrow (from butchery) to get fat. A food (the fat nutrient), fuel for fat lamps, and a possible source for fur treatment (open question 9 stays open).
    - **Built (M4.1 batch 5, first draft):** cracking a bone with a hammerstone gives its **marrow** with the 3 splinters (a recipe's `also` byproducts): a fatty food that spoils in a day or two. Animal fat, marrow and whole bones boil (in a bark pot or a hot-stone tub; bones take 3 hours) into **tallow**, rendered fat that keeps for months. **Fur treatment** (question 9, Block): right-click tallow or beeswax into the open air to rub one into the first untreated fur garment you wear or carry; soaked, it keeps 80% of its warmth (`Clothing.treat`). Fat lamps still to come (with M5 lighting).
  - **Bone and antler working (placed by Block, 2026-12-16):** a knapped burin cuts grooves to split out blanks (the groove-and-splinter technique), carved into awls, needles, hooks and harpoon points. A carving system for the bone that butchery gives (see "Hunting, trapping, fishing and butchering" under "Tool stages").
  - **Weaving and twining (placed by Block, 2026-12-16):** its own pattern system (over and under on a grid), for mats, baskets and fish traps from withies.
    - **How it plays (decided by Block, 2026-12-16):** click each crossing to match. The withies are laid as a workpiece and the grid shows the target weave; the player works it row by row, left click for the weft over a crossing and right click under it. A wrong crossing is a mistake that costs quality, like a knapping mistake.
    - **Built (first draft, `Weaving`, recipe kind `weave`):** a recipe lists `weave` rows of X (over) and O (under). Weaving is its own skill, and its `extras` are used when it's finished. Too many mistakes unpick the work: the stock comes back and nothing is used. The basket fish trap is now woven (6 rows of 8, plain weave, up to 4 mistakes) and keeps its outputs. Mats and withy baskets have no items yet; they can use the same recipe kind when they're added.
- **Food caches (decided by Block, 2026-12-16):** once wildlife arrives, animals raid stored food. Raised caches out of reach and sealed or covered pits protect it; open storage near camp draws animals. This adds raiders to the spoilage and storage plan (see "Bowls and food storage" under "Tool stages").
  - **Built (M4.1 batch 5, first draft, `Raiders`, numbers in `data/animals.json` "raiders"):** each whole game hour, placed storage holding food may be raided while no player is within 12 m: an active raider species (the wolf on its night hours; the fox once it is built) takes 1 to 3 portions, and the storage's lines say what got in. The chance scales with the container's `raid_mult`: an open basket 1, a split-plank box 0.5, a lidded bark box 0.6 and 0.15 once sealed with pitch, a storage pit 0.5 lined with grass and 0.35 with bark (covered pits). A burning fire within 8 m cuts it to 0.4x. The **raised food cache** (3 poles, 8 withies, 4 cordage: a pole tripod with a withy platform hung high) is out of reach (`raid_mult` 0), holds a 3 x 3 grid and stays where it is set. The numbers, the fire's effect and the tripod form are first drafts (Block decided that raised caches protect food, not their exact form; the hide bag hung from a branch suggested under storage is still open). Raiders don't yet walk to the storage as animals; that can come with the animal AI walk-ins (question 28).
- Husbandry (capturing and penning small animals) moved to M5, after M4.1's animal AI, beside its pens (placed by Block, 2026-12-16).
- **Tanning with oak (decided by Block):** oak galls and oak bark tannin, beside brain tanning (see "More wild plants" under M4).
- **Uses of grass (decided by Block):** grass stuffed into clothing and footwear for insulation; a grass broom or brush for cleaning hides; green grass on a fire as a smudge, to smoke hides and fish and keep insects off (see "Tall grass" under M4).
- **Wild animals (decided by Block, 2026-12-16):** the species M4.1 adds, chosen for the oak, birch, pine and spruce setting with its streams, river and ponds. Each one supplies something an M4.1 tool or process already needs. The details of each (numbers, behaviour, where it lives) are first drafts when built.
  - **Fish and shore:** brown trout in streams; pike and perch in ponds and the river; eel, caught in the weir and eel traps (a Mesolithic staple in Denmark); crayfish and freshwater mussels gathered by hand in the shallows, protein before any tool, with mussel shells as scrapers.
  - **Small game and birds:** hare, for snares; grouse, for the throwing stick; ducks and geese on ponds, for feathers (arrow fletching), down and eggs (spring eggs once seasons exist); beaver, for fur, fat and castoreum, with dams that pond streams.
  - **Large game:** red deer, for antler, hide and sinew, and the target of pit traps and drive fences; roe deer, smaller and easier; wild boar, dangerous when cornered, for tusks, hide and fat.
  - **Predators and raiders:** the wolf (already planned) at night; the fox, for fur and as a raider of food caches.
  - **Built (M4.1 batch 5, first draft; numbers in `data/animals.json`, models in `AnimalModels`):**
    - **Fish:** pike and perch spawn only in wide water (`wide_water`: the ponds and the river, not the narrow streams); trout anywhere; eels anywhere, out at night. The fish trap now also catches perch and eels, the net perch and pike, the gorge line pike, perch and eels. Gutting gives raw fish (pike 3 and a bone, eel 2 and fat).
    - **Shore (`habitat: shore`, dry land within 4 m of water):** mallard and greylag goose (pluck for 10 or 20 feathers, then meat, bone and fat) and the beaver (out from dusk to dawn; pelt, fat, meat). Down, eggs from the live birds, castoreum and beaver dams are not built.
    - **Large game (forest):** red deer and roe deer run from far off (35 m and 25 m) and fast. Skinning gives a hide, jointing gives much meat, bone, sinew, fat and brains; a red deer also gives an **antler** item, kept for antler working (not built). Pit traps now take both deer and the boar. Drive fences are not built.
    - **Wild boar (`charge`):** it turns on a player who hurts it or comes within 5 m, runs at them and gores (14 health a hit) until 3 hits or heavy wounds drive it off. Tusks are not an item yet.
    - **Red fox:** night and dawn, forest, for its pelt; snares and deadfalls catch it now and then, and it raids placed food stores (`Raiders`).
    - **Hides:** beaver and fox pelts are fur (scrape, brain-tan and smoke into tanned fur, or dry into rawhide); red deer, roe deer and boar hides are dehaired for leather (a red deer hide gives 3 leather, roe and boar 2) or dried into rawhide; every rawhide cuts into thong. The new furs aren't used by any clothing recipe yet (the mitts, wraps and cloak still name hare and wolf fur).
    - The new models reuse the hare, wolf, grouse and trout fur, feather and skin layers, tinted per species; layers of their own can follow.
  - **Small life:** wild bees in hollow trees, smoked out with a smudge for honey and beeswax (beeswax mixed into resin glue); beetle grubs dug from punky logs; bird eggs and snails; mosquitoes and biting flies near water in warm weather, which the grass smudge keeps off.
- **Later wild animals (decided by Block, 2026-12-16):** brown bear (rare and very dangerous; fat and fur) and lynx, plus elk and aurochs, which need far more room than the phase 1 map. They come with world generation phase 2 (chunk streaming and larger maps), after M4.1's animal AI exists.
- **Built (first draft, asked for by Block, 2026-12-16): the wild foods gathered by hand,** outside the animal AI (rules in `WildFoods` and `Bees`, numbers in `data/items.json` and `data/plants.json`). Crayfish and mussel beds lie in the shallows, snails in damp grass near water, duck and goose nests near water and grouse nests in the forest: all are patches in the plant framework, gathered with E and coming back after some game days. Raw crayfish, mussels and snails cost health when eaten (`raw_risk`); roasted or boiled they are safe. Mussel beds also give an empty shell. Beetle grubs live in dead fallen logs, mostly punky ones (E breaks the log open; they don't come back). About one oak in ten holds wild bees: a smouldering ember right-clicked onto the tree smokes them calm for half a game hour, then E takes a honeycomb; unsmoked bees sting for 15 health, and a robbed hive builds a comb back every 10 game days. Eating a honeycomb leaves its beeswax (`eat_leaves`). Every number is a first-draft choice, open to change.
- **Beekeeping (asked for by Block, 2026-12-16; first draft built):** hives in the forms people could make with Stone Age tools. Honey hunting from wild nests is the oldest form (rock art at the Cuevas de la Araña, Spain, about 8,000 years ago), and Neolithic farmers across Europe used beeswax from about 9,000 years ago ([Roffet-Salque et al. 2015](https://www.nature.com/articles/nature15757)). Hollowed log hives and bark hives are the traditional forest forms, known from later history rather than Stone Age finds; fired-clay tube hives (Tel Rehov, about 900 BC) and woven or straw skeps come with later ages.
  - **Built:** wild bee oaks show a dark hollow with comb low on the trunk. Two craftable hives: a **log hive** (raw timber charred and scraped hollow beside a fire, an entrance cut, a bark cap lashed on; up to 4 combs, one per 8 game days) and a **bark hive** (birch bark rolled two layers deep and stitched with root lashing, with a bark cap; up to 3 combs, one per 10 days, lighter). Set one on the ground; once a game day a swarm may move in from a wild bee tree within 50 m (kept hives must be set within reach of wild bees, decided by Block; a hive with none in range stays empty) (15% or 12% a day, three times that when beeswax is rubbed inside as bait). Smoke the bees with a smouldering ember, then E takes a comb; unsmoked they sting. **Taking the last comb drives the colony out**, wild or kept: leave one to keep the bees (a wild tree stays empty for 20 game days). An empty hive is picked up with E. Every number is a first-draft choice, open to change.
  - **Tie-ins (asked for by Block, 2026-12-16: "work on all of them"). Built:** flowering patches (dandelion, willow, ramps; `bee_forage` in `data/plants.json`) within 30 m of a kept hive speed its combs (4 or more patches: combs 25% faster; none: 50% slower), and patches near an occupied hive regrow 30% faster once picked (pollination). Each comb taken also gives **propolis**, which heals a little when eaten (10 health) and seals a bark container like pitch. Honeycomb heals 3 health when eaten. **Mead:** honeycomb right-clicked into a full watertight container (sealed bark or better) dissolves into honey water (the wax comes back as beeswax) and ferments into mead over 7 game days; sips then give food energy. **Honey-preserved food:** cooked meat or fish sealed in honey keeps about 3 months. **Honey flatbread:** acorn meal or cattail flour baked with honey. Every number is a first-draft choice, open to change.
  - **Tie-ins on the plan, not built yet (asked for by Block):** overwintering and swarming seasons (need seasons); hive raiders (badgers, and bears with world gen phase 2) knocking over hives; sting protection from hide clothing (batch 3 hides) and a green-grass smudge as an alternative to the ember; waxed tinder that resists damp (needs weather and rain); bowstring wax (with bows, Stage 2); wax polish for leather (with hide work); candles and fat lamps (M5) and lost-wax casting (M8) were already planned.
  - **Where it stands (for whoever picks it up):** the hand-gathered wild foods and beekeeping plus the tie-ins are all on main (PR #69; the beekeeping PR #70 was merged into it). Next step: build the unbuilt tie-ins above as their prerequisites land. Rules live in `scripts/gameplay/bees.gd` (`Bees`) and `wild_foods.gd` (`WildFoods`); icon art comes from the generator script `icons_wild.py` (Block has the generator scripts).
  - **Later:** tree beekeeping (a cavity cut into a living tree and closed with a board) with metal tools; clay tube hives with pottery; woven skeps with weaving; seasons (swarming in spring, harvesting in late summer) once seasons exist.
- **Uses of the wild animals' products (asked for by Block, 2026-12-16):** built where marked; the rest is placed with the work that needs it. How each one works is decided when it is built.
  - **Built:** every new food roasts on a fire and boils in a pot (eggs and grubs roast; shellfish and snails roast or boil); honeycomb is a high-energy food that keeps for months; beeswax melted into warm resin makes spruce pitch in place of wood ash (a new recipe), so it seals containers and glues hafts like any pitch; a mussel shell is a tool that scrapes resin and peels bark (slower than a flake) and scoops ash from a fire pit.
  - **M4.1:** grubs, crayfish and snails as bait for the gorge and fish traps; feathers for arrow fletching, down for bedding and stuffing clothing; antler for the pressure flaker, soft-hammer knapping (cleaner flakes) and barbed points; bone for awls, needles, gorges and fish hooks, and fish bones for fine needles; sinew for bowstrings and lashing; beaver incisors as a carving chisel; boar tusks as scrapers; castoreum as a scent lure for traps; fish skin, hooves and hide scraps boiled into glue; bladders and stomachs as water containers; fox, wolf, beaver and hare pelts for clothing; animal fat for food, fat lamps and waterproofing; beeswax rubbed into cordage to waterproof it; honey and smoking to preserve food (see "Spoilage and preservation").
  - **M5:** eggs, fat or plant gum as binders for ochre paint (pigments); down and feathers in bedding; beeswax with fat for lamp and candle fuel.
  - **M8:** beeswax for lost-wax casting of copper.

### M5: Building (decided by Block)

M5 is the building update, replacing "Shelter". It is modelled on Vintage Story–style building and includes shelter, because shelter can't work without building.

- **Placing processed materials:** logs, cut timber, sod, packed earth and rough stone, placed as full blocks or as 0.5 m cells. Processed blocks are made by crafting; otherwise a placed cell stays the harvested form (loose dirt, rubble, cut sod), as it does now.
- **Shelter parts (decided by Block):** poles, bark slabs, bough or thatch bundles and leaf-litter bedding stay as building materials.
- **Wild plants for building (decided by Block):** reeds and rushes for thatch, mats and baskets; sphagnum moss to chink log walls; clubmoss and bracken as bedding and thatch; mullein-stalk torches and rush lights for lighting (see "More wild plants" under M4).
- **Uses of grass (decided by Block):** thatch bundles of cut grass for roofs; grass bedding beside leaf-litter bedding; woven grass mats for floors, doorways and windbreak panels; chopped grass as temper in mudbrick, cob and daub, so they crack less as they dry (see "Tall grass" under M4).
- **Oriented pieces:** slabs, stairs and logs, placed facing a chosen way.
- **New block types (decided by Block):** a good portion of the new block types come with the building mechanics, from Block's planned block list under "Blocks and materials". Which ones is decided while working on M4 and M5 (decided by Block), and the block storage has to grow for them (see "Block data" under "Open questions").
- **Lighting (decided by Block):** comes at the same time as building. Torches first, since they are the only light that fits the current mechanics and items. A lit torch can light fires. Details are still open (see "Open questions").
- **Enclosure and room detection:** a flood-fill check of enclosure, roof coverage, openings and insulation. Each class warms players through `GameAuthority.warmth_sources` (built in M3). The classes are Block's (question 51, below).
- **Freeform building, evaluated (decided by Block, 2026-12-16, from his features document):** there are no blueprints and no large placeable building pieces. The player builds from individual components (logs, cut timber, sod, packed earth, rough stone and so on), cell by cell or block by block; oriented pieces (slabs, stairs, beams) are allowed, but the player designs the structure. The game evaluates what was built.
  - A room-detection pass (a flood fill with a size cap, like Vintage Story) checks enclosure (walls, roof, openings), the quality and condition of the components, and construction criteria (enough support, no major gaps, materials that suit the climate).
  - The result classifies the structure. The class and the material quality set how much it buffers temperature and keeps out wet.
- **Shelter classes (decided by Block, 2026-12-16; answers question 51):**
  - **None:** open air, no protection.
  - **Covered:** a roof only. Keeps rain off.
  - **Partial:** a roof and at least 3 walls. Rain and some wind protection.
  - **Shelter:** a roof and 4 walls, sealed. Full weather protection and temperature buffering.
  - **Solid shelter:** a shelter built of high-quality, well-conditioned materials. Stronger buffering over a wider temperature range.
  - Any material works for walls and roofs unless it breaks an existing material rule. Material quality and condition scale how well it insulates and the temperature range it protects against. A shelter's insulation also scales how well a fire inside it warms.
  - **Openings:** a doorway is sealed by a door and a window by shutters. Four or more unsealed openings drop the structure out of the Shelter classes' benefits. Doors and shutters are new crafted pieces.
  - **Size and heating:** a room up to 8 × 8 blocks heats normally; a bigger one needs extra fires and takes longer to warm. A sealed room is at most 24 × 24, with a ceiling at most 12 blocks high.
  - **Cellar:** at least 5 blocks below the average ground level within a 32-block radius, fully sealed (no windows, at most 3 doors). It cools stored food passively, by how well it is built and insulated (realistic factors).
  - **Smokehouse:** a room 4 × 4 to 12 × 12 with a ceiling at most 8 high. It needs an attached firebox (3 × 3 × 4, which can share a wall) with a 1-block opening into the smokehouse, and a chimney on the opposite side. The chimney is a crafted block, also used for indoor fires. Food smokes inside the room or on racks; the most efficient setup hangs it from ceiling beams with cordage. How many items it holds and how fast they smoke scale with the quality of the setup. This brings dedicated smokehouses into M5 (they were deferred).
  - **Player feedback:** a HUD indicator shows the current structure class. A tab in the inventory and equipment screen shows the weather, temperature, date, season, geographic region and structure status (weather, seasons and regions show once they exist), with what is still needed for the next class or to meet the cellar or smokehouse requirements. A first draft is built (HUD line and Tab's Surroundings panel, `Shelters` and `Surroundings`; see "HUD and equipment screen"): room evaluation should replace `Shelters.evaluate`.
  - **Several players in one shelter (asked for by Block, 2026-12-16, with the M6 co-op playtest):** room detection must work correctly with several players inside the same structure. Suggested: evaluate a structure once on the host, keyed by the room, and warm each player by whether they stand inside it.
  - A poor structure of green wood or loose material gives little or no benefit. A well-built one of seasoned timber or stone clearly cuts heat loss and keeps the inside drier.
  - Cellars, smokehouses and storage buildings are made the same way: build the space and meet its criteria. There is no special "cellar" block.
  - The evaluation reuses the warmth hook (`warmth_sources`) and must work correctly with body heat, wetness and fire. Keeping out wet matters once weather exists (deferred).
- **Support rule (decided by Block, kept from the shelter plan):** placed parts need support, and each material can only span so far. Beams can be that support, but they aren't required (see "Beams" below).
- **Block gravity (asked for by Block, 2026-12-16; question 35 answered by Block, 2026-12-16):** gravity is tied into the building system and its support rule, and covers **placed building parts only**. Placed blocks, shapes, beams and roofs need a support path to the ground within each material's span; when a cut breaks that path, the unsupported part falls. Natural terrain stays put (cave-ins come with M8 mining), and loose material keeps slumping as it does now (`Settling`).
- **Cellars** (moved here from "Deferred features"): player-built, earth-cooled cellars slow spoilage. They are rooms that meet a cellar's criteria, not a special block (see "Shelter classes" above for the criteria). Spoilage comes with food, before M5 (see "Spoilage and preservation" under "Tool stages").
- **Materials progress** from wood and earth to stone and metal.
- **Beams (decided by Block):** for looks and for roof building, where you set the roof's angle and peak. They can support structures, but they are never the only way to: other parts can carry a span too. Underground they are mining supports that prevent cave-ins (M8). Build them in M5 so they can work as mine supports later without being reworked: for example, each beam keeps its position, span, wood species and condition.
- **Beams and roofs on the grid (decided by Block, 2026-12-16; questions 10 and 11):** beams, roofs and thin pieces are block shapes drawn by the chunk mesher, not free entities, so room detection, rain cover, support and M8 cave-ins are all grid checks.
  - A beam item (hewn from raw timber) is placed as a run of `beam` blocks along x or z, high, middle or low in the block, or sloped at a roof pitch for rafters. The authority keeps one saved record per beam, keyed by beam ID: start, axis, length (span), species, condition and quality; each block of the run stores that ID in its per-block data. Breaking any block of the run takes down the whole beam and returns the item. Span limits come from the species and condition traits in `data/materials.json`.
  - Roofs are `roof` shapes in a covering material (thatch, bark, sod, later shingles) at three pitches that land on 0.5 m cells: 1:2 (about 27°), 1:1 (45°) and 2:1 (about 63°; it needs front-half and back-half pieces). The pitch is chosen when placing or taken from the rafter underneath; the piece (straight, outer corner, inner corner, ridge) is picked from the neighbours. Peaks: gable, hip and lean-to. Round huts get a hip roof on a square or octagonal plan.
  - Each shape state carries "seals" bits (which faces stop air and heat) and a "covers" bit (keeps rain off), for the enclosure flood fill and roof coverage.
  - Still open (suggested, not decided): a minimum pitch per covering before it leaks, once weather exists.
- **Moved in from the "not yet placed" list (placed by Block, 2026-12-16):**
  - **Stone Age farming** (Stages 1–2; see "Farming and husbandry" under "Tool stages"): tending and replanting wild patches, ground cleared with a digging stick or an early wooden hoe (Stage 2), crops that grow over game days, soil moisture and fertility, and simple pens of stakes and withies. Builds on M4's foraging and regrowth.
  - **Husbandry:** capturing and penning small animals, with M4.1's animal AI and the pens above.
  - **A wooden mallet and wedges** (Stage 2): drive stakes for building, and split raw timber into about 90% firewood. The mallet and wedges themselves are built already, for splitting planks (see "Storage and carrying containers" under "Tool stages"); M5 adds stakes and the firewood split.
  - **A wattle fish weir,** built from the same stakes and wattle as building.
  - **Bedding:** leaf-litter bedding (M3 sleep on the bare ground needs 3 °C more warmth).
  - **First shapes, posts and bedding (decided by Block, 2026-12-16):** a wooden post is hewn from raw timber with an axe (hand axe or hafted axe) and keeps its species, condition and quality; leaf litter is gathered with E on the ground under broadleaf trees and builds back up over game days. Bedding laid on the ground spares the bare-ground sleep penalty. First draft built with the shapes step.
  - **Fat lamps (placed by Block, 2026-12-16):** a carved stone bowl of fat with a wick. Steady light for over an hour, about as bright as a candle (about 3 m), with little smoke and no tending. In the same experiments, torches were about 5 times brighter but smoky, needed tending and lasted about 40 minutes ([Inside Science](https://www.aip.org/inside-science/scientists-recreate-stone-age-lamps-and-torches-to-see-how-ancient-artists-illuminated-caves)); that is data for open question 15 (torches), which stays open.
  - **Ground and polished stone axes and adzes** (late Stone Age): grind a roughed-out head on a sandstone slab over game hours for a tougher edge that lasts longer. Sandstone is already on the planned block list. A stone adze fills the gap before copper adzes.
- **Hauling (decided by Block, 2026-12-16):** the pack frame is built already (see "Storage and carrying containers" under "Tool stages"; brought forward at Block's request); a pack frame first (a bent hazel rod and two boards lashed with cordage, like Ötzi's, [South Tyrol Museum of Archaeology](https://www.iceman.it/en/oetzi/equipment)), for more carrying than the basket; then a sledge or travois, dragged, for logs, stone and other building materials.
- **Pigments and painting (decided by Block, 2026-12-16):** ochre (and charcoal) ground in the mortar and mixed with fat or water, for marking and painting. Ochre in glue comes earlier, in M4. Marking also leads toward the deferred maps.

- **How M5 is built (proposed 2026-12-16 when Block asked to begin implementing M5; one small pull request each, to main, in this order because each later one needs the earlier ones):**
  1. **Walls and openings:** facing for placed pieces, the "seals" and "covers" flags the room check reads, wattle and bark wall panels, and doors and shutters that open and close. **Built, on main (PR 83)** (see "Walls and openings" below).
  2. **Rooms and shelter classes:** the flood-fill room check with Block's classes (see "Shelter classes" above), size limits, heating by fires inside and warmth through `warmth_sources`. **Built, on main (PR 87)** (see "Rooms and shelter classes" below). It replaced the display-only scan in `Shelters.evaluate` and kept its result keys.
  3. **Beams:** beam records, spans by species and condition, rafters. **First draft built on `claude/m5-beams`** (see "Beams and rafters" below). Next step for whoever picks it up: PR 4 lays roof covering on the rafters and can read a rafter's pitch from its record.
  4. **Roofs:** sloped faces at the three pitches in thatch, bark and sod, and thatch bundles. **First draft built on `claude/m5-roofs`** (see "Roofs" below). Next step for whoever picks it up: corner, hip and ridge pieces picked from the neighbours (only straight slopes and ridge caps on beams are built).
  5. **Cellars, smokehouses and the chimney block.**
  6. **Lighting:** fat lamps; torches wait on question 15.
  - After these: farming and pens, stakes, the wattle fish weir, the sledge, pigments and ground stone axes.
- **Walls and openings (M5 PR 1; materials decided by Block, 2026-12-16: a wattle hurdle door, plus a split-plank door and plank shutters):** first draft built.
  - Block types can have a `facing` property (north, east, south, west); their shape boxes are written facing north and turned for the others. A piece is placed facing away from the player, so a wall panel spans across your view. A `half` property makes a two-block piece (doors): both halves are placed, taken down and fall together, and the item is kept on the lower half. An `open` property makes a piece that E opens and shuts (`Doors`); open, it uses its `open_shape` (swung to the hinge side) and you can walk through. A door won't shut on someone standing in it.
  - Every block state has two room-check flags: **seals** (stops air and heat at its block; full solid blocks always, shut doors and shutters and wall panels too, open ones never) and **covers** (keeps rain off; full solid blocks for now, roofs later).
  - New pieces, each with its icon and block faces: the **wattle panel** (woven from withies on three hazel poles), the **bark wall panel** (dried birch bark lapped and lashed on a pole frame), the **hurdle door** (a taller woven hurdle with cordage hinge loops), the **plank door** (six split planks lashed to two battens) and the **plank shutter** (two planks on a batten). Panels and doors carry what is placed on them, so a wall can be stacked.
  - Open choices are questions 81 and 82.
- **Rooms and shelter classes (M5 PR 2; Block's classes and limits from question 51):** first draft built (`Shelters`, numbers in `data/survival.json` "shelter").
  - The room is the air around the player, flood-filled through blocks that don't seal, at most 24 blocks across and 12 high. A spot with nothing that covers within 12 blocks above it is open sky; the fill stops there, and each gap to the sky is an **opening** (up to 2 blocks counts once, a bigger gap once per 2 blocks: the provisional reading of question 81).
  - Classes: **none** (sky overhead), **covered** (a roof overhead), **partial** (a roof and walls on 3 or more sides), **shelter** (a closed room with at most 3 openings), **solid shelter** (a shelter whose walls and roof keep heat in at least 55%). A room too big or tall, or with 4 or more openings, falls back to covered or partial.
  - How well a room keeps heat in is the mean `insulation` (in `data/blocks.json`) of the blocks walling and roofing it, each placed piece scaled by its quality (0.6–1.1) and by 0.85 for green wood, less 10% per opening.
  - Warmth through `warmth_sources["shelter"]`: covered +0.5 °C, partial +2 °C, shelter up to +6 °C and solid shelter up to +9 °C scaled by that insulation. A burning fire inside a closed room adds 0.8 × its heat × the insulation, spread over the room (a room over 8 × 8 needs more fires). A room warms up over half a game hour (longer for a bigger room) and cools in a quarter hour. These numbers are question 89; the material values are question 90.
  - The HUD class and the Surroundings panel read the same result, and the panel says how many open gaps a partial shelter has or whether the space is too big to close in. Cellars and smokehouses are still listed as requirements only (PR 5).
- **Beams and rafters (M5 PR 3; Block's design from questions 10, 11 and 95 to 98):** first draft built (`Beams`, span numbers in `data/materials.json` "beams").
  - **Placing (decided by Block, 2026-12-17, question 95):** right-click where the run starts, then where it ends. Between the clicks a preview of the run follows the cursor (green when it can go, red with the reason when it can't), and every 1 m timber the run needs is pulled from the inventory, the held stack first. A hewn beam is hewn from one raw timber and makes 1 m; a rafter pole is a trimmed coppice pole and makes 2 m.
  - A **beam** is a hewn beam ended level with its start: a run of `beam` blocks along x or z, low, middle or high in the block by where on the face the first click aims. It needs a bearing at both ends: a block or carrying piece under its end blocks, or one just past either end.
  - A **rafter** is a hewn beam or a rafter pole ended higher up (both work as rafters, decided by Block, question 98): a sloped run of `rafter` blocks at 1:2, 1:1 or 2:1. The **pitch is automatic** (the one that lines the foot up with the block aimed at, or with the space in front of the face aimed at), and **C cycles a fixed pitch** (automatic, 1:2, 1:1, 2:1), so two rafters can lean together with no ridge beam (decided by Block, question 97). A rafter needs its foot on something and its top on a ridge, a wall or another rafter, except a short one (up to 60% of its span) that stands on its foot alone, so the first of a leaning pair can go up.
  - A run is **one piece**: the authority keeps one saved record per run in `beams`, keyed by beam ID (start, direction, length, span, the span its timbers allow, species and condition of its weakest timber, quality, the stacks it was built from), and each block stores that ID in its per-block data. A swing at any block takes the whole run down and gives the timbers back.
  - **Spans (decided by Block, 2026-12-17, question 96: longer spans, up to 8 m):** the longest stretch between bearings (a rafter: its sloped length) can't pass `span_min_m` + (`span_max_m` - `span_min_m`) x the weakest timber's "beam" role score (toughness 0.5, hardness 0.35, flexibility 0.15, after condition), times 0.9-1.1 by quality. With 1 m and 8 m, seasoned oak spans about 6 m, seasoned spruce 3.8 m and punky oak 2.7 m.
  - **Gravity** (question 35): a run checks itself in `Settling`'s waves when something near it changes, and falls whole, as its items, once it no longer bears. Beams and rafters carry: posts, panels and other runs can stand on them. They don't seal or cover (the roof covering does, PR 4).
  - Rafters are drawn as stepped boxes for now; the sloped faces come with the roof shapes (PR 4). `Beams.describe` gives a run's wood and span for a later look-at readout (nothing shows it yet).
- **Roofs (M5 PR 4; Block's design from questions 10 and 11):** first draft built (`Roofs`; each covering item's `roof_cover` in `data/items.json`).
  - **Sloped faces:** a shape can list `slopes` in `data/blocks.json` (a slab rising along its facing), which the mesher draws instead of its boxes; the boxes stay for collision and aiming. Rafters are now drawn as smooth slopes.
  - **Coverings:** thatch bundles (12 reeds tied with rushes, or 16 cut grass tied with cordage), bark shingles (birch bark flattened and trimmed, 2 from 3 bark) and sod, which goes only over bark (a sod roof needs bark under it to shed water). One block takes 2 items (`per_block`).
  - Right-click a covering on a rafter piece: it becomes a covered piece (`<roof>_roof`, `frame` rafter) that stays part of the rafter's run, so it falls with it. On the side of a covered piece, across the slope: the next block gets a covering with nothing under it (`frame` none), held by a rafter piece within `reach` (1 m), so rafters can stand every other block. On a beam: a ridge cap (`<roof>_cap`), so the ridge seals where the slopes meet. Sod right-clicked on bark turns it into sod over bark.
  - A swing takes the top covering off (sod first, then the bark or thatch) and gives the items back; the rafter or beam stays. A covering whose rafter goes falls as its items.
  - Coverings and caps seal and cover, so a room under a finished roof closes (Shelters); insulation thatch 0.7, bark 0.35, sod 0.75.
  - Textures: thatch (reed courses) with cut ends on the sides, bark roofs reuse the bark panel, sod roofs the grass top and dirt (generator `m5_roofs.py`).
  - Not built yet: corner, hip and ridge pieces picked from the neighbours (hip roofs and round huts need them), coverings for odd-width apexes without a ridge beam, and wear or leaks by pitch once weather exists.
  - New open questions: 105 (how much covering a block takes and how far it reaches), 106 (grass thatch against reed).
- **Walls follow-up (Block's answers to questions 81, 82 and 90):** built on `claude/m5-walls-followup`.
  - Openings (81): a gap of up to 2 open blocks counts as one opening, a bigger one once per 2 blocks (`blocks_per_opening`); already how the room check counted, now with tests.
  - Middle or flush (82): wall panels, doors and shutters have an `inset` property (`middle`, `flush`; shape `panel_flush`). C with one in hand toggles it before placing; flush puts the panel against the far face of its block, so it lines up with a full-block wall. Pieces saved before `inset` existed load across the middle (`BlockRegistry.id_of_saved`), so no save version bump.
  - Thick walls (90): a wall two blocks thick adds `thick_share` (0.5) of the outer block's insulation, up to 1 (`Shelters.wall_insulation`); roofs are not counted twice. Daub raising wattle waits for daub.

Chiseling is a later goal, not part of M5 (see "Deferred features").

### M6: Stone Age playtest and tuning

- Success criteria: by night 3 a player can have a hafted tool, a fire that keeps going and an enclosed shelter. Night 1 is dangerous but fair.
- A friction budget: find the steps that are tedious rather than interesting, and cut or speed them up.
- **Settled in the playtest (decided by Block):** curing times (1 game day to ret, 2 to season), mistake tolerance (each mistake ×0.92, 2–3 allowed per recipe) and the crafting-depth numbers (a flaw next to a strike adds 40% fracture chance and one left inside costs ×0.90; re-edging costs ×0.90 quality; skill reaches 50 after about 200 strikes).

#### Co-op for the playtest (asked for by Block, 2026-12-16)

Block's brief: a minimal listen-server co-op for 2–4 players, built on the co-op-ready authority, so the Stone Age playtest can be played together. No dedicated server, voice chat, anti-cheat or full animal AI networking in this step. His order: connection and player ids, the request bridge, remote player models, voxel and entity sync, join in progress and disconnects, then checking maps and shared fires, storage and workpieces with 2 and then 3–4 players.

- **Built (first draft, branch `claude/project-thread-ld30io`):**
  - **Connection:** Godot's high-level multiplayer over ENet (`NetSession`, node `Main/Net`). The host plays as player 1. Esc → Co-op... hosts (port 7777 by default) or joins by address and name; joining restarts into the host's world. Command line: `-- --host` or `-- --join=ADDRESS --name=NAME [--port=N]`.
  - **Player ids:** not ENet peer ids. The host gives each name the next free id (2, 3, 4) and the same id every time it joins, so a player who drops and rejoins gets their character back. A player who leaves is set aside with everything they carry (the authority's `away`, saved), so nothing steps their meters while they are gone. A second player under a name already playing is refused.
  - **Request bridge:** a client runs a `ReplicaAuthority` (a `GameAuthority` that simulates nothing). Every `request_*` and the F6 debug calls go to the host, which runs them as the sender's player, only from an explicit allow-list with argument types (`ReplicaAuthority.FORWARDED`). The client gets a pending result at once and the host's answer after (sounds, opening a workpiece or storage). Remote swings get a little more rate slack for network jitter (`rate_slack`).
  - **Join in progress:** the host sends the joining player a snapshot (the same data as a save: `SaveSystem.snapshot`), and the client loads it into its own copy of the world (generated from the same seed).
  - **Sync (`NetSync`):** ten times a second the host sends what changed: entities by stable id (added, changed, removed; a rolling hash sweep also catches changes made without a signal), edited chunks (blocks and per-block data, `VoxelWorld.net_dirty`), each player's state (inventory, meters, skills) and the shared state (work in progress, tall grass, trails). Fifteen times a second, unreliably: every player's position and facing, every animal, and the clock.
  - **Other players:** drawn as their `PlayerModel` with their body and what they wear, their name above them in their map arrow colour, lying down while asleep (`RemotePlayers`).
  - **What other players do (second step, branch `claude/project-thread-ld30io`):** their held item is drawn in their right hand (`HeldModels`), and when they swing, scoop, place, throw, strike or weave a workpiece or mark a map, the host tells everyone else (`NetSession.acted`): their arm swings and the chips and sounds play where they hit.
  - **Saves:** only the host saves and loads; the autosave every 5 minutes includes every player, those set aside too. The host can't quickload while others are connected. Online, the Esc menu doesn't pause the world.
  - **Maps:** marking runs on the host, so every player's arrow lands on the page by player id, in their colour (checked with two players in the smoke test).
- **Tested:** the smoke test runs a host and a client over real ENet on loopback in one process, each with its own world: joining, matching worlds and entities, the client's position and swings reaching the host, dug cells, dropped items, added and removed entities, the sweep, inventories and meters, map arrows by player id, remote models, leaving, the save keeping a player who left, and rejoining. Two game processes (host and client, headless) also join on loopback.
- **Not built yet / next steps:**
  - A playtest with 2, then 3–4 real players (step 6 of the brief), on a LAN or a forwarded port.
  - Other players walk without moving their legs, and their off-hand item isn't drawn yet.
  - Animals on clients ease toward each update (the entity views already smooth them), with up to a tenth of a second of lag.
  - The whole 512 m world is sent as edits only, so a big save makes a big join snapshot; chunk streaming (world generation phase 2) changes this.
  - What a player leaves behind: the brief allowed keeping their items in the world; for now they keep them (open question 86).
- **Open questions from the brief:** two-handed items (50, 74), map coverage, marking and damage (70, 71, 73) were answered by Block on the maps branch (`claude/project-thread-1apdpu`); 72 is still open. None of them changes the co-op work: the host runs the map rules for everyone, so all players see the same result whatever the numbers. Shelter (51): Block answered it (shelter classes, see M5). The first-draft structure status (`Shelters.evaluate`) reads only the world and the position it is given, so each player, host or client, sees the class where they stand; Block asked that the real room evaluation (M5) also works with several players inside the same structure (see M5).

### M8: Copper bridge

Each step is here because a later one needs it: pottery gives grog for fireclay, fireclay lines the furnace and makes the crucible, hides make the bellows, and charcoal and the bellows together reach smelting heat.

- **Pottery and pit firing.** Late Stone Age work, so the bridge starts before any metal. Fired pottery is needed for grog, and so for fireclay. Pots also make boiling direct, bigger and more durable (see "Boiling" under M4 Fire).
- **Leather** (from Stone Age hide work) for the bellows bags.
- **A charcoal pit.** Needed because wood alone doesn't burn hot enough to smelt. Wood is stacked in a pit, covered with earth and lit from outside. The batch size scales with the pit. How much charcoal you get, and how good it is, depends strongly on the wood type and its dryness (the same species and conditions as the M4 fuel table).
- **Fireclay:** clay plus grog. Grog is crushed fired clay, from broken or spare pottery. Needed for the furnace lining and the crucible, which plain clay can't survive.
- **Bellows,** made from leather and wood (hides for the bags), which work in bursts. Lower quality means more frequent bursts are needed; intermittent pumping is enough. Needed to push enough air into the fire for smelting heat. More air means higher heat and a faster burn; iron needs a tighter balance (see Iron under "Later ages").
- Geological prospecting from surface signs. Panning, a sluice and a sieve.
- **Fully procedural world generation probably begins here (decided by Block):** ore and rock placed by geology, so prospecting reads real surface signs. See "Fully procedural world generation" under world generation phase 1.
- **Mining and cave-ins (decided by Block):** mining for copper ore brings cave-ins. Beams from M5 building, placed as supports, prevent them.
  - **What counts as supported (decided by Block, 2026-12-16; answers question 12):** beams run from floor to ceiling on at least two sides, with a cross-beam between them that also touches the ceiling. That frame holds up 2 to 8 blocks forward and back and 1 to 4 blocks to either side; the exact reach comes from the wood's species, quality and condition, by realistic strength (stronger, better-conditioned wood reaches further).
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
- **Lighting through the ages (decided by Block):** after M5's torches, candles, lanterns and other light sources used in history, changing with each age.

- **Kinetics and automation** in the spirit of Create.
- **Industry** (19th–20th century).
  - Paper-like grass fibre (decided by Block; see "Tall grass" under M4).

### Co-op (moved to the end of the plan; decided by Block)

Comes last, after the metal ages (the M8 copper bridge, then bronze and iron), which are developed first, and after kinetics and industry (decided by Block; it was M7, right after the M6 Stone Age playtest, also decided by Block). It still needs all core systems tested and the game working solo. Until then, every system stays co-op ready (the Architecture rules in `CLAUDE.md`), so adding co-op later needs no rewrite.

- 2–8 players. A listen server first (a minimal one for 2–4 players is built for the M6 playtest, see M6), then a dedicated headless server.
- Chunk sync. Every edit goes through the authority, which is already in place.
- Autosave every 5 minutes.
- Any player can continue any workpiece.

## Stone Age slice features not yet placed in a milestone

Everything that was on this list now sits in a milestone (Block asked for every unplaced part to go into the fitting existing milestone, 2026-12-16): see M4, M4.1 and M5. New Stone Age ideas without a milestone can be listed here until they are placed.

Added by the tall grass work and not yet placed:

- Coiled or woven grass baskets: placed and built (see "Storage and carrying containers" under "Tool stages"). Lighter than bark baskets; "less sturdy" (decided by Block) waits for container wear (open question 44).
- Medicinal plants and poisonous look-alikes (decided by Block; they need a health system): see "More wild plants" under M4.
- Grass for farming and husbandry (decided by Block): mulch that holds soil moisture, compost that puts fertility back, and feed, hay and bedding for penned animals.

## Deferred features (wanted, no milestone yet)

- **Dugout canoe (decided by Block):** a log hollowed with fire and an adze, for crossing water and fishing deeper. Waits until world generation has larger bodies of water (decided by Block); world generation phase 1 adds a river and ponds (see "World generation, phase 1"). The Pesse canoe from the Netherlands (about 8040–7510 BC) is a hollowed Scots pine log about 3 m long ([Wikipedia](https://en.wikipedia.org/wiki/Pesse_canoe)).
- **Maps:** now designed by Block (see "Maps" under "Tool stages"); still without a milestone (question 49).
- **Food preparation and cleanliness:** now designed by Block (see "Food cleanliness" under "Tool stages"); still without a milestone (question 53).
- **Storage and preservation:** dedicated smokehouses take smoking further; Block placed them in M5 as rooms with a firebox and chimney (see "Shelter classes" under M5). Smoking over a campfire comes earlier, in the Stone Age (see "Spoilage and preservation" under "Tool stages"), and cellars moved to M5 building (decided by Block). Preservation stacks with container quality and preparation.
- **Clothing:** leather, fibre and cloth made into wearables. Insulation, durability and mobility come from material quality and crafting care. Clothing works with shelter and fire for body temperature. Includes rainproof or water-resistant layers that slow how fast rain wets you. Basic hide and fur clothing comes earlier, with hide work in M4.1, and its wear slots are decided (see "Hide work" under "Tool stages"); fibre and cloth, layers and rainproofing stay deferred. How condition and mobility work is decided by Block (see "Equipment depth" under "HUD and equipment screen"); when is question 57.
- **Full seasons and latitude-based climates:** placed by Block with world generation phase 2 (see "Seasons and latitude climates" under world generation phase 1, "Later phases"). Phase 2 itself is not yet placed (question 34).
- **Weather.** Rain wets you slowly over time, not all at once like water (decided by Kyle after the M3 playtest); rainproof or water-resistant clothing slows it. Rain puts out fires (decided by Block). Drying wood and bark need a place out of the rain (decided by Block; see "Drying" under M4 Fire).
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
  - Packed earth or trampled dirt, from foot traffic or deliberate tamping (M5 places packed earth). [Packed earth from foot traffic is built: see "Trails from packed ground" under M4. Tamping it on purpose is still to come.]
  - Mud (wet clay and dirt).
  - Peat or leaf-mould soil, in limited areas.
  - More rock for variety and later prospecting: sandstone, basalt or another volcanic rock, and a second knappable stone (flint or obsidian).
  - Ore-bearing rock later (copper-stained limestone or granite, native copper pockets), starting as visual variants of the existing rock (M8 prospecting).
  - Loose forms: loose dirt, sand, gravel and clay are built; topsoil piles are new.
- **Wood products** (trees and raw logs stay entities; these are crafted and placed):
  - Debarked log sections (full or half), split logs or half-rounds, and cut timber and beams of rectangular section (M5 places logs, cut timber and beams; beams are grid shapes, decided by Block: see "Beams and roofs on the grid" under M5).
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
  - Wattle (stake and withy panels, as thin `panel` shapes on the grid, decided by Block) and daub (clay and fibre over the wattle). Withies come in M4.1.
- **Early metal, for the copper bridge (M8) and just after:**
  - Copper ore in rock or as concentrated pieces, crushed ore or concentrates, and native copper chunks.
  - Copper ingots or cast blanks: items first; large pieces could be blocks.
  - Slag.
  - Fireclay crucibles and tuyeres (often entities or special blocks), and the charcoal pit's contents (a structure, with temporary blocks while it burns).
- **Farming and utility:**
  - Tilled or loosened soil that carries moisture and fertility (farming has these soil traits).
  - Fertilized or amended soil, enriched with ash or compost (fertilizer is decided).
  - Path or packed-trail blocks. [Packed earth trails worn by walking are built: see "Trails from packed ground" under M4.]
  - Simple stake or withy fence segments, as `fence` shapes on the grid (decided by Block) (farming has pens of stakes and withies).
  - Bedding or leaf litter as thin ground cover (bedding comes in M5).

## Art and textures

- **Resolution (decided by Block):** 64×64 textures, one per 1 m block face. A 0.5 m cell shows its quarter of the texture.
- **How they're drawn (decided by Block):** a texture array (one image per layer) sampled with world-position UVs, so cells and whole blocks line up seamlessly. It's still one material and one draw call per chunk. Blocks with no art keep their flat colour, so art can be added a few blocks at a time.
- **Style guide (written by Block):** `docs/texture_style.md` is the baseline for all block textures: clean stylized realism, flat neutral lighting, seamless tiling, variants that only rearrange detail, matching related faces, subdued olive grass and warm brown dirt.
- **Who makes it (decided by Block):** Block handed the texture work to Claude. The first set is generated procedurally (no licensing concerns) and approved by Block from preview sheets.
- **Order (asked for by Block):** first slice (built: grass top and side, dirt, granite, loose dirt, granite rubble, cut sod and cut dirt, and a chert item icon), then the rest of the blocks currently in the game (built and approved by Block: bedrock, limestone with a bedded side, chert, sand, gravel, clay and their loose and rubble forms; water stays as it is), then trees, plants and other objects in the world (built: bark for oak, birch, pine and spruce, pine and spruce crowns, and a cut-out nettle sprite; Block asked for them to be styled on the real species: grey fissured oak, papery silver birch, flaky Scots pine, scaly Norway spruce). Tall grass art belongs to the tall grass work.
- **Trees (decided by Block):** every tree is in leaf or needle (this replaces the bare early-spring oak and birch), and trees grow in natural ways, each one noticeably different. Built: species shapes (spruce spire of drooping tiers, Scots pine with a long bare trunk and flat-topped crown, oak with a short trunk, spreading limbs and broad crown, slender birch with a narrow crown, sometimes in a clump of stems), varied per tree by its id (limb count, proportions, lopsided crowns, forked oaks), and the tree's recorded lean (the one felling uses) now shows. Crowns are not solid shapes (Block: perfect spheres look wrong): leaf and needle clumps are cut-out leaf cards round a small dark core, and spruce whorls are rings of drooping branch cards.
- **Tree shapes from reference photos (asked for by Kyle, 2026-12-16; built):** every species was reworked against Wikimedia Commons photos of the real tree, and Kyle approved the look before it went to Block. Shapes live in `TreeModels` (`scripts/entities/tree_models.gd`): each tree is a crooked branching skeleton (limbs bend, wander and taper, with a root flare at the foot) plus a crown shell of leaf clumps over it, shaded darker low and inside and lighter on top and outside. Pedunculate oak: a short bole splitting low into crooked limbs under a broad, lumpy dome. Silver birch: a white stem with a dark, rugged foot (`bark.birch_base`) and a narrow, airy oval crown of hanging twigs. Scots pine: grey-brown plated bark low down, fox-orange flakes higher up (`bark.pine_upper`); most grow as in a stand (tall clean trunk with dead stubs, dense oval crown on the top half), about a third as open-grown trees (a few big climbing limbs, a broad bushy crown). Norway spruce: a dense, wide cone nearly to the ground, each whorl with a ring of shorter in-between branches below it. Wych elm: a fork into big climbing, arching limbs under a broad, billowing crown. Yew: a solid, dark, rounded cone on a fluted trunk, its skirt hanging low. Each tree's instance data is cached, so felling one no longer rebuilds the whole forest (about 45 ms instead of 160 ms on the test map); the forest draws about 5.5 million triangles instead of 3.2 million. Every number is a first-draft choice, open to change.
- **Brighter spring leaves (asked for by Kyle, 2026-12-17; later):** the leaf art is darker than fresh early-spring foliage, which the reference photos show as a light yellow-green. Brighten the broadleaf greens (oak, birch, elm) for spring in a later pass, not in the tree-shape rework. This changes Block's leaf card art, so agree the look with Block first.
- **Icons, logs and built pieces (built):** every item has a painted inventory icon; fallen logs and stumps have bark and end grain; fire pits (stone ring, ash bed, charred wood, tinder), drying racks, woodpiles, bark tubs and pots, stone mortars (worn hollow, coarse or ground meal in it), bark food boxes (lid, cord bands, pitch seam when sealed), storage pits (overlapping bark sheets or a cut-grass mat, wrapped food on it) and workpieces are textured; items lying on the ground keep their colour over a stone, wood, fibre or soft detail texture.
- **New items ship with textures (decided by Block):** once every current item is textured, each new item, placed piece or world object is designed with its textures (inventory icon, and its look in the world) in the same pull request that adds it. The smoke test already fails when an item has no icon.
- **Held tools (asked for by Block):** the first-person held view (in `ActionFeedback`) now uses the same textures: wood, bark, stone and chert parts sized in metres, every hand tool built from joined, distinct parts in `HeldModels` (asked for by Block: tools more refined, parts connected and distinct): bark-on or peeled shafts, carved and fire-hardened points, knapped biface heads with flake scars, heads set through the haft with pitch and lashing, a flake knife in a bound handle, split-stick tongs bound at the hinge, a bow drill with its cord round the spindle. Any other item is held as its ground shape over its detail texture. Block chose to texture the built pieces first, then the held view. Better held models and animation are still open.
- **Next art (decided by Block):** once the tools and items are done and Block is happy with their models, add a basic character model, then design the look of the wildlife that has been implemented. Block then chose wildlife first (2026-12-16); the character body moved to the HUD and equipment screen work (`PlayerModel`).
- **Wildlife (first draft):** `AnimalModels` builds the hare, grouse, brown trout and wolf from boxes in real metres (chunky shapes in the spirit of Vintage Story's animals, asked for by Block), textured with fur, feather and skin layers (`surface.fur_hare`, `fur_wolf`, `feathers_grouse`, `skin_trout`). An `AnimalRig` swings the legs (bounding hare, trotting wolf, stepping grouse), bobs the head, flicks the ears and beats the fish's tail from how fast the animal moves, and looks about when idle; render clock only, no game state. Carcasses lie on their side, show bare flesh (`surface.flesh`) once skinned or plucked, shrink once gutted and turn dull green-grey as they spoil. Proportions and colours are a first draft, open to change.
- **Art status, for whoever picks it up next (2026-12-16):**
  - Done and on main: every block, tree, log and stump, plant, built piece (including the mortar and food stores), item on the ground, held tool and item icon; wildlife models for the hare, grouse, brown trout and wolf (box style asked for by Block in PR 61, darker carcass flesh).
  - M4.1 follow-up (asked for by Block): traps are textured (snare noose, deadfall stone on a figure-4, woven-withy fish trap with `surface.weave`, gorge line) and show a catch as its carcass model; drying-rack pieces are drawn as what they are (split fish, meat strips, root and nettle bundles, pelts and hides, darker when dried, browner when smoked); the mallet, club, throwing stick, wooden spear, leister, scraper and grass brush have held models. Kept beehives are textured too: the log hive in its own bark, the bark hive a rolled birch-bark tube with a seam, both with a birch-bark lid lashed with spruce root, and bees about the entrance of an occupied hive. Batch 4 art (asked for by Block, 2026-12-17): held models for the stone-tipped spear, bow, spear-thrower, bone awl, bone needle, pressure flaker, chert flake, mussel shell and pyrite, and textured fishing nets and pit covers.
  - Partly done: none in this area. The character body and worn items belong to the HUD and equipment screen work (`PlayerModel.build(worn)`, see that section).
  - Next: each new species needs an `AnimalModels` entry (a `_<species>` builder, a `LOOK` row and `has_model`; the smoke test fails without one), in the same box style. Species already planned by Block: pike, perch, eel, ducks, geese, beaver, red and roe deer, boar, fox. Each new item or placed piece ships with its art (Block's rule).
  - How the art is made: Python generators (numpy and PIL) render at 256 px and scale down to 64 (`texlib.py`, `surf.py`, `plants.py`, `icons.py`, `animals.py` and others), kept outside the repo; ask Block for them. Previews are rendered headless under Xvfb with a throwaway SceneTree script copied into the project as `_shot.gd` and deleted afterwards (never commit it or its `.uid`).
- **Wild plants (built):** ramps, cattail and dandelion sprites join nettle, and each species has a `height_m` in `data/plants.json`.
- Open questions: see 18–20 under "Open questions".

## Code structure

- **Block storage that can grow:** Block decided that the plan leaves room for many block types with variants and properties (see "Blocks and materials"), so the world's block storage has to grow, in time for M5, where a good portion of the new block types arrive (decided by Block). How (decided by Block, 2026-12-16; question 13; design: [proposal](https://claude.ai/artifact/WdHk3AVJfrvwhCdqsCK2sL)):
  - **16-bit block states.** A new `data/blocks.json` defines each block type and its properties (species, condition, facing, shape), validated by `GameData`. A registry expands every combination into a numbered state at startup (up to 65,536), with property tables in packed arrays in `Engine` metadata for worker threads. Today's 20 materials come first, in today's order, so their numbers and the `VoxelDefs` constants stay; its fixed arrays become accessors.
  - **Chunk palettes.** Each chunk keeps its 1-byte block array and 8-byte cell arrays, now holding indices into a per-chunk palette of up to 255 state IDs (255 stays the subdivided marker). Every chunk starts with the identity palette for natural terrain, so the generator keeps writing raw bytes. Uniform chunks (all air, all one stone) store no array.
  - **Per-block data.** Values that change with game time and don't change the look (moisture, fertility, crop growth, curing) and links to larger objects (beam ID) live in a sparse dictionary per chunk, keyed by block or cell, stored as a value plus the game time it was set and computed when read. Anything the mesher or collision must see is part of the state ID instead.
  - **Saves.** Palettes are saved as block names, so new block types never break a save; unknown names load as a placeholder block and are reported. The rework bumps `SaveSystem.VERSION` once.
  - **Shapes.** A shape table (boxes in 1/16 m, plus sloped faces) is drawn by a separate mesher loop for non-full shapes only, and used by the voxel mover and raycast: `floor_cover`, `panel`, `post`, `fence`, `beam`, `roof`, and oriented `slab` and `stairs`. Shapes are 1 m blocks in the first version; cells stay cubes.
  - **Phasing (decided by Block):** (1) block storage, one branch with no gameplay change; then world generation phase 2 (chunk streaming) builds on it; (2) shapes (Block chose to build shapes before chunk streaming, 2026-12-16), with posts and bedding as first users and a benchmark case for a built-up chunk; (3) M5 building content, one system per branch.
- **Split up `game_authority.gd` (planned by Block; done before the rest of M4, decided by Block and agreed by Kyle).** It had grown past 1,150 lines, which made parallel work and reviews harder. It now keeps only the `request_*` gateway, shared checks and the wiring (about 700 lines), and forwards to focused helpers: `Digging` (cells, spade cuts, placing), `Felling` (trees), `Settling` (slumping, items settling) and `PlayerSurvival` (the M3 meters, death, eating, drinking and sleeping), besides `Gathering`, `Workpieces` and `Fires`.
  - New systems go in their own helper, not in `game_authority.gd`.

## Follow-ups from M2

- Move crafting from pattern-based to action-based once the core systems are fleshed out, as Block decided for M2.
- **Drying (decided by Block):** moved into M4 (decided by Block); see "Drying" under M4 Fire.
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
9. **Fur treatment:** answered by Block (2026-12-16): wax and oils come from **rendered fat** and **beeswax**, both built in M4.1 (rendering fat with butchery; beeswax from wild bees).
10. **Beams and roofs:** answered by Block (2026-12-16): **cells on the grid,** as block shapes, with one saved record per beam (see "Beams and roofs on the grid" under M5).
11. **Roof angles and peaks:** answered by Block (2026-12-16): **three pitches, 1:2, 1:1 and 2:1** (about 27°, 45° and 63°), with gable, hip and lean-to peaks (see "Beams and roofs on the grid" under M5).
12. **Underground supports:** answered by Block (2026-12-16): **beams floor to ceiling on at least two sides with a cross-beam touching the ceiling, holding 2–8 blocks forward and back and 1–4 to either side by wood species, quality and condition** (see "Mining and cave-ins" under M8).
13. **Block data:** answered by Block (2026-12-16): **16-bit block states from `data/blocks.json`, per-chunk palettes over the existing 1-byte arrays, and a sparse per-block data layer,** saved by name (see "Block storage that can grow" under "Code structure"). It lands before chunk streaming and M5.
14. **Thin pieces:** answered by Block (2026-12-16): **thin shapes on the grid,** not entities: bark sheets and bedding as `floor_cover`, wattle and bark walls as `panel`, stake and withy fences as `fence` (see "Block storage that can grow" under "Code structure").
15. **Torches:** what is a torch made from (a stick with birch bark, resin or fat?), how long does it burn, and what puts it out (water, and rain once weather exists)? Mullein stalks dipped in fat or resin are one decided kind (decided by Block); the rest is still open.

Raised by M3.1 (crafting depth):

16. **Abandoning half-assembled work:** parts a finished step used (a haft with its socket carved, cordage already wound) are lost if you abandon the piece. Give them back instead?

Raised by the texture work:

18. **Texture filtering:** smooth (linear with mipmaps, as built, which follows "not pure pixel art" in Block's style guide) or crisp nearest-neighbour? One line in `blocks.gdshader` switches it.
19. **Shader files:** the block textures need a `.gdshader` file (Godot's own shading language). It is not a plugin, module or extension, but the "pure GDScript" rule is under "Leave alone", so both developers should confirm it's fine.
20. **Where texture data lives:** `data/textures.json` maps block names to images for now. Should it fold into the block definitions when the "Block data" rework (13) moves block types into `data/`?

Raised by tall grass (asked for by Block; the first draft uses the provisional answer in brackets):

21. **Grass regrowth:** how fast does a pulled stand grow back, and from how short can it be pulled again? (3 game days; pullable at half grown, for fewer handfuls.) Should it ever not regrow, for example after heavy use? Trampling: asked for by Block (2026-12-16), built as a first draft: walked grass is trodden flat and kept short, and heavily walked ground packs into packed earth (see "Trails from packed ground" under M4; its numbers are question 75). Spreading to bare dirt and placed sod: answered by Block (2026-12-16): yes, built (see "Plant growth stages and natural spread" under M4).
22. **Grass yield and tools:** how much does a stand give, and does a tool change it? (3 cut grass by hand; no tools.) A sharp flake could cut more or faster, or later a sickle.
23. **What grass crafts into:** answered by Block: every use from the brainstorm, each in its milestone (see "Tall grass" under M4). How each one works is decided when it is built.
24. **Where tall grass grows:** patchier meadows answered by Block (2026-12-16): grass grows in swaths, thick in places and thin in others, in four clump shapes (see "Plant growth stages and natural spread" under M4). Still open: less under trees, more in the valley? And should grass drying use the planned drying rules (a dry place, out of the rain) instead of the built "lying on the ground" fibre rule?

Raised by the hunting and tool research (numbered 25 to 31 after the tall grass questions; see "Hunting, trapping, fishing and butchering" and "Tool heads, materials and hafting" under "Tool stages"; suggestions, not decisions):

25. **Fire-hardening and brittleness:** answered by Block (2026-12-16): fire-hardening stays a straight upgrade (harder, longer-lasting), with no brittleness trade-off.
26. **New wood species:** answered by Block (2026-12-16): add whichever species fit each need, when the item that needs them is built (for example hazel and willow for withies, traps and shafts, yew and elm for bow staves, ash or dogwood where they fit).
27. **Bone and antler as materials:** answered by Block (2026-12-16): red deer are in M4.1 (see "Wild animals" under M4.1), so bone and antler both arrive there.
28. **Trap catches:** answered by Block (2026-12-16): a chance per game hour first, real animals walking in through the AI later (see M4.1).
29. **When to split tool form from material:** answered by Block (2026-12-16): whichever makes coding both aspects better. Chosen: split before M4.1's new heads (points, knife blades, hooks) are built, so they use it from the start and metal reuses it at M8.
30. **Bow staves:** answered by Block (2026-12-16): staves are a pattern recipe with flaws (knots), like chert nodules.
31. **Spear-thrower:** answered by Block (2026-12-16): add it. A carved spear-thrower (atlatl) and light darts come before the bow, throwing further and harder than a hand-thrown spear; built in M4.1 batch 4 with the bow.
32. **World size for phase 1:** about 512 × 512 m to start (suggested), or larger? Kyle hasn't weighed in yet.
33. **Water in phase 1:** answered by Block (2026-12-16): simple moving water and swimming, plus water filling dug holes, drowning and floating items (see "Moving water and swimming" under world generation phase 1). Full fluid simulation (water levels dropping, draining) is not planned.
34. **Later world generation phases:** streaming built on the block storage rework, which lands first, both before M5 (order decided by Block, 2026-12-16; Block chose to build block shapes first, so streaming comes after them; exact placement still open), and caves with M5 lighting and M8 mining (suggested). Not yet placed.
35. **Block gravity:** answered by Block (2026-12-16): **placed building parts only** need a support path within each material's span and fall when it is cut; natural terrain stays put until M8 cave-ins (see "Block gravity" under M5).
36. **Procedural world scope:** a large fixed-size map or an endless one, and how deep the geology goes (rock layers and ore bodies only, or faults, folding and erosion too)? Suggested: a large fixed map (a few km) with layered rock and ore bodies, enough for M8 prospecting.
37. **Unsafe water:** answered by Block (2026-12-16): a small chance per sip of still pond water to feel unwell for a few hours (health, water and energy drop); springs, the river, streams and boiled water are safe (see "World details" under world generation phase 1).
39. **Spear shafts:** answered by Block (2026-12-16): add poles (straight young trees or saplings cut for spear shafts and other long pieces); the spear is made from a pole once they exist.

Raised by the HUD and equipment screen (asked for by Block; suggestions, not decisions):

40. **Who builds the character model:** answered by Block (2026-12-16): **the HUD and equipment thread builds the body and the worn-item models** (`PlayerModel`), with previews first.
41. **Belt:** answered by Block (2026-12-16): **a belt with hang points** (built: cord and leather belts, one tool per loop).
42. **Tools on the belt:** answered by Block (2026-12-16): **yes, with a quick-draw key** (built: X draws the next hung tool).
43. **HUD scale:** answered by Block (2026-12-16): **yes, add a HUD size setting** (built: Esc menu, 75-150%).
63. **Starting clothes:** answered by Block (2026-12-16): **simple rough fibre clothes** (tunic, leggings, foot wraps). They can't be crafted, and their quality is lower than anything a player can make.
60. **Clothing on death:** answered by Block (2026-12-16): **worn clothes never drop** when you die; you respawn wearing what you had on (crafted clothing and starting clothes alike).
61. **Warmth of the starting clothes:** answered by Block (2026-12-16): **they give a very small amount of warmth** (base comfort raised by the same amount, so dressed play is unchanged and going without them is colder).
62. **Body under the clothes:** answered by Block (2026-12-16): **keep the loincloth, and add a female body** that also wears a bra and has long hair.

Raised by storage containers (see "Storage and carrying containers"; suggestions, not decisions):

44. **Container wear:** answered by Block (2026-12-16): **start with the suggestion** (baskets and bags wear out with use and spill their contents when they break; grass fastest, then bark, then hide); it may change later.
45. **Belt pouch timing:** bring the belt slot forward with a bark or grass pouch now, or wait for the hide pouch in M4.1 (suggested: wait)?
46. **Container sizes:** grass basket and bark basket 3 x 2, storage basket 4 x 4 as built; later hide bag 4 x 2, plank box 5 x 4, chests 9 x 3? First-draft tuning.

Raised by plant growth stages (asked for by Block; the first draft uses the provisional answer in brackets; numbered 66 and 67 because 47 was taken twice and 58 to 65 are in use on other branches):

66. **Plant cycles before seasons:** until seasons exist, should grown plants keep going round flowering and seeding every couple of weeks (built), or stay grown and flower only once seasons come?
67. **Gathering young plants:** should a young patch give a smaller harvest instead of nothing? (Nothing until grown.) Young nettle tops and dandelion leaves are the best eating in real life, so they could give food but no fibre.

Raised by trails from packed ground (asked for by Block; the first draft uses the provisional answer in brackets):

75. **Trail numbers:** how many passes each stage takes and how fast an unused trail fades. Block decided the shape (slow, the first stages quick, each later one far slower); the numbers are open. (Trodden after 3 passes, bare after 20, packed after 150; wear fades by 1 a game day and stops at 300; a player step counts 1, a wolf 0.4, a hare 0.1, a grouse 0.05.) Real trampling studies find most ground cover gone after a few hundred passes.
76. **Game trails:** animals wander at random today, so they rarely wear a trail. Should they keep to habitual routes (between water, food and cover) so game trails form and show where to set snares, and should world generation lay down old game trails to water from the start? (Neither yet.)
77. **What packed earth does:** should walking on a trail be faster than on grass or through tall grass, and should packed ground turn to mud or puddles once weather exists? Should M5's deliberate tamping make the same block? (None yet; it is only harder to dig and grows nothing.)
78. **Other ground:** should sand, gravel, clay or snow wear too (sand and snow show tracks, clay packs hard), and should walkers trample wild plant patches and seedlings, not only tall grass? (Only soil tops wear, and only tall grass is trampled.)
85. **Sleeping in co-op:** time runs faster only while every connected player sleeps (as built, the M3 rule). Keep that, or let a majority (or the host) speed it up?
86. **A player who leaves:** they are set aside with everything they carry and get it back when they rejoin (as built). Or should what they carry drop where they stood, like a death, so the others can use it?
87. **Joining:** players join by address and a name, with no password, and the name is their identity. Enough for the playtest, or add a host password?
88. **Host pause:** online, the Esc menu doesn't pause the world for anyone (as built). Should the host be able to pause everyone?

Raised by Block's features document (2026-12-16; the designs are decided, these details are not):

49. **Answered (Block, 2026-12-16): build the four Stone Age tiers now.** Was: when maps come: which milestone? Suggested: the crude stone, bark and wooden slab tiers in M5 with pigments and painting (marking already leads toward maps there), the bound multi-page Stone Age maps in M6 or with M8 travel, and better tiers in each later age.
50. **The off-hand:** answered by Block (2026-12-16): **a real off-hand slot for general use** ("the off hand slot needs to be implemented"); built on the maps branch, holding any item not marked `two_handed`. **Answered by Block (2026-12-16): two-handed work is blocked, not slowed, while the off-hand is full** (as built), with realistic logic for what takes both hands: digging stick, spade, hafted axe, fire and bow drills, spear, leister, and any braced or two-hands-on-the-tool action; eating, drinking, using a flake or knife and placing small items stay one-handed (see "Maps"). Block noted that some actions are already thought of as one- or two-handed; the code had no such list before the maps branch.
51. **Shelter classes:** answered by Block (2026-12-16): **none, covered, partial, shelter and solid shelter,** with rules for openings, room size and heating, cellars, smokehouses and player feedback (see "Shelter classes" under M5). Whether the planned shapes (posts, beams, roof pieces, panels) count as components under the "no large placeable pieces" rule wasn't part of the answer; they are read that way for now.
52. **Season details:** how many game days a season lasts (suggested: about 28, so a year is under four months of play time), and does weather (rain, snow) come with phase 2 too, since precipitation follows the season, or stay a separate deferred feature?
53. **When food cleanliness comes:** suggested M5, where split-plank cutting boards and ground and polished stone both exist, with butchering on the bare ground counting as a dirty surface. Or with M4.1 batch 5?
54. **Soil data, how early:** define the soil traits (base quality, hardness, nutrients, moisture, drainage) now, so world generation writes a base soil value per column, or at the start of M5 farming? Suggested: the data shape in `data/` and a generator field with M5 farming, kept in per-block data for tilled plots.
55. **Husbandry species and products:** which animals can be kept, and which products come in the Stone Age? In Europe dogs came first, then Neolithic sheep, goats, cattle and pigs; milking came with them, and woolly sheep only around the Bronze Age. Suggested: capture and pen small game and wild boar or goat young in M5 (meat, fat, hides), dairy with Neolithic goats or cattle, eggs from penned fowl, and wool with Bronze.
56. **Wear slots:** answered by Block (2026-12-16): **keep the face or scarf slot** (nine slots).
57. **When clothing condition and mobility arrive:** answered by Block (2026-12-16): **add more now**: clothing wear (condition) and mobility come with the equipment screen, together with the warmth and wetness effects (reading of Block's "add more").
70. **Map coverage per tier:** answered by Block (2026-12-16): **keep the proposed sizes**; future tiers roughly double useful coverage each age, with an age's early maps smaller and less convenient (see "Maps").
71. **Marking pace and sight:** answered by Block (2026-12-16): **scale strokes and range with tier** (low tiers shorter range and more strokes), within a believable visual distance for the era. Built as 8/24 m, 6/32 m, 5/48 m, 4/64 m (tuning).
72. **What each tier records:** today stone shows water, bare rock and hills; bark adds forest; the slab and bound maps add your fires, storage and traps. Should the stone map show forest too, and should paths walked be drawn?
73. **Map damage:** answered by Block (2026-12-16): **lower tiers lose quality over time and can be touched up; higher tiers lose quality only when you die carrying them**; wetness and fire optional later (see "Maps").
74. **Two-handed maps:** answered by Block (2026-12-16): **by tier, size and weight**: stone and bark two-handed, the slab in the off-hand, bound maps two-handed (as built).

Raised by M5 walls and openings (the first draft uses the provisional answer in brackets):

81. **What counts as an opening:** Block's rule drops a structure out of the Shelter classes at 4 or more unsealed openings. (Read as: any gap in a room's wall or roof that air passes through is an opening, whatever its size; doorways and windows count together; a shut door or shutter seals its gap.) Should a large gap count as several openings, by the block?
82. **Where a panel stands in its block:** wall panels, doors and shutters stand across the middle of their block (built), not against one face. Should they sit flush against the face you place them on instead, so a wall lines up with a full-block wall beside it?

Raised by M5 rooms and shelter classes (the first draft uses the provisional answer in brackets):

89. **Shelter warmth:** how much each class adds to the air you feel. (Covered +0.5 °C, partial +2 °C, shelter up to +6 °C, solid shelter up to +9 °C, scaled by insulation; a fire inside adds 0.8 × its heat × insulation; a room warms over half a game hour and cools in a quarter hour.) Should a shelter instead hold the air inside toward a set temperature, so it also keeps you cooler on hot days once seasons exist?
90. **Material insulation:** (cut sod 0.75, earth 0.65–0.7, sand 0.55, stone 0.45, rubble 0.35, planks 0.5, bark panel 0.4, wattle and hurdle 0.2; solid shelter needs 0.55.) Should stone walls count as better (thick walls hold heat), and should wattle need daub (M5 mudbrick, cob and daub) before it keeps much heat in?

Raised by the tree shape rework:

91. **Thicker trunks (suggested by Kyle):** next to the reference photos the trunks look thin. A tree's `radius` (0.14–0.30 m) sets both its look and how many chops it takes, and sizes its stump and log, so making trunks thicker either changes felling work and saves (thicker for real: more chops, bigger stumps and logs, more raw timber) or only the look (stumps and logs then no longer match the standing tree). Kyle would like thicker trunks; which way, and how thick?

Raised by M5 beams and rafters:

95. **Timber for a beam:** answered by Block (2026-12-17): **click a start, then an end; a preview follows the cursor, and one 1 m timber per metre comes out of the inventory** (see "Beams and rafters" under M5). Block confirmed (2026-12-17) that the run pulls **hewn beams** from the stack, one per metre.
96. **Beam spans:** answered by Block (2026-12-17): **longer spans, up to 8 m** (see "Beams and rafters" under M5). Whether M8 mine supports use the same numbers is still open.
97. **Choosing a rafter's pitch:** answered by Block (2026-12-17): **automatic, plus a key (C) that cycles it,** so two rafters can lean together with no ridge beam (see "Beams and rafters" under M5).
98. **Rafter poles:** answered by Block (2026-12-17): **both the rafter pole and the hewn beam work as rafters** (see "Beams and rafters" under M5).

Raised by M5 roofs:

105. **Covering amounts:** one block of roof takes 2 thatch bundles, 2 bark shingles or 2 sod blocks, and a covering reaches 1 m sideways from a rafter, so rafters stand every other block (built). Right amounts, and should a thicker covering (more bundles) insulate more?
106. **Grass thatch:** a thatch bundle can be tied from reeds or from cut grass, and both make the same roof (built). Should grass thatch be worse, wearing or leaking sooner once weather exists?
