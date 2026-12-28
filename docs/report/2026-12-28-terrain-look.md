# Terrain look: depth, light, relief and wet ground (2026-12-28)

Asked for by Block on 2026-12-28 in two messages: corner shading, sky light with AgX and ambient occlusion, surface relief with puddles, and no repeating grid; then damp banks beside water and dark ground at the foot of trunks and rocks.
How each works is in [block-looks.md](../design/block-looks.md) and [world-lighting.md](../design/world-lighting.md); pull request 1150.

## Where the build differs from the message

- Baked corner shading costs the graphics card nothing, but it isn't free: the mesher's worker threads have more to do (see below), and new land already waits on them.
- Trees, posts, thin wall pieces and roofs don't fill a block, so the corner shading doesn't reach them; ambient occlusion (Medium and High) and the rings at trunks do.
- Ambient occlusion was already on for High; it is now shorter and gentler there, and on for Medium.
- The block pictures have no height yet, so the game works one out from their brightness when it loads, until the redrawn ones (pull request 1154) bring their own.
- Limestone's sides aren't turned at random, since their beds have a direction; its tops are.

## What it costs

Measured in a cloud container (4 threads), the same surface chunks near the start for each build:

| Part | Cost |
|---|---|
| Corner shading, damp banks and the picture's turn, all together | 16 percent more meshing time on the worker threads (5.2 to 6.05 ms a chunk, best of five passes over 134 chunks on an idle machine), about 0.02 ms a chunk on the main thread |
| Of which corner shading | about 12 percent |
| Height from brightness | about 0.03 s once, when the game starts |
| Triangles, texture layers, video memory | unchanged: the block pictures were already kept with an unused alpha channel |

On Block's PC (RTX 4070, about 1640 x 925), graphics card time per frame of about 3.5 to 5 ms, each part against the same frame without it (`docs/benchmarks/block/look_bench_2026-12-28T14-59-17.txt` for Medium, `look_bench_2026-12-28T15-04-38.txt` for High):

| Part | Medium | High |
|---|---|---|
| Block shader (relief, land tone, turned tiles, damp banks) | under 0.1 ms | 0.1 to 0.2 ms |
| The same in rain, with puddles | nothing measurable | nothing measurable |
| Ambient occlusion | about 0.45 ms, new on Medium | 0.5 to 0.65 ms, it was on before |
| Rings at trunks and stones | nothing measurable | about 0.1 ms at most |
| AgX tone mapper | nothing measurable | nothing measurable |

Ambient occlusion on Medium is the one part a slow card would feel, and it can be switched off by itself in the graphics options.
It hasn't been measured on a slow card, and the sky's share of the shade wasn't measured by itself.

## Made stronger after Block's look

Block saw the before and after pictures on 2026-12-28 and chose "Stronger corners and rings" on a card.
Corners now go down to 0.80, 0.60 and 0.42 of a block's brightness (0.87, 0.74 and 0.60 before), and the rings to 58 percent darker to the eye (about a quarter before).
Two faults hid part of the first version: built walls that fill their block (plank, log, stone, brick) had no corner shading, so rooms looked flat, and the rings lay under the spreading roots of most trees.
Both are fixed, and meshing the same 134 chunks takes as long as the first version did (6.17 to 6.20 against 6.04 to 6.33 ms a chunk).

## Found on the graphics card

The first pictures had small white glowing spots.
At the rim of a far block top, anti-aliasing read the corner shading from past the face, where it runs below 0, and bloom spread the broken pixel.
The shader now keeps it within 0 and 1, and all nine pictures were taken again without a spot.
The software renderer in a cloud container doesn't show this fault.
