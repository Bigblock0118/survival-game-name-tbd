# Hardware targets

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for what the game should run on here.

## Decided

- **The game should reach the people who play Minecraft mods and Vintage Story (Block, 2026-12-21).**
  "Ideally this game should be available to anyone playing Minecraft mods and Vintage Story."
- **Three hardware tiers, matching Vintage Story's published system requirements (decided by Block, 2026-12-21).**
  Block gave Vintage Story's own tiers as the bar to match; they are targets, not specs measured for this game yet.

  | Tier | Frame rate and settings | OS | CPU | RAM | Disk | Graphics |
  |---|---|---|---|---|---|---|
  | Minimum | about 25 FPS on Low, no mods | Windows 10+, macOS 13+ or Linux, 64 bit | 2nd generation Core i3 or i5, 2 threads or more | 8 GB | 3 GB HDD | a card from 2012 on with Vulkan (GTX 600 or Radeon HD 7000 class; Vulkan-less cards such as the GT 440 are not in the tier, Block, 2026-12-21, question 1610), or integrated graphics from 2016 on (HD 620, Radeon R5) |
  | Recommended | about 30 FPS on Medium | as above | 4th generation Core i5 or i7 (2 cores, 4 threads) or any Ryzen | 16 GB | 6 GB SSD | dedicated graphics from 2017 on, such as GT 1030 or RX 560 |
  | Optimum | 60 FPS or more on High, fewer than 20 mods | as above | 7th generation Core i5 or i7 (4 cores, 8 threads) or any Ryzen | 16 GB | 10 GB SSD | stronger cards from 2017 on, such as GTX 1070 |

- **These tiers replace the old "Minimum spec: an RTX 2060 with 16 GB RAM" line in `ROADMAP.md` and `CLAUDE.md` (Block, 2026-12-21).**
  Block's earlier performance target from the same day (an RTX 2060 class card on Medium to High, Kyle's PC as the measure) still stands: a GTX 1070 is close to an RTX 2060, so it now reads as the Optimum tier, and Kyle's runs are the measure for that tier.
- **Integrated graphics (Block, 2026-12-22, on cards; from the GMKtec M8's F10 runs, `docs/report/2026-12-22-m8-f10-review.md`):**
  ground and models well past the shadow distance stop casting into the sun's shadow map, on every preset, so nearby shadows look the same and only long low-sun shadows from far away go (question 1910);
  the F10 report prints the game hour, the sun's height and what the shadow pass costs (question 1911);
  on the first start, a computer with an integrated graphics card starts on Low and any other on Medium, and the player can still change it (question 1912).
  The F10 lines (1911) and Low on integrated graphics (1912) are built (PRs 440 and 445); the far shadow cut (1910) was built and measured but saves almost nothing once it keeps the shadows near the player right, so it is not merged (question 1950, below).
- "Mods" in the tiers is Vintage Story's wording; this game has no mod support, and none is planned yet.

## Status (2026-12-21, main `a939800`)

Measured in the cloud (4-core 2.1 GHz Xeon, no graphics card): see the report, `docs/report/2026-12-21-hardware-targets.md`.

- **Graphics, Minimum tier:** the game uses Godot's Forward+ renderer, which needs Vulkan 1.0, Direct3D 12 (feature level 12_0) or Metal 3.
  An HD 620, a Radeon R5 (Kaveri), a GT 1030, an RX 560 and a GTX 1070 all have Vulkan; a GT 440 (2010, Fermi) has none of the three.
  On such a card Godot falls back to its Compatibility renderer (OpenGL 3.3) by itself (`rendering/rendering_device/fallback_to_opengl3`, on by default).
  The game starts and draws in the Compatibility renderer here (software OpenGL), with one warning (rain splashes use particle sub-emitters, which it lacks); its picture is lighter than Forward+, it has no ambient occlusion, and it made about three times the draws at the same spot.
  Nobody has played it that way; Block (2026-12-21, question 1610) chose not to support it: the Minimum tier names cards with Vulkan, so the Compatibility fallback stays as Godot does it, untested.
- **Processor:** the game's own scripts cost the same on Low as on Medium (they don't follow the preset), about 15 to 20 ms a frame standing and 19 to 25 ms walking, before any drawing.
  Limiting the game to 2 threads changed little.
  The biggest part is `EntityViews` (trees and tiles), 5 to 6 ms a frame while walking and still about 13 ms a frame 20 s after stopping.
  A 2nd generation i3 is roughly as fast per thread as this machine, so the Minimum tier's 40 ms frame (25 FPS) leaves only about 10 to 25 ms for drawing; questions 1612 and 1614.
