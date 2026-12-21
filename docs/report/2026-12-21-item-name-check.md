# Item name check (2026-12-21)

Asked for by Block (2026-12-21): "a check for uncommon names, so item names can be more recognizable and easily understood, similar to the nodule-stone and charcoal mound changes".
Branch `claude/project-thread-nkodaw`, docs only: nothing is renamed yet.
The questions are 1780 to 1793 (`docs/questions/q1780-item-names.md`).
After Block answers, a small second pull request makes the renames.

## How the check was done

- I read every display name in `data/items.json` (472 items), `data/blocks.json` (104 blocks), `data/plants.json`, `data/animals.json`, `data/materials.json` (materials and conditions), `data/tool_forms.json`, `data/survival.json` and the guide chapters, and the names the scripts build (`Storage.name_of`, `Husbandry.name_of`, `Fires`, the target hints).
- A name is listed when a player who has not read about the Stone Age would likely not know it (jargon, archaic, a trade word), when it can mean something else in a game (plantain, mortar, down, sod), when it is regional (British or US words), or when two things share a name.
- The columns: **Now** is what the player reads today, **Suggested** is a plain replacement, **Call** is my view (**strong** means I would rename it, **maybe** means it is a judgement call, **keep** means I checked it and would leave it), and the counts say how many places a rename touches.
- Counts are mentions of the word in `data/*.json` (game data and field guide text), `scripts/` (code and player text) and `tests/` (checks that name things).
  They include item IDs that spelled the same, which would not change, so they overstate the work a little.
- I did not run the game, so nothing here says what a tooltip or the target box shows beyond what the data files say.
- Names Block already renamed on purpose ("Knapping stone", "Charcoal mound", "Raw timber") are not listed.

## What a rename touches (when Block has answered)

- Display names only: item, block and plant IDs stay the same, so saves keep loading and `SaveSystem.VERSION` does not change.
- `name` in the data files, `{item:id|text}` and `{recipe:id|text}` text in `data/guide.json` that spells the old name out, recipe names, player text in `scripts/`, and the checks in `tests/` that compare a name.
- The field guide pages and `docs/design` pages that use the old words, and the plan files that quote them.
- `by_material` names in `data/items.json` for the stone variants.


## Question 1780: Handles, hammers and small tools

Axe and adze words are the most used in the game, so this group touches the most places.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| Axe haft; Hafted stone axe; hafted tools | Axe handle; Stone axe (with handle); "handled" tools | strong | 147 | 38 | 115 |
| Grooved stone maul | Grooved stone hammer (or Grooved stone sledge) | strong | 10 | 7 | 17 |
| Ground stone adze; Roughed-out adze head; Copper adze | keep "adze", add "(wood-shaping axe)" to its guide line and tooltip | maybe | 51 | 31 | 43 |
| Burin | Engraving point (antler or stone) | strong | 26 | 2 | 31 |
| Antler tine | Antler prong | strong | 16 | 2 | 3 |
| Antler blank | Antler piece (uncut) | maybe | 15 | 0 | 9 |
| Pressure flaker | Flaking tool (antler tip) | maybe | 7 | 1 | 2 |
| Leister (fish spear) | Fish spear | strong | 13 | 11 | 10 |
| Gorge and line | Bone gorge hook and line (the guide explains the gorge) | maybe | 19 | 6 | 12 |
| Hammerstone | keep (widely known); "Pounding stone" is the plain alternative | keep | 88 | 52 | 155 |
| Stone core; Chert core | Flaking core (the nodule left after flakes are struck) | maybe | 2 | 0 | 1 |

## Question 1781: Wood, walls and building words

Several of these are Block's own words from the early building answers (questions 1140 to 1145), so they are listed with that in mind.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| Wattle panel; Wattle wall; Daubed wattle | Woven-stick panel; Woven-stick wall; Mud-plastered woven wall | maybe | 37 | 27 | 68 |
| Daub | Mud plaster | maybe | 30 | 22 | 35 |
| Cob | Clay-straw mix (or Clay-straw wall block) | maybe | 17 | 6 | 23 |
| Boughs; Bough roof | Leafy branches; Leafy-branch roof | maybe | 26 | 40 | 43 |
| Withies; Withy pack basket | Willow rods; Willow-rod pack basket | strong | 100 | 44 | 54 |
| Hewn beam | Squared beam | maybe | 19 | 17 | 17 |
| Pen hurdle; Hurdle door; hurdle | Pen fence panel; Woven fence door | maybe | 37 | 40 | 38 |
| Pole travois | Pole drag sled | strong | 14 | 18 | 33 |
| Tamping rammer; tamping (rammed earth floors) | Earth rammer; ramming (you chose "tamping rammer" under question 1144, so I only list it) | keep | 20 | 24 | 47 |
| Pole upright (item) beside Wooden post | Pole post, or say what makes it different (light load) | maybe | 5 | 8 | 11 |
| Chinked log wall; Chinked dry stone | Log wall, gaps filled; Dry stone, gaps filled | maybe | 8 | 4 | 11 |
| Ridge cap (thatch, bark, sod, bough) | Roof peak cap | maybe | 5 | 10 | 7 |
| Raised food cache; Cache (map sign) | keep | keep | 4 | 154 | 30 |

