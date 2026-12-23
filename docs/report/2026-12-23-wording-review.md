# Wording review: names and words a new player can follow (2026-12-23)

Asked for by Block (2026-12-23): "go over names and words to ensure everything is easily understood".
Pull request 524 (branch `claude/project-thread-ifexj1`).
The choices are questions 2700 to 2710 (`docs/questions/q2700-wording-review.md`), one per group below, so a whole group could be approved at once.
Block answered all eleven on 2026-12-23: 2703 left the machine words alone, and every other group was applied in the same pull request as display text only (no item, recipe or block IDs changed, and the save version is unchanged).

## How the check was done

- Read on `main` at `51533c5`: every display name in `data/items.json` (537 items and 18 stone variants), `data/blocks.json` (126 blocks), `data/plants.json`, `data/animals.json`, `data/materials.json` (materials, conditions and part roles), `data/tool_forms.json`, `data/survival.json`, `data/climate.json`, `data/maps.json` and `data/sound.json`.
- Every recipe name and every recipe step line in `data/recipes.json` (369 recipes, 348 with step lines).
- The whole field guide, `data/guide.json` (9 chapters, 102 pages and 285 "where it comes from" lines, about 35,000 words), read page by page.
- About 4,300 strings in `scripts/` that the player can read: the crosshair box and its right-click line (`scripts/ui/target_hints/`), the HUD, inventory, map, options, start menu, co-op panel, death and loading screens, next-step hints, journal lines and the messages the game systems print.
  The F6 debug panel and the F10 benchmark report were left out, since only developers read them.
- A spelling check over all of it, and a check for two different things sharing a name.
- Not checked: how the text looks on screen (it was not run), and the questions and design files, which players never read.

## What a change touches

- Display text only: item, block, plant and recipe IDs stay, so saves keep loading and `SaveSystem.VERSION` does not change.
- The data files, the guide, player text in `scripts/`, the name checks in `tests/` and `tests/golden/target_hints.txt` (written again with the shard that runs it, as the 2026-12-21 rename did).
- The `docs/design/` pages that quote the old words.

## Left alone on purpose

These were checked and are not asked about again, because Block chose to keep them on 2026-12-21 (questions 1780 to 1793) or they are already plain:

