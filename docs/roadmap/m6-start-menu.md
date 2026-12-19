# Start screen and main menu (asked for by Block, 2026-12-19)

Part of the plan in `ROADMAP.md`. Record decisions, status and partly built work for this part of the plan here.

## Plan

Block asked for a start screen and a main menu for save files, options and the like (2026-12-19).
It isn't tied to a milestone; it serves the M6 playtest, like the options menu.

## Status

- **Built (first draft, branch `claude/project-thread-18r4ii`):**
  - The game opens on a start screen: Continue, New game, Load game, Join a co-op game, Options, Quit.
  - Each world keeps its own save and autosave in a folder of its own, with a small info file the menu reads (name, date in the game, time played, last played, save version).
  - Load game lists the worlds, with Load, Load the older save or autosave, Rename and Delete (asked twice).
    Worlds saved by another build say why they can't load.
  - Saves made before the start screen show up as the world "Earlier game".
  - The Esc menu gained Main menu and Quit game (both save first), and Quicksave/Quickload became Save and Load last save.
  - Leaving a co-op game, or losing the host, goes back to the start screen.
  - How it works: `docs/design/start-menu.md`.
- **Decided, not built yet:**
  - **A random world each time (decided by Block, 2026-12-19, question 750):** every New game picks a random seed instead of the standard world (seed 20261215).
    The first-day tips and hints lose their directions (such as "a limestone hill to the east"), since they only fit the standard world (decided by Block, 2026-12-19).
    Next step: remove the directions from the tips and hints, check the spawn search on many seeds, store the seed in the world's info file, and keep tests on the fixed seed.
  - **A painted title picture (decided by Block, 2026-12-19, question 751):** a still title picture from Block's art behind the leather menu, instead of the plain dark screen.
    Next step: Block sends or picks the picture; it goes in `assets/ui/` and the start screen draws it scaled to fill the window.
  - **Save when the window closes (decided by Block, 2026-12-19, question 752):** the title bar's X saves the world first, like Esc → Quit game.
    Next step: handle the close request (`NOTIFICATION_WM_CLOSE_REQUEST` with auto-quit off) to save in a world, and quit straight away on the start screen or as a co-op client.
  - **Rolling autosaves (decided by Block, 2026-12-19, question 753):** each world keeps its last few autosaves (about 3) beside its save, so a bad moment can be undone further back.
    Next step: rotate `autosave.sav` into numbered older copies in `SaveSlots`, and list them under Load game's older saves.
  - **Host from the menu (decided by Block, 2026-12-19, question 754):** New game and Load game get a "Host for co-op" switch, so the world opens for others as it loads; hosting from Esc → Co-op stays too.
    Next step: pass a host flag through the `game_launch` meta to `main`, which starts hosting once the world is up, as `-- --host` does.
- **Next:** build the decided items above (questions 750 to 754 are answered).
