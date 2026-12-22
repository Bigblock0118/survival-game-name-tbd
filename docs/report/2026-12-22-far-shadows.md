# Far things cast no sun shadow: built, measured, not merged (2026-12-22)

Block chose question 1910 (a): ground and models well past the shadow distance stop casting into the sun's shadow map, so the shadow pass costs less on integrated graphics (the M8 spent half its graphics card's time on it).
Built by the thread "Build F10 report and shadow speed-ups" on `claude/project-thread-7tsbfp-shadows`; it is pushed but not merged, because it saves almost nothing once the shadows near the player stay the same (question 1950).

## What the branch does

- `ShadowReach` (`scripts/world/shadow_reach.gd`): the sun's `shadow_caster_mask` leaves out visual layer 15 (`FAR_LAYER`); things further across the ground from the camera than the shadow distance plus 32 m go on that layer and are still drawn and lit.
- `ChunkRenderer` checks its chunks, joined ground groups and building pieces a few each frame (250 µs, when the camera has moved 8 m or every 2 s); `TileBatches` splits each 256 m block of tree tiles into a casting batch and a `|far` batch.
- Second version: a thing toward the sun keeps casting while its shadow can fall within the reach (its top above the camera less 24 m, over the sun's height, at most 640 m), because the first version lost a real shadow (below).
- Smoke step `smoke_shadow_reach` passes, run with `smoke_draw_calls`; the walk test was not run, since it is not merged.

## How it was measured

Lavapipe (Vulkan on the processor, Forward+, the game's own lighting), 480 × 270, the real game at the test start spot after 75 s of loading, the HUD hidden, two views (yaw 1 and 3), the clock set to 07:00 (sun 7.9°), 09:00 (28.4°, Medium only) and 12:00 (48.4°).
Each build drew the same views with the cut off (`set_shadow_reach(0)`), the first version and the second version, and read the shadow pass's own draws and triangles (`viewport_get_render_info`, `VIEWPORT_RENDER_INFO_TYPE_SHADOW`) and the camera's.

Shadow pass draws, off / first version / second version:

| View | Medium (reach 92 m) | High (reach 132 m) |
|---|---|---|
| 07:00 yaw 1 | 508 / 435 / 511 | 595 / 474 / 593 |
| 07:00 yaw 3 | 318 / 239 / 318 | 411 / 269 / 406 |
| 09:00 yaw 1 | 371 / 349 / 365 | |
| 09:00 yaw 3 | 312 / 243 / 302 | |
| 12:00 yaw 1 | 213 / 188 / 204 | 263 / 242 / 246 |
| 12:00 yaw 3 | 244 / 219 / 238 | 257 / 238 / 248 |

Shadow pass triangles (millions), same order:

| View | Medium | High |
|---|---|---|
| 07:00 yaw 1 | 2.450 / 2.398 / 2.450 | 2.982 / 2.706 / 2.981 |
| 07:00 yaw 3 | 2.219 / 2.167 / 2.219 | 2.297 / 2.008 / 2.298 |
| 09:00 yaw 1 | 1.964 / 1.954 / 1.963 | |
| 09:00 yaw 3 | 2.123 / 2.079 / 2.117 | |
| 12:00 yaw 1 | 1.423 / 1.413 / 1.420 | 1.629 / 1.591 / 1.623 |
| 12:00 yaw 3 | 1.946 / 1.938 / 1.946 | 1.940 / 1.881 / 1.935 |

The camera drew 0 to 13 more draws with the first version and 0 to 28 more with the second (tree blocks split in two).

## The pictures

- Medium, first version: the same as with the cut off in all six views (31 to 119 of 129,600 pixels differ by more than 16 levels, scattered single pixels, the same at noon as at 07:00).
- High, first version, 07:00 yaw 3: a grass terrace about 30 m from the player was sunlit instead of in shadow (2,416 pixels); the shadow came from something past the 132 m reach toward the sun, which at 7.9° throws a shadow seven times its height.
- High, second version: that view is back to 286 pixels, and the others are 140 to 516, the same scattered noise as at noon.

## Why it saves so little

Godot draws into the sun's shadow map only the casters inside the light's box over the area the shadow map covers, stretched toward the sun; things to the side of or behind that area are already left out.
What is left past the reach is mostly toward the sun, and with a low sun those things do throw shadows onto the ground near the player, so they can't go without changing what the player sees.
With a high sun their shadows are short and the second version still leaves some out, which is where its 3 to 6 % of the draws come from.
Most of the shadow pass's triangles are trees within about 60 m (95 % of them are `EntityViews`' trees on Medium), which question 1851 leaves until Kyle's F10 run.

## Next

- Question 1950: wait for the M8's F10 run on today's `main` (recommended), or try one shadow split on Medium, or shadows off on Medium for integrated graphics.
- To measure on a real card: on today's `main`, press F10 as `docs/benchmarks/block/README.md` says; the report now prints the game hour, the sun's height, the shadow pass's draws and triangles (`shCalls`, `shMtri`) and a "Shadow cost" line (as set minus shadows off). Run it once in the morning (before 08:00 game time) and once near noon to see what a low sun costs.
