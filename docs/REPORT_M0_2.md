# Milestone 0.2: Technical Spike (second revision after your playtest)

> **Patch 0.2.1:** the startup threading problem is the Godot debugger. See "Threading result" just below.

**Engine:** Godot 4.8 stable (GDScript only, stock engine, no plugins)
**Verdict:** still **GO**.

## Threading result from your M0.2 benchmark (patch 0.2.1)

Your F10 thread-scaling table:

| Threads | Wall time | CPU per chunk | Speed-up |
|---|---|---|---|
| 1 | 160 ms | 1.66 ms | ×1.00 |
| 2 | 141 ms | 2.93 ms | ×1.13 |
| 4 | 155 ms | 6.40 ms | ×1.03 |
| 8 | 153 ms | 12.57 ms | ×1.04 |

The wall time stays flat while CPU per chunk doubles with each doubling of threads. That means only one thread runs at a time: something serializes them. It's a lock, not the cache contention fixed in M0.2.

**Cause:** the **Godot debugger**. Pressing F5 in the editor always attaches it. I reproduced your numbers in the container by turning the debugger on (`-d`):

| Same container, 4 threads | Terrain generation | Meshing speed-up on 4 threads |
|---|---|---|
| No debugger | 143 ms | ×3.67 |
| Debugger attached | 825 ms | **×0.68** (slower than 1 thread) |

Exported games, and the project launched without the editor, don't attach the debugger, so players won't see this.

**What patch 0.2.1 does:**
- When the debugger is attached, the game uses **1 worker thread** (`scripts/core/worker_threads.gd`). In that mode extra threads only add overhead and could stall the main thread. Startup in the editor will take about the same time as before (≈0.6 s generation, ≈0.9 s meshing), but CPU per chunk should read ≈1.7 ms instead of 13.5 ms.
- F10 now says whether the debugger is attached.
- For real multi-thread numbers, launch with **`run_without_debugger.bat`** (edit the Godot path on its second line), or from a terminal: `Godot_v4.8-stable_win64.exe --path <project folder>`. Then F10's scaling table should show close to ×6–8 on your 12700F. Please send me that file once; it's the last unverified piece of the spike.

**GPU headroom:** your GPU takes **1.28 ms per frame** at 3440×1369 (≈780 FPS if nothing else limited it), and the CPU render cost is 0.30 ms. The 165 FPS is your monitor cap, as suspected. An RTX 2060 is roughly 2.5–3× slower than your card, so it should land around 3.5 ms per frame at that resolution: plenty of room for the minimum spec.

## Changes since Milestone 0.1 (your feedback)

| Your feedback | What changed |
|---|---|
| Loose material keeps its shape and position | Loose material now **slumps**. Loose dirt, sand, gravel, clay, rubble, and natural sand and gravel all fall when unsupported. They also slide off any edge that drops 1 m (2 cells) or more, so piles settle at about 45°. A loose pillar spreads out flat; dig beside a sand bank and it caves into the hole. Loose clay is cohesive and holds a 1 m step. Compact dirt, clay, sod and rock still hold their shape. Collapses cascade in short waves (0.06 s apart), so you can see them happen. Natural sand and gravel stay put until something nearby is dug or placed, so the map doesn't collapse at load. |
| A digging stick that digs material up is unrealistic. It should break up dense ground for a shovel | Digging is now **two steps: break the ground up, then collect it.** Details below. |
| Digging a block cell by cell should take as long as, or slightly longer than, cutting the whole block with a tool of equal quality | Times retuned. Cell by cell is now **1.05× to 1.13×** the spade's whole-block cut (table below). An automated check enforces this, so later tuning can't break it. |
| A better HUD can wait for the visual pass | Left as it is. I only changed the target text so it says which step a cell needs next. |

### Two-step digging

1. **Break up.** Compact ground (dirt, grass, clay, cut sod and dirt) is **loosened in place** into loose dirt or loose clay. Stone is **broken in place** into rubble. Neither step gives you an item.
   - Digging sticks only loosen.
   - The hammerstone breaks stone.
   - Hands and the spade can loosen too, hands slowly.
