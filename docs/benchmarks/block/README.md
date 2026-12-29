# Block's F10 benchmark reports, and how a thread runs them

Raw F10 reports from Block's PC, kept beside Kyle's (`docs/benchmarks/kyle/`) so runs can be compared.
The report file names are the date and time each one was written (Block's local time, UTC-5).
Nothing in them was edited; they hold only the hardware and the game settings.

Machine: Henrys_Rig, Core i7-12700F (20 threads), GeForce RTX 4070, 3440 x 1440 monitor, Windows 11, `forward_plus`.
It is above every hardware tier, so it is for comparing builds, not for judging a tier (`docs/roadmap/hardware-targets.md`).

See `docs/report/2026-12-21-block-pc-f10-run.md` for the table and what it shows.

## How a Claude thread runs the game on Block's PC

A thread on Block's PC (through Remote Control) can run the real game on the real graphics card, which a cloud thread can't: there it has only lavapipe, a software renderer.
First run on 2026-12-21 (asked for by Block); these are the exact steps it took.

What needs Block at the keyboard:

- Starting the thread on his PC and approving its folder.
- Approving computer-use access to the game window (`Godot_v4.8-stable_win64.exe`) when the thread asks; the approval box times out after a short while if nobody is there, and the thread then has to ask again.

Everything else the thread does by itself.

`<engine folder>` below is the folder on Block's PC that holds the Godot exes, Git and the clone.
Its real path is in the vault's agent notes and in the folders the project has approved on his PC, not in this public repository (`CLAUDE.md`, "Keep private details out of the repository").

1. **Use a clean clone, not Block's working copy.**
   The clone for these runs is `<engine folder>\Survival game test\pc-run\survival-game-name-tbd`.
   Block's GitHub Desktop copy (`Documents\GitHub\survival-game-name-tbd`) holds his own unfinished work: leave it alone.
   Use Git for Windows at `<engine folder>\Git\cmd\git.exe` (installed 2026-12-22, signed in to GitHub as Bigblock0118 through its credential manager), so the thread can push its own branch; GitHub Desktop's built-in git can't push from the command line.
   Bring the clone to the branch to test (`git fetch origin <branch>`, `git checkout <branch>`) with no local changes.
2. **Import once after cloning or pulling new art.**
   `"<engine folder>\engine\Godot_v4.8-stable_win64_console.exe" --headless --path . --import`
   Without it a fresh clone runs with its pictures missing.
3. **Back up the settings.**
   Copy `%APPDATA%\Godot\app_userdata\Stone and Embers\settings.cfg` somewhere outside the clone; switching presets with F2 can change it, and it is put back at the end.
4. **Start the game without the debugger.**
   `run_without_debugger.bat` points at `C:\Godot\...`, which doesn't exist on this PC, so start Godot the way the .bat does instead:
   `Start-Process "<engine folder>\engine\Godot_v4.8-stable_win64.exe" -ArgumentList '--path','"<clone folder>"'`
   The window is titled "Stone and Embers (DEBUG)"; that is the engine build's name, not the debugger (the report says "Godot debugger: not attached").
5. **Start a new world** from the start screen (New game, name it `pc_bench` or similar, Start).
   It takes about a minute to generate, and adds one save folder next to Block's own worlds; don't load or change his worlds.
6. **Press F10** once the world has loaded.
   Since 2026-12-22 F10 waits by itself until new land, chunk meshes and tree tiles have been idle for 3 s (2 minutes at most) and prints how long it waited, so standing still first is no longer needed (Block, question 1921).
   The report takes about three minutes (the 20 s sweep, then a short sweep for each setting) and is written to `%APPDATA%\Godot\app_userdata\Stone and Embers\benchmark_<date>T<time>.txt`; wait for that file rather than a set time.
   The game's own settings are put back when it finishes.
7. **For Medium, press F2 twice** (it goes High, Low, Medium), then F10 again (it waits for the new view's land itself).
   F2 once more returns to High.
8. **Screenshots:** V turns flying on (Space up, Ctrl down); F6, then Player, then "Back to the spawn point" returns to spawn, where the first abandoned camp and a stream are.
   Mouse look works through computer use, but it is fast: small moves.
   For colour checks, save the screen at its native size as a PNG with a small PowerShell script kept outside the clone (System.Drawing `CopyFromScreen`), not the computer-use screenshots, which are scaled and compressed.
9. **Close the game** (stop the process the thread started) and copy the settings backup back.
10. **Share the results:** copy the new reports into this folder and add a row to the report's table, on a docs branch.
    Full-size screenshots are about 10 MB each, so they are sent to Block in the thread, not committed.

## Scripted runs that need no keys (2026-12-23)

`tools/bench/sun_bench.gd` measures set sun heights and snow with the game clock held, at the spawn and in thick forest, with no keys pressed and nothing saved, so a thread needs no computer-use access to the game window (question 3322).
From the clean clone, after the import step: `"<engine folder>\engine\Godot_v4.8-stable_win64_console.exe" --path . -s res://tools/bench/sun_bench.gd`, with no other copy of the game open; wait for the line "SUN BENCH DONE" (about 6 to 10 minutes).
It writes `sun_bench_<date>.txt` in the same folder as F10's reports.
The first run is `sun_bench_2026-12-23T13-20-11.txt`; see `docs/report/2026-12-23-low-sun-snow-measure.md`.

`tools/bench/look_bench.gd` measures each part of the terrain look (block shader, ambient occlusion, rings at trunks, tone mapper, rain) against the same frame without it, in the same two places (pull request 1150).
Write main's block shader to a file first (`git show origin/main:scripts/world/blocks.gdshader`, plain text without a byte order mark), then run it as above with `-- --preset=1 --before=<that file>`; it takes about 5 minutes, ends with "LOOK BENCH DONE" and writes `look_bench_<date>.txt`.
Compare its GPU ms, each row with the "all on" rows beside it: the FPS and 1% lows swing too much between equal rows.
