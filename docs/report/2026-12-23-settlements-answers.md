# Settlements: Block's answers to questions 3420 to 3424 (2026-12-23)

Block answered the five questions the settlements test version (pull request 580) raised, each with option (a); this branch builds them.
Plan: `docs/roadmap/settlements-and-trade.md`; design: `docs/design/settlements.md`; questions: `docs/questions/q3420-settlements-test.md`.

## What was built

- **Finding a band (question 3420):** `BandSmoke` (`scripts/world/band_smoke.gd`) draws a tall column of smoke over each band camp within about 640 m, the nearest four, leaning with the wind; close in the camp's own fire takes over.
  The old bark map at the first abandoned camp marks the nearest band's fire with a fire sign named "Band camp" when it is picked up (`Maps.fill_found`).
  The first band now camps 120 to 230 m from the first old camp (it was 130 to 320 m from the spawn search centre), so it is always on the map's page (a bark page is at least 512 m across).
- **The band's fire (question 3423):** the band's fire pit is marked as theirs; while its people are out they keep it burning (`Settlements.keep_fire`: 3 hours of seasoned birch, topped up, no one's fuel used, lit again an hour after rain puts it out), and it goes cold when they go in (`Settlements.put_out`).
- **Theft (question 3422):** taking down a piece of a band's lean-tos lowers the player's goodwill with that band by the piece's worth, at least an hour of work (`Settlements.took_piece`, called after `Shapes.take_down` in `request_swing`).
  When the band's people next come out they put the missing pieces and beds back (`Settlements.mend`), at most once a season (Block chose that on question 3425 the same day).
- **Goods at the season's turn (question 3421):** the band's record counts what players brought it (`brought`); at the turn food and fuel are used up and half (rounded up) of the rest is kept beside the new season's goods (`Settlements.kept_at_turn`).
- **Copper before traders (question 3424):** as built; recorded.

## Numbers

All in `data/trade.json`: `sites.first_m`, `sites.map_sign`, the new `camp` section (fire, theft, mending, season turn) and the new `smoke` section.

## Save version

62: the first band camp moves (anchored to the first old camp) and the band fire pits carry their band, so generation changes (59, 60 and 61 are held by other open pull requests).
The generation golden was written again.

## Tests

`tests/smoke_settlements.gd` gains checks for the fire (cold when no one is near, lit when people come out, fed without anyone's wood, not lit again at once after rain, lit again later, cold and idle when they go in), theft (the wall taken down through `request_swing`, goodwill falls, a piece far from any band costs nothing, the camp mended once a season and again the next), the season turn (food used up, half the flint kept, `brought` halved), the bark map's band sign, and the smoke columns (shown from far off, stopped close in, not beyond 640 m, about 32 m tall).
