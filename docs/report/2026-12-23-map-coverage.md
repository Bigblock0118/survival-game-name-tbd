# Maps that cover much more ground (2026-12-23)

Asked for by Block: "make all maps much larger." Choices on cards: questions 2800 to 2804 (`docs/questions/q2800-map-coverage.md`).

- Pages are 4 times as wide with the same square size: stone 384 to 640 m, bark 512 to 896 m, slab 768 to 1280 m, bound 1024 to 2048 m (`data/maps.json`).
- Bark and slab maps lay their next page by themselves when you walk off one (bark 4, slab 9 until question 2804 is answered).
- The minimap shows about 256 m round you; the map screen zooms with the mouse wheel and pans with a drag.
- The page is drawn in kept tiles of 16 x 16 squares; only tiles round changed squares are drawn again, a few a frame from the shared frame budget.
  Before, the minimap drew the whole page again every 4 m a live map marked: 8 ms for a full 24 x 24 page here, and it would have been 130 ms at the new 96 x 96.
  Now a tile is about 2.5 to 3 ms here and a step that marks new land redraws about 4 tiles over 4 frames.
- `Maps.view` no longer copies the page grid every frame.
- Old maps keep the page size they were laid out at; no save version change.
- Tests: `tests/smoke_map_coverage.gd` (step `smoke_map_coverage`), and the older map checks updated for the bigger pages.
