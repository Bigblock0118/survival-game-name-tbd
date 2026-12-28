# Terrain look: depth, light, relief and wet ground (2026-12-28)

Asked for by Block on 2026-12-28 in two messages: corner shading, sky light with AgX and ambient occlusion, surface relief with puddles, and no repeating grid; then damp banks beside water and dark ground at the foot of trunks and rocks.
How each works is in [block-looks.md](../design/block-looks.md) and [world-lighting.md](../design/world-lighting.md); pull request 1150.

## Where the build differs from the message

- Baked corner shading costs the graphics card nothing, but it isn't free: the mesher's worker threads have more to do (see below), and new land already waits on them.
- Trees, posts, wall pieces and roofs aren't blocks, so the corner shading doesn't reach them; ambient occlusion (Medium and High) and the rings at trunks do.
- Ambient occlusion was already on for High; it is now shorter and gentler there, and on for Medium.
- The block pictures have no height yet, so the game works one out from their brightness when it loads, until the redrawn ones (pull request 1154) bring their own.
- Limestone's sides aren't turned at random, since their beds have a direction; its tops are.

## What it costs

Measured in a cloud container (4 threads), the same 66 to 271 surface chunks near the start for each build:

| Part | Cost |
|---|---|
| Corner shading | about 12 percent more meshing time on the worker threads (4.5 to 5.0 ms a chunk), about 0.02 ms a chunk on the main thread |
| Height from brightness | about 0.03 s once, when the game starts |
| Triangles, texture layers, video memory for textures | unchanged in layers; block pictures were already loaded with room for an alpha |

