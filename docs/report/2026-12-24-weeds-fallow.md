# Soil strengths, the weeds item and fallow plots (2026-12-24)

Built Block's answers to questions 2240 (b), 2242 (a) and 2245 (a) (`docs/questions/q2240-soil-nutrients-weeds.md`), handed over from the agents' task board as tasks T-0040 and T-0041.
Branch `claude/project-thread-6ysoab`.

## What changed

- **Folk names (question 2240).** The plot reading, the harvest message and the field guide call the three nutrients leaf strength (`n`), root strength (`p`) and ash strength (`k`), with what each grows: leaves and stalks, roots and bulbs, tough stems and fibre.
  Only `names` in `data/soil.json` and the text changed; the keys, the data and saves are as they were.
- **Weeds item (question 2242).** Pulling or hoeing weeds gives the new `weeds` item: 4 for a plot cleared from full, into the inventory or beside the plot; the part of an item left over waits on the plot for the next pull, so pulling little and often gives no more (found by Grok's review: "at least one" each pull multiplied weeds).
  It goes on the compost bin (1 unit) and kept goats and sheep eat it.
  New voxel icon and ground model drawn by `tools/items/weeds_art.py`; preview `previews/weeds/weeds_icon_v1.png` in the project files, approved by Block (2026-12-24).
- **Fallow plots (question 2245).** An unsown plot weeds over at half a sown plot's pace, worked out on read, so nothing is written each hour.
  A plot nobody tills, sows, harvests, weeds, waters or feeds for a season (28 game days) with no crop standing goes back to grass, through the same pass that lets grass creep back over bare ground; the plot's record goes with it, so tilling it again starts afresh.
  The plot reading warns once a plot has lain untended a third of that time.
- New questions 4010 (how fast a fallow plot regains its strengths) and 4011 (how fast a fallow plot weeds over), both answered by Block on cards (2026-12-24) to keep what is built (`docs/questions/q4010-fallow-plots.md`).

## Saves

No save version bump: plot records gain `tend_h`, `weed_h` and `weed_p`, and a record from before reads them from `nut_h` and the least weed pressure.
Generation is unchanged.

## Tests

New smoke step `smoke_weeds_fallow` (`tests/smoke_weeds_fallow.gd`): the folk names in the reading, weeds from pulling and hoeing, ten small pulls giving only what they are worth, compost and fodder, fallow weeds at half pace, old records, the untended warning, a standing crop keeping a plot, a season untended turning a plot to grass, and ash counting as tending.
`smoke_soil_nutrients` checks the new names, and now puts its test site in the active area before its first two days pass, so it passes run alone (on main it failed alone: the crop was never stepped).
`data/ground_spots.json` has the weeds' footprint (`tools/ground/write_ground_spots.gd`).
