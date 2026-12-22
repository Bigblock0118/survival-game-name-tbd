# F10 report additions (2026-12-22)

Built from Block's card answers of 2026-12-22 to questions 1850, 1911, 1920 and 1921 (raised by the reviews of Kyle's, the M8's and the ASUS's F10 runs).
Branch `claude/project-thread-7tsbfp`; benchmark code only, nothing in the game's picture or play changes.
Design: `docs/design/benchmark.md`.

## What changed

- **F10 waits for loading (question 1921).**
  Before measuring, it waits until new land (regions made in the background, their carvings, their entities joining), chunk meshes and tree tiles have been idle for 3 s, at most 2 minutes, and prints how long it waited, or what was still loading if it gave up.
- **The build (question 1921).**
  A "Build:" line names the commit and branch, read from the clone's `.git` files (`BuildInfo`); an exported build says it has none.
- **Game hour and sun (question 1911).**
  The game day and hour and the sun's height (and whether the sun or the moon casts the shadows) at the start and end of the sweep and after the settings rows.
- **Shadow pass cost (question 1911).**
  The sweep prints the sun's shadow pass's own draw calls and triangles a frame (the viewport counts that pass apart from the camera's); every settings row has them as `shCalls` and `shMtri`; and a "Shadow cost" line gives as set minus shadows off: frame, drawing, GPU, draws and triangles.
- **The five slowest frames (question 1850).**
  Each with its length, the three spans and every part's time in that frame, as a tree like the breakdown.
- **The animals line in parts (question 1920).**
  Spawning, the players' speed and sneaking, near steps and far and calm steps; inside the steps, senses (alarm distance and cover), herds, wolves and packs, and predators stalking.
  The timing marks cost one clock read and one metadata lookup each when F10 isn't running.
- **Graphics card kind:** integrated, discrete, virtual or software, for question 1912.

## Checked

- Boot test (headless, Medium): the report waited 28 s for loading, then printed its build line, game time ("Day 1 13:2x, sun 46 degrees above the horizon"), the animals parts and the five slowest frames; headless draws nothing, so its shadow numbers are 0 there.
  In the headless run the slowest frames (about 20 ms) were the live map and floating items step (about 10 ms) plus animal sounds (about 4 ms), which no part's own worst number showed together before.
- New smoke step `smoke_bench_report`: slow frames kept slowest first with all their parts, the part tree, the animals marks, the shadow cost line and the commit read from a ref file and from packed-refs.

## How to run it on a real machine

Pull `main` once this is merged (or check out the branch), import, start without the debugger, start or load a world and press F10: there is no need to stand still first, the report waits for loading itself.
On Block's PC the steps are in `docs/benchmarks/block/README.md`.
Useful next runs: the ASUS on High (question 1920's animals parts and the loading wait), the M8 on Medium (question 1911's shadow cost at a known sun height), and Kyle's PC on High (question 1851).
