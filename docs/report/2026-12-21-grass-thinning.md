# Thinner far grass and a 128 m grass distance (2026-12-21)

Asked for by Kyle: "what are things we can do to make the grass load farther but not tank performance".
He picked four ways: no shadows on far grass, a dithered edge, small see-through edges, and thinning with distance with the kept clumps wider.

## What was already so

- No tall grass casts a shadow, near or far.
- The edge of the grass comes in by an ordered dither, clump by clump.
- Grass is solid cubes and flat-coloured blades: there is no see-through texture to overdraw.

## What was built

- Past 40 m fewer of the distant tufts are drawn, down to a quarter at 128 m, each kept one wider (`TallGrassView.THIN_*`, `grass_thin` in `grass_sway.gdshaderinc`).
- A far tile's MultiMesh draws only the tufts its nearest point can show (`_thin_sorted`, `tile_sent`), so the thinned tufts are never sent.
- Grass distance (Graphics) gained 128 m; 92 m stays the default and what High uses.
- Distant tiles are 3 by 3 chunk columns, not 2 by 2.

## Measured

Headless count of what the grass sends, all round the player, summed over six spots on High:

| | grass draw calls | grass triangles | distant tufts sent |
|---|---|---|---|
| before, 92 m | 1,321 | 24.9 million | 109,731 |
| now, 92 m | 1,212 | 24.7 million | 101,377 |
| now, 128 m | 1,290 | 25.9 million | 153,576 |

The grass's own step while sprinting into new land (walk test, 4-core machine, 92 m): 1.07 ms a frame against 0.92 ms before; the walk test's worst frame is unchanged.
Not measured on a real graphics card: Kyle's F10 run at 92 m and 128 m is owed (question 1632).

## Tests

- `smoke_grass_distance`: the option's values, the reach at 128 m, the thinning numbers and a drawn meadow's tiles (order, what is sent).
- `smoke_grass_far`: the tile check follows `DISTANT_TILE`.

## Open

Questions 1630 to 1632 in `docs/questions/q1630-grass-thinning.md`.
Previews: `grass-distance/` in the project files.
