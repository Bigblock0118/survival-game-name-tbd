# The ASUS VivoBook's F10 runs read against the hardware targets (2026-12-22)

Asked for by Block: read the two F10 reports from the ASUS VivoBook M570DD (GeForce GTX 1050 4 GB, Ryzen 5 3500U), the Recommended tier's stand-in, against the hardware targets and against the M8's, Kyle's and Block's runs.
The raw reports and the notes on how they were run are in `docs/benchmarks/block-asus/`.
No game code changed.

## In short

- **Medium meets the Recommended tier's average, just: 31.1 FPS against about 30.**
  It was in a 1600 x 900 window without the debugger; at 1920 x 1080 the card would need about 2 ms more a frame (judged from the render scale row), so about 30 FPS, right at the line.
  On the tier's own cards (a GT 1030 or RX 560, a little slower than this GTX 1050) Medium would fall under 30 as it is.
- **The stutter doesn't meet it.** The 1% low is 13.2 FPS (frames of about 76 ms) and the worst frame 121 ms.
  The single parts with the longest frames were animals (39 ms), floating items and the live map (29 ms), chunk meshes (18 ms), unloading and region checks (17 ms) and water flow (17 ms).
- **On Medium the graphics card is the first limit and the game's scripts are close behind.**
  The card needs 23.5 ms a frame (a ceiling of about 43 FPS) and the main thread's own work about 19 ms (15.8 ms of scripts and 3.5 ms of the renderer's own work); neither waits fully for the other, so together they give 32 ms.
  Shadows are the card's biggest cost: shadows off took Medium from 31 to 41 FPS (6.3 ms less on the card).
- **The High run was taken while land was still loading, so its 17.2 FPS is not a steady High figure.**
  The run came right after Medium in the same session, and switching to High lengthens the view from 160 to 300 m.
  Through most of the sweep new land took 12 ms a frame, chunk meshes 6 ms and `EntityViews` 5.5 ms; on Block's PC on High they were under 0.5 ms together.
  The settings rows near the end of the same sweep, at the same 300 m view, ran at 35 to 39 ms a frame (25 to 29 FPS) with the card at about 28 ms, so a steady High run on this laptop is probably about 25 to 29 FPS, held by the card.
