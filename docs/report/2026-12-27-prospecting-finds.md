# Prospecting finds saved to the map, and shared in co-op

Asked for by Block (2026-12-27, idea 2 of `docs/roadmap/mod-inspired-features.md`); pull request 958.

## What was built

- `ProspectFinds` (`scripts/gameplay/prospect_finds.gd`): a good find marks itself on every map you carry with a marked page round the spot, with the new `find` sign (`auto_only`, outside the page's hand sign cap, fading on bark, can be scraped off).
- Finds: a panful with a good trail of copper (0.2 richness and up, "rich" from 0.45), a dark line of tin sand (0.15 and up, "rich" from 0.45), a native copper nugget, and copper ore rock looked over with I (`request_study_outcrop`, forwarded for co-op clients).
- One sign per metal per 64 m square; a richer find there moves and renames it.
- Each player keeps their finds in the player dict (`finds`, newest 200), and a companion awake within 6 m gets them written on their carried maps once, naming whose find it was (`finds_got`), checked from the host's tick every 0.02 game hours.
- Which finds mark themselves is the `marks` list in `data/metal.json` "finds": built to question 95503's recommended option (a) until Block answers.
- The panning guide page has a line on it.

## Save version

None: the new player dict keys and map signs are read with defaults, so older saves load as they are.

## Tests

`tests/smoke_prospect_finds.gd` (found step `smoke_prospect_finds`): pans below and above the thresholds, one sign per square renamed when richer, the tin sign beside the copper one, the hand sign cap, nuggets, the marks list, I on ore rock and on plain ground, the forwarded request, sharing within 6 m, once only, not from 20 m, and new finds only.
