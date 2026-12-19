# Start screen and main menu (2026-12-19)

Asked for by Block (2026-12-19): "a start screen and main menu for save files, options etc."
Branch `claude/project-thread-18r4ii`.

## What the player sees

- The game now opens on a start screen with the game's name and a leather menu: Continue (names the last world played), New game, Load game, Join a co-op game, Options and Quit.
- New game asks for a world name and starts a new world in early spring, saved at once so Continue finds it.
- Load game lists every world with its date in the game, time played and when it was last played, and offers Load, Load the older save or autosave, Rename and Delete (a second press confirms).
  A world saved by another build says why it can't load.
- Saves made before this change appear as the world "Earlier game".
- Esc in game: Resume, Options..., Co-op..., Save (F5), Load last save (F9), Main menu and Quit game.
  Main menu and Quit game save first (alone or hosting).
- Leaving a co-op game, or losing the host, now returns to the start screen with the reason.

## How it works

- `StartMenu` (`scenes/start_menu.tscn`, now `run/main_scene`) and `SaveSlots` (world folders, `world.cfg`, the launch handed to `main.tscn`).
- `main.gd` changes are small: the world's seed and folder come from the launch, `_open_launched_world` loads or first-saves the world, `_leave_game` saves and leaves, saves and autosaves go to the world's folder and add the time played.
- No save format change: `SaveSystem.VERSION` stays 37.
- Design notes: `docs/design/start-menu.md`; open questions 750 to 754 in `docs/questions/q750-start-menu.md`.

## Tested

- New smoke step `smoke_start_menu` (in its own saves folder): world folders, names, play time and dates, older-build saves refused, Continue's choice, adopting old saves, the menu's pages (new, load, rename, delete, join, options) and the Esc menu's buttons.
- Boot test passes (`main.tscn` run directly keeps the old quicksave path).
- A headless run of the real flow: new world from the launch saved at once, quit, loaded back from the menu's launch at the saved position, Main menu returned to the start screen.
