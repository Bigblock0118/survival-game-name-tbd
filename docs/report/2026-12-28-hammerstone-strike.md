# Making a hammerstone by striking rock (pull request 1050)

Asked for by Block (2026-12-28): hit rock with a hard cobble in hand, see it take shape, learn from the wrong stone, be prompted at the right moment and find hard cobbles near the start.

## What was built

- **Strike in the hand** (`StoneStriking`): hold a granite, quartzite or basalt cobble, hold the left mouse button on any solid rock or boulder.
  Four blows of 0.8 s; the hammerstone ends up in the hand, at the quality the crafted one had (by hand).
  `strike_hammerstone` is marked `struck` in `data/recipes.json` and left out of every pick list.
- **Seeing it work:** chips and a chip sound at each blow, and the cobble in the first-person hand shows a crack, then trimmed sides, then pale battered ends before it becomes the hammerstone.
- **Wrong stone:** a limestone, chalk, sandstone, shale or slate cobble crumbles at the first blow with "Too soft. Try a harder, heavier stone." and is used up; chert, flint, quartz and obsidian are kept and say they would shatter.
- **Prompt:** the crosshair on rock says "Strike to shape a hammerstone" while a hard cobble is held, with the blows counted once striking starts; the start tips, guide and discovery line say the same.
- **Cobbles near the start** (`StartCobbles`): a new world lays three granite cobbles beside the bare rock nearest the start.
  Where no bare rock with room lies within 24 m, a granite boulder of four blocks is set 7 m or more from the start and the cobbles lie by it.
  Old saves get nothing new.
- **Co-op:** the strike goes through the existing `request_swing`, so there is no new request.

## Measured

Eight seeds, before: no hard cobble within 15 m on any, nearest 19 to 27 m.
After: three cobbles 5 to 24 m from the start on every one, beside rock; two of the eight needed the boulder.
Some lie up a climb of up to 5.5 blocks.

## Choices that are mine, not Block's

- The prompt shows whenever a hard cobble is held, not only the first time.
- A soft cobble is used up when it crumbles.
- Chert, flint, quartz and obsidian are kept, not broken.
- Numbers, as built until a playtest: 0.8 s a blow, 3 cobbles, 24 m before a boulder is set, climbs of 5 blocks.
- The finished hammerstone keeps its one grey look whatever rock it came from.

## Tests

`tests/smoke_bank_cobbles.gd` covers the strike in the hand, the soft and brittle stones and the crosshair line; `tests/smoke_night3_run.gd` makes its hammerstone this way.
No save version change.
