# Stone Age ruins (current design)

Decided by Block (question 95506 (a), 2026-12-27: all three kinds; plan idea 4 in `docs/roadmap/mod-inspired-features.md`); first draft on main (pull request 957; Block said yes to merging it, 2026-12-27); how rare they are is question 95507 (as built until a playtest); open questions 95701 to 95704 (`docs/questions/q95700-stone-age-ruins.md`).

- `Ruins` (`scripts/world/ruins.gd`; numbers, loot and texts in `data/discovery.json` "ruins") leaves rare places earlier people built, as a reason to cross the larger world.
  No tech unlock and no fight: the reward is knowledge, a find and a landmark.
- Three kinds, on one field guide page ("Standing stones, mounds and hut rings", `entry:stone_age_ruins`, in the Exploring chapter after old work sites):
  - `standing_stones`: a ring of 11 upright stones (one of granite or sandstone, two or three blocks high, a few fallen) with a lone stone set outside it, or a row of four stones; the lone stone or the row lies along the sunrise at midsummer or midwinter (half each).
    The line is worked out from the latitude the sky is drawn at (`Ruins.rise_dir`, from `SkyLight.body_dir` with the solstice declination main.gd's sun uses), so the sun really rises over the stone on that day.
    Standing stones take the highest of the first places that fit, so they stand on a rise.
  - `burial_mound`: a turfed earth mound three blocks high over a cist of two air cells walled and roofed with sandstone; the grave goods lie in it (bones, a flake, often a shell bead string, a pot or red ochre, sometimes a ground axe head, arrowheads or copper beads).
    Its floor is levelled to whole blocks; it is reached by digging.
  - `hut_ring`: a ring of dry stone footing one block high with the door gap facing the midwinter sunrise (south-east), a cold fire pit in the middle and a midden of loose items behind it, opposite the door: shells within 300 m of the sea, fish bones and a bone hook within 60 m of water, game bones, an antler tine and a scraper elsewhere.
- Placement (`Ruins.place_region`, called from `WorldGenerator._finish_job` after the old work sites, before the band camps, which keep clear of them):
  - none in the first map's four regions (`WorldGenerator.in_first_map`);
  - each region rolls once per kind against its `chance` from the seed (standing stones 0.07, burial mound 0.08, hut ring 0.10; question 95507), then tries up to `tries` places from the region's seed: grass, dirt or heath over the footprint, stepping at most `lean` blocks (none for a mound), the kind's distance from water, clear of trees, 80 m from the region's other ruins and 30 m from its camps and old work sites (only the region's own count, so a region comes out the same whichever were made before it);
  - all of it reads the generator's column data; no chunk is filled.
- A ruin holds its standing blocks as a list; `Ruins.stamp` (from `VoxelWorld._finish_fill`) lays them as each chunk column fills, as generator output, filling a half-height block under them up to its whole block.
  Ruins are in the world's meta (`Ruins.sites_of`), not saved: the same seed finds them again; their loot and hearth are generated entities with the region's.
- Finding them (`Ruins.step`, from `Journal.step`, on the host): walking within `find_m` (10 m) writes "ruin:KIND" in the journal once and says what is there (a hut ring also says what its midden tells), and every map you carry that covers the place marks it once with the new `ruin` sign ("Old stones", `auto_only`, in `data/maps.json`), named by the kind's `map_name`, as old work sites do (`Maps.mark_place`).
  Standing within `cist_reach_m` of a mound's cist (dug into) notes "ruin:grave_goods".
- Reading the stones: I aimed at a standing stone (`main._on_inspected`, `Ruins.stones_of_target`) shows the character's thought on which sunrise the stones mark and sends `request_study_ruin(pid, block)` (`Ruins.study`, forwarded for co-op clients), which notes "ruin:stones_aligned" once.
  From then on I at the morning sun (`SkyReading.line` with `reads_rise`, `SkyReading.season_line`) says where the sun came up against the stones' line, and so the season: far north-east near midsummer, due east at the equinoxes, far south-east near midwinter (question 95702).
- Journal lines read "Came upon standing stones raised long ago (old stones and mounds), day 40", with the link to the guide page (`Ruins.journal_text`).
- Smoke checks: `tests/smoke_ruins.gd` (a found step): the sunrise line matches the sky's own sunrise, the season lines, roll rates, none in the first map, each kind made in a world of its own a region east of the test world, blocks laid, the stones' line, the cist shut under its capstone with the goods inside, the hut's hearth, door and midden, journal notes once, the grave goods only at the cist, studying near and not far, the forwarded call.
