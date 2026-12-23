# Banks fall away to meet a slope (2026-12-23)

Asked for by Kyle (2026-12-23), with two screenshots: a pond on a grass shelf that ended downhill in a sheer wall of bare dirt, and a frozen pond at the foot of such a wall with another pond on the shelf above ("i dont like how this pond spawned with the dirt block ledge", "i have seen rivers like this as well").

- Cause (`WorldGenerator._column_data`): every river, stream and pond pulls the ground round it toward its bank's height, and never lets it lie lower.
  That lower limit was the bank's own height all the way out to the edge of the shaped ground (twice a pond's radius, 14 m from a stream, 26 m from a river), and one column further the hillside took over, however far below it lay.
  So water on a slope got a level shelf on its downhill side ending in a wall.
- Fix: the lower limit now falls away from the water (`WorldGenerator.bank_floor`): level for `BANK_FLAT` (3 m) from the water's edge, then down `BANK_FALL` (1 m in 3 m), and it carries on up to `BANK_REACH` (24 m) past the old edge until it meets the hillside.
  The uphill side, the tapered bank at the water and the beds are as they were.
- Measured in the test world's eight start regions (79 ponds and spring pools): drops of two blocks or more off the level bank fell from 662 to 72, and the 72 left are cave fissures that open beside two ponds.
- Generated terrain changes beside water on slopes, so `SaveSystem.VERSION` goes to 55 and `tests/golden/generation.txt` is written again.
- Checks: `tests/smoke_water_edges.gd` (`_bank_slopes`).
- Not changed: a pond's level, and two waters at different heights close together still step between them (more gently).
