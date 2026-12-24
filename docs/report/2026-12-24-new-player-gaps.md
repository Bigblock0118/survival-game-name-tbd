# New-player gaps: hint and text fixes (2026-12-24)

Asked for by Block ("Make fixes for these issues"), about the ranked gaps list from Grok's path walks (first fish to winter stores, first shelter to a winter house, seed to bread, held items).
Checked against `main` `3f0e0f30` first: the night-3 gaps, greenware at a fire pit, the bronze pointers and most pelt gaps were already fixed by other pull requests, so they are left alone.

## Built

- Hints: held clay names the coiled pot first (it hid the pottery step); wall logs, cob and whole wall blocks count as shelter walls (brush walls don't, they take no roof); a hurdle door's cordage is asked for when none is carried; carrying raw fish after the first fire says to dry or smoke it on a rack.
- "Leads to" names the drying rack for everything that dries or smokes on it (raw fish and meat, scraped and brain-tanned pelts, berries, mushrooms).
- Field guide: the first-day page names a wooden spear for trout, the drying rack and making camp; first shelters says boughs go on a wall top or pole upright and that a brush wall takes no roof; building basics says a narrow hut needs no rafters; old camps' lean-tos are open at the front; hunting says a wooden spear takes a trout; traps say lines need bait carried, which fish each trap misses, and what ice does; the rooms page gives the chimney recipe and a paragraph on a house for winter; raw fish, boughs, fish skin, grain and flour pages, the animals line on pike and perch, the farming page's first seed and the threshing mallet.
- Wild grain's pick message threshes by beating on a floor instead of in the mortar, which no longer threshes.
- Thoughts: the butchery thought says a fish only wants gutting; raw fish has a thought about drying and smoke; withies say daub keeps heat in.
- Surroundings' Solid shelter line names daub on the wattle, cob and packed logs.

## Tests

`tests/smoke_hints.gd` checks the new lines (the door's cordage, the extra wall pieces, brush walls left out, the fish hint and H hiding it, Leads to for drying, the grain tip, the first-day page). Ran smoke_hints, smoke_guide, smoke_copper_polish, smoke_target_hints, smoke_discovery, smoke_camp_respawn, smoke_berries and smoke_mushrooms alone: 547 passed, 0 failed.

## Left as questions

85701 to 85704: something that starts fishing, a winter house goal, wild grain out of season, the hammerstone and flake "likely" craft.
Block answered all four the same day, and the answers are built here: a thought on a swimming fish (85701), the Tab goal "Build a Solid shelter" after the first closed room (85702), wild grain giving ears all year with the guide's ear pages saying so (85703), and the "likely" craft kept as built (85704).