- Haft and hafted, maul, burin, adze, antler tine and blank, pressure flaker, gorge, hammerstone, stone core.
- Wattle, daub, cob, boughs, pole upright, tamping and the tamping rammer.
- Fireclay tuyere, potsherd, stone mortar, crucible, fireclay, annealed, work-hardened, as cast.
- Dehair, leach, smudge, riffles, burnish, whorl, warp-weighted loom, cordage, fur mitts, acorn grits.
- Chert, pyrite, malachite, sod, stalagmite and the other stone and ground names.
- Rawhide, tallow, sinew, kindling, raw timber, knapping stone, charcoal mound, bowl furnace and shaft furnace (each explained where it first appears).
- The shelter class names (Open air, Covered, Partial shelter, Shelter, Solid shelter: Block's own, question 51).

## Group 2700: finish the renames Block already chose

These are words Block renamed on 2026-12-21 that the rename pull request (408) missed, mostly in guide text and recipe step lines.
No new choice is needed beyond "go ahead".

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| 8 recipe names, 24 recipe step lines, 4 guide lines, 1 next-step hint (37 in all) | peck, pecked ("Crushing stone (peck a sandstone slab flat)", "Peck it flat into a crushing stone") | chip, chipped ("Crushing stone (chip a sandstone slab flat)") | Block chose "chipped" for "pecked" (question 1790); "peck" stayed in every verb form. |
| Guide (9 lines), recipe "Fireclay (2 clay : 1 grog)", "Break a fired pot into 3 potsherds (for grog)", 4 script lines, 1 journal thought | grog on its own ("grind them in a mortar into grog") | crushed pottery ("grind them in a mortar into crushed pottery"); "Fireclay (2 clay : 1 crushed pottery)" | The item is "Crushed pottery (grog)" (question 1782), but the text still says only "grog". |
| Guide (11 lines), 3 script lines, recipe names "retted nettle" | ret, retted, retting ("leave them on the ground for a day to ret"); page title "Seasoning and retting"; guide search hint "(e.g. bark, axe, retting)" | soften, softened; keep "(retted)" once as the gloss ("leave them on the ground for a day to soften (retting)"); title "Seasoning wood and softening fibre"; recipe names "softened nettle" | The condition is "Soaked and dried (retted)" (question 1785); the running text never says it in plain words. |
| Guide, furnaces page | "first the cakes come out", "Melt the cakes in a crucible" | "first the ingots come out", "Melt the ingots in a crucible" | Copper cake became Copper ingot (question 1782). |
| Target box and messages (`machines.gd`), guide "The rope walk." | Rope walk (the machine's name in the crosshair box) | Rope-making frame (the item's name); the guide keeps "a clear walk in front of it" for the ground it needs | Rope walk jack became Rope-making frame (question 1786), but the machine still shows as "Rope walk" once set down, so one thing has two names. |
| `beams.gd` message, guide beams page | "A rafter pole only makes rafters", "A rafter pole is always placed that way" | "A rafter only makes rafters", "A rafter is always placed that way" | Rafter pole became Rafter (question 1788). |
| Guide, first shelters page | "one sphagnum moss" | "one bog moss" | Sphagnum moss became Bog moss (sphagnum) (question 1783). |
| Guide, wild leek line | "Ramps grow in patches" | "Wild leek grows in patches" | Ramps became Wild leek (ramps) (question 1783). |
| Recipe names, repair recipes, guide first day and tool stages | "Improvised digging stick", "Digging stick (basic)", "Re-point the digging stick (improvised)" and "(basic)"; guide links "improvised digging stick", "basic digging stick"; "the improvised stick only needs your hands" | "Digging stick (rough)", "Digging stick (fitted)", "Re-point the digging stick (rough)" and "(fitted)"; guide "rough digging stick", "fitted digging stick" | The three sticks became rough, fitted and refined (question 1788); the recipes and guide kept the old words. The tool stages (Improvised, Basic, Refined) are a different thing and stay. |

## Group 2701: one name for one thing

Places where the same thing is called two different names, or two things share one.

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Item `bark_container`; guide page "Boiling in a bark pot" and 17 more guide lines; 3 script lines | The item is "Bark water container"; the guide calls it "a bark pot" everywhere | Name the item "Bark pot" (recommended: shorter, and it is what the guide and boiling hints already say), or change the guide to "bark container" | A player reading "boil it in a bark pot" can't find a bark pot in the pack. |
| Recipes that make the item Cordage | "Grass twine", "Sinew cord", "Flax cord", "Milkweed cord", "Inner-bark cord", "Elm inner bark cord", "Rawhide strip (cut from wolf rawhide)" and 11 more rawhide strip recipes | Name each by what it makes: "Cordage (grass)", "Cordage (sinew)", "Cordage (flax)", "Cordage (milkweed)", "Cordage (willow inner bark)", "Cordage (elm inner bark)", "Cordage (rawhide strip, from wolf rawhide)" | "Grass twine" makes Cordage, while "Twine" is another item made from spun thread; the guide also says "Grass twine is quicker but weaker". |
| Block `chert_rubble` and item `chert` | Block "Chert rubble"; the same stuff picked up is "Chert fragments" | "Chert rubble" for both (like granite and limestone rubble) | Every other rock reads "rubble" both ways. |
| Block `cut_sod` and item `sod_block` | "Cut sod" placed; "Sod block" carried | "Sod block" both ways | Same piece, two names. |
| Block `chimney` and item `chimney` | "Chimney" placed; "Chimney block" carried | "Chimney block" both ways | Same piece, two names. |
| Materials `hare_hide` to `boar_hide` (shown in an item's parts and quality lines) | Hare skin, Wolf hide, Beaver pelt, Fox pelt, Badger pelt, Bear hide | Match the items: Hare pelt, Wolf pelt, Beaver pelt, Fox pelt, Badger pelt, Bear pelt (the fur animals); Deer hide, Boar hide, Goat hide, Sheepskin stay | The items say "Wolf pelt (fresh)" and "Bear pelt (fresh)"; the material line under them says "Wolf hide" and "Bear hide". |
| Material `mullein` | Mullein down | Mullein fluff | "Down" now means feathers: "Soft feathers (down)" (question 1784). |
| Material `malachite` | Malachite (copper ore) | Copper ore (malachite) | Block's bracket rule (question 1789): the plain words first; the block already reads "Copper ore (malachite)". |
| 5 recipe names, guide sickle page | "Retouch the knife's flake", "Retouch the sickle's flakes", "Retouch a sharp flake" | "Re-edge the knife's flake", "Re-edge the sickle's flakes", "Re-edge a sharp flake" | Every other repair says "Re-edge"; "retouch" is a stone-tool word few players know. |
| Item `map_stone` | Crude stone map (and the guide's "A crude stone holds only a few signs") | Scratched stone map | "Crude" is also a quality tier (Poor, Crude, Fair...), so "Crude stone map, quality Fine" reads oddly. |
| Guide kiln page | "a daub-packed log wall" | "a clay-packed log wall" | The block is "Clay-packed log wall" (question 1791). |
| Guide threshing page | link text "husked grain" | "threshed grain (in husks)" | The item is "Threshed einkorn wheat (in husks)". |
| HUD shelter line | "Shelter: Shelter", "Shelter: Solid shelter" | "Here: Shelter", "Here: Solid shelter" (the label says where, the class says what) | The label and the class name repeat each other. |
| Copper shaft recipe step | "Hammer the rod true and its journals round" | "Hammer the rod true and its ends round" | "Journal" is the player's journal everywhere else. |

## Group 2702: crafting words a new player may not know

Answered (Block, 2026-12-23): (a), applied as listed.
A half-block cell outside the crafting grid is called a "piece" rather than a "half block", since "half block" already names the half-height step; the digging page says once that a block breaks into eight pieces.

Words in the crafting pages, hints and recipe names that are hard to follow even in context.
Block kept most tool names, so this group is only about words that describe how things work.

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Guide (13 lines), crosshair box, loading tip, inventory tooltips (27 in all) | stock, craft stock ("Select craft stock on the hotbar", "Lay a piece of stock on a rock or stump", "Craft stock: right-click it onto a surface") | material ("Select a material on the hotbar", "Lay a material on a rock or stump", "Material to craft: right-click it onto a surface"); page title "Laying materials down (workpieces)" | "Stock" is a workshop word; "material" says the same and is the word the quality lines already use. |
| Guide first day, knapping page | knap, knapping, with no gloss on the first day | Keep, and gloss it the first time: "knap (chip into shape by striking) a stone hand axe" | It is the core word of the first hour and is used 141 times; a gloss once is enough. |
| Guide weaving and spinning pages, crosshair box, cloth recipe | weft, warp ("the weft passes over it", "hang the warp") with no gloss | Keep, and gloss the first time on each page: "the weft (the strand you weave across)", "the warp (the threads hanging down)" | Plain weaving words, but most players won't know them. |
| Guide cordage and spinning pages, spinning wheel message | ply, plies, plied ("how many plies it has", "it plies them into twine") | "strands" ("how many strands it has", "it twists them together into twine") | Block renamed "Plied twine" to "Twine" (question 1785). |
| Guide spinning page, spinning wheel messages and item note (4) | "dress its distaff", "the wheel's distaff" | "load the fibre onto its distaff (the fibre holder)" the first time, then "the wheel" | "Dress the distaff" says nothing to a new player. |
| Guide smelting pages, crucible and furnace messages (8) | charge ("charge it with ore") | fill, load ("load it with ore") | "Charge" reads as electricity or attack; a bear "charges" on the same page. |
| Guide smelting and furnace pages (5) | "Smelted copper runs together in lots", "Each pour takes one lot", "one lot each" | "pours" ("runs together in pours, each just enough for one tool", "Each pour takes one") | "Lot" reads as "a lot of"; the next sentence says "Charge it with enough for a whole lot". |
| Guide hide page, recipe names "Scrape (flesh) the hare pelt" | "flesh it with a scraper" | "scrape the flesh off it with a scraper" | "Flesh" as a verb is a tanner's word; the recipe names already put "Scrape" first. |
| Guide lime page | "the grain comes out better than scraping", "the hair has slipped" | "the leather comes out smoother than scraping", "the hair has loosened" | Tanner's words. |
| Guide fireclay page | "clay opened with grog, crushed fired clay" | "clay mixed with crushed pottery" | "Opened" is a potter's word. |
| Guide fireclay and fire pages, fire and heat-treat messages (4) | crazes, crazed ("a clay pot crazes and at last cracks") | "crackles with fine cracks" / "fine cracks" | Potter's word. |
| Guide lime page, kiln item note | slakes ("it slakes, hot and hissing, into lime putty") | "it bubbles, hot and hissing, into lime putty" | Lime burner's word; the sentence already says what happens. |
| Guide flaws page | "cracks and inclusions" | "cracks and specks" | Geology word. |
| Guide burin page, burin recipe | "strike a spall off its end", "Strike a burin spall off the end" | "strike a small chip off its end" | Stone-tool word. |
| Guide "where it comes from" lines for sticks and hammerstones; quality text | "Deadwood is sound; half-rotten sticks score lower", "weathered ones score lower", "scores higher once seasoned" | "Dead, dry sticks are good; half-rotten ones make poorer things", "weathered ones make poorer tools", "makes better things once seasoned" | "Score" sounds like points; quality is what is meant. |
| Wood condition (shown on every stick and log) | Dead, sound | Dead and dry | "Sound" means "not rotten", which few players know; the guide says "deadwood" and "dry wood from dead fallen logs". |
| Stone and bone condition | Sound | Sound (no cracks) | Same word; the gloss tells it apart from "Flawed (cracked)". |
| Guide wild plants page, pole line | "cut hazel or willow stools", "The stools grow new shoots" | "cut hazel or willow stumps", "The stumps grow new shoots" | Coppice word. |
| Guide where to find things | "yew in the understorey", "the lowest saddle of their ridge" | "yew growing under the taller trees", "the lowest gap in their ridge" | Forester's and map-reader's words. |
| Crosshair box (`craft_in_world.gd`, `voxel_hints.gd`), inventory help, guide (44 in all) | cell, cells ("Strike off 12 cells around the outline", "3 swings per cell", "loose material (8 cells)") | Keep "cell" on the crafting grid, where the guide explains it; elsewhere say "piece" or "half block" ("3 swings per half block", "loose material (8 handfuls)") | "Cell" is the code's word for a half-block; outside crafting it means nothing to the player. |
| Guide salvage line `chert_core` | "Left over when a knap of a knapping stone is ruined" | "Left over when knapping a stone goes wrong" | Reads oddly. |

## Group 2703: machine and building trade words

The machines and some building steps use millwright's and carpenter's words.
Recipe step lines show while the step is worked, so they matter as much as the guide.

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Guide mills page, mill message "breastshot, below a fall" | breastshot wheel | "a wheel struck half way up by falling water" (the guide already says this; drop the word); the message reads "below a fall: struck half way up" | Millwright's word. |
| Guide power page (3), 4 recipe step lines | cams, camshaft, tappets | Keep "cams" with a gloss once: "cams (pegs that lift it as the shaft turns)"; "tappet arm" becomes "lifting arm" | Machine words; a gloss once is enough. |
| Guide trip hammer, 3 recipe step lines | helve ("the tail of a long helve") | "handle" ("the tail of a long handle") | Old word for a hammer's handle. |
| Saw mill: guide and 2 recipe step lines | sash, pitman rod, carriage rails | "saw frame", "connecting rod", "sliding bed rails" | Sawyer's words. |
| Copper clutch and clutch recipe steps | dogs ("cast two shaft halves with their dogs", "file the dogs to mesh", "slide the bright half") | "teeth" ("with their teeth", "file the teeth to mesh", "slide the sliding half") | "Dogs" reads as animals; "bright half" is unclear. |
| Gear box recipe step | "Make a lantern pinion of staves between two discs" | "Make a small cage gear of pegs between two discs" | Millwright's words. |
| Windmill and millstones recipe steps | cross-trees, windshaft, "a bedstone and a runner", "the eye through the middle" | "cross-beams", "sail axle", "a bottom stone and a top stone", "the hole through the middle" | Millwright's words. |
| Plank door, shutter recipes and guide | battens | "cross-boards" | Carpenter's word. |
| Building guide, place hint "(C: flush)" | "flush on its far side", "(C: flush)" | "against its far side", "(C: far side)" | "Flush" is a carpenter's word, and the hint shows it alone. |
| Guide roofs page | "Keep it on straight for a gable's overhang" | "Keep it on straight for the end wall's overhang" | Builder's word. |
| Mud brick block step, thatch steps | "two courses, joints crossed"; "a sheaf of reeds with the butts level" | "two rows, joints crossed"; "a bundle of reeds with the cut ends level" | Mason's and thatcher's words. |
| Woven mat step | "a two-over, two-under twill" | "a two-over, two-under weave" | Weaver's word. |
| Grinding steps, tusk scraper | "Grind the bit to a keen, even edge", "a single bevel on the bit", "a scraping bevel" | "Grind the edge keen and even", "a single slant on the edge", "a slanted scraping edge" | Toolmaker's words. |
| Nail recipe step | "Upset a flat head on each" | "Hammer a flat head on each" | Smith's word. |

## Group 2704: numbers, keys and notation

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Crosshair key badges (63 lines: `target_hints/`, next-step hints, guide) | "Hold LMB", "RMB", "Shift+RMB" | "Hold left click", "Right click", "Shift+right click" (recommended), or keep LMB and RMB and spell them out once in F1 and the guide | Most players know LMB, some don't; the guide itself writes "left mouse button" everywhere else. |
| HUD load line, inventory load line, heavy load badge, clothing and quality lines (22) | "slowed x0.85", "speed x0.85", "Mobility x0.95", "Work speed x1.10 from quality", "keeps x0.60 of its warmth" | "85% speed", "Mobility 95%", "Work speed 110%", "keeps 60% of its warmth" | A percentage is plainer than a multiplier; the HUD already shows wetness and condition as percentages. |
| Item quality breakdown (`quality.gd`) | "Process modifiers x0.92 (clamped from x0.55)" | "How it was made: 92% (held up from 55%)" | "Process modifier" and "clamped" are code words that reach the tooltip. |
| Guide quality page | "Quality changes speed by x0.8 to x1.2" | "Quality changes speed from 80% to 120%" | Same. |
| Rafter and roof pitch (C key, guide, hint) | "1:2, 1:1 or 2:1", "(C: rafter 1:1)" | "low (1:2), even (1:1) or steep (2:1)", "(C: rafter, steep)" | The ratio doesn't say which is steep. |
| HUD tooltip | "Structure class where you stand (Tab shows what the next tier needs)" | "How sheltered you are here (Tab shows what would make it better)" | "Structure class" and "tier" are design words. |

## Group 2705: units written into the text

`CLAUDE.md` says numbers with units go through `Units`, so the metric or US setting applies.
These guide lines write the unit as a word, so a US player reads metres and litres.

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Guide bees page | "about 0.15 L, a comb's worth" | "a comb's worth" (drop the number) or `{l:0.15}` | A unit written in. |
| Guide power page | "about four horsepower" | "only so much power, whatever the mill gives" (drop the number), or a `{kw:3}` tag through `Units.power` | Horsepower in metric, and not through Units. |
| Guide (11 lines) | "a metre of hewn pole", "one half-metre cell of brick wall", "half-metre steps", "one timber per metre", "a metre high", "a couple of kilometres across", "a few metres from the water's edge", "a litre", "about a litre", "a few litres a day" | `{m:1}`, `{cm:50}`, `{m:2000}` and so on, or plain words ("a block", "half a block", "a pace", "a cupful") | Same rule. |
| `data/guide.json` tags (`GuideBook.UNIT_KINDS`) | only `c`, `dc`, `m` and `cm` | add `l` (volume, `Units.volume`) and `w` (power, `Units.power`) if Block wants the numbers kept | A small change in `guide_book.gd`, needed only for the litre and power lines. |

## Group 2706: text that is out of date

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Guide, sinew line | "a strong cord once dried (later in M4.1)" | "a strong cord once dried" | Milestone names mean nothing to players, and sinew cord is built. |
| Guide, bone line | "Joint a carcass. Bone working and marrow come later in M4.1." | "Joint a carcass. Crack it with a hammerstone for splinters and marrow (see bone and antler)." | Bone working is built. |
| Guide, dried cattail root line | "Later it can be ground into flour." | "Grind it in a mortar or quern into cattail flour." | The mortar and quern are built. |
| Guide spoilage page | "rotten food, which can't be eaten (it will go into compost later)" | "rotten food, which can't be eaten but goes in a compost bin" | The compost bin is built and takes rotten food. |
| Guide food page | "Starving to death sends you back to the start" | "Starving kills you (see death and respawn)" | Since camps, you wake at your camp if you have one. |
| Guide pyrite and ochre lines | "the grassy foot of the limestone hill" | "the grassy foot of limestone outcrops" | The world has many outcrops now, not one hill. |

## Group 2707: co-op network words

The co-op panel, the start menu's Join and Host screens, and the join help messages.
Some of these words can't be avoided, because the player has to match them to their router's settings.

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Co-op panel and start menu check box | "Open the port on my router (UPnP)" | "Let my router open the way in for players (UPnP)" | Says what it does before the technical name. |
| Join help, co-op panel, guide (25) | "public IP", "UDP port 7777", "forward the port", "firewall" | Keep, since the router uses these words; add one line to the guide's co-op page: "Your public IP is your home's address on the internet (search 'what is my IP'); forwarding a port tells your router to pass players in to your PC" | The words are needed; the guide should say what they mean once. |
| Join help and router messages | "use Tailscale" | "use a free private network app such as Tailscale" | A product name with no explanation. |

## Group 2708: options and HUD labels

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Options, graphics (`GameSettings.OPTIONS`) | No explanations for Ambient occlusion, V-Sync, Anti-aliasing, Render scale, Eye adaptation, Shadow distance, Firelight shadows | A one-line tooltip for each, for example "Ambient occlusion: darker corners and creases (costs speed)", "V-Sync: waits for the screen to stop tearing", "Render scale: draws fewer pixels and stretches them (faster, blurrier)", "Eye adaptation: your eyes get used to dark and bright" | Graphics names are game jargon; one line each lets a player choose. |
| Options | "Frame target for loading", "Full grass detail to", "Tree detail distance", "Message time" | "Loading speed (frame rate kept while loading)", "Full grass detail distance", "Full tree detail distance", "Message time on screen" | The first two are hard to read as labels. |
| Options, anti-aliasing values | "2x MSAA", "4x MSAA" | "2x", "4x" (the label already says Anti-aliasing) | MSAA is jargon. |
| HUD key line | "F1 controls   Tab inventory   G field guide   F6 debug" | "F1 controls   Tab inventory   G field guide" (F6 stays, but not advertised) | F6 is the developer panel that spawns items; new players will open it. |
| Field guide window title | "Field Guide" | "Field guide" | Every other title and mention is in sentence case. |
| Co-op panel title | "Co-op (playtest)" | "Co-op" | Fine for now; asked so it isn't forgotten before a release. |

## Group 2709: spelling, style and small fixes

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Guide furnaces page | "chokes the draft" | "chokes the draught" | British spelling (question 1789); the kiln page says "draught". |
| Guide farming and wood ash lines | "Fertilizers", "fertilizes" | "Feeds" / "feeds the soil" | Plainer, and avoids the -ize/-ise question. |
| Guide game stocks page | curly quotes “ ” | straight quotes " " | Every other page uses straight quotes. |
| Guide (several pages) | link text "Fire spreading" mid-sentence | "fire spreading" | Sentence case mid-sentence. |
| Guide maps page | "a worn bark map someone scratched of the land round them" | "a worn bark map of the land round them" | Grammar. |
| Guide hive raiders page | "Brown bears are rarer: about on some days only" | "Brown bears are rarer and come out only on some days" | Reads oddly. |
| Guide cordage page | "Three cords laid together, three strands of twisting, make rope" | "Three cords twisted together make rope" | Garbled. |
| Guide traps page | "(see Keeping animals)" as plain text | a link: "(see {entry:husbandry\|keeping animals})" | Every other cross-reference is a link. |
| Guide pottery page | "two sherds pound together" | "two potsherds pound together" | The item is "Potsherd"; "sherd" is a second word for it. |

## Group 2710: text longer than it needs to be

| Where | Now | Proposed | Why |
| --- | --- | --- | --- |
| Guide "Fire" page | 1,017 words on one page: lighting, heat-treating, sparks, fuel, embers, banking, ash, cooking, rain | Split into "Lighting a fire" (what you need, laying, lighting, sparks, building it up) and "Keeping a fire" (fuel, heat, embers, banking, ash, cooking, rain); heat-treating moves to the knapping stones page | The longest page by far; a player looking for "how do I light a fire" has to read past heat-treating. |
| Guide "Shafts, belts and machines" page | 849 words | Split into "Shafts, gears and belts" and "Machines" (one paragraph per machine, as now) | Second longest. |
| Inventory help text (`inventory_panel.gd`) | One paragraph with quality tiers, stack sizes, wear and cells | Keep the first line and the tiers; move stack sizes and wear to the guide's carrying page, which already has them | Shown every time the inventory opens with nothing hovered. |
| Start menu, Join screen help | Three sentences on host address formats, ports and UPnP | Keep the first sentence; move the rest behind the existing "If a join finds no host" message and the guide | Long before the player has even tried. |
| Recipe names with every ingredient | "Trip hammer (1 hewn beam, 2 planks, 2 poles, 6 stakes, 2 sandstone slabs, 1 copper ingot)" and about 330 others (329 recipe names carry a bracket) | Keep as they are | Checked: the line under the craft list says how a thing is made and what is missing, not its whole parts list, so the bracket is where a player sees the parts. Listed so it is a choice, not missed. |