- **Memory:** about 2.4 to 2.5 GB used after loading and a 300 m walk, on Low or Medium, plus about 0.7 to 0.8 GB of video memory at Low.
  It grows about 60 MB for every 512 m region visited and is never freed (questions 1602 and 1615), which an 8 GB machine with integrated graphics (sharing that memory) will feel on long trips.
- **Video memory, Optimum tier (Kyle's 6 GB card; asked for by Block, 2026-12-21):** the video memory pass (`docs/report/2026-12-21-video-memory.md`) drew pack tree trunk steps from one mesh and packed the voxel meshes, 357 to 186 MB of mesh buffers on High (1,397 to 1,226 MB in all, lavapipe at 1900 x 1070); with PR 383's far-view pictures about 380 MB less in all.
  The F10 report now splits video memory by kind.
  Left: 4x MSAA on High at 1440p stays, and the Anti-aliasing option can drop it on a 6 GB card, until Kyle's next F10 run (question 1680); pack tree textures are compressed with high-quality BPTC after Block saw close-up pictures, about 46 MB down to about 12 MB (question 1681; decided by Block, 2026-12-22; branch `claude/project-thread-gdkn74`); merged models stay on the card unless a 6 GB card still runs short after those two (question 1682); ground chunk meshes (question 1550). All three decided by Block, 2026-12-21.
- **Disk:** the project is about 200 MB; nothing near the 3 GB limit yet.
  A Windows build is made by CI on every pull request and push to main and runs on Block's PC (see "Builds and CI checks" below); macOS and Linux builds wait (question 1616).
- **Recommended tier, first measure (ASUS VivoBook, GTX 1050, Ryzen 5 3500U, 2026-12-22 01:19 to 01:31 UTC, a `main` after PR 417, no debugger, 1600 x 900 window):** Medium 31.1 FPS on average, so the tier's 30 FPS is just met in that window and about at the line at 1080p, but the 1% low is 13.2 FPS and the worst frame 121 ms.
  The graphics card is the first limit on Medium (23.5 ms a frame, 6.3 ms of it shadows) with the game's scripts close behind (15.8 ms, 5 times Block's PC; animals 4 ms and up to 39 ms in one frame).
  The High run (17.2 FPS) was taken while land for the 300 m view was still loading after the switch from Medium, which used about 24 ms a frame against `FrameBudget`'s 3 to 8 ms; steady High there is probably 25 to 29 FPS.
  See `docs/report/2026-12-22-asus-f10-review.md` and questions 1920 and 1921.
  Decided by Block (2026-12-22, questions 1920 and 1921), first draft on main: F10 splits its "animals" line into parts (senses, near steps, far steps, spawning, herds and predators), to be run on the ASUS before animal behaviour changes; and F10 waits for loading land to go idle for a few seconds (at most two minutes) before its sweep, prints how long it waited, and prints the build's commit.
  F10's camp people and fighters are one "people" part with both under it, out of the "curing, fire spread, trails" line; the camps' own line was never printed before (Block asked for the fix, 2026-12-29).
