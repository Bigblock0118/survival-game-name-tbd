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
- **Decided (Block, 2026-12-19, questions 750 to 754):**
  - 750: every new world gets a random seed, and directional hints such as "a limestone hill to the east" are removed.
  - 751: a painted title picture from Block's art behind the start screen.
  - 752: closing the window saves first.
  - 753: keep about 3 rolling autosaves per world.
  - 754: a "Host for co-op" switch on New game and Load game.
- **Built (branch `claude/project-thread-18r4ii`, second pass):** 750, 752, 753 and 754 as decided; the menu shows a world's older saves to load.
  751 is wired (`assets/ui/title.png` is drawn behind the menu when it exists) and waits on Block's picture.
- **Next:** Block's title picture (751).