## Question 1782: Fire, metal and clay words

Words from fire lighting, smelting and pottery.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| Amadou; Smouldering amadou | Tinder fungus (prepared); Smouldering tinder fungus | strong | 26 | 46 | 46 |
| Horse-hoof fungus (raw tinder fungus) | Hoof fungus (raw); Tinder fungus (prepared), so the pair reads as one thing in two states | strong | 3 | 4 | 4 |
| Fireclay tuyere; Unfired fireclay tuyere | Blast nozzle (air nozzle of clay) | strong | 31 | 44 | 32 |
| Copper cake | Copper ingot | strong | 2 | 6 | 3 |
| Potsherd | Pottery shard | strong | 20 | 8 | 21 |
| Grog (crushed fired clay) | Crushed pottery (grog)  -  the plain words first | strong | 31 | 13 | 38 |
| Stone mortar; Mortar stone | Grinding bowl (mortar); "mortar" also means building cement | maybe | 47 | 114 | 49 |
| Crucible; Fireclay; Fireclay brick | keep (common smelting words, and the guide explains them) | keep | 74 | 92 | 150 |
| Quench (guide word) | "Cool in water" | maybe | 9 | 12 | 7 |
| Annealed; Work-hardened; As cast (copper condition) | keep, each already has "(soft)" or "(brittle)" beside it | keep | 8 | 10 | 6 |

## Question 1783: Plants and animals

Names of wild plants and animals as the player sees them in the target box and the guide.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| Einkorn ears; Einkorn grain; Threshed einkorn | Einkorn wheat ears; grain; threshed einkorn wheat (so the player sees it is wheat) | strong | 65 | 3 | 70 |
| Sphagnum moss | Bog moss (sphagnum) | strong | 32 | 3 | 15 |
| Hazel coppice (plant) | Hazel thicket | strong | 43 | 2 | 15 |
| Broadleaf plantain; Plantain leaves | Plantain weed; Plantain leaves (a banana is not meant) | maybe | 40 | 3 | 16 |
| Red ochre seam; Pyrite nodules (plants.json placements) | Red ochre vein; Pyrite lumps | maybe | 20 | 30 | 11 |
| Great mullein; Mullein torch; Mullein down | keep "Mullein"; drop "Great" | maybe | 77 | 8 | 50 |
| Greylag goose | Grey goose | strong | 3 | 1 | 0 |
| Mallard (the duck) | Mallard duck | strong | 3 | 1 | 1 |
| Ramps (wild leek) | Wild leek (ramps)  -  the plain words first | maybe | 21 | 3 | 31 |
| Reeds; Rushes; Cattails; Sedge-like plants | keep; they are three different plants, and the guide explains the difference | keep | 20 | 2 | 11 |
| Elder shrub; Elderberries | keep | keep | 4 | 0 | 0 |
| Willow shoots | keep | keep | 6 | 2 | 0 |

## Question 1784: Food, bees and animal parts

Food names and things taken from animals.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| Cattail gruel; Grain gruel; Acorn gruel | Cattail porridge; Grain porridge; Acorn porridge | strong | 7 | 1 | 5 |
| Acorn grits; Ground acorns | Ground acorns (one name; "grits" implies a different food) | maybe | 5 | 0 | 3 |
| Acorn meal (leached) | Acorn meal (washed) | maybe | 4 | 1 | 3 |
| Brood comb; Roasted brood comb | Comb with bee grubs | maybe | 4 | 14 | 3 |
| Propolis | Bee glue (propolis) | maybe | 9 | 9 | 13 |
| Castoreum (scent lure) | Beaver musk (scent lure) | maybe | 9 | 0 | 12 |
| Down; Down bedroll | Soft feathers (down); Feather bedroll | maybe | 44 | 35 | 29 |
| Paunch boiling bag | Stomach boiling bag | strong | 8 | 0 | 7 |
| Fur mitts | Fur mittens | maybe | 11 | 8 | 12 |
| Rendered fat (tallow) | keep (the plain words come first already) | keep | 44 | 13 | 46 |
| Brains (tanning) | Animal brains | maybe | 56 | 0 | 7 |

