# Start screen, main menu and worlds (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- The start screen and main menu (asked for by Block, 2026-12-19; first draft): `scenes/start_menu.tscn` (`StartMenu`) is the game's first scene (`run/main_scene` in `project.godot`).
  Its main page has Continue (the last world played that this build can load, named on the button), New game, Load game, Join a co-op game, Options, Update (Kyle, 2026-12-22; `docs/design/updates.md`) and Quit.
  New game has a "One life only" switch (off to start with; `StartMenu.one_life_on`, asked for by Block, 2026-12-21, question 1062): a world made with it is a one-life world (`OneLife`, see `docs/design/survival.md`).
  New game asks for a world's name (the next free "World N" offered) and starts it, from a random seed (`SaveSlots.random_seed`; Block, question 750).
  Region (0, 0) keeps its fixed layout (outcrops, streams, the river) whatever the seed, so the spawn search still finds grass by the stream; checked on 6 random seeds.
  New game and Load game have a "Host for co-op" switch (Block, question 754): on, it shows your name and the port, and the world started is hosted (it sets `NetSession.launch()` mode "host", as `-- --host` does, which also turns the switch on); off, any earlier host mode is cleared.
  Load game lists every world, the last played first, with its name, its date in the game (`Day 12 (early spring, year 1)`), time played and when it was last played; each has Load (its newest save), Older saves (N) (opens a list of its other saves, each "Autosave, 2026-12-19 01:58" with its own Load), Rename (the name becomes a field) and Delete (a second press confirms, in place, no dialog).
  A one-life world that has ended has Look around instead of Load (`StartMenu.look_around`, launch key "look"; Block, question 1391 (c)): its last save opens to fly over, never played, saved or hosted (the Host switch is ignored for it; see `docs/design/survival.md`).
  A world saved by another build's save version shows why it can't load (`SaveSystem.version_error`) and its Load buttons are off.
  Join a co-op game takes a name, address and port and starts the game as a client.
  Options opens the same `OptionsPanel` as Esc → Options....
  Esc on a page goes back to the main page.
  Leather look from `UiStyle` like the in-game menus.
  Behind it is the campfire title picture (Block, question 751), a short looping video recorded from the game itself (Block, 2026-12-24, replacing the AI-made clip first used; how it is filmed: `docs/design/capture-tool.md`): `StartMenu.TITLE_VIDEO` (`res://assets/ui/title.ogv`, Ogg Theora, the only video Godot plays without plugins) on a `VideoStreamPlayer` with `loop` on, over its first frame as a still (`StartMenu.TITLE_ART`, `res://assets/ui/title.png`), which is all a headless run shows.
  The loop is seamless because the recording's last 2 seconds are cross-faded into its first 2 (`tests/capture/loop_frames.gd`, see `assets/ui/SOURCES.md`); the fire sits left of the menu column, low in the picture.
  The video has no sound: the first clip's cross-faded sound track made Godot hang while opening the file (the same video with no sound, or the uncut clip with its sound, open fine), so the track is dropped (`tools/ui/ogg_video_only.py`).
  The camera pans gently (asked for by Block): the picture is drawn `PAN_ZOOM` (1.12) times larger than the window inside a clipping holder (`TitleArt/Pan`) and `StartMenu.pan_rect` drifts it side to side over `PAN_PERIOD_S` (60 s), with a slight rise and fall kept low so the fire shows under the menu; it always covers the window.
  On the main page the menu column ends at `MENU_BOTTOM` (0.8 of the window) so the campfire shows below it; the taller pages use the whole window.
  The shading is one smooth radial gradient (`StartMenu._Vignette`, a stretched `GradientTexture2D`), not stacked rectangles, which showed as steps over the picture: over the picture it dims everything (Block: keep the video dark, like his mockup), least around the fire and most at the edges, so the menu stays readable; without the picture, it is an opaque warm glow, dithered by a small shader so the dark gradient shows no rings.
  The title is a logo picture (`StartMenu.TITLE_LOGO`, `res://assets/ui/title_logo.png`; after Block's mockup): "Stone" in cracked stone, a small "and" between two rules, "Embers" in glowing molten orange, in the heading font, drawn by `tools/ui/make_title_logo.py`; it is smaller on the pages with tall panels, and without the file the name is plain text.
  Under it is the line "From the Stone Age onward." (Block's wording).
  Any of the three files can be replaced by a new one of the same name; the picture is best wide with the fire low and near the middle.
- Worlds (`SaveSlots`): each world is a folder `user://saves/<id>/` (the id comes from its name: `my_camp`, then `my_camp_2`) holding `save.sav` (Esc → Save, F5, and the save made when the world starts), its last `SaveSlots.AUTOSAVES` (3) autosaves (`autosave.sav`, `autosave_2.sav`, `autosave_3.sav`, newest first: `SaveSlots.rotate_autosaves` moves them down one and drops the oldest once the new autosave is written whole, so a save that fails moves nothing; Block, question 753) and `world.cfg` (name, seed, created, last played, seconds played, game hours and save version at the last save, `one_life`, and for a one-life world that has ended `ended`, `ended_cause`, `ended_who` and `ended_hours`; an ended world isn't `loadable` but is `lookable`, its line says how it ended, and its Older saves list is hidden like a one-life world's), which the menu reads without opening the save.
  Since pull request 698 (Codex), rotation takes the backup when the regular autosave is missing and moves it into the next numbered slot as a regular save.
  The save files themselves are `SaveSystem`'s, unchanged (no save version change).
  Since pull request 646 (Codex), when a save or rolling autosave is missing but its `.bak` survives an interrupted swap, `SaveSlots.saves` lists the backup under its normal save path, sorts by the backup's modification time and labels it as a backup; Continue, Load and Load last save use that path and `SaveSystem.load_game` opens the backup.
  The primary wins when both are present, temporary files are ignored, and the ordinary version and one-life restrictions still apply.
  `SaveSlots.note_saved` updates `world.cfg` after every save; main counts unpaused seconds between saves for the time played.
  Saves from before the start screen (`user://saves/quicksave.sav` and `autosave.sav`) move into a world called "Earlier game" the first time the start screen opens (`SaveSlots.adopt_legacy`, which reads the old save once for its seed, date and version).
  The game was renamed "Stone and Embers" on 2026-12-19 (Block), and Godot keeps `user://` in a folder named after the project (`%APPDATA%\Godot\app_userdata\<name>` on Windows).
  So the first time the renamed game starts (`StartMenu._ready`, or `main._ready` when `main.tscn` runs on its own), `UserDataMove.run` copies every file from the old name's folder (`UserDataMove.OLD_NAMES`) into the new one: worlds, old quicksaves, `settings.cfg`, benchmark files.
  It copies and never moves, so the old folder stays as a backup; it never overwrites a file the new folder already has, skips Godot's `logs` and shader caches, and writes `user://copied_from_old_name.txt` so it runs once.
  A later rename adds the outgoing name to the front of `OLD_NAMES`.
  `SaveSlots.ROOT_META` moves the saves folder (the smoke test uses its own, so it never touches the player's worlds).
- How the menu starts the game: it sets `SaveSlots.launch()` (`{"world", "load", "seed"}`, kept in `Engine` metadata like `NetSession.launch()`) and changes to `scenes/main.tscn`.
  `main._start_world` (its building is in `WorldStart`, `scripts/core/world_start.gd`) generates the world from the launch's seed (`SaveSlots.DEFAULT_SEED` only without the start screen), then `_open_launched_world` loads the chosen save (and meshes around the loaded position behind the loading screen, `docs/design/loading-screen.md`) or, for a new world, saves it at once so Continue finds it.
  A save that fails to load goes back to the start screen with the reason, so the world's folder is never written over by a fresh world.
  The first-day tips show only for a new world.
  Running `main.tscn` without the start screen (the editor's Run Current Scene, the boot test) has no launch: it plays a new default world and keeps the old `SaveSystem.QUICKSAVE` / `AUTOSAVE` paths.
  `-- --join=ADDRESS` on the command line skips the start screen; with `-- --host` the world you start or load is hosted.
- The Esc menu: Resume, Options..., Co-op..., Save (F5), Load last save (F9: the newest of the world's save and autosaves), Main menu and Quit game.
  Main menu and Quit game save first when playing alone or hosting (hosting stops first, so the others are kept in `away`), then go to the start screen or quit; a save that fails keeps the game open with the reason (`main._leave_game`).
  A client leaves without saving.
  The pause panel centres itself on its contents (`HUD._center_pause`).
  Closing the window (the title bar's X) saves first too (Block, question 752): `main` turns off `auto_accept_quit` and its `NOTIFICATION_WM_CLOSE_REQUEST` runs `_leave_game(true)`; if that save fails the game stays open with the reason, and closing again quits without saving.
  The start screen turns `auto_accept_quit` back on.
- No directional hints (Block, question 750): the first-day tip, the chert next-step hint (`ProgressHints`), the chert stone's guide line and the New game page no longer point a compass way ("the limestone hill to the east"); the chert hint says "on a limestone hill".
- Checks in `tests/smoke_start_menu.gd` (step `smoke_start_menu`) and, for the copy from the old name's folder, `tests/smoke_user_data_move.gd` (step `smoke_user_data_move`).
