# Stone and Embers

A hardcore, realism-focused survival crafting game that runs from the Stone Age through copper, bronze and iron to early industry. It draws on Vintage Story, TerraFirmaCraft and Create.

The world is built from voxels. 1 m blocks break into 2×2×2 cells of 0.5 m, which you dig, gather and build with. Every item carries a material, a condition and a quality, and that quality flows into whatever you make from it.

**Status:** first drafts of the Stone Age are in the game: digging, gathering and crafting (M0 to M3.2), fire and foraging (M4), animals, hunting, trapping and fishing (M4.1), a large generated world with rivers, caves, seasons and weather, and most of building (M5). The Stone Age playtest (M6) is under way, with a minimal co-op for 2 to 4 players, and the copper age has started (M8 and M9: pottery, charcoal, mining, smelting and casting). Every system is a first draft that will be updated as development continues. The status table in [`ROADMAP.md`](ROADMAP.md) says where each milestone stands.

- [`REPORT.md`](REPORT.md) covers the current milestone: what changed, how to try it, and the questions still open.
- [`STATUS.md`](STATUS.md) lists the top priorities for the next playtest, with who owns and drives each.
- [`ROADMAP.md`](ROADMAP.md) has the full plan: every milestone, feature and open decision. Since 2026-12-18 it is a short index into `docs/roadmap/` (the plan for each part), `docs/questions/` (open questions) and `docs/design/` (how each system works now); see `docs/MOVED.md`.
- [`CLAUDE.md`](CLAUDE.md) holds the rules for code and workflow. Every contributor, human or Claude, should read it.
- [`docs/`](docs) keeps the earlier milestone reports.

## Running it

1. Install **Godot 4.8 stable**. No other version is supported.
2. Open `project.godot` in Godot and press **F5**.
   The game opens on the start screen: continue the last world, start a new one, load, rename or delete a world, join a co-op game, or change the options.
   Each world keeps its own save and autosave in `user://saves/<world>/`.
   Running `scenes/main.tscn` on its own (F6 in the editor) skips the start screen and uses the old quicksave.
   The game was called "Survival Crafting (name TBD)" before 2026-12-19; the first time the renamed game starts, it copies your worlds and settings from the old name's folder (`UserDataMove`), and leaves that folder as it was.

The Godot debugger (editor F5) slows the threaded world builder down to one thread. For real performance numbers, run `run_without_debugger.bat` (Windows). Edit `GODOT` at the top of the file if Godot isn't on your PATH.

A new game starts with nothing. To skip ahead, press **F6** for the debug menu: **"Give test kit"** on its Items page gives you six tools and a basket.

## Controls

**F1** in game shows the full list. The main ones:

| Key | Action |
|---|---|
| WASD, Space, Shift | Move, jump, sprint (V flies) |
| 1–6 / mouse wheel | Choose the hotbar slot (what you hold) |
| Hold left mouse | Use the held tool (empty slot = bare hands) |
| Right mouse | Place the selected block, or lay stock (or a worn tool, to re-edge it) on a surface to craft |
| E | Pick up, gather, open a workpiece; hold E to scoop loose material |
| Hold E at water | Drink |
| Right mouse with food | Eat one portion (at a fire it cooks instead) |
| Right mouse with a tinder bundle | Lay a fire on the ground; add sticks (kindling) and raw timber (fuel) the same way |
| Hold left mouse on a fire with a fire drill | Light it |
| Right mouse with raw food at a fire / E on the fire | Cook it / take it off |
| Z | Sleep / get up (time runs x10 while asleep) |
| Tab | Inventory |
| G | Field guide: recipes, materials and tools, how each mechanic works, survival topics |
| Q / Ctrl+Q | Set one down / set down all of it you carry (at a pile: all you carry like it) |
| F5 / F9 | Save / load the last save (of the world you are playing) |
| Esc | Menu: resume, options, co-op, save, load, back to the main menu or quit (both save first) |
| F6 | Debug menu: spawn items, test kit, time skips, fly, back to spawn, saves, graphics, benchmark |
| F3, F10, T | Performance overlay, benchmark, skip 1 hour |

## Layout

| Path | What's there |
|---|---|
| `data/` | Game data in JSON: materials, curing, items, quality, durability, the test kit, recipes, survival (`survival.json`), fire (`fire.json`) and the field guide's written text (`guide.json`). It is validated at startup; tune numbers here, not in code. |
| `scenes/` | `start_menu.tscn` (the start screen, the game's first scene) and `main.tscn` (the game). Everything else is built in code. |
| `scripts/core/` | Game clock and worker-thread helpers. |
| `scripts/world/` | The sparse voxel world: chunks, meshing, raycasts and world generation. |
| `scripts/entities/` | Trees, logs, dropped items, plants, workpieces and fires, plus how they are drawn. |
| `scripts/gameplay/` | `GameAuthority` (the single gateway for every change), inventory, quality, durability, crafting, gathering, curing, survival meters and fire (`fires.gd`). |
| `scripts/player/` | Player controller, voxel movement and hit feedback. |
| `scripts/ui/` | HUD, inventory, craft panel, field guide and debug menu. |
| `scripts/save/` | Save and load (`SaveSystem`), and the worlds the start screen lists (`SaveSlots`). |
| `scripts/bench/` | The F10 benchmark. |
| `tests/` | The headless smoke test (the merge gate) and the boot test. |
| `.github/workflows/` | CI that runs the smoke test on every pull request and every push to `main`. |

## Tests

```
godot --headless --path . --import                      # once, and after adding a class_name
godot --headless --path . -s res://tests/smoke_test.gd  # must exit 0 and end with "0 failed"
godot --headless --path . -s res://tests/boot_test.gd   # drives the real scene with real key presses; exits 1 if a check fails
```

## Working on it

Two people work on this repository, each possibly with their own Claude session. In short (the full rules are in `CLAUDE.md`):

- Pull `main`, then branch from it. One system per branch.
- Run the smoke test before every commit. New behaviour gets new checks.
- Merge only through pull requests that the other person has reviewed. The smoke-test check must be green.
- Work in milestones. At the end of each one, update `REPORT.md` and the status in `ROADMAP.md`.
