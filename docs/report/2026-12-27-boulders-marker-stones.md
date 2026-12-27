# Boulders and marker stones (pull request 984)

Agent: Claude Code. Owner: Block.

## What was built

- Marker stones: loose stones on open ground that are the rock under the soil, read from `Geology.rock`, so granite, limestone, sandstone, shale and slate show their rock without extra work (`MarkerStones`, `data/discovery.json` "markers").
- Ore lumps: rare lumps of copper, hematite and limonite ore over ore within six blocks of the surface (question 98403, answered by Block).
- Boulders: the granite erratics and new boulders of the local rock are blobs of three size classes instead of cubes (question 98401, answered by Block).
- Every cobble shows one of four looks (ridged, egg, flat, angular) by its id, still the one item (Block, 2026-12-27).
- Sandstone, shale and slate cobbles are refused for knapping and hammerstones like limestone (question 98402, open for Block's word).

## Save version

`SaveSystem.VERSION` is 98: this branch changes what the seed generates (stones, lumps, boulders and the erratics' stored form), and main stood at 97 (pull request 982) when this branch took its last merge of main.
`tests/golden/generation.txt` was written again at 98.

## Older checks changed

`smoke_hints` leaves marker stones out of "cobbles lie by water", and `smoke_geology` skips columns holding a boulder when it checks the order of the rock beds, since both lie on open ground over their own rock.
