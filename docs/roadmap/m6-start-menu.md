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
- **Decided (Block, 2026-12-19, questions 750 to 754), built on main (second pass) except 751:**
  - **A random world each time (decided by Block, 2026-12-19, question 750):** every New game picks a random seed instead of the standard world (seed 20261215).
    The first-day tips and hints lose their directions (such as "a limestone hill to the east") (decided by Block, 2026-12-19).
    Built: random seeds (stored in the world's info file), directions removed from the first-day tip, the chert hint, the chert guide line and the New game page; spawns checked on 6 random seeds; tests keep the fixed seed.
  - **A title picture (decided by Block, 2026-12-19, question 751):** Block's campfire picture behind the leather menu.
    Built: Block sent it as a short video of a campfire in the forest at dusk; it loops behind the menu with the camera gently panning (asked for by Block), kept dark like his mockup (asked for by Block).
    The title is a stone and glowing-ember logo after Block's mockup, with the line "From the Stone Age onward." under it (Block's wording; "You start with nothing" dropped).
    The menu's shading is a smooth gradient instead of stepped rectangles.
    The video plays without its sound (the looped sound track made Godot hang opening the file); a fire sound for the menu is not built.
    **Replaced with a video recorded from the game (decided by Block, 2026-12-24: "We will replace it to avoid risk"):** Block's first video had been made by Grok from a screenshot of the game, and xAI's own pages disagree on whether shipping it needs permission or only a credit, so it was swapped for a campfire filmed in the game with the capture tool (1280 by 720, a 6 s loop, the fire left of the menu), which needs no AI disclosure on Steam.
    No frame of the old clip is used.
    First draft on branch `claude/title-video-ingame` (pull request 868), waiting for Block's look at the previews.
  - **Save when the window closes (decided by Block, 2026-12-19, question 752):** built; the title bar's X saves the world first, like Esc → Quit game.
  - **Rolling autosaves (decided by Block, 2026-12-19, question 753):** built; each world keeps its last 3 autosaves, listed under Load game's Older saves.
  - **Host from the menu (decided by Block, 2026-12-19, question 754):** built; New game and Load game have a "Host for co-op" switch (name and port); hosting from Esc → Co-op stays too.
  - **A loading screen like the main menu (asked for by Kyle, 2026-12-22):** built, first draft; the campfire, the logo, the world's name, a glowing progress bar and tips while a world is made, loaded or joined (`docs/design/loading-screen.md`).
- **Worlds saved only as a backup (first draft on main, pull request 646, Codex):** worlds whose last save or autosave survives only as its backup after an interrupted file swap appear in Continue and Load game again, with a backup label and the usual save version and one-life restrictions.
  First draft on main (pull request 698, Codex): an autosave left only as its backup moves down at the next autosave.
- **Next:** nothing else planned; a new title video is filmed with the capture tool's `title_campfire` shot (`docs/design/capture-tool.md`), and Block may send his own logo art, which replaces `assets/ui/title_logo.png` by name.
