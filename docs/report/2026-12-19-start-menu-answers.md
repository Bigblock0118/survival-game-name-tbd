# Start menu: Block's answers to questions 750 to 754 (2026-12-19)

Block answered the start screen's open questions on cards (2026-12-19).
Branch `claude/project-thread-18r4ii` (restarted from main after PR 259 merged).

## What the player sees

- Every new world is different: New game starts from a random seed (750).
- No compass hints: the first-day tip, the chert next-step hint, the chert stone's guide line and the New game text no longer say "the limestone hill to the east" (750).
- Closing the window saves first, like Esc → Quit game; if the save fails the game stays open with the reason, and closing again quits (752).
- Each world keeps its last 3 autosaves; Load game's "Older saves" opens the world's other saves, each with its time and its own Load (753).
- New game and Load game have a "Host for co-op" switch with your name and port; the world then starts hosted (754).
- The title picture (751) is wired: `assets/ui/title.png` is drawn behind the menu once Block sends it.

## How it works

- `SaveSlots.random_seed`, `AUTOSAVES`, `autosave_n_path`, `rotate_autosaves` (main calls it before each autosave), `saves` (every save of a world, newest first) and `save_label`.
- `StartMenu`: `host_on` / `host_name` / `host_port` and `_host_rows`, the Older saves list, `TITLE_ART`.
- `main`: `set_auto_accept_quit(false)` and `NOTIFICATION_WM_CLOSE_REQUEST` → `_leave_game(true)`.
- Region (0, 0) keeps its fixed layout whatever the seed; spawns checked on 6 random seeds (grass by the stream, standing on the ground).

## Tested

- `smoke_start_menu` gains checks for random seeds, rotating autosaves, the Older saves list, the Host switch and the close handling; `smoke_hints`'s chert check now checks the hint names no direction (the mechanic changed on purpose).
- A headless run: a new world from a random seed, hosted from the launch, three autosaves rotated, and a window close request that saved and stopped hosting.
