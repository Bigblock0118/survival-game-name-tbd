# Finding the way: the turning sky and coasts seen from a boat (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

Kyle asked for "finding your way at sea by landmarks and stars, with islands marked on maps" (2026-12-24).
There is no compass on the screen: the sun, the stars and what your map has seen show the way.
Its open choices are questions 4900 to 4907 (`docs/questions/q4900-boats-and-navigation.md`).

## The turning sky

- Stars turn once a day round a still star over north (`SkyLight.star_turn`, `star_dir`, `named_stars`; data in `data/lighting.json` "star_sky").
  Stars sit at a right ascension and declination as on a real star chart, and the sky gains one turn a year (`year_turns`), so the midnight sky shifts with the seasons.
- The still star stands over due north (-Z) as high as the stars' latitude: the lighting's `latitude_deg` plus how far north of the start band you are (`WorldGenerator.latitude_deg`), held below `pole_max_deg` (`SkyLight.star_lat_deg`).
  The sun's path still uses the lighting's fixed latitude (question 4903).
- Named groups: the seven stars of the Plough (its last two, the pointers, line up with the still star) and the W of Cassiopeia across from it.
- The sky shader (`scripts/world/sky.gdshader`) turns the background field into the turning sky's frame (`star_turn`, `star_lat`) and draws the named stars (`named_stars`, `named_count`) a little bigger and brighter; `WorldLighting._update_stars` sends them only at night and when they moved enough to see (key snapped to 0.002 radians and 0.05 degrees).

## Reading the sky (I)

- I aimed at the open sky (no target) at least 15 degrees up gives the character's thought (`SkyReading.line`, from `main._on_inspected`):
  - at the still star: north lies right under it, and how high it stands in fists at arm's length;
  - at the Plough or the W: what it is and how it points to the still star;
  - elsewhere at night: that the stars turn round one still star over north;
  - at the sun: rising in the east, due south at midday, sinking to the west;
  - under cloud (overcast over 0.6 at night, 0.7 by day): nothing can be read.

## Coasts and islands seen from a boat

- Sitting in any boat, a live map in the map slot also marks the land and water out to its tier's `sea_sight_m` (stone 160 m, bark 240 m, slab 360 m, bound 480 m; `data/maps.json`), every `sea_step_m` (24 m) paddled (`SeaSighting`, `scripts/gameplay/sea_sighting.gd`, called from `Maps.step_live`).
- Past twice the tier's sight the squares are marked `sea_coarse` (2) at a time, so the far shore reads rougher than what is near; a square marked in the last `sea_keep_h` hours is left alone.
- Far land is read only from the generator's column data (`gen_height`, `water_surface`), so far squares are water or open ground (hills by height), with rock and forest only once you come near, and no chunk is filled; land no region has been made for is left unknown.
- The sweep is spread over frames (at most `BUDGET_US`, 300 us, a call, carrying on from its row; the whole of it was about 2 ms), and the smoke test checks the spread-out sweep gives the same page as all at once.
- Islands (pull request 627) join the sea's distance field, so once they are on main they are marked the same way; band camps' old bark maps showing nearby islands waits for them (question 4904).
- The map still shows where you are only inside its own page, as before.
