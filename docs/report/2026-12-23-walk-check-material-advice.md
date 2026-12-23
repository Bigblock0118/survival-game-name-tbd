# Walk check: the first crosshair look no longer builds the material rankings

2026-12-23, asked for by Block (thread "Fix failing walk frame time check").

CI's "walk frame times (Low, 2 threads)" job failed on unrelated pull requests with one 340 to 370 ms frame in "HUD text (main._update_hud)" near (381, 56, 225).
Reproduced locally under `taskset -c 0,1` (111 to 170 ms here): the frame is the first time the walking player's crosshair rests on a tree and then a stick, and the crosshair box asks `MaterialAdvice.tree_line` and `stock_line` (best materials, question 3131), which built every ranking for every tool part on that first call.
Not one merge's fault: the lazy build arrived with the best-materials work, and only a slow runner pushed it over 300 ms.

- `MaterialAdvice.warm()` builds the rankings and the wood lines while the world loads (`WorldStart`, guide stage); boot time is unchanged within noise.
- `tree_line` and `stock_line` cache their answer per wood and per item and material, so later looks cost a lookup.
- Smoke check in `tests/smoke_material_advice.gd`: after `warm()` the lines are ready and a repeat look adds nothing to the cache.
- Low walk locally: worst frame 125 ms before, 62 ms after, no frame over 100 ms.
