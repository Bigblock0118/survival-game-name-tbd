# Block's F10 run as a co-op host, read against the targets (2026-12-22)

Asked for by Block: read the F10 report he took on his PC (RTX 4070, i7-12700F) on High while hosting a co-op world with Kyle, against the hardware targets and his solo runs, and see what co-op adds on the host.
The raw report and the notes on how it was run are in `docs/benchmarks/block-coop/`.
No game code changed.

## In short

- **The average is fine; the stutter is co-op's.** 71.9 FPS on average (Block's solo High run of 2026-12-21: 85.3), but a 1% low of 26.8 FPS (solo 50.9) and frames of 54 to 57 ms.
- **The five slowest frames are one hitch, every 4 seconds.** Each is 54 to 57 ms, and in each about 46 ms is in "every node's `_process`" while every part F10 names adds up to only about 3 ms.
  So about 43 ms a time is spent somewhere F10 doesn't name.
  They are 268 to 328 frames apart (about 4 seconds at this frame rate), five in the 20 s sweep.
- **That hitch is very likely the host's trails check for co-op.** The host checks the shared trails state every 4 s (`NetSync.STATE_EVERY_MS`, "trails": 4000), whether or not it changed and whether or not anyone is connected: it copies the whole state (`Trails.to_save`, a deep copy of every worn column), hashes it, and when it changed compares it key by key with the last copy sent (`StateDelta.diff`) and copies it again.
  That work grows with every column of game trail laid and every column walked, and this world had built 46 regions (Block's solo run: 15).
  `NetSession` is a node of its own whose time F10 doesn't name, which is why the hitch shows only as unnamed `_process` time.
- **Measured here, headless, on a fresh world (this container's 2.1 GHz Xeon):** after standing, the trails state held 1,043 worn columns and the check cost 1.7 ms; after a 60 s sprint, 4,018 columns and 14.9 ms when it changed (5.5 copying, 1.3 hashing, 5.1 comparing, 3.0 copying again), 4.9 ms when it hadn't.
  Every other shared state check cost under 1 ms.
  A world with three times the regions and two players walking would hold several times as many columns, which fits 43 ms on Block's faster processor; that is an estimate, as the report doesn't record the trails state's size.
- **On a slower host it would be a freeze.** Scripts cost about 5 times as much on the ASUS as on Block's PC (`docs/report/2026-12-22-asus-f10-review.md`), so the same world hosted there would stop for something like 200 ms every 4 seconds (estimated, not measured).
- **F10 records nothing about co-op:** not whether the game was a host, a client or alone, not how many players were connected, not the bytes sent, and not the co-op parts of the frame.
  Question 2090 proposes adding them; question 2091 asks how the trails check should stop costing a long frame.
- **The rest of the frame looks like Block's solo High run with more land:** the engine's draw step 8.6 ms (solo 7.9), the game's named scripts about 4 ms (solo 3.3), the graphics card 4.7 ms (solo 4.7).
  The main thread is still the limit, not the card.

## This run beside Block's solo High run

| Run | FPS avg (1% low) | Worst ms | Frame ms | Drawing ms | `_process` ms (worst) | Not named ms | Renderer CPU / GPU ms | Draw calls | Mtris (shadow pass) | Video MB |
|---|---|---|---|---|---|---|---|---|---|---|
| Co-op host, exported build after PR 440, night | 71.9 (26.8) | 64.9 | 13.9 | 8.6 | 5.2 (48.8) | 1.08 | 2.2 / 4.7 | 1,995 | 11.1 (4.6) | 2,154 |
| Solo, `d552935f`, day | 85.3 (50.9) | 50.0 | 11.7 | 7.9 | 3.7 (20.6) | 0.35 | 1.7 / 4.7 | 1,627 | 7.5 | 2,012 |

The solo row is from `docs/report/2026-12-21-block-pc-f10-run.md` (raw report in `docs/benchmarks/block/`).
They are different worlds, builds and times of day, so only large differences mean much.

- Unnamed `_process` time went from 0.35 to 1.08 ms a frame on average, and the worst `_process` frame from 20.6 to 48.8 ms; nothing named grew by anything like that.
- The co-op world kept 2.5 times the chunks in memory (44,182 against 17,432) and had 160,464 entities against 129,573: the host keeps land loaded around both players.
- 11.1 million triangles a frame against 7.5: more land and the moon's shadows (the shadow pass drew 4.6 million triangles at night, about what the sun's does by day).
- The world generation line adds up every region built in the session: 46 regions, 74 s of features and 410,283 generated entities in all, against 15 regions and 23 s solo.

## What co-op adds on the host

Read from `scripts/net/` (no code changed) and measured on a headless world after a 60 s sprint on High (`main` at `eb9b7ab`, this container's processor, about half the speed of Block's per thread):

| Host work | How often | Cost measured here |
|---|---|---|
| Trails check (`NetSync.shared_part("trails")`, hash, `StateDelta.diff`, copy) | every 4 s, whether or not anything changed | 4.9 ms unchanged, 14.9 ms changed, at 4,018 worn columns; grows with them |
| Changes gathered (`NetSync.collect`: 700 entities hashed by the sweep, each player hashed) | 10 a second | 1.5 ms (worst 2.0) |
| Hashing every entity when the first player joins (`NetSync.baseline`) | once per hosting | 219 ms for 130,386 entities |
| Animals checked for changes (`note_animals`) | 15 a second | 0.1 ms |
| Tall grass, dams, work, beams, climate checks | every 0.2 to 1 s | under 1 ms each |

- The changes gathered ten times a second come to about 0.15 ms a frame here, less on Block's PC; with `RemotePlayers` drawing Kyle and ENet's own polling, that fits most of the 0.7 ms rise in unnamed time.
- `NetInterest` also splits a trails change by place for each client (question 1661) when someone is connected; that wasn't measured and adds to the 4 s hitch.
- The once-per-hosting hash of every entity (about 0.1 to 0.2 s on Block's PC with 160,000 entities) is part of what a joining player waits through, beside the world snapshot; it isn't in this report.

## The settings rows

- After the two view distance rows, every row ran 3 to 4 ms a frame slower than "as set" (15.5 to 18.0 ms against 13.2) with about 300 more draw calls, whatever the setting; Block's solo run didn't do that.
  The report can't say why (land around the second player, or the game hour moving on from 01:12 to 02:35, are guesses), so read those rows against each other, not against "as set".
- Within that: view distance is still the biggest lever (160 m: 10.5 ms, 96 m: 9.3 ms, against 13.2), and shadows off saved 0.9 ms on the card and 548 draws.
  The "Shadow cost" line's frame figure (minus 2.28 ms) comes from that drift, not from shadows making the frame faster.

## Against the tiers

- Block's PC is above every tier, so this run judges co-op, not a tier.
- **Optimum (60 FPS on High):** met on average even as a host; the 1% low isn't, and on this PC the 4 s trails hitch is now the biggest cause of it.
- Every host pays the hitch, and it grows with the land the world has covered, so a long-played co-op world on a Recommended or Minimum machine would feel it far more than this PC does (see "In short").
- **Video memory:** 2.15 GB of the card's 12 GB, about the solo figure; no concern.

## Ranked: what would help most

None of these is built here.

1. **Stop the 4 s trails check from costing a long frame** (about 43 ms every 4 s on this PC; question 2091).
   It breaks the "keep every frame short" rule in `CLAUDE.md`, so it needs fixing either way; the question is how.
   Block chose (a) on 2026-12-22: `Trails` notes the columns it changes and the host sends just those; built in PR 472 (`docs/report/2026-12-22-coop-trails-check.md`).
2. **Let F10 see co-op** (question 2090), so the fix can be measured on both PCs and a host's and a client's costs can be told apart.
   Block chose (a) on 2026-12-22: a header line and named co-op parts; built on branch `claude/project-thread-bi63hr-f10coop` (`docs/report/2026-12-22-f10-coop.md`).
3. **Name the build in exported runs** (question 2092), so a run like this one can be matched to its code.
4. **A run as Kyle's client** on the same world would show what a client pays (applying changes, drawing the host); none has been taken.

## Not done

- No run as a client, no solo run on the same world, and nothing walked.
- The trails state's size in Block's world isn't known, so the 43 ms is matched to the trails check by its 4 s spacing, by `NetSession` being unnamed in F10, and by the cost measured here, not measured on Block's world.
