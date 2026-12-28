# Loading screen (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Asked for by Kyle, 2026-12-22 ("a better screen for loading into a world", "like the main menu").
- **What it shows (`LoadingScreen`, `scripts/ui/loading_screen.gd`):** the main menu's campfire video with its slow pan and shading, the logo, the world's name with its date and time played (`StartMenu.loading_words`), what is being made ("Shaping the land"), a bar that fills like glowing coals with a flickering, sparking end and a percentage, and a tip that changes every 9 s (`TIPS`).
  Check a tip when its mechanic changes.
- **Where it is used:** starting a new world, loading one, joining a co-op host, and Load last save (Esc, F9 and the death screen).
  The start screen opens it on the root window (`StartMenu._start`), carrying on from where the video and the pan had got to; `main` takes the same one over (`LoadingScreen.take`), so the fire keeps burning through the change of scene.
- **How it moves while the main thread is busy:** a load holds the main thread, so Controls can't redraw.
  The long loops report to `LoadProgress` (`scripts/core/load_progress.gd`): `stage(id)`, `split(i, n)` for a job done several times, `at(share)` inside a loop, and `wait_group` instead of `wait_for_group_task_completion`.
  When a frame is due (25 a second at most, and never more than about a sixth of the load's time: `SHARE_OF_LOAD`) the screen paints straight onto its canvas items and calls `RenderingServer.force_draw`; the video is stepped by hand.
  It also answers the window system (`DisplayServer.force_process_and_drop_events`), so Windows doesn't call the game "not responding"; keys and clicks made meanwhile are dropped.
  With no load running every `LoadProgress` call returns at once, and it is main thread only.
- **What is made behind it (the loading pass, asked for by Kyle, 2026-12-24):** the regions the first view draws (`WorldStart.start_reach`, the view distance + 48 m), their ground and tree tiles, and every model the world draws; the rest of the land kept round a player is made in the background once play starts (`docs/design/regions-on-demand.md`).
  A load makes that land where the save's player stands (`SaveSystem.peek_player_pos`).
  The voxel item models (about 1,200 models) are worked out on every worker thread and only handed to the renderer on the main thread (`VoxelItems.prewarm`); the meshes are the ones `VoxelItems.mesh` builds one at a time.
  Built voxel item surface arrays and tree trunk girth points are kept between runs in a single ZSTD-compressed file under `user://cache/models-<hash>.bin` (`ModelCache`, `scripts/entities/model_cache.gd`, Block's answer to question 93303), keyed by a SHA-256 hash of every `assets/models/*.json` file, `data/textures.json`, pack tree `.glb` models, and the builder scripts' source text (with `BuildInfo.stamped_commit()` fallback in exported builds).
  On a matching hash and valid checksum, the next start reads and validates the file instead of rebuilding; any missing, corrupted, truncated, or stale file falls back to building and rewrites it, pruning older `models-*.bin` files.
- **New loading work** that takes more than about a quarter of a second calls `LoadProgress.at` in its loop, or the picture stops while it runs; a new part of the start gets a stage in `LoadingScreen.STAGES`, with its weight in about seconds.
- The 3D view is off while loading (`disable_3d`), so the half-made world isn't drawn.
  At the end the world draws `SETTLE_FRAMES` under the screen, since the first frames are long, then the screen fades out over 0.7 s.
- **Joining a host:** after its own world is made the client waits with the connection's own words and no percentage, and Esc goes back to the main menu; once connected the bar starts again for the host's world (`NetSession.connected`), and stays up over the first two frames, which make the land around where the host has you.
- **A far jump** (the F6 jumps, `main._jump_far`) opens the screen before any land is made at the new place: a jump that needs the ground's height there passes `on_ground` and has it read once the land is made, never `ensure_regions_near` before the screen (the jump to the sea did, and the window stood still for a minute; Kyle, 2026-12-24).
- Closing the window during any load waits for the load, so a half-loaded world is never saved.
  `main.close_waiting` remembers the close and `_process` acts on it once `LoadProgress` is over (a load that drops back to the start screen quits instead).
  It used to call `_notification` again deferred, which Godot runs in the same flush, so a load that needed another frame never finished and the game hung for good (fixed 2026-12-24; checked in `tests/boot_test.gd`).
- Checks in `tests/smoke_loading_screen.gd` (step `smoke_loading_screen`).
