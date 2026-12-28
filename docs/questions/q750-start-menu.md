# Open questions 750 to 754: start screen and main menu (asked for by Block, 2026-12-19)

The start screen's first draft (branch `claude/project-thread-18r4ii`) is built to the most likely reading of Block's ask; these choices are still open.

750. **New worlds and seeds.** Every new world is the same standard world (seed 20261215): the spawn search and the first-day tips ("a limestone hill to the east") are made for it.
     Options: (a) keep the standard world for now; (b) add a seed field on New game, blank meaning the standard world; (c) a random world each time.
     Recommended: (a) until the spawn search and tips are checked on other seeds, then (b).
     **Answered by Block (2026-12-19): (c), a random world each time** and the first-day tips drop their directions (such as "a limestone hill to the east") instead of reading them from the world (Block, 2026-12-19; built on `claude/project-thread-18r4ii`).
     Block added one exception on 2026-12-28: a start step's tip may say which way to look once the player has made no progress for a few minutes and has switched Tip help on (it is off by default), read from the world (`docs/design/progression-hints.md`).
751. **The start screen's backdrop.** It is a plain dark screen with the leather menu.
     Options: (a) a slow camera pan over a real world behind the menu (costs a few seconds of world generation before the menu shows); (b) a painted title picture from Block's art; (c) keep it plain.
     Recommended: (b), since (a) slows every start.
     **Answered by Block (2026-12-19): (b), a painted title picture from Block's art** (built: his campfire video, looping, with a gentle camera pan and a stone and embers logo after his mockup).
752. **Closing the window.** The title bar's X quits without saving, as before; Esc → Quit game saves first.
     Options: (a) save on the X too; (b) leave it as it is.
     Recommended: (a).
     **Answered by Block (2026-12-19): (a), save on the X too** (built).
753. **More saves per world.** Each world keeps one save and one autosave.
     Options: (a) keep that; (b) keep the last few autosaves (for example 3) so a bad moment can be undone further back; (c) named manual saves per world.
     Recommended: (b) later, if playtests ask for it.
     **Answered by Block (2026-12-19): (b), keep the last few autosaves (about 3) per world** (built: 3).
754. **Hosting from the start screen.** Hosting is started in game (Esc → Co-op... → Host), or with `-- --host`.
     Options: (a) leave it in game; (b) add a "Host for co-op" switch on New game and Load game.
     Recommended: (b) if co-op playtests start from the menu often.
     **Answered by Block (2026-12-19): (b), a "Host for co-op" switch on New game and Load game** (built).
