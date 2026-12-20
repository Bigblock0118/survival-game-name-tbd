# Map look, bark in the off hand, named signs (2026-12-20)

Asked for by Block: "Early game maps need to be better visual quality, birch bark should be usable in the off hand, and players should be able to mark specific locations with name and small icons that match the styling."
Branch `claude/project-thread-vmqmav`.

## What the player sees

- The map screen (M) and the minimap draw the page on its material: pecked stone, a birch bark sheet, a carved board with a cord, bound boards on a pole spine.
- Shorelines are traced round water with ripples inside, hills are ranges of peaks (ochre on their shaded side on maps with ochre), forest is little pictograph trees, bare rock pebbles, trails dashed; each player's arrow is a flint point in their colour.
- Two looks are built: carved lines (the default for now) and chunky pixel; Block picks (question 1240).
  Previews: `/mnt/project-files/previews/maps/v2/maps_looks_and_signs_v2.png` (all four maps in both looks and the 13 signs) and `maps_closeup_v2.png` (the bark map at map-screen size, and the slab minimap).
- The birch bark map goes in the off hand (F) and works as a live minimap; it still fades and cracks.
- Click a spot on the map screen, pick a sign (camp, fire, water, fishing, game, food, wood, stone, cave, danger, cache, trap, meeting place), name it and mark it; click a sign to change it, right-click to scrape it off.

## How it works

- `MapSurface` paints the material; `MapCanvas` draws the ground (redrawn only when the page changes) and the top layer (signs, names, arrows); `MapSigns` draws the pixel signs from `data/maps.json`.
- `Maps.add_sign` and `Maps.remove_sign` through `request_map_sign` and `request_map_unsign` (forwarded for co-op); signs live on the map item's page, so they save with the world.
- `map_bark` lost `two_handed` in `data/items.json` and is `live` in `data/maps.json`.
- No save version change: old maps simply have no signs.

## Tested

- `tests/smoke_map_signs.gd` (new step `smoke_map_signs`): sign data and validation, co-op forwarding, bark in the off hand as a minimap, marking, the page cap, changing, scraping, needing a tool, fading on bark and the touch-up, both looks set up, click-to-world, the ground key ignoring arrows, and the map screen's sign row.
- The map off-hand checks in `test_offhand_and_maps` and the first-person hands check in `smoke_motions` (a bark map was held by both edges; now the bound map is, and bark by one hand) were updated on purpose: bark is now one-handed and live.
- Full smoke test locally: 4668 passed and only the bark hands check failed before that update; the changed steps and the boot test pass after it.
- Previews rendered with `_shot_maps2.gd` (kept in the previews folder) on the test seed.

## Left

- Block's pick of look (question 1240), then set `settings.look` in `data/maps.json`.
- Questions 1241 to 1244.
