# Bee nests foretell the winter's snow (2026-12-23)

Asked for by Kyle; built to his answers to questions 3010 to 3014 (all option a).

- Each hollow oak's bee entrance has its own height, 0.8 to 2 m up the trunk.
- The colonies move once a year, when they swarm in late spring; the swarms take hollows near the height that matches the coming winter's snow (high for deep, low for light), so most nests agree and one can mislead.
- The coming winter is read from the seeded weather: the snow that will fall from late autumn to the end of the year at the nest's latitude, ranked against the three winters either side.
- More oaks have a hollow (a quarter, up from a tenth), since only some hold bees in a year.
- Kept hives wall their entrance down with propolis from late summer before a deep winter, shown on the hive and in its inspect text, and open it again in spring.
- The field guide's bee page tells the lore; nothing names the forecast.
- The winter sums are worked out a little each frame from the shared frame budget, ahead of the player.

Tests: new checks in `tests/smoke_bee_nests.gd` (bee year, heights in reach, nests following the winters with r above 0.85, nests moving, the sign usually right, opened hollows passed over, spread and at-once sums equal, kept hive seals); the older wild bee checks now start just after a swarm.
No save version change: a wild hollow gains an optional `bee_year`, and one without it counts as this year's.
