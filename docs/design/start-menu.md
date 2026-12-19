# Start screen, main menu and worlds (current design)

Part of "Current design" in `CLAUDE.md`. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- The start screen and main menu (asked for by Block, 2026-12-19; first draft): `scenes/start_menu.tscn` (`StartMenu`) is the game's first scene (`run/main_scene` in `project.godot`).
  Its main page has Continue (the last world played that this build can load, named on the button), New game, Load game, Join a co-op game, Options and Quit.
  New game asks for a world's name (the next free "World N" offered) and starts it.
  Load game lists every world, the last played first, with its name, its date in the game (`Day 12 (early spring, year 1)`), time played and when it was last played; each has Load (its newest save), Load the older save or autosave (when it has both), Rename (the name becomes a field) and Delete (a second press confirms, in place, no dialog).
  A world saved by another build's save version shows why it can't load (`SaveSystem.version_error`) and its Load buttons are off.
  Join a co-op game takes a name, address and port and starts the game as a client.
  Options opens the same `OptionsPanel` as Esc → Options....
  Esc on a page goes back to the main page.
  Leather look from `UiStyle` like the in-game menus, on a plain dark backdrop (question 751).
- Worlds (`SaveSlots`): each world is a folder `user://saves/<id>/` (the id comes from its name: `my_camp`, then `my_camp_2`) holding `save.sav` (Esc → Save, F5, and the save made when the world starts), `autosave.sav` and `world.cfg` (name, seed, created, last played, seconds played, game hours and save version at the last save), which the menu reads without opening the save.
  The save files themselves are `SaveSystem`'s, unchanged (no save version change).
  `SaveSlots.note_saved` updates `world.cfg` after every save; main counts unpaused seconds between saves for the time played.
  Saves from before the start screen (`user://saves/quicksave.sav` and `autosave.sav`) move into a world called "Earlier game" the first time the start screen opens (`SaveSlots.adopt_legacy`, which reads the old save once for its seed, date and version).
  The game was renamed "Stone and Embers" on 2026-12-19 (Block), and Godot keeps `user://` in a folder named after the project (`%APPDATA%\Godot\app_userdata\<name>` on Windows).
  So the first time the renamed game starts (`StartMenu._ready`, or `main._ready` when `main.tscn` runs on its own), `UserDataMove.run` copies every file from the old name's folder (`UserDataMove.OLD_NAMES`) into the new one: worlds, old quicksaves, `settings.cfg`, benchmark files.
  It copies and never moves, so the old folder stays as a backup; it never overwrites a file the new folder already has, skips Godot's `logs` and shader caches, and writes `user://copied_from_old_name.txt` so it runs once.
  A later rename adds the outgoing name to the front of `OLD_NAMES`.
  `SaveSlots.ROOT_META` moves the saves folder (the smoke test uses its own, so it never touches the player's worlds).
- How the menu starts the game: it sets `SaveSlots.launch()` (`{"world", "load", "seed"}`, kept in `Engine` metadata like `NetSession.launch()`) and changes to `scenes/main.tscn`.
  `main._start_world` generates the world from the launch's seed (every new world uses `SaveSlots.DEFAULT_SEED` for now, question 750), then `_open_launched_world` loads the chosen save (and meshes around the loaded position behind the loading text) or, for a new world, saves it at once so Continue finds it.
  A save that fails to load goes back to the start screen with the reason, so the world's folder is never written over by a fresh world.
  The first-day tips show only for a new world.
  Running `main.tscn` without the start screen (the editor's Run Current Scene, the boot test) has no launch: it plays a new default world and keeps the old `SaveSystem.QUICKSAVE` / `AUTOSAVE` paths.
  `-- --join=ADDRESS` on the command line skips the start screen; with `-- --host` the world you start or load is hosted.
- The Esc menu: Resume, Options..., Co-op..., Save (F5), Load last save (F9: the newer of the world's save and autosave), Main menu and Quit game.
  Main menu and Quit game save first when playing alone or hosting (hosting stops first, so the others are kept in `away`), then go to the start screen or quit; a save that fails keeps the game open with the reason (`main._leave_game`).
  A client leaves without saving.
  The pause panel centres itself on its contents (`HUD._center_pause`).
  Closing the window (the title bar's X) still quits without saving (question 752).
- Checks in `tests/smoke_start_menu.gd` (step `smoke_start_menu`) and, for the copy from the old name's folder, `tests/smoke_user_data_move.gd` (step `smoke_user_data_move`).