2. **Collect.** Loose cells are scooped up as items, either **by hand (hold E, whatever you're holding)** or with the spade (left mouse, a little faster). Natural sand and gravel are already loose, so you scoop them directly.

Usual workflow: hold left mouse with the digging stick to loosen, then hold E to scoop by hand, without switching tools. A digging stick swung at loose material tells you to scoop it instead.

The spade's whole-block cut is unchanged: it still lifts out an intact sod or dirt block in one go.

## Times per 1 m block (8 cells): break up, then collect

| Tool | Dirt | Grass | M0.1 dirt |
|---|---|---|---|
| Hands (loosen + scoop) | 28 s | 31 s | 30 s |
| Digging stick, improvised, + hand scoop | 14.4 s | 17.0 s | 19 s |
| Digging stick, basic, + hand scoop | 12.0 s | 14.0 s | 14 s |
| Digging stick, refined, + hand scoop | **8.4 s** | **10.6 s** | 8 s |
| Wooden spade, cell by cell | **8.4 s** | **10.8 s** | 8 s |
| Wooden spade, whole-block cut | 8.0 s | 9.6 s | 8 s |
| Hammerstone on limestone (break + scoop rubble) | 54 s | — | 50 s |

The refined stick and the spade are both "Refined" tools. Dug cell by cell, they take 1.05× the cut time for dirt and 1.10–1.13× for grass (roots make the sod tougher to loosen). Scooping a loose cell takes one swing (0.5 s by hand, 0.45 s with the spade); gravel and loose clay take two swings by hand. Every number is in `scripts/gameplay/tool_defs.gd` (per tool) and `scripts/world/voxel_defs.gd` (per material: `TOUGHNESS`, `REPOSE`).

## Startup meshing on your CPU: cause found and fixed

Your M0.1 benchmark still showed **12.4 ms of CPU per chunk** on 8 threads, against 1.7 ms on one thread, so the first fix wasn't enough. I measured the cause directly in Godot 4.8. On worker threads, **calling a method on a script object** becomes 8–17× slower as soon as several threads do it at once. That includes an object the thread created itself, and reading another object's property is just as bad. Static functions, local variables and packed arrays scale normally.

| Operation, 4 threads vs 1 | Slowdown |
|---|---|
| Method call on a script object | ×8.7 |
| Method call on `self` | ×17 |
| Reading another object's property | ×12.6 |
| Static function call / packed-array work | ×1.0–1.1 |

The mesher was making a method call for every face it emitted. It now uses only static functions and packed arrays, and the world generator's per-column helpers are static too. On this 4-thread container, meshing the same chunks gives:

| Threads | Wall time | CPU per chunk | Speed-up |
|---|---|---|---|
| 1 | 144 ms | 1.50 ms | ×1.0 |
| 2 | 79 ms | 1.64 ms | ×1.8 |
| 4 | 40 ms | 1.58 ms | **×3.6** |

CPU per chunk now stays flat as threads are added, which means no contention. I can't run 8+ threads here. **F10 now runs this same 1/2/4/8-thread table on your machine**, so one run will show whether it holds on your 12700F.

**Your frame rate was probably capped.** Both of your runs averaged exactly 164.9 FPS, which looks like a 165 Hz monitor with vsync, G-Sync or a driver frame cap still applied. F10 now also reports **CPU and GPU render time per frame**, which shows real headroom whatever the cap. It prints a note if the average matches your refresh rate.

## How to run

Open the folder in Godot 4.8 (Import → `project.godot`), then press F5 to run. In game, F1 shows the controls.

| Key | Action |
|---|---|
| WASD / Space / Shift | Move, jump (clears 1 m), sprint |
| 1–7 or mouse wheel | Pick a tool (all tools are granted for testing) |
| Hold left mouse | Use the tool: loosen / break / scoop (spade) / cut block (spade) / chop |
| **Hold E** on loose material | **Scoop it up by hand**, whatever you're holding |
| E (anything else) | Inspect, or pick up a dropped item |
| Right mouse | Place the selected item (loose → one 0.5 m cell that then settles; cut block → 1 m block) |
| Q / Tab | Drop the selected item / next inventory item |
| V | Fly mode |
| T | Skip ahead 1 hour |
| F2 / F3 | Quality preset / performance overlay |
| F5 / F9 | Quicksave / quickload (autosave every 5 min) |
| F10 | Benchmark (about 30 s; writes a report file) |
| Esc | Pause menu |

Tools: 1 hands · 2–4 digging stick (improvised, basic, refined; loosens only) · 5 wooden spade · 6 hammerstone · 7 stone hand axe.

## Measurements

The last two columns are from this container: 4-thread 2.1 GHz Xeon, no GPU.

| Measure | Your PC (M0.1) | M0.1 | M0.2 |
|---|---|---|---|
| Frame rate, Medium | 165 avg / 153 (1% low), probably capped | — | — (no GPU) |
| World generation (threaded) | 0.66 s | 0.16 s | 0.15–0.19 s |
| Startup meshing, CPU per chunk | **12.4 ms** (contention) | 1.8 ms | 1.6–1.9 ms (×3.6 on 4 threads) |
| Remesh after a typical edit | 1.7 ms | 1.8 ms | 1.8 ms |
| Remesh worst case (heavily dug chunk) | — | 13.8 ms | **8.5–9.2 ms** |
| Edit → new mesh, heavily dug chunk | — | — | ~15 ms (mostly that chunk's 10 ms mesh, off the main thread) |
| Save / load | — | 47 KB, 6 / 17 ms | 48 KB, 8 / 33 ms |
| Automated checks | — | 88/88 | **107/107 pass**; the real scene boots cleanly |

M0.1 reported edit → mesh as about 2 ms. Most of those test swings didn't actually change anything. The test now only counts swings that changed the world.

## What I need from you

1. Playtest the two-step digging (stick to loosen, hold E to scoop) and the slumping. Tell me whether the feel and the times are right.
2. Run F10 once on Medium and send me the file. The new "Meshing thread scaling" lines show whether the threading fix works on your CPU: CPU per chunk should stay near 2 ms at 8 threads. The "render time per frame" line shows your real GPU headroom.

## Known limitations

- **Water** is static and counts as solid ground for slumping: loose material stops on the water surface instead of sinking. You still can't place loose cells into water.
- **Slope resolution.** With 0.5 m cells, the shallowest stable pile is a 1-cell step, about 45°. Real sand rests nearer 34°. Getting closer needs a rule over 2-cell spans; I can add it if 45° reads wrong in play.
- **Slumping onto the player.** A collapsing cell can land where you're standing; you get nudged up, not hurt (no injury system yet).
- **Placeholder audio and visuals**, as in M0.1. Loosening uses the dig sounds; scooping has no sound of its own yet.
- **Crafting.** There's no crafting yet, so no way to turn loose material back into a proper block. Tools are granted for testing.

## Files

```
scripts/world/      voxel_defs, chunk_data, voxel_world, world_generator, chunk_mesher, chunk_renderer, voxel_raycast
scripts/gameplay/   game_authority (the gateway, incl. slumping), tool_defs, item_defs
scripts/entities/   entity_manager, entity_views, tree_logic (felling technique)
scripts/player/     player, voxel_mover, feedback (tool swing, particles, sounds)
scripts/save/       save_system        scripts/core/  game_clock, worker_threads
scripts/ui/         hud                 scripts/bench/ benchmark
tests/              smoke_test.gd, boot_test.gd
run_without_debugger.bat   launch the game without the editor's debugger (Windows)
```

Run the tests headless:

```
godot --headless --path . -s res://tests/smoke_test.gd
godot --headless --path . -s res://tests/boot_test.gd
```

## Next: Milestone 1 (data foundation), waiting for your review

Planned work:
- Material, trait and quality data
- The quality combining rule with clamping, and player-facing quality tiers
- Item definitions
- The slot inventory (hands, belt, containers)
- Carrying weight
