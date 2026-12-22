# Vintage Story feature ideas checked against the plan (2026-12-22)

Block shared a 40-page comparison written by another AI assistant (ChatGPT), "Stone and Embers vs Vintage Story: Feature Comparison & Expansion Ideas", on 2026-12-22, with no question attached.
It read the README, `ROADMAP.md`, `REPORT.md` and some milestone files, and the Vintage Story mod site, and suggests features in tiers (S, A, B), a list to avoid, four "stand out" ideas and a priority list.
Each idea was checked against main `1860e78e`, the files in `docs/roadmap/`, `docs/design/` and `docs/questions/`, and the six open pull requests (451, 465, 468, 477, 479, 480).
It builds on the earlier comparisons rather than redoing them: the 2026-12-18 Vintage Story and TerraFirmaCraft comparison (questions 330 to 333) and the 2026-12-22 ranking of missing survival systems, from which Block picked stews, salt, mushrooms and poisoning, the kiln and lime, the flint sickle and cheese.
No game code changed; the ideas worth asking about are questions 2210 to 2218 (`docs/questions/q2210-vintage-story-ideas.md`).
Block answered all nine on cards the same evening; the answers are recorded in that file and in each part's plan file.

## Verdict in short

Most of the document describes what the game already has or has already planned: about two thirds of its suggestions are built, and most of the rest are decided and waiting in a milestone.
Its feature table under-sells the game, since it read only the top-level files: threshing, winnowing and grinding, salting, smoking, pickling, cheese, stews, mechanical power with shafts, gears, clutches and belts, rope bridges, dams and maps are all on main.
Two of its ideas were already declined by Block: animals smelling a player on the wind (question 217) and an experience-bar style of progression (the game's skills grow by practice, which is what the document itself asks for).
About nine ideas are new to the plan; the strongest are game and fish that thin out where they are hunted, crop rotation with weeds (rotation is already Block's decision, but not built), and old work sites that teach a technique.

## Each idea

Built means a first draft is on main.
Decided means Block or Kyle chose it and it waits in a milestone.

### S tier

| Idea | Verdict | Where |
| --- | --- | --- |
| Soil types, hardness, moisture, drainage, fertility | **Built** | `Soil.traits` from world generation (question 54), plots keep moisture and nutrients (`docs/design/farming.md`). |
| Fertilizer: ash, compost, manure, each fading | **Built** | Compost bin, pen dung, per-fertilizer half-lives (`docs/roadmap/farming-and-husbandry.md`). |
| Compost maturity, manure quality | **Built in part** | Compost rots over 12 game days and slower in the cold; a heap's size slowing the cold less is decided, not built (question 422). |
| Frost damage, seasonal planting windows | **Built** | Frost kills crops below -1 °C; einkorn and barley overwinter from autumn sowing (question 205). |
| Crop rotation, several nutrients | **Decided, not built** | "Leaving a plot fallow and rotating crops are real choices" (Block); a plot has one nutrient number, so every crop draws the same thing. Question 2211. |
| Weeds and plant competition | **Not built** | Listed as "still not built" under farming. Question 2211. |
| Irrigation channels | **Decided** | Iron Age, for larger fields; carried and rain water first (Block). |
| Seed quality and wild plants domesticated over generations | **New** | Wild einkorn and barley shatter (question 2040); domestic crops "come later" with no path decided. Question 2215. |
| Soil erosion | **New** | Not proposed: loose ground already slumps, and erosion on top of that adds cost to every rain for little play. |
| Threshing, winnowing, grinding | **Built** | Threshing floor, winnowing, saddle quern, mills (`docs/design/pounding.md`, `docs/design/mills.md`). |
| Baking | **Built in part** | Flatbreads and porridges from grain, acorn and cattail flour baked in a bowl; no oven and no raised bread. Question 2213. |
| Dairy: milk, cheese | **Built** | Milk sours into curds and cheese (`docs/design/dairy.md`). Butter is new (question 2213). |
| Fermentation: vinegar, drinks | **Built** | Mead, birch wine, berry wine, vinegar. Lacto-fermented vegetables (sauerkraut) are new (question 2213). |
| Salting, drying, smoking, pickling | **Built** | `docs/design/salt.md`, `docs/design/drying-and-curing.md`, pickling in vinegar. |
| Rendered fat, marrow | **Built** | Tallow, marrow; sausage is new (question 2213). |
| Food storage by temperature and contamination | **Built** | Cellars, cave air, storage pits and sealed jars; food cleanliness and one food poisoning system (`docs/design/mushrooms-and-poisoning.md`). |
| Cooking by combining ingredients | **Built** | One-pot stews (`docs/design/stews.md`). |
| Geological formations, ores following the rock | **Built** | Folded and faulted geology, copper ore by rock (`docs/design/rock-and-soil.md`). |
| Mineral identification, prospecting | **Built in part** | Panning reads what the stream carries; the streak test is decided, not built (question 331). |
| Rock instability, supports | **Built** | Cave-ins, roofs and beam frames, fire-setting (`docs/design/mining.md`). |
| Ore crushing, washing, sorting | **Built** | Crushing stone, stamp mill, washing crushed ore, the sluice. |
| Mine ventilation, mine drainage, tailings | **New** | Question 2218 (later ages). |
| Predator and prey, herds, packs, wounds, blood trails | **Built** | `docs/design/animals-hunting-traps.md`. |
| Overhunting and overfishing a place | **New** | Animals are kept at a set number near each player, so a valley never empties. Question 2210. |
| Forest regeneration | **Decided, not built** | "Trees coming back": stumps resprouting and planted saplings (question 330, in its milestone); hazel coppice regrowth is built. |
| Beaver dams changing water | **Built** | Beaver ponds and dams (`docs/design/water-power-and-dams.md`). |
| Seasonal migration, territory, animal disease and parasites | **New, not proposed** | Large cost in the animal step (already a named F10 part on the slow laptops) for something a player rarely sees. |

### A tier

| Idea | Verdict | Where |
| --- | --- | --- |
| Woodworking: planks, wedges, stakes, adze, hewing | **Built** | `docs/design/planks-stakes-weirs.md`, `docs/design/ground-stone.md`; the saw mill is built. |
| Wood species with their own uses | **Built** | Eight wood materials with their own properties (yew bows, willow withies, oak and so on). |
| Chisels, joints, timber framing | **Decided (chiseling) / new (joinery)** | Chiseling placed blocks is a goal that needs a finer grid (deferred). Joinery is new but runs against Block's 2026-12-22 "building is too complicated" (`docs/roadmap/building-simplification.md`), so not proposed. |
| Barrels and casks | **Decided** | With metal tools (soaking vessels, question 332). |
| Furniture | **Built in part** | Beds, chests, racks, looms and storage pieces; tables and chairs with no use are not proposed. |
| Sledges, hauling | **Built** | Travois, sledge, lashed logs, sledges on snow (`docs/design/haulers.md`). |
| Canoes | **Decided** | Dugout canoe (Block); its blocker, larger water, is gone. |
| Carts, wheelbarrows, pack animals, ox wagons, ploughs | **Decided in part** | The ard or plough with draft animals is Iron Age; wheeled transport is new. Question 2218. |
| Rafts and cargo boats | **New, not proposed** | The canoe comes first. |
| Goats and sheep, milk, wool, manure, breeding | **Built** | `docs/design/husbandry.md`. |
| Cattle | **Decided** | Aurochs tamed over generations (question 333). |
| Pigs, poultry, horses | **New, not proposed now** | Species "follow the real order" (Block, question 55); boar, ducks and geese live wild already. |
| Breeding for traits | **New, not proposed now** | Waits until more than goats and sheep are kept. |
| Abandoned camps, carvings, clues in the world | **Built** | Decayed camps, rock carvings, world clues (`docs/design/progression-aids.md`). |
| Old work sites that teach a technique | **New** | Question 2212. |
| Burial sites, stone circles | **New, not proposed** | Little to do there beyond look. |
| Mechanical power in stages | **Built** | Waterwheel and post windmill, shafts, gear boxes, clutches, rope belts, stamp mill, trip hammer, saw mill, bellows, drum thresher, rope walk (`docs/design/mechanical-power.md`). |

### B tier

| Idea | Verdict | Where |
| --- | --- | --- |
| Footprints in mud, sand and snow | **Built in part** | Sand and clay take tracks; snow footprints are decided, not built (question 78). Animal tracks to follow are new (question 2214). |
| Scent and wind | **Declined** | Block, question 217: prey notice by sight and motion only. |
| Storms, blizzards | **Built** | Storms, lightning, snow (`docs/design/wind-and-weather-effects.md`). Summer heat is decided, not built (question 330). |
| Diseases | **Built in part** | Food poisoning from mushrooms, spoiled food, raw shellfish and pond water. |
| First aid | **Built in part** | Remedies (Block chose "remedies only, no injuries"); falls and sprains are decided and were put first by Block (question 330), not built. |
| Clothing layers | **Built** | Wear slots, hide, fur, cloth, rain gear. |
| Candles, lamps, lanterns | **Built in part** | Torches and fat lamps; candles and lanterns come with the ages (Block). |
| Wells, aqueducts, drainage | **Decided in part** | Aqueducts and pipes come later (Block); wells are new (question 2218). |
| Roads and bridges | **Built** | Trails, gravel paths, paving slabs, rope bridges; trail markers in pull request 477. |
| Trade and NPC settlements | **New** | Question 2216. |
| Cartography | **Built** | Maps, marking, the map slot. |
| Bows, snares, nets | **Built** | Bow and arrows, snares, deadfalls, nets, weirs. |
| Sound by material and distance | **Built** | Footsteps by surface, cave echo, animal calls. |

### The "avoid" list and the "stand out" ideas

The avoid list (experience levels, magic, loot drops, instant crafting, unlimited automation, too many meters, skill trees) matches the plan: skills grow by practice and teaching, crafting is worked in the world, and machines need power and upkeep.
Of the four "stand out" ideas, resource depletion is question 2210, environmental engineering is mostly built (dams, pools, water that flows cell by cell, channels dug by hand, rope bridges), settlements are question 2216, and keeping an item's whole production history is question 2217.
Its age plan (Stone, Copper, Bronze, Iron, early industry) is the plan already in `ROADMAP.md`.
Its three closing questions about the game's direction are answered by `CLAUDE.md` ("a hardcore, realism-focused survival crafting game") and by Block's note with the document: lean into Vintage Story while keeping realism.

## Already decided and still not built

The document points at several things Block already chose that have no branch yet; they need no question, only a thread:

- Falls and sprains (question 330, which Block put first with stews and daub).
- Trees coming back: stumps resprouting and planted saplings (question 330).
- The streak test and readable fire heat (question 331).
- Snow footprints (question 78).
- The dugout canoe.
- Soaking vessels and arsenical copper (question 332).
