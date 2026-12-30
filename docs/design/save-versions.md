# Save versions

`SaveSystem.VERSION` (`scripts/save/save_system.gd`) is the save format's version: a save written at another version is refused instead of loading wrong.
This file holds why each version up to 85 was bumped, moved here word for word on 2026-12-24 from the comment beside the number, which had grown to one line of 9,548 characters that every pull request changing the save format or generation had to edit (Block, question 4600).

From version 86 on, nothing is added here: a branch that bumps the version says why in its pull request description (and, until 2026-12-28, in its report file in `docs/report/`), and `git log -G'^const VERSION' --oneline -- scripts/save/save_system.gd` lists every bump with the pull request that made it.
A shared list would put every branch's new line in the same place again.

## Versions up to 85

- **85**: starfish, cockles, razor clams and shells on the beach (asked for by Kyle, 2026-12-24: four more generated shore species along the sea's coast shift generated entity ids there; it held 72, 75 and 77 before) (82 to 84 are held by other open pull requests)
- **81**: mountains break into ridges and valleys, their cliff ledges follow tilted rock beds with scree at their foot, and the high ground is a mix of bare rock, scree and meadow by slope (asked for by Kyle, 2026-12-23: generated terrain, soil and trees on the mountains change) (78 to 80 are held by other open pull requests)
- **77**: puffballs and parasols grow on the meadow (Block, question 2029; generated plants change; it held 72, then 75)
- **76**: rivers into the sea come down to its level before the shore (asked for by Kyle, 2026-12-23: a sea basin's rivers ran out two and three blocks above the sea, held by walls; generated rivers and the land beside them near a coast change; it held 68, then 72)
- **74**: the beech and linden wildwood (asked for by Kyle, 2026-12-23: generated trees, plants and the leaf litter floor change south of 4 degrees, outside the first 1024 m; two new block states shift the later states, which saves keep by name; it held 70 before the bronze stock change merged) (68, 69, 72 and 73 are held by other open pull requests)
- **71**: bronze stock melts back in a crucible with its tin (Block, question 3467): a charge row can carry copper and tin together, and bronze stacks keep their tin share ("tin"), which an older build would misread (Codex review of pull request 651) (65 and 68 to 70 are held by other open pull requests)
- **67**: the moor's heath is one block of turf on dirt (reported by Kyle, 2026-12-23: the soil under a heath top was heath too, so its green edge showed again on every block down a step; generated blocks under the heath change) (65 is held by another open pull request)
- **66**: river floodplains (asked for by Kyle, 2026-12-23, Block's biome list number 6: flat silt plains, oxbow ponds, alder carr and meadowsweet beside basin rivers outside the first 1024 m change generated terrain, trees and plants there; it held 61 before the moor merged) (65 is held by another open pull request)
- **64**: sea life (asked for by Kyle, 2026-12-23: kelp, dulse, sea lettuce, eelgrass, bladderwrack and shore crabs generated along the sea's coast add generated entities there; it held 59 before the moor merged) (65 and 66 are held by other open pull requests)
- **63**: the granite moor (Block's biome plan, 2026-12-23, built by Kyle: a granite dome or two beyond the first map change generated terrain and rock there, five more generated species shift generated entity ids, four new block states shift the later states, which saves keep by name)
- **62**: the first band camps a short walk from the first old camp, so its old bark map marks it (Block, question 3420), and the bands' fire pits marked as theirs (question 3423) (59, 60 and 61 are held by other open pull requests)
- **58**: banks fall away to meet a slope (asked for by Kyle, 2026-12-23: generated ground on the downhill side of ponds, lakes, streams and rivers changes)
- **57**: Stone Age band camps (settlements, first test version; Block, 2026-12-23: two lean-tos round a fire pit in most regions, a new generated entity per camp after every other, and "settlements" in the authority state: the bands' people, goods and goodwill) (53, 54 and 56 are held by other open pull requests)
- **55**: old work sites that teach a technique (Block, question 2212: a fallen-in charcoal mound, a fire-set adit, a slag heap and a ruined kiln as generated blocks and new generated entities, shifting generated entity ids and chunks)
- **52**: the sea (asked for by Kyle, 2026-12-23, questions 2450 and 2452: some basins outside the first 1024 m are sea, with a coast, beaches and river mouths, and the lakes beside them spill into it; generated terrain, lakes and rivers there change)
- **51**: mountain ranges with peaks near 200 m (Block, 2026-12-23, questions 3220 to 3224: generated terrain, rock, soil, trees, ponds and salt springs change outside the start's lowland)
- **50**: the world is 320 blocks tall (Block, 2026-12-23: "height 0-320"; it was 128): generated land is the same, but the generated world has 20 chunks a column, so the generation fingerprint and the chunks round the land change
- **49**: cave camps (asked for by Kyle, 2026-12-23: a rock shelter cut bigger for a camp in some regions, and the camps' hearths and loot as new generated entities, shift generated chunks and entity ids)
- **48**: game and fish stocks by land square ("stocks" in the authority state; Block, question 2210)
- **47**: the map slot (Block, 2026-12-22: "map" in every inventory) and old bark maps found at abandoned camps (questions 2143, 2144: new generated entities shift generated entity ids)
- **46**: salt springs (Block chose salt, 2026-12-22: generated brine pools on region faults and their salt crust change generated chunks; two new block states shift the later states, which saves keep by name)
- **45**: mushrooms (Block, question 2020: eight more generated species shift generated entity ids) and food poisoning courses in the vitals ("ill", question 2024; an old "gut_h" becomes a pond water course)
- **44**: wild flax and milkweed (Block, question 1492: two more generated species shift generated entity ids)
- **43**: berry bushes (raspberry, blackberry, elderberry: Block, 2026-12-21; three more generated species shift generated entity ids)
- **42**: no generated plant stand on a tree's block or under a fallen log (asked for by Kyle, 2026-12-20: plants came up inside each other; fewer generated plants shift generated entity ids)
- **41**: volcanic fields of basalt and obsidian, and flint, quartzite, quartz, basalt and obsidian knapping stones (Block, 2026-12-20: generated terrain, rock and stones change; six new block states shift the later states, which saves keep by name)
- **40**: the outermost ring of every river, stream, pond and lake is 0.5 m deep, a bed half block with water over it (Block, question 920: generated terrain at the water's edge changes)
- **39**: plunge pools under waterfalls (decided by Kyle, question 644: the generated river bed at a fall's foot is deeper)
- **38**: banks taper into the water on a half block and stand at a waterfall's top beside its sheet (Block, 2026-12-19: generated terrain beside rivers, streams and ponds changes)
- **37**: cave pools and springs (Block, question 666: generated water in caves and spring streams from cave mouths change generated chunks)
- **36**: karst caves (world generation phase 3, Block: carved under the limestone hills, cave mouths lower the ground, formations and finds shift generated entity ids)
- **35**: lake outflows (Block: lakes spill into the next valley; generated terrain and rivers outside the first 1024 m change)
- **34**: drainage basins (Block, question 161: terrain, rivers, streams and lakes outside the first 1024 m change)
- **33**: beaver dams (generated dam and lodge blocks, their ponds)
- **32**: half-metre steps on bare rock and on river, stream and pond beds (Block, question 192: generated chunks change; nine new half states shift the later block states, which saves keep by name; 31 is the dams)
- **31**: dams' pools ("dams" in the authority state)
- **30**: yarrow and broadleaf plantain (new generated plants can shift generated entity ids)
- **29**: the map past its first 1024 m (west and north of the start too, "span" saved), the water network laid out per region
- **28**: regions built on demand as players come near (saves keep changes to regions not built yet, no "generated" count)
- **27**: generated entities placed per chunk column with ids from the column, and folded and faulted rock with sandstone, shale and copper ore (world generation phase 2, step 3)
- **26**: terrain filled per chunk column on demand (the half-height top kept in the column data; generated chunk contents unchanged apart from ordering)
- **25**: great mullein (new generated plants shift generated entity ids)
- **24**: quarter-block terrain (half-height ground blocks: generated chunks, entity heights and ids change)
- **23**: abandoned camps (new generated entities: fire pits, loot, snares; Camps)
- **22**: 1024 m map in 512 m regions (Block, Q32: chunks, generated entity ids and layout change)
- **21**: wild einkorn and barley (new generated plants shift generated entity ids) and tilled plots (Farming)
- **20**: thicker tree trunks (Block, Q91: 0.2-0.45 m radius; generated trees, logs and stumps change size)
- **19**: co-op: players who left are kept aside ("away" in the authority state) with their name
- **18**: trails (packed earth block, trails state)
- **17**: the off-hand slot ("offhand" in every inventory) and maps kept on their stacks
- **16**: wear slots (worn clothing in the inventory, rough fibre starting clothes)
- **15**: plant growth stages and natural spread (plants placed in clumps shift generated entity ids)
- **14**: placed storage: the M4 food stores ("store" entities) folded into grid storage ("storage")
- **13**: M4.1 hazel and willow coppice (new generated plants shift generated entity ids)
- **12**: world details (springs, fords, marsh plants change the generated entity ids)
- **11**: moving water (pending water flow, breath)
- **10**: block storage rework (chunk palettes saved as block names, per-block data)
- **9**: world generation phase 1 (512 m map; generated entities saved as changes only)
- **5**: M3 survival meters (vitals per player)
- **6**: M3.1 crafting (flaws, stages, skills)
- **7**: M4 fire (fire entities, dead fallen logs)
- **8**: M4 firewood (woodpiles; wood seasons only in a woodpile)

## Carrying older saves forward

Asked for by Block (2026-12-28); `SaveMigrations` (`scripts/save/save_migrations.gd`).

- A step turns a vN save into a vN+1 save in place, filling what is new with safe values.
  `load_game` runs the steps before the save is checked (`SaveCheck`), and keeps the file as it was beside it (`save.sav.vN`).
- A save loads when every step from its version to this build's is there, and is refused as before when one is missing.
  The Load game list offers it and says it will be brought up to date.
- The first step is the season length choice: a save from just before it opens with 28-day seasons.
  `PROMISED_FROM` is 0, so no other older save is promised.
- From the first public demo (Block, question 116901, 2026-12-29) `PROMISED_FROM` is that build's version, and `tests/smoke_save_migrations.gd` fails on any later bump without its step.
- A step changes only what the file holds.
  Land nobody edited is made again from the seed, so after a bump that changes what the generator makes, the world round the player's edits changes too: after the promise, such a bump has to keep old worlds' land as it was, or is refused for them.
- A co-op host and client still need the same build.