## Question 1785: Fibre, cloth and spinning

Cordage, spinning and weaving words.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| Great wheel | Spinning wheel (hand-turned) | strong | 5 | 8 | 4 |
| Plied twine | Twine | strong | 3 | 0 | 1 |
| Laid rope | Rope | strong | 2 | 0 | 1 |
| Spindle whorl (Clay spindle whorl) | Spindle weight | maybe | 27 | 19 | 15 |
| Warp-weighted loom | Weighted loom | maybe | 5 | 5 | 2 |
| Elm bast; Willow bast (inner bark) | Elm inner bark; Willow inner bark | strong | 21 | 6 | 9 |
| Retted and dried; retting (flax, nettle, milkweed) | Soaked and dried (retted); "soaking" in guide text | strong | 114 | 15 | 72 |
| Cordage | Cord  -  one word for the player; "cordage" stays the name of the rule in the guide | maybe | 305 | 22 | 136 |
| Drop spindle; Loom weight; Thread | keep | keep | 7 | 7 | 6 |

## Question 1786: Machines, mills and grain work

The chain from mills to machines, and grain work.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| Line shaft | Drive shaft | strong | 3 | 2 | 0 |
| Gear box | keep | keep | 3 | 10 | 8 |
| Belt pulley | Rope pulley (the belts are rope) | maybe | 2 | 1 | 1 |
| Stamp mill | Ore-crushing mill (stamp mill) | maybe | 4 | 2 | 14 |
| Rope walk jack | Rope-making frame | strong | 5 | 9 | 6 |
| Plank sluice | Plank wash trough (sluice) | maybe | 11 | 71 | 19 |
| Winnowing basket; winnowing | Grain-tossing basket; tossing grain in the wind (winnowing) | maybe | 38 | 25 | 20 |
| Chaff | keep (known); guide explains it as the husks blown away | keep | 19 | 6 | 13 |
| Threshing drum; Threshing floor | keep | keep | 42 | 22 | 24 |

## Question 1787: Stone and ground words

Rocks, soils and cave formations.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| Chert (block, rubble, fragments) | Chert is the real rock name; most players know "flint". Keep, with a plain gloss on first sight ("Chert, flint-like stone") | maybe | 89 | 100 | 141 |
| Chert fragments; Obsidian fragments; ... rubble | Chert chips; keep "rubble" for the big rocks | maybe | 5 | 0 | 1 |
| Sharp flake | keep | keep | 33 | 28 | 17 |
| Vein quartz; Quartzite | keep; add "white vein quartz" and "hard sandstone (quartzite)" to the guide | keep | 25 | 11 | 22 |
| Pyrite nodule | Pyrite lump (fire-stone) | maybe | 17 | 15 | 32 |
| Malachite grains; Malachite powder | Green copper ore grains; Green copper ore powder (malachite) | maybe | 49 | 17 | 36 |
| Sod block; Cut sod | Turf block; Cut turf ("sod" is the US word) | maybe | 21 | 27 | 24 |
| Shale rubble; Shale paving | keep | keep | 74 | 25 | 59 |
| Stalagmite; Stalactite | keep; add "(rises from the floor)" and "(hangs from the roof)" in the target box | maybe | 18 | 18 | 9 |

## Question 1788: Condition names and names used twice

Condition and stage words, and places where two things share one name or one thing has two.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| Hide stage names: fresh, scraped, dehaired, brain-tanned unsmoked, tanned | (fresh), (scraped), (hair removed), (brain-tanned, not yet smoked), Tanned | maybe | 26 | 1 | 6 |
| Wood condition names: Punky (rotting), Deadwood, Weathered, Flawed (cracked), Seasoned (dry) | Rotting; Dead and dry; Weathered; Cracked; Dry (seasoned) | maybe | 19 | 15 | 26 |
| Digging stick (three items, one name: improvised, basic, refined) | Digging stick (rough); (fitted); (refined)  -  so the three are told apart in the pack; I did not check whether the quality or stage already shows beside the name in the pack | maybe | 34 | 17 | 63 |
| Hollowed log trough; Dugout trough | one name for the two (or say how they differ) | maybe | 3 | 5 | 5 |
| Pole upright; Wooden post; Pole post (block) | see question 1781 | maybe | 6 | 0 | 5 |
| Rafter pole; Rafter | Rafter (one name in the pack and on the roof) | maybe | 3 | 7 | 2 |
| Spruce resin; Spruce pitch; Ochre pitch; Birch tar | Resin; Pitch glue; Pitch glue with ochre; Birch tar  -  three glues named by use | maybe | 156 | 124 | 88 |

