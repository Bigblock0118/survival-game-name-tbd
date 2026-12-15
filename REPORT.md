# Milestone 1.2: Data Foundation, Hotbar Inventory, Durability, New HUD

**Engine:** Godot 4.8 stable, GDScript only. Older reports are in `docs/`.
**Tests:**
- Smoke test **167 / 167 pass** (107 in M0.2, 152 in M1, 155 in M1.1).
- The boot test drives the real scene: hotbar keys, placing from the hotbar, the inventory and spawn panels, save/load and the benchmark. No engine errors.

**Saves:** the save format is now version 3. Older quicksaves are refused; start a new game.

## What changed in 1.2 (your feedback)

| You asked for | What it does now |
|---|---|
| Full blocks stack 16, partial blocks 64 | Cut sod and dirt blocks stack to **16**. Loose material and rubble (0.5 m cells) stack to **64**. Tools don't stack. |
| A 6-slot hotbar plus a container on the back | **6-slot hotbar.** 1–6 or the mouse wheel chooses what you hold, and an empty slot means bare hands. **Back slot** for the bark basket, whose **6 slots** form the storage. Hands and belt are gone. Anything goes in the basket except another container. |
| No dropping the spade to pick up a block | Two-handed carrying is gone. A spade-cut block goes **straight into your inventory** while you keep holding the spade. If every slot is full, it's left in its hole instead. |
| A more user-friendly HUD | New HUD and inventory screen; details below. |
| Item durability | Tools wear with every swing that does work, and break at 0. Details below. |
| Hammerstone quality | Left as is (Crude 40), to revisit with crafting. |

**Carrying:** slots and stack sizes are the limit, and weight never refuses an item.
- Full hotbar plus basket: 12 slots, e.g. 768 cells of dirt.
- Weight now only slows you:
  - full speed up to 40 kg
  - no sprinting above 80 kg
  - ×0.5 speed at 150 kg and above
- To make the bigger stacks workable, a 0.5 m cell weighs about 0.5 kg in game terms, and a full block (8 cells) 4 kg. A full stack of 64 dirt (32 kg) is still "light". Several full stacks of earth or stone put you at the slowest speed.
- All numbers are in `data/items.json`.

## Durability

- Each tool has a number of uses at quality 50 in `data/items.json`.
- Quality scales it from ×0.5 (quality 0) to ×1.5 (quality 100).
- A swing that does work costs 1. Against stone it costs ×1.5; scooping loose material costs ×0.5. Missed or refused swings cost nothing.
- At 0 the tool breaks, its slot empties, and a message tells you.
- Durability shows as a bar under the slot, as "uses left / max" on the hotbar caption, and in the inventory details.

| Default kit tool | Quality | Uses | Roughly |
|---|---|---|---|
| Refined digging stick | Good 71 | 484 | about 60 blocks of dirt loosened |
| Basic digging stick | Good 70 | 300 | |
| Improvised digging stick | Crude 40 | 90 | |
| Wooden spade | Good 71 | 605 | about 50 whole-block cuts |
| Hammerstone | Crude 40 | 360 | about 27 cells of chert (3–4 blocks) |
| Stone hand axe | Good 70 | 300 | about 15 small trees |
| Hafted stone axe | Good 78 | 770 | about 35 small trees |

## HUD (placeholder art, final layout)

- **Bottom centre: the hotbar.** Each slot shows:
  - a simple drawn icon: pile, cube, tool or basket;
  - the count;
  - a quality-tier colour strip;
  - a durability bar;
  - its key number.

  The selected slot is outlined. The held item's name, quality and durability appear above the hotbar for a moment when you switch.
- **Left of the hotbar:** your basket and how many of its slots are used.
- **Right of the hotbar:** load meter, green (light) → amber (slowed) → red (no sprint).
- **Below the crosshair:** a target box with what you're looking at, what the held tool would do ("Hold LMB: loosen into loose dirt, 1 swing per cell (0.5 s)"), and a progress bar.
- **Top left:** clock and key hints.
- **Bottom left:** messages, which fade.
- **F1:** a controls sheet.

**Inventory screen (I):**
- Back slot, basket grid and hotbar row.
- **Drag to move, merge or swap.**
- **Ctrl+drag** moves one.
- **Shift+click** sends a stack between hotbar and basket.
- **Right-click** splits a stack in half.
- Drag onto **"Drop on the ground"** to drop.
- Hovering shows the full quality and durability breakdown.

**F6 debug spawn** works as before.

## Controls

| Key | Action |
|---|---|
| 1–6, mouse wheel | Choose the hotbar slot you hold |
| Hold LMB | Use the held tool (empty slot = bare hands) |
| RMB | Place the selected block or material |
| Hold E | Scoop loose material by hand (whatever you hold) |
| E | Pick up an item, or inspect |
| Q / Ctrl+Q | Drop one / the whole stack |
| I | Inventory screen |
| F6 | Debug spawn |
| F1 | Controls |
| Esc | Close a panel, or pause |

**New game:**
- **Hotbar:** refined digging stick, wooden spade, hammerstone, stone hand axe, hafted stone axe, basic digging stick.
- **On your back:** a bark basket.
- **On the ground beside you:** an improvised stick.

To place dirt, move it from the basket to the hotbar (Shift+click), select it, and right-click.

## Team setup (your notes)

- **`CLAUDE.md`** at the project root holds the rules every Claude Code session reads:
  - Godot 4.8 only, pure GDScript.
  - Explicit types where `:=` can't infer, with the patterns that broke for us.
  - The `is_tool` shadowing and static-var gotchas.
  - The threading rule.
  - The authority/co-op architecture.
  - The design decisions so far.
  - Milestones and `REPORT.md`.
  - Smoke test as the merge gate; pull before starting; one system per branch; merge only through reviewed pull requests.
- **`.github/workflows/smoke-test.yml`** runs on every pull request and every push to `main`. It:
  - downloads Godot 4.8 stable (cached);
  - imports the project;
  - runs `tests/smoke_test.gd`;
  - fails unless Godot exits 0, the log ends with "0 failed", and there are no script errors;
  - uploads the log.

  It has a 15-minute cap, because a script error can stall a headless test instead of exiting. To make it a hard gate, enable branch protection on `main` and require the "Smoke test" check.
- `dist/` is now in `.gitignore`, so zips don't end up in the repository.

## Open questions for you

1. **Weights.** A 0.5 m cell weighs about 0.5 kg in game terms, so that 64-stacks are carryable. Do you want weight shown as kg at all, or as an abstract "load" bar only?
2. **Placing from the basket.** Right-click places only the selected hotbar item. Should it fall back to the basket when the hotbar has none of that item?
3. **Breakage.** A broken tool simply disappears. Later it could leave parts behind, such as a haft to re-use or a head to re-haft, once crafting exists.