- **Optimum tier, first measure (Kyle's PC, High, 2560 x 1440, 2026-12-21 21:46 UTC, before PRs 410, 411, 416 and 417):** 80.5 FPS on average, but a 1% low of 25.9 FPS and a worst frame of 122 ms; 2,049 draws, 5.6 M triangles, 1.6 GB of video memory of 6 GB.
  The frame was held by the main thread (12.4 ms, 7.5 of it the engine's draw step), not the graphics card (9.5 ms).
  So the average meets the tier and the stutter does not; see `docs/report/2026-12-21-kyle-f10-review.md` and questions 1850 and 1851.
  F10 lists its five slowest frames with every part's time in each (question 1850, decided by Block, 2026-12-22; first draft on main).
  The shadow pass's draws on High wait for an F10 run on today's `main` before anything is cut (question 1851, decided by Block, 2026-12-22).
- **A co-op host, first measure (Block's PC hosting Kyle, High, 2026-12-22 06:45 UTC, an exported build after PR 440, night):** 71.9 FPS on average, but a 1% low of 26.8 FPS (Block's solo High run: 50.9), from a hitch of about 43 ms every 4 seconds that F10 doesn't name.
  It is very likely the host's trails check for co-op (`NetSync`, every 4 s, a whole copy, hash and comparison of the trails state, which grows with the land covered; measured at 5 to 15 ms for 4,018 worn columns on a slower processor).
  F10 records nothing about co-op yet; see `docs/report/2026-12-22-coop-host-f10-review.md` and questions 2090 to 2092.
  Decided by Block (2026-12-22, question 2091) and built in PR 472: `Trails` notes which columns it changes as it changes them, and the host sends just those, with no whole copy, hash or comparison of the trails state.
  Also decided (question 2090) and built on main: F10 prints a co-op line (solo, host or client; players connected; round trip; kilobytes a second each way) and names co-op's parts in its frame breakdown (`CoopBench`).
  An exported build names its commit in the F10 report: CI's Windows export writes `scripts/update/build_commit.txt`, read by `BuildInfo` when there is no clone (decided by Block, 2026-12-22, question 2092; first draft on main (pull request 648)).
- **Between Minimum and Recommended, first measure (GMKtec M8, Radeon 660M, 2026-12-22 00:24 to 00:39 UTC, a `main` after PR 417, debugger attached, small windows):** Medium 22.7 FPS and High 17.2 FPS, held by the graphics card (36 and 47.5 ms a frame), not by the processor.
  The shadow pass is half of the card's work (about 8 million triangles); shadows off took Medium to 30.9 FPS, and the Shadow distance option saved nothing.
  So Medium misses the Recommended tier's 30 FPS on a card of about that tier's class; see `docs/report/2026-12-22-m8-f10-review.md` and questions 1910 to 1912 (answered by Block, 2026-12-22; 1911 and 1912 are on main, pull requests 440 and 445; 1910's shadow cut is built on a branch and not merged, question 1950).
- **Snow and a low sun on the graphics card (Block's F10 runs on `main` 4a48370, 2026-12-23; thread "Cut snow and low-sun GPU cost"):** snow costs nothing measurable on lavapipe (the 15 ms snowy night was a second game copy sharing the card); a light with no brightness no longer draws a shadow pass, and the drops' ground map is drawn only while rain or snow falls (both the same picture; first draft on main (pull request 570), report `docs/report/2026-12-23-snow-low-sun-gpu.md`).
  A sun within a few degrees of the horizon about doubles the shadow pass's time by filling the shadow map, not by triangles; below 5° the light now casts its shadows in one split instead of two (decided by Block, question 3310, 2026-12-23; same pull request).
  Measured on one game copy on Block's PC (question 3322, `docs/report/2026-12-23-low-sun-snow-measure.md`): snow costs nothing on the card, shadows cost about 1.3 ms a frame in the open and 2.4 ms in thick forest, and the sun's height changes little now; his 15.5 M sunset was thick forest with two splits.
  In thick forest the close-up pack trees are most of the shadow pass because each model's MultiMesh is drawn whole; each tree is now drawn on its own, and plants and ground items per 16 m square (decided by Block, question 3500; first draft on main, pull request 613), and lighter voxel stones and plants are question 3501.
- **Not measured:** real frame rates on the Minimum tier's cards, Low on the M8, any run on the M8 without the debugger, and Medium or Low on Kyle's; only Block's and Kyle's F10 runs can measure them (see "Test machines").

## Built: the Low preset trims (2026-12-21)

Block answered questions 1611 to 1614 and 903 on cards (2026-12-21); built on `claude/project-thread-ll9tns`, report `docs/report/2026-12-21-low-preset-trims.md`.

- **Tall grass on Low (1611):** Low draws grass to 24 m, and the Grass distance option has an Off step.
- **Trees on Low (1612):** a new Graphics option, Tree detail distance (30, 45 or 60 m); Low hands built trees to their far view at 30 m, Medium and High keep 60 m.
- **Animals past 30 m (1613):** drawn as one joined mesh on every preset, the same picture.
- **`EntityViews` standing still (1614):** found and fixed; it was about 10 ms a frame for 20 s after a long walk and is 0.4 ms now.
- **Frame target (903):** a Graphics option for the frame rate background work fills up to, 60 fps unless changed.
- Not measured yet: real frame rates on Block's K10 and VivoBook, which is what tells whether Low reaches 25 FPS on the Minimum tier.
- Decided by Block (2026-12-21): Tree detail distance stays a Graphics option as built (question 1710); far bedded animals keep the standing joined mesh (question 1713).
- Built (decided by Block, 2026-12-21; branch `claude/project-thread-gdkn74`, report `docs/report/2026-12-22-grass-ground-animal-answers.md`): on Low the near grass is drawn whole only to about 6 m and at half detail to about 12 m, a new Graphics option "Full grass detail to" (6 or 12 m), cutting Low's grass triangles in a view by 33 to 39 % (question 1711); a far animal's parts that differ only by colour share one surface, their colours on the vertices, so a far animal is 3 surfaces (a goose was 10) with the picture the same (question 1712).

## Built: the F10 report's additions (2026-12-22)

Block answered questions 1850, 1911, 1920 and 1921 on cards (2026-12-22); built on `claude/project-thread-7tsbfp`, design in `docs/design/benchmark.md`, report `docs/report/2026-12-22-f10-report-additions.md`.

- **F10 waits for loading (1921):** new land, chunk meshes and tree tiles idle for 3 s, 2 minutes at most, and the report says how long it waited; it also prints the build's commit when run from a git clone.
- **Game hour, sun height and shadow cost (1911):** printed at the start and end of the sweep; the shadow pass's own draws and triangles for the sweep and every settings row, and the cost of shadows (as set minus shadows off).
- **The five slowest frames whole (1850):** every part's time in each.
- **The animals line in parts (1920):** spawning, near steps, far and calm steps, and inside the steps senses, herds, wolves and predators; the next step is an F10 run on the ASUS, then Block chooses how to make animals cheaper.
- The report also says whether the graphics card is integrated (for question 1912).
- Question 1851 (shadow draws on High) still waits for an F10 run on today's `main`, as Block chose; nothing in this branch changes what is drawn.

## Built: Low on integrated graphics (2026-12-22)

- **A new player on integrated graphics starts on Low (Block, question 1912, 2026-12-22); any other card starts on Medium as before.**
  Built on `claude/project-thread-7tsbfp-low-igpu` (`GameSettings.first_preset`); a preset the player has saved is kept, and F2 and the options menu change it as before.
  Godot names the card's kind; a software renderer, a virtual card or one it can't name starts on Medium.

## Tried: far things cast no sun shadow (2026-12-22, question 1910)

- Built on `claude/project-thread-7tsbfp-shadows` (`ShadowReach`, not merged): ground, pieces and tree batches further than the shadow distance plus 32 m go on a visual layer the sun's shadows leave out.
- Measured on lavapipe (`docs/report/2026-12-22-far-shadows.md`): cutting everything past the reach took 6 to 35 % of the shadow pass's draws but only 0.5 to 13 % of its triangles, and on High a 7 a.m. sun lost a far hill's shadow on ground about 30 m from the player.
  Keeping things toward the sun casting while their shadow can reach the player's area put that shadow back, and then the cut saved 0 to 6 % of the shadow draws and under 1 % of the triangles, while the split tree batches added up to 28 camera draws.
- Godot already leaves out casters that can't shadow what the shadow map covers; what it still draws is mostly toward the sun, and at a low sun those shadows are real.
- Decided by Block (2026-12-22, question 1950): wait for the M8's F10 run on `main` (its new "Shadow cost" and sun height lines) before choosing the next shadow change; the cut stays unmerged.

## Built: the loading pass (2026-12-24)

Asked for by Kyle (2026-12-24: "big performance patch", "also work on the world loading faster"); first draft on main (pull request 725); report `docs/report/2026-12-24-loading-pass.md`.
Measured first on `main` 3eb80bdb (4-core cloud machine, no graphics card): a sprint and flights at 14 and 35 m/s had no long stop left after pull requests 644 and 662, so the pass went to loading, where a new world took 42 s and a save 2 km from the start 86 s.

- **A region's plants are placed about three times faster (2.2 s to 0.7 s a region), the same plants in the same places** (`GenPlacement._cell_clumps`; the generation fingerprint is unchanged, no save change).
  It was two thirds of the main thread's part of making a region, so land ahead of a moving player is made sooner too.
- **Only the land the first view draws is made behind the loading screen** (`WorldStart.start_reach`, the view distance + 48 m; question 93302): four regions at the first map's start where it was eight, the rest in the background.
- **A world about to load a save makes the land where its player stands**, not round the start first (`SaveSystem.peek_player_pos`).
- **The voxel item models are built on every worker thread** (`VoxelItems.prewarm`), the same meshes.
- Next step: Kyle's PC (a load timed on his processor, and an F10 run for the graphics card's side: triangles, draws and video memory were not measured here).
- A load makes only the land round the saved spot; a save's changes in far land not made yet wait for it, and that land is made in the background after the load (decided by Kyle, 2026-12-24, question 93301; first draft on main (pull request 725)).
- Models built behind the loading screen are kept in a ZSTD-compressed file in the user folder between runs, named by a hash of the model files and the builder (decided by Block, 2026-12-27, question 93303 (a)); first draft on main (pull request 1123; `ModelCache`, `46.84 MB` on disk, `EntityViews.prewarm_models()` `10.1 s` cold / `~8.9 s` build-only vs `5.4 s` warm on an i7-12700F, 20 threads).
- Not part of this pass: the wildwood's far tree pictures (uncompressed, no mipmaps; its own thread), far views of built trees, a node each for far logs, stumps, fires and traps (question 1122).

## First draft on main: the land loading pass (2026-12-28)

Asked for by Kyle (2026-12-28: "making chunk of land load faster"); first draft on main (pull request 1090); report `docs/report/2026-12-28-land-loading.md`.
Measured first on `main` f9a6631a0 (4-core cloud machine, no graphics card, held to 60 frames a second): on High, land came in at about 18 chunk columns a second, half of what a flight at 14 m/s uncovers, and the worker threads stood idle most of the time.

- **A chunk column's blocks are filled about nine times faster, the same blocks** (the granite under the beds in runs and whole chunks; the generation fingerprint is unchanged, no save change).
- **The chunk mesher keeps its share of the worker threads busy**: lanes that go straight on to the next chunk, at high priority (the engine ran its low priority tasks on one thread of four), with finished meshes uploaded before the next are sent.
- **New land goes first**: ahead of chunks meshed again for their ground group, and not held up behind columns whose region is still being made; a player's edit goes ahead of both.
- Flying at 14 m/s on High there, the nearest land not drawn yet was about 290 m off where it had been about 180 m (the view is 300 m), and after a longer view was chosen its land was in after about 19 s where it took 49 s.
- Next step: Kyle's PC, where the graphics card draws too (a flight and a jump on High, and an F10 run), since nothing here measured drawing.
- Not part of this pass: making a region's own data and entities faster (land waits on its region when flying far; `docs/design/regions-on-demand.md`), and meshing a chunk only once when it comes in at the view's edge (it is meshed again for its ground group when that joins, 95 KB of arrays a chunk being too much to keep).

## First draft on main (pull request 1309): the speed audit, first slice (2026-12-29)

Block pasted an outside audit of drawing and processor costs and asked for it next in line (Block, 2026-12-28 and 2026-12-29).
Its claims were checked against the code first; this slice takes what held up and looks the same.

- **Water** (`water.gdshader`): each noise is read only where its result can show (foam and white caps far off, the bank line away from a bank, fast-water streaks in still water), and the ice sums are skipped when `SnowView` says there is no ice (`ice_any`).
  The picture is the same: old and new shader drawn in the same frame differ in no pixel over five views (one pixel by 1/255 with ice on).
  In the software renderer a frame of open water costs about 5 to 20 % less; a real graphics card is not measured yet.
- **Screen text:** the hints, goals, start step card and unlock lines are worked out 5 times a second, on the frame after the meters, not every frame; they can show 0.2 s later. Headless in the cloud a frame's text update went from 0.39 ms to 0.12 ms off that beat.
- **Low preset memory:** a view of 96 m or less keeps land to 256 m, not 384 m. A 150 s sprint into new land on Low, headless in the cloud: 2,399 MB against 2,536 MB static (peak 2,459 against 2,564), and no frame over 100 ms either way.
- **Medium shadows:** the sun's shadow map is 2048 for a shadow distance up to 60 m (Medium), 4096 above it (High), and a square of items or plants all under 25 cm as drawn casts no sun shadow (`ShadowCasting`). In the cloud's software renderer, before and after pictures of a camp at noon and evening differ no more than two shots with the same settings, and a view has about 10 to 13 % fewer draws. Block saw the pictures and said to use the new shadows (Block, 2026-12-29).
- **Not built, with why:** restoring LODs and shadow meshes (no drawn model goes through the code that drops them, and the fading shaders can't use shadow meshes); FSR by default (decided, question 82401: the player chooses); remeshing off the main thread (already there; the F10 line measures one thread on purpose); merging flat faces (about 12 % on real land, and it breaks the sea's waves); a shortcut in the block shader (about 70 % of land, and branches there have reset Kyle's card's driver before); Rust or C++ (GDScript only). Trees are pull request 1158's.
- **Later, each with its own preview:** lighter models for the heavy placed props; an FXAA option.

## Test machines

The machines Block has, and the tier each one stands for:

- **GMKtec K10 (Intel Iris Xe, i9-13900HK, 32 GB):** the Minimum tier's integrated graphics, but Iris Xe is about twice an HD 620, so run Low at 1280 x 720 or with render scale 50 to stand in for an HD 620.
- **ASUS VivoBook M570DD (GTX 1050 4 GB, Ryzen 5 3500U, 4 cores 8 threads):** the Recommended tier (a little faster than a GT 1030 or RX 560); run Medium.
  First runs (Medium and High, no debugger) in `docs/benchmarks/block-asus/`; after changing preset, stand still on the new one for two minutes before F10, so land for the new view distance has finished loading.
- **GMKtec M8 (Radeon 660M, Ryzen 5 PRO 6650H, 16 GB):** between the Minimum and Recommended tiers; run Low and Medium.
  First runs (Medium and High, debugger attached) in `docs/benchmarks/block-m8/`; run it with `run_without_debugger.bat` so the processor's share is real.
- **Kyle's PC (RX 5600 XT 6 GB, Ryzen 7 5800X3D, 2560 x 1440):** the Optimum tier; run High.
- **Block's PC (RTX 4070, i7-12700F):** above every tier; useful for comparing builds, not for judging a tier.
  A thread on it can run F10 itself through Remote Control (first done 2026-12-21, asked for by Block; steps in `docs/benchmarks/block/README.md`, results in `docs/report/2026-12-21-block-pc-f10-run.md`: 85 FPS on High and 135 on Medium at `d552935f`).
  Block's folder was tidied on 2026-12-21 (asked for by Block): the Godot exes are now in `<engine folder>\engine\`, and the pc-run clone and Git did not move; `<engine folder>\README.txt` maps the folder.

Each F10 run is done after standing still for a minute, so new land has finished loading.

## Builds and CI checks (built 2026-12-21, branch `claude/project-thread-sepm5i`)

- **Windows build (Block, question 1616: Windows only for now; macOS and Linux wait).**
  `export_presets.cfg` has one preset, "Windows Desktop" (x86_64, the `.pck` beside the `.exe`, no console window, no signing, no resource editing), and `.github/workflows/export-windows.yml` exports it on every pull request and every push to main and keeps `StoneAndEmbers-windows.zip` as a build artifact for 14 days.
  The job fails if the export logs an error, if the `.exe` is under 50 MB or the `.pck` under 100 MB (today about 105 MB and 208 MB), if `data/items.json`, `data/blocks.json` or `assets/models/voxel_items.json` is missing, or if `tests/`, `tools/` or `docs/` went into the export.
  Data the game reads with `FileAccess` is not a resource, so `include_filter` names `*.json` and `*.txt`; tests, tools, docs and scripts for the art tools are in `exclude_filter`.
  **Runs on Windows (Block, 2026-12-22):** the CI build of main (2026-12-22), downloaded and unzipped, starts and plays on Block's PC (RTX 4070); his F10 runs from it, without the debugger, gave 91.6 FPS on High and 124.4 FPS on Medium (question 1720).
  Which graphics path it picked (Direct3D 12 or Vulkan) was not recorded.
  `project.godot` asks for Direct3D 12 on Windows; the export has no Direct3D 12 helper libraries beside the `.exe`, so what Godot does on a PC without them (it may use Vulkan instead, `fallback_to_vulkan`) is the first thing to look at when Block or Kyle tries it; question 1720.
  Decided by Block (2026-12-21, question 1720): Block or Kyle runs the CI build once on a Windows PC and says what happens; if it does not start, Windows is set to Vulkan or the helper libraries are added.
  **Direct3D 12 crash, fixed on main (pull request 738, 2026-12-24):** a playtest build of main at 27415866 closed as soon as a world drew on Block's PC, and so did main run from the project, both on Direct3D 12 (Godot's fatal `MAX_SUBRESOURCES` check); with `--rendering-driver vulkan` it played.
  The cause was one texture array of 600 layers x 7 mip levels, over Direct3D 12's 4096; pull request 738 splits it into a block array and an entity array and adds a smoke check, and Windows stays on Direct3D 12.
  **Entity textures in pages, first draft on main (pull request 819, 2026-12-24; asked for by Kyle through Block):** with every open pull request merged the entity array would have reached 643 layers (4,501 layers x mip levels) and crashed again, so it is cut into pages of 512 layers, three of them, room for 1,536 (`docs/report/2026-12-24-entity-texture-pages.md`); whether every system should share one set of pages is question 81900.
  Every system shares one set of entity texture pages built once per session in `BlockTextures` and dropped by `tests/exit_cleanup.gd` (decided by Block, 2026-12-27, question 81900 (a); first draft on main (pull request 1122), `tests/smoke_entity_texture_pages.gd`).
  The build stays a CI artifact for now (question 1721) and stays two files, the `.exe` and the `.pck`, in one zip (question 1722); both decided by Block, 2026-12-21.
- **Update button (asked for by Kyle, 2026-12-22; first draft on main (pull request 480); `docs/design/updates.md`).**
  The start screen has an Update button: a copy run from its project files through the playtest launcher (`tools/playtest/play_game.bat`) downloads Block's newest main from GitHub and installs it on restart, warning when old worlds won't load and that co-op needs the same version; a git clone is told to `git pull`.
  Exported builds for friends update from an unlisted link that only the game knows, and a build goes out only when Block chooses, not on every merge (decided by Kyle, 2026-12-22); the link is never in the public repository.
  Tried on Kyle's PC (2026-12-22): a source copy updated itself to main and restarted in about a minute.
  The button is for the developers' own use, Block's and Kyle's (Block, 2026-12-23): a git clone on `main` pulls the newest main itself and restarts, importing first, and a copy that can't update itself leaves the button out (first draft on main, pull request 517); on any other branch it never moves the clone (decided by Block, 2026-12-23, question 2440).
  The game's side is built; Block chose (question 2150, 2026-12-23) a "Publish build" workflow that only he starts by hand, uploading to a storage bucket under a long random path, with the keys and link in repository secrets; not built yet, so until it is, exported builds say they can't update themselves.
  The start screen checks for an update by itself, in every copy that can update (decided by Block, 2026-12-23, questions 2151 and 2441).
  The playtest launcher (`tools/playtest/play_game.bat`) stays in the repository, and testers who run from source are pointed at it (decided by Block, 2026-12-23, question 2152).
  Launcher copies follow `main`, so every merge reaches them (decided by Block, 2026-12-23, question 2153).
  Changed by Block (2026-12-26, on a card): launcher copies install only the signed playtest builds he publishes, and every update a launcher copy or published build installs must be signed with the game's update key; the launcher checks Godot's download against Godot's own SHA-512 (first draft on main (pull request 894)).
  How Block pushes an update out is in `docs/design/updates.md` ("How to push an update").
- **Walk check on Low with 2 threads (Block, question 1617).**
  `tests/walk_test.gd` takes `--preset=N` and `--threads=N`; the `walk` job runs it on High as before and on Low with `taskset -c 0,1` and `--threads=2`, with the same limits (no frame over 300 ms, at most 6 over 100 ms).
  `--threads=2` calls `WorkerThreads.limit_processors(2)`, so the game's own thread counts (`count`, `background_count`) see 2 threads, since `OS.get_processor_count()` ignores `taskset`; Godot's own worker pool sizes itself from the machine too, so CI writes an `override.cfg` with `threading/worker_pool/max_threads=2` for the Low run (not committed).
  On the 4-core cloud machine Low with 2 threads gave a worst frame of 114 ms and 3 frames over 100 ms, so it passes with room, but it is closer to the limit than High.
  Headless draws nothing, so this check is about script work and loading, not about what a graphics card does on Low.
  The full Minimum tier run (option c of question 1617) stays impossible on a CI machine; Block's F10 runs on the K10 are the measure.
- **Walk check red on main (2026-12-22, branch `claude/project-thread-t198nl`).**
  Not one merge: the chunk queue's sort in `ChunkRenderer.stream_around` took 40 to 70 ms each time the player crossed a chunk column, and slow GitHub machines tipped over the limit; it is a packed sort now (`docs/report/2026-12-22-walk-check-stream-sort.md`).
  The walk test prints every frame over 100 ms with its biggest parts.
  The limits stay as they are (decided by Block, 2026-12-22, question 1890 in `docs/questions/q1890-walk-check-runners.md`): watch a few days of runs, and look again if slow CI machines still fail it.
- **Low walk check red on main: water and dam ponds in new land (2026-12-22, branch `claude/project-thread-aku296`).**
  Every failure was one frame of 400 to 740 ms at the same spot on the walk path, about (200, 31, 160): a beaver dam laid in a column just filled 200 m ahead woke water flow and its pond, and both filled the land round it on the main thread, where a fill can wait behind a background region's workers.
  Water flow and dam ponds now leave land not filled yet to the worker threads and carry on once it is filled (`docs/report/2026-12-22-water-dam-wait.md`); what the water does is unchanged.
- **Spike pass after Block's F10 runs of 2026-12-23 (asked for by Block: "fix").**
  First draft on main (pull request 572): storms no longer hold frames for 140 to 270 ms (lightning read land 768 m off and every block round each strike), water flow, floating items, far animal steps and a co-op host alone no longer burst in single frames, and the F10 run says it takes about 3 to 5 minutes and shows its step (`docs/report/2026-12-23-spike-pass.md`).
  Animals aren't drawn past a new Animal distance option (asked for by Block, 2026-12-23: not too far from the player, to save cost); the distances per preset (Low 96 m, Medium 128 m, High 160 m) are kept as built (Block, question 3320, 2026-12-23).
  Block answered questions 3321 (strikes in unfilled land light no grass, kept as built) and 3322 (a separate thread measures the low sun's shadow pass and a clean snow run) on 2026-12-23 (`docs/questions/q3320-spike-pass.md`); 3322 is measured (see the snow and low sun line above).
  Next: Block's F10 runs on main, in a storm and as a co-op host, to check the 1% low.

## Plan

- Questions 1610 to 1617 (`docs/questions/q1610-hardware-targets.md`) hold the choices for reaching the Minimum tier: the renderer for old cards, a cheaper Low preset ranked by gain, memory, builds for each platform and a CI check.
- The voxel speed research (`docs/report/2026-12-21-voxel-speed-research.md`, questions 1620 to 1629) is the other input: question 1629 is the preset below Low, and question 1628 asked how to write the tiers (target, resolution and preset); Block's tiers give the preset and frame rate, and the screen resolution for each tier is still open there.
  Nothing is built until Block or Kyle answers them.