## Question 1789: Spelling and bracket style

Two style rules rather than single names.

| Now | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | ---: | ---: | ---: |
| British spellings: mould, smouldering, grey, colour, plough | Keep British, or switch to US (mold, smoldering, gray, color) | maybe | 83 | 60 | 67 |
| Names carrying a gloss in brackets: "Grog (crushed fired clay)", "Ramps (wild leek)", "Leister (fish spear)", "Castoreum (scent lure)" | one rule: plain words first, the old word in brackets | maybe | - | - | - |
## Second pass: words in the guide and on-screen prompts (asked for by Block, 2026-12-21)

Block asked whether other unclear names or words are used.
I read the field guide text and the strings the game shows (target box, right-click line, messages, options menu) for rare words.
Question 1790 (`docs/questions/q1780-item-names.md`) holds the ones worth a choice.

| Word | Where | Suggested | Call | In data | In code | In tests |
| --- | --- | --- | --- | ---: | ---: | ---: |
| Rawhide thong ("thong" is also a shoe in the US) | item and material names, guide | Rawhide strip | strong | 34 | 10 | 10 |
| dehair | guide, hide stage names | "remove the hair" | strong | 15 | 0 | 6 |
| leach, leached | guide, acorn meal | "wash out the bitterness" | maybe | 12 | 30 | 13 |
| pecked (rock drawings) | guide, carving messages | "chipped" | maybe | 4 | 18 | 7 |
| smudge (smoke from green grass) | guide, hints | "smoky fire" | maybe | 8 | 34 | 12 |
| burnish, burnished | pottery guide and hints | "polish" | maybe | 12 | 48 | 27 |
| temper (clay additive; also means temperature) | pottery guide and hints | "grit (temper)" | maybe | 12 | 14 | 8 |
| greenware | pottery guide, data | "unfired clay" | maybe | 30 | 35 | 24 |
| riffles (the sluice) | guide | "ridges" | maybe | 1 | 8 | 1 |
| back-cut, notch, kneaded, fire-harden, heat-treat, tow grip, hitch up | felling, clay, hauler prompts | keep (said in words people know) | keep | - | - | - |
| Eye adaptation, Ambient occlusion, Firelight shadows | options menu | keep (standard graphics words, each has a short note) | keep | - | - | - |

Other words I checked and would keep: crucible, embers, tinder, thatch, shaft, carcass, rafter, bellows, smelting, panning, native copper.

## Looked at and left alone

- Plain names that read well: Stick, Pole, Stake, Plank, Firewood, Kindling, Charcoal, Wood ash, Bone, Sinew, Feathers, Leather, Bark basket, Bark tub and Wooden bowl.
- Animal names: Hare, Wolf, Red deer, Roe deer, Wild boar, Brown bear, Badger, Beaver, Red fox, Wild goat, Wild sheep, Brown trout, Pike, Perch and Eel are all ones a player knows.
- Wear and menu words: Belt, Loop, Pouch, Hat, Shirt, Pants, Gloves, Shoes, Main menu, Field guide.
  (I only checked the English words; I did not judge the layout of any screen.)
- Names Block chose in earlier answers (Knapping stone, Charcoal mound, Raw timber, Pole upright under question 1143, Tamping rammer under question 1144, Threshing floor, Crushing stone): listed only where a plainer word might still help, and marked keep.

## Things I noticed that are not renames

- Many names already carry the old word in brackets (Grog (crushed fired clay), Leister (fish spear), Ramps (wild leek)).
  The gloss is a good habit, but the plain word comes second in some and first in others; question 1789 asks for one rule.
- Three glues, Spruce resin, Spruce pitch, Ochre pitch and Birch tar, are told apart only by the recipe; question 1788 asks about naming them by use.
- The guide often spells a name out with `{item:id|text}`, so renaming an item does not rename the guide text that hard-codes the old word; the rename pull request has to edit both.
- Counts are rough: a word such as "down" or "pitch" is used in other senses too, and the counts include those.

## What is left

- Block answers questions 1780 to 1793 (cards, a few at a time).
- Then one small pull request: display names only, IDs and `SaveSystem.VERSION` unchanged, the guide, recipes and `docs/design` pages updated, and the checks that compare names updated in the same branch.
- Recorded in `docs/roadmap/art-and-textures.md` under "Item names".
