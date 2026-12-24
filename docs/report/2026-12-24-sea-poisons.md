# 2026-12-24: sea food that poisons you

Part 5 of Kyle's sea animals, on branch `claude/sea-food-poison-1798116168`, built on the sea biomes of pull request 772 (its sea mussels, oysters, scallops, clams and whelks).

- `SeaBlooms`: blooms by stretch of coast in late spring and summer; shellfish gathered there carry the poison through stacking, cooking and the stew pot; eating them starts the new `shellfish_toxin` course.
- Acid weed: a new generated sea plant on the reefs with its item, models and icon; eating it starts the new `acid` course.
- Save version: acid weed is a new generated plant, so generation changes; while this waits on the sea biomes it shares their number (86, main's next), and it takes main's next number again in its last merge of main before it is marked ready (question 4600).
- Checks in `tests/smoke_sea_poisons.gd`.

Save version: 86, main's next number when this was merged with main (hold no numbers, Block, question 4600); the pull request that merges later takes the next one again. Why it changes: acid weed (sea food that poisons you, asked for by Kyle, 2026-12-24: a new generated sea plant on the rocky reefs adds generated entities along the coast).
