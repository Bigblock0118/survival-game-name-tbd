# Kyle's work in flight (a list for Block, 2026-12-23)

Kyle asked for one place that tells Block everything his side has started, so nobody builds the same thing twice.
This is a snapshot of open and just-merged pull requests as of `main` 211e769b, checked against GitHub.
The pull requests are the source of truth: each says what is done and what is left, and this file only points to them.
Nothing here is a decision; decisions are in the roadmap files each pull request links.
Block had no similar list, and none of his open pull requests (562 bug reports, 563 thunder, 564 falls and sprains, 565 co-op text chat) touch the systems below.

Agent for all of these: Claude Code. Owner: Kyle.

## Sea and coast

- **The sea, pull request 519 (ready for review).**
  Done: sea basins by seed, a winding coast and beaches, rivers and lake outflows running into the sea, salt water that boils down to brine and salt, tides of about 1 m tied to the moon, deeps to 12 m, sea ice only in the far north.
  Left: questions 2451 (do most lakes drain to the sea; needs Block), 2453 and 2454 (how common and how salty), then merge. Save version 50, take the next free number at merge.
  Plan: `docs/roadmap/ocean-and-coasts.md`.
- **Sea life, pull request 547: first draft on main.**
  Done: cod, herring schools, flounder, crab, lobster, seaweeds and shore plants with growth stages, their art, items and guide page; at low water crabs walk back to the water, fish go with it and seaweed droops on the sand (Kyle tried it on his graphics card, 2026-12-23).
  Left: questions 3040 to 3043.
  Block's shore biomes (seals, shellfish beds) are left to him.

## Biomes (from Block's list in `docs/roadmap/biomes.md`)

- **Granite tin moor, pull request 535 (first draft on main).**
  Done: domes, tors, heath, peat, five moor plants, peat turves and stacks, heather and gorse fuel, beds, guide page, stream tin by pan and sluice, a stream of its own for each dome, the moor as open hill ground; Kyle approved the look from previews.
  Tin smelting in the shaft furnace followed it onto main (pull request 574).
  Left: a look at the moor on Kyle's graphics card, which had not happened when Block merged 535 (2026-12-23), so anything it shows is a follow-up fix; heather thatch, dyes, peat smoke and a guide picture for later.
  Questions 3330 to 3335 were answered by Kyle on 2026-12-23 (`docs/questions/q3330-granite-moor-build.md`).
- **Beech and lime wildwood, pull request 554: first draft on main.**
  Done: beech, linden, ash, maple, hornbeam, crab apple and wild cherry in every season, leaf-litter ground, beech nuts, linden bast cord, fallen fruit, the aurochs, generation from 4 degrees south; Kyle saw the previews and played it.
  Left: its open questions 3300 to 3309 and 3440 to 3445, and first-draft art for the fallen fruit and the aurochs.
- **Fen and bog, pull request 556 (first draft; Kyle said to send it to Block, 2026-12-24).**
  Done: generation of fens and raised bogs, soft ground (question 2504), four plants placed with ChatGPT's art, cranberries and bog myrtle leaves, tests.
  Left: the bog moss ground texture (a placeholder), the guide page, the dead bog pine, questions 3102, 3103 and 3105 to 3108, Kyle's look on his graphics card.
- Block's other ranked biomes (taiga, floodplain, steppe, tundra, maquis, semi-desert) are **not started** by Kyle's side.
- **Fen and bog, pull request 556 (unfinished draft, do not merge).**
  Done: five plants and a bog moss ground as art, plan and questions 3100 to 3109.
  Left: moss texture, generation, items, the slowing ground (question 2504), guide, tests. Must be rebuilt on the moor after 535 merges and reuses its peat.
- **Northern mixed forest and taiga, draft pull request on branch `claude/project-thread-wprn06` (2026-12-24).**
  Done: the mixed forest and taiga by latitude, the larch, lingonberry, cloudberry, reindeer lichen and bilberry on the taiga's floor, a guide page.
  Left: elk, lynx and capercaillie, Kyle's look on his graphics card, its open questions 4400 to 4409.
- Block's other ranked biomes (steppe, tundra, maquis, semi-desert) are **not started** by Kyle's side.
- Shared limits: the generator can write only 64 block states (the moor, wildwood and fen share the last few), and 519, 535, 547, 553 and 554 all bump the save version, so whoever merges later takes the next free number and rewrites `tests/golden/generation.txt`.

## Water and weather

- **Banks slope instead of ending in a dirt wall, pull request 553 (draft).**
  Done: ponds, lakes, rivers and streams lie on ground that falls away to meet the hillside; tests pass. Left: Kyle's look on his PC, merge after the sea (both edit the same generator lines).

## Co-op and fixes

- **Shorter co-op join, pull request 555 (draft).** Done: a joining game no longer makes a world it throws away (join about 97 s to 53 s here). Left: smoke and walk tests, a new check, Kyle's PC, loading the host's world in steps.
- **Floating cave painting fix, pull request 557 (draft).** Done: carving decals are redrawn when the world is made again, with a check. Left: CI and a rejoin on a real card.

## Merged already (do not rebuild)

- Fresh water freezes mostly in winter (cold spell needed, sun and rain melt, deep water later), pull request 552; question 3150 is Block's view.
- Bee nest drawn round the combs in an opened hollow, pull request 541.
- Grass distance slider out to 256 m, pull request 479.

## Rule for adding to this file

Kyle's sessions add or remove a line here in the same pull request that starts or finishes the work; Block and Codex can do the same for their own.
