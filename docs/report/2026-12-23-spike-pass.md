# Spike pass (2026-12-23)

Asked for by Block ("fix") after his F10 runs of 2026-12-23 on main (High): the average cleared 60 FPS but the 1% low didn't, and single frames held 6 to 270 ms in a few parts.
Branch `claude/project-thread-waiwe4`, pull request 572.

## What held the frames, and what changed

- **Storms (the worst):** in Block's storm run the five slowest frames were 155 to 298 ms in "weather, snow and ice".
  The sky shows ground strikes up to 768 m from the camera, and `Lightning.target` read every block of the 41 by 41 columns round each one, filling chunk columns (and building regions) far out on the main thread; the host's own strikes (within 256 m) read the same 50,000 blocks.
  Now it reads no column no one has filled (the generator's land holds nothing tall) and skips the air layers of each chunk (`Lightning._layer_top`); the tallest block it finds is the same (a smoke check compares it with the old read).
  A forced storm on the cloud machine: worst frame 2,752 ms before, 80 ms after; strikes in the sky 2,724 ms to 21 ms, the host's strikes ("survival every game minute") 244 ms to 57 ms (what is left is a fire being started, at most once a game hour).
- **Water flow (189 ms in Block's second run):** beaver dams laid with new land were logged as edits; since pull request 550 a dam block in the stream counts as water flow's to look at, so water flow queued them at the edge of new land and had the columns beside them filled from its own step.
  `BeaverDams.stamp` now lays dams as quiet edits (their ponds still come from `dam_seeds`), and `WaterFlow.note_edits` looks at edits 16 at a time within 1.5 ms a frame, the rest waiting in order with their fill hour.
  Cloud machine, standing: worst 14.6 ms to 4 ms; sprinting 9 ms to 5.5 ms.
- **Floating items (6 to 22 ms in Block's runs):** every item in the active area was looked at each half-second step.
  Now the look goes a cell at a time, paced to see every item about once a second, at most 1 ms a frame, and each step moves only the items found in water.
  Cloud machine: standing worst 18.4 ms to 3.1 ms (average 0.19 to 0.18 ms), sprinting 15.6 ms to 4.7 ms (average 0.52 to 0.41 ms).
- **Co-op host alone (11 to 18 ms "changes gathered"):** with nobody connected the host still hashed changed entities and packed edited chunks every tenth of a second; now `NetSync.drop_changes` forgets them, and a joining player gets the snapshot and everything whole after it, as before.
- **Far animals (23 to 47 ms "far and calm steps"):** after a slow frame every far animal's tenth-of-a-second step fell due at once.
  Far steps now stop at 2 ms a frame (`Animals.FAR_BUDGET_US`); the rest step next frame with their time kept.
  Cloud machine sprinting: "animals" worst 53 ms to 24 ms.
- **Animals drawn far off (asked for by Block):** a new Graphics option, Animal distance (Low 96 m, Medium 128 m, High 160 m; question 3300 on a card), hides animals past it and stops their bodies' animation; they still live and move on the authority.
  The F10 settings rows gained "animal distance 96 m".
- **F10 text:** the start message and the F6 button said "about 25 s"; a run takes about 3 to 5 minutes (up to 120 s waiting for loading, a 20 s sweep, up to 16 settings rows of 11 s).
  They say so now, and each step shows on screen as it starts.

## How it was measured

A throwaway probe (not committed) booted the real game headless on High as a co-op host with a live map and recorded `FrameTimes` with extra marks inside water flow, dams, floating items, the co-op gather and the weather span: 90 s standing, 45 s sprinting at 6.8 m/s, and 120 s in a forced storm (F6 debug weather), on main and on this branch.
The cloud machine is a 4-core CPU with no graphics card, so the numbers compare parts with each other, not with Block's PC.

## Tests

- `tests/smoke_spike_pass.gd` (new step `smoke_spike_pass`): the quick lightning read finds the same tallest block as reading every block, and reads no land no one has filled; water flow looks at a big batch a slice at a time and keeps its fill hour; the floating look finds a stick in the river, it drifts at the next step, a removed stick leaves the list, and the look is paced; beaver dams laid with the land log no edits; a host alone drops what changed; animals past the animal distance aren't drawn, and Low's distance is the shortest.
- Smoke test, 4 shards: 7,806 passed, 0 failed.
- Walk test: High worst 75 ms, Low on 2 threads worst 70 ms, no frame over 100 ms in either.
- Boot test done.

## Not done here

- The low sun's shadow pass (about 15 M triangles a frame against 2 M at noon) and the snow run's GPU time (taken with a second game copy on the same card) are question 3302, suggested as a separate thread.
- A co-op client's spikes when the host's changes arrive (applying them 21 ms, other players' bodies 21 ms, carvings 15 ms in the 01:39 client run) are left for a follow-up.