- **That loading broke the shared background budget.** New land, chunk meshes and `EntityViews` used about 24 ms a frame between them, where `FrameBudget` allows them 3 ms a frame on a slow frame (8 ms for the region builder while land ahead isn't ready).
  On this processor the pieces of that work probably run long before they look at the clock; this is what a player on a Recommended-tier processor would feel while walking into new land, and on a preset change.
- **The processor is the slowest of the four machines by far.** It needs 11.7 ms to mesh one chunk on one thread (Block's PC 2.9, Kyle's 6.9, the M8 6.1), all 8 threads mesh only 2.6 times faster than one (Block's and Kyle's PCs 6.6 to 6.7 times), and the game's scripts cost 5 times what they cost on Block's PC on Medium.
  A new world took 86 s to generate (Block's PC 36 s, Kyle's 52 s).
- **Ambient occlusion is cheap on this card:** off saved about 1.8 ms of the card's 27 ms on High (Medium already has it off).
  The frame dropped more than that in the AO row (59 to 53 ms) only because land was loading.
- **View distance 96 m on High "halved the frame" (59 to 32 ms) because it stopped the loading,** not because 300 m is twice as dear to draw here: the engine's draw step was the same (13.4 against 13.1 ms) and the card saved 3 ms.
  On Block's PC, where nothing was loading, 96 m saved 4.6 ms of 11.5 in the draw step.

## The two runs beside the others

| Run | Preset, window | FPS avg (1% low) | Worst ms | Frame ms | Drawing ms | `_process` ms | Renderer CPU / GPU ms | Draw calls | Mtris | Video MB |
|---|---|---|---|---|---|---|---|---|---|---|
| ASUS, no debugger | Medium, 1600 x 900 | 31.1 (13.2) | 121 | 32.2 | 16.3 | 15.8 | 3.5 / 23.5 | 1,124 | 5.7 | 1,167 |
| ASUS, no debugger, land loading | High, 1600 x 900 | 17.2 (8.2) | 129 | 58.1 | 11.3 | 47.0 | 7.1 / 26.8 | 1,407 | 6.5 | 1,530 |
| M8, debugger attached | Medium, 1063 x 598 | 22.7 (10.0) | 117 | 44.1 | 26.3 | 17.5 | 2.3 / 36.0 | 1,255 | 12.9 | 1,179 |
| M8, debugger attached | High, 1559 x 877 | 17.2 (8.3) | 125 | 58.3 | 28.6 | 29.3 | 2.8 / 47.5 | 1,567 | 13.0 | 1,263 |
| Block's PC, `d552935f` | Medium, 2548 x 1067 | 135.1 (73.0) | 33 | 7.4 | 4.2 | 3.2 | 1.2 / 3.5 | 1,252 | 5.8 | 1,517 |
| Block's PC, `d552935f` | High, 2548 x 1067 | 85.3 (50.9) | 50 | 11.7 | 7.9 | 3.7 | 1.7 / 4.7 | 1,627 | 7.5 | 2,012 |
| Kyle's PC, before PRs 410 to 417 | High, 2560 x 1440 | 80.5 (25.9) | 122 | 12.4 | 7.5 | 4.5 | 1.9 / 9.5 | 2,049 | 5.6 | 1,593 |

The M8 rows are from PR 431 (`docs/report/2026-12-22-m8-f10-review.md`, raw reports in `docs/benchmarks/block-m8/`); Block's PC rows from `docs/report/2026-12-21-block-pc-f10-run.md`; Kyle's from `docs/report/2026-12-21-kyle-f10-review.md`.

- On Block's and Kyle's PCs the main thread is the limit; on the M8 the graphics card is, by a long way; on the ASUS both are close, the card a little ahead on Medium.
- The M8's High run, like this one, followed its Medium run, and also showed new land at about 10 ms a frame; the debugger makes that hard to read there, but it looks like the same loading.
- The ASUS card's shadow pass drew far fewer triangles than the M8's (about 0.9 million on Medium and 1.8 million on High, against about 8 million), yet still cost 6 ms; the sun's height in each run isn't known (question 1911).

## The processor, part by part (Medium, ms a frame, average / worst frame)

| Part | ASUS | Block's PC | ASUS ÷ Block's PC (average) |
|---|---|---|---|
| every node's `_process` | 15.83 / 60.8 | 3.16 / 16.1 | 5.0 |
| animals (52 here, 65 on Block's PC) | 3.95 / 39.4 | 0.50 / 5.5 | 7.9 |
| tall grass | 2.61 / 10.1 | 0.15 / 4.4 | 17 |
| HUD text | 1.10 / 7.1 | 0.38 / 1.5 | 2.9 |
| weather, snow and ice | 1.05 / 10.5 | 0.25 / 1.6 | 4.2 |
| floating items, live map | 0.98 / 29.2 | 0.09 / 5.2 | 11 |
| trees and things (`EntityViews`) | 0.96 / 3.8 | 0.44 / 0.8 | 2.2 |
| animal sounds | 0.58 / 9.4 | 0.07 / 2.3 | 8 |
| ambient sound | 0.52 / 7.3 | 0.09 / 1.1 | 5.8 |
| unloading, region checks | 0.04 / 17.0 | 0.00 / 4.0 | |
| water flow, dams, mining | 0.07 / 16.7 | 0.02 / 5.8 | |

- Animals are the biggest steady script cost on this processor (4 ms on Medium, 7.9 ms on High with 58 animals) and give the longest single-part frames (36 to 39 ms).
  They cost about 8 times what they do on Block's PC, more than the 5 times of the scripts as a whole.
- Tall grass costs 17 times as much as on Block's PC.
  F10 turns the camera all the way through its sweep, and `TallGrassView` works out the levels it shows again whenever the camera turns, so this is mostly the cost of turning; a player turning often would pay it too.
- Floating items and the live map, animal sounds and ambient sound also cost more than the processor gap alone explains; nothing in the report says why.
- One chunk remeshed after a small edit took 22 ms on one thread (worst 42 to 69 ms; Block's PC 8.9, Kyle's 13.0).
- The "drawing" part's worst frames (278 ms on Medium, 253 ms on High) are far above the sweep's worst frame (121 and 129 ms), so they probably come from the settings rows that change shaders, not from play.

## Every setting, one at a time (ms a frame)

| Setting changed | Medium frame | Medium GPU | High frame | High GPU | High scripts (frame less drawing) |
|---|---|---|---|---|---|
| as set | 31.2 | 23.6 | 58.6 | 27.3 | 45 |
| view distance 160 m | already 160 m | | 45.5 | 25.4 | 34 |
| view distance 96 m | 29.6 | 22.6 | 32.1 | 24.3 | 19 |
| shadows off | 24.5 | 17.3 | 58.0 | 21.3 | 49 |
| shadow distance 60 m | already 60 m | | 42.1 | 27.6 | 32 |
| firelight shadows off | already off | | 44.1 | 27.8 | 34 |
| ambient occlusion off | already off | | 53.0 | 25.5 | 35 |
| anti-aliasing off | 31.4 | 22.7 | 37.9 | 25.3 | 23 |
| render scale 75% | 28.6 | 21.4 | 32.3 | 24.9 | 15 |
| bloom off | 29.6 | 22.6 | 37.5 | 27.4 | 22 |
| tree detail 30 m | 29.0 | 22.1 | 38.7 | 27.1 | 21 |
| grass distance 70 m | 31.2 | 23.8 | 39.5 | 28.5 | 22 |
| grass distance 46 m | 30.9 | 23.6 | 35.3 | 28.3 | 11 |
| grass distance 24 m | 30.0 | 23.1 | 34.8 | 27.7 | 11 |

- The rows are in the order F10 runs them.
  On High the scripts' share falls from about 45 ms to about 11 ms down the table whatever the setting, which is the land finishing loading; read the High frame column as noise from that, and the High GPU column as the setting's own cost.
- On the card, the savings on High were: shadows off 6 ms, view distance 96 m 3 ms, render scale 75% 2.4 ms, anti-aliasing off 2 ms, ambient occlusion off 1.8 ms; shadow distance 60 m, firelight shadows, bloom, tree detail and grass distance saved nothing.
- On Medium: shadows off 6.3 ms, render scale 75% 2.2 ms, tree detail 30 m 1.5 ms, view distance 96 m and bloom off 1 ms each; anti-aliasing and grass distance under 1 ms.

## Ranked: what would help most on this machine

Most saving first, by what this run measured.
None of them is built here.

### Medium (the Recommended tier's preset)

1. **Cut the shadow pass** (up to 6.3 ms on the card; shadows fully off was 31 to 41 FPS).
   Option (a) of question 1910 keeps the shadows near the player and stops far things casting into the sun's map, so it would save part of that; how much needs measuring.
   Questions 1910 and 1851 already ask this; one answer covers all three machines.
2. **Make animals cheaper** (about 4 ms a frame on Medium and 8 ms on High, and frames of up to 39 ms on their own).
   Far and calm animals already step only ten times a second, so the cost is somewhere F10 doesn't split yet (near animals, senses, spawning or herds).
   Splitting that line and measuring here comes first; a time budget for animal steps would then cap the long frames; question 1920.
3. **See which parts line up in the slow frames** (the 1% low of 76 ms).
   Question 1850 (F10 prints its worst frames whole) is what tells whether the 76 ms frames are animals, floating items, water flow or several at once.
4. **Look into tall grass while turning** (2.6 ms, 17 times Block's PC) **and floating items and the live map** (1 ms, 11 times, frames of 29 ms).
   These cost more than the processor gap explains, so there is likely work to save without changing the picture; no choice is needed to look.
5. **Settings a player can already change** each saved 1 to 2 ms on the card: render scale 75%, tree detail 30 m, bloom off, view distance 96 m.

### High (and walking into new land on any preset)

1. **Make the background budget hold on a slow processor** (about 24 ms a frame while land loads, against 3 to 8 ms allowed).
   New land alone used 12 ms a frame on average and 25.6 ms at worst, more than the region builder's 8 ms.
   The rule is already in `CLAUDE.md` (check the clock inside the loop, not only between big pieces), so this is a fix, not a choice: find which pieces overrun on this processor and cut them smaller.
   Expected: the frame while land loads drops from about 58 ms towards the steady 35 to 39 ms, and the walk test on Low with 2 threads gains room.
2. **Rerun High after standing still on it for two minutes**, so the steady High figure is measured, not estimated; question 1921 asks whether F10 should wait for loading by itself.
3. **Shadows** (6 ms on the card), as Medium's item 1.
4. **Animals** (7.9 ms a frame on High), as Medium's item 2.
5. **View distance, render scale, anti-aliasing and ambient occlusion** saved 3, 2.4, 2 and 1.8 ms on the card; ambient occlusion is not a big cost on this card.

## Against the tiers

- **Recommended (about 30 FPS on Medium):** met on average in a 1600 x 900 window, about at the line at 1080p, and likely just under on the tier's own cards; the 1% low (13 FPS) is not met.
  Item 1 of the Medium list (shadows) is what brings the average clearly over; items 2 and 3 are what the 1% low needs.
- **Minimum (about 25 FPS on Low):** not run on this laptop, and it isn't the Minimum stand-in.
  From the Medium rows, Low (no shadows, 96 m, 75% render scale, no anti-aliasing or bloom, grass to 24 m, trees to 30 m) should leave the card at roughly 12 to 16 ms, so the processor would decide: about 16 to 20 ms of its own work, so likely 40 FPS or more here (an estimate, not measured).
  A 2nd generation i3 is slower per thread than this Ryzen, so the processor work above (animals, the background budget) matters most for the Minimum tier too.
- **Optimum (60 FPS on High):** not this machine's tier; steady High here is probably 25 to 29 FPS.
- **Memory:** about 0.9 to 1.1 GB for the game and 1.2 to 1.5 GB of the card's 4 GB: no concern.

## Not done

- No steady High run (the land was still loading) and no Low run.
- No walk: the sweep only turns the camera, so the hitches of walking into new land on this processor are inferred from the High run's loading, not measured.
- Which parts make up the 1% low frames can't be told from the report (question 1850).
