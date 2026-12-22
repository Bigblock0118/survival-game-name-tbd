# F10 on Block's PC, run by a thread (2026-12-21)

Asked for by Block: run the game on his own PC so threads get real graphics card numbers instead of lavapipe's.
A thread on his PC cloned `main` at `d552935f` (PR 418 merged), started a new world, stood still for a minute and ran F10 at High and then Medium.
The steps it took are in `docs/benchmarks/block/README.md`, and the raw reports are beside it.
No game code changed.

Machine: Core i7-12700F (20 threads), RTX 4070, `forward_plus`, borderless window at 2548 x 1067 (the game's own measure of a 3440 x 1440 screen), debugger not attached.

## F10 camera sweeps

| Report (UTC-5) | Build, preset | FPS avg (1% low) | Frame ms | Drawing ms | `_process` ms | Renderer CPU / GPU ms | Draw calls | Mtris | Video MB | Nodes |
|---|---|---|---|---|---|---|---|---|---|---|
| 08:18, Block's own run | an earlier main, High | 28.2 (18.1) | 35.5 | 19.2 | 16.1 | 4.9 / 5.5 | 5,784 | 6.4 | 4,309 | 22,380 |
| 19:14, this thread | `d552935f`, High | 85.3 (50.9) | 11.7 | 7.9 | 3.7 | 1.7 / 4.7 | 1,627 | 7.5 | 2,012 | 6,488 |
| 19:17, this thread | `d552935f`, Medium | 135.1 (73.0) | 7.4 | 4.2 | 3.2 | 1.2 / 3.5 | 1,252 | 5.8 | 1,517 | 4,720 |

- The morning run is a different world and an older build, so it is only a rough before; it shows how far the day's draw call, video memory and `EntityViews` passes moved Block's own High run (28 to 85 FPS, 5,784 to 1,627 draw calls, 4.3 to 2.0 GB of video memory).
- On High the graphics card needs 4.7 ms a frame and the main thread 11.7 ms, so the main thread is still the limit: 7.9 ms in the engine's draw step and 3.7 ms in the game's own `_process`.
- Worst frames: 50 ms on High and 33 ms on Medium during the sweep; the worst `_process` part is the game tick (12.2 ms worst on High, 6.5 ms of it animals).
- The single-chunk remesh after a micro edit averaged 8.9 ms on both runs, against 6.0 ms in the morning run; that is one thread on a different world, so it is a lead to check, not a measured slowdown.

## One setting at a time, High (8 s sweeps, ms per frame)

| Setting changed | Frame | FPS | Drawing | GPU | Draw calls |
|---|---|---|---|---|---|
| as set | 11.47 | 87.2 | 7.82 | 4.73 | 1,631 |
| view distance 160 m | 8.11 | 123.2 | 4.86 | 4.39 | 1,289 |
| view distance 96 m | 6.89 | 145.2 | 3.81 | 4.25 | 1,104 |
| ambient occlusion off | 9.45 | 105.8 | 6.09 | 3.87 | 1,632 |
| shadows off | 11.93 | 83.8 | 7.49 | 3.97 | 946 |

Every other row (shadow distance, firelight shadows, anti-aliasing, render scale, bloom, tree detail, grass distance) stayed within half a millisecond of "as set".
View distance is still the biggest lever on this PC, then ambient occlusion.
On Medium only view distance 96 m (6.55 ms) and shadows off (6.92 ms) moved the frame by more than half a millisecond.

## Screenshots

Ten full-size screenshots on High (grass, trees, the spawn camp's lean-to, the stream and water, the sky) were sent to Block in the project thread; at about 10 MB each they are not committed.
One thing they show: some clouds have long straight hard edges, as if a cloud layer were cut off at a line (the sky shot, `4-sky-cloud-edges-high.png`).
That is an observation for Block to judge, not a decided change.

## Not done

- No Low run; the ask was High and Medium.
- The settings sweep is what F10 does by itself; nothing was walked, so the walk test's hitch numbers on this PC are still owed.
