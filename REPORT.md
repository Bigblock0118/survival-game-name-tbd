# Milestone 1: Data Foundation (materials, quality, items, inventory)

> **Patch 1.1 (your feedback: weight was too restrictive).** Container slots and stack sizes are now the main limit on what you carry. Weight only slows you down.
> - **Weight never refuses an item.** The 60 kg hard cap is gone. You pick up whatever fits in a free slot or tops up a stack.
> - **Weight still matters:** full speed up to **40 kg**, no sprinting above **80 kg**, and speed falls to **×0.5 at 150 kg** and stays there.
> - **Loads weigh half as much:** dirt 6 kg, sand, granite and limestone rubble 7, gravel and clay 7.5, chert 6.5. A whole dug block (8 loads, 48 kg) now slows you only slightly. A basket full of one material (24 loads, about 150–180 kg) puts you at the slowest speed.
> - **Capacity in practice:**
>   - Bark basket: 6 slots × 4 loads.
>   - Hands: one load each.
>   - Belt: 4 tools.
>   - Six different materials fit at once, one per slot.
>   - Bigger or better containers (larger baskets, sacks, later carts) are how capacity will grow.
> - All numbers are in `data/items.json` (`carry`, and each item's `weight` / `stack`).
> - **Tests:** 155 / 155 pass. New checks:
>   - A basket holds 26 dirt including the hands, and six materials fill its six slots.
>   - Weight never refuses a pickup; full slots do, with partial pickup into a half-full stack.
>   - A full basket hits the slowest speed, while 6 loads still give full speed.

**Engine:** Godot 4.8 stable, GDScript only. The M0.2 / 0.2.1 report is now in `docs/REPORT_M0_2.md`.
**Tests:** smoke test **155 / 155 pass** after patch 1.1 (was 107 in M0.2); the boot test drives the real scene, including the new keys and panels, with no engine errors.
**Saves:** the save format is now version 2. Quicksaves from M0.2 are refused with an "incompatible version" message; start a new game.

## What M1 adds

| System | Where | Summary |
|---|---|---|
| Materials and traits | `data/materials.json` | 10 traits (hardness, toughness, flexibility, workability, fracture, tensile, decay resistance, heat value, burn rate, density). 14 materials: 4 woods, 3 stones, 3 fibres, 4 bulk. Conditions per category scale traits: wood is green / seasoned / deadwood / punky; stone is sound / weathered / flawed; fibre is fresh / retted / rotten. 7 part **roles** (digging point, spade blade, haft, cutting edge, percussor, binding, weave) weight the traits. |
| Items | `data/items.json` | 17 items: 7 bulk loads, 2 cut blocks, 7 tools, 1 bark basket. Each tool's parts, default materials, stage and work profile are data. The test kit is data too. |
| Loader and validator | `scripts/data/game_data.gd` | Loads and cross-checks both files: unknown materials, roles, conditions or voxel names, wrong-category parts, and similar. Any error shows on the HUD at startup. |
| Quality rule | `scripts/gameplay/quality.gd` | Explained below. |
| Slot inventory | `scripts/gameplay/inventory.gd` | Hands (2), belt (4), back (1 basket), and pack (the basket's 6 slots). Explained below. |
| Authority | `game_authority.gd` | The tool you swing is whatever is in your main hand, read on the authority side. Pick up, drop, place, move, draw, stow and swap all go through requests. This keeps the co-op design intact. |
| Controls and UI | `player.gd`, `main.gd`, `ui/inventory_panel.gd`, `ui/spawn_panel.gd` | Explained below. |

### The quality rule (all numbers in `items.json` → `quality`)

1. **Part quality** = how well the material suits the part's role: a weighted sum of traits after the condition multiplier, 0–100. A material of the wrong category scores 0.
2. **Base** = weighted mean of the parts, **capped at the weakest part + 20**.
3. **Process modifiers** multiply, **clamped to 0.6–1.1**. For now the debug spawn panel sets them by hand; crafting will set them later.
4. **Stage ceiling**: improvised 40, basic 70, refined 100.
5. **Final** is clamped to 1–100. **Tiers:** Poor <25, Crude 25–45, Fair 45–65, Good 65–85, Fine 85+.
6. **Effect in M1:** work speed ×0.8 at quality 0, ×1.0 at 50, ×1.2 at 100. Durability is not in yet.

Default qualities of the kit: refined digging stick Good 71, basic digging stick Good 70, improvised digging stick Crude 40, wooden spade Good 71, hammerstone Crude 40, stone hand axe Good 70, hafted stone axe Good 78, bark basket Fair 59.

Here is an example from the tests. A hafted axe with a **punky pine haft** and bad workmanship (modifiers 0.9 and 0.5):
- The mean is 66, but the weakest part (22) caps it at 42.
- The modifier 0.45 is clamped to 0.60.
- The result is **Poor 25**, against **Good 78** for the default axe.

The inspect text (hover in the inventory panel) shows each of those steps.

### Inventory rules

- **Hands.** The main hand is the tool you use, and empty means bare hands. Two-handed items (wooden spade, cut blocks, a carried basket) need both hands. Scooping by hand (hold E) needs a free hand.
- **Belt.** 4 slots for tools that hang: sticks, stones and axes. The spade, loads and blocks can't go on it.
- **Back.** One basket. Its 6 slots form the pack, for loads and small stone tools. A basket can't go in a basket. Dropping the basket drops everything in it, and picking it up brings it all back.
- **Stacks.** Loads stack to 4, and you can hold 1 load per hand. Items stack only with the same item, **same quality tier** and the same materials/conditions; a stack keeps the count-weighted average quality. No M1 item has both quality and a stack size above 1, so this rule only shows up in the tests for now. It is ready for flakes and cordage.
- **Weight** (patch 1.1). Full speed up to 40 kg, then slowing to ×0.5 at 150 kg. No sprinting above 80 kg. Weight never stops a pickup; free slots and stack room do. If not all of a pile on the ground fits, you pick up what fits and the rest stays.
- **Cut blocks** (spade) now drop as a 35 kg item in the hole instead of going into the inventory. You need both hands to pick one up.

## How to test

On a new game you start with:
- **In hand:** a refined digging stick.
- **Belt:** hammerstone, stone hand axe, hafted stone axe, basic digging stick.
- **On your back:** a bark basket.
- **On the ground beside you:** a wooden spade and an improvised digging stick.

| Key | Action |
|---|---|
| 1–4, or the mouse wheel | Draw a belt tool into your main hand (what you held goes to that belt slot) |
| B | Stow the main hand (belt, then pack) |
| X | Swap hands |
| Q | Drop what you hold (main hand, or the off hand if the main hand is empty) |
| E | Pick up. Hold E on loose material to scoop by hand. |
| Tab / RMB | Choose what to place (off hand → pack → main hand), then place it |
| **I** | Inventory panel. Click a slot, then click another to move it there (merge or swap); right-click moves one; "Drop selected". Hover to see the quality breakdown. |
| **F6** | Debug spawn. Any item, with any material and condition per part, a count and process modifiers. A live quality preview shows before you put it in the inventory. |
| Esc | Close a panel, or pause |

Things worth trying:
- Spawn a hafted axe with a green or punky haft, or a rotten binding, and compare its tier and chopping speed with the default.
- Dig three blocks, fill the basket, and feel the slowdown (24 loads of dirt ≈ 145 kg).
- Cut a sod block with the spade, then drop the spade to carry the block.

## Decisions for you (these are assumptions I made; easy to change in data)

1. ~~**How much a load weighs.**~~ Settled in patch 1.1: containers are the limit, and weight only slows you.
2. **Two-handed spade and blocks.** Cutting a block now goes: cut, drop the spade (Q), pick up the block (E), place it, pick the spade up again. That's realistic but fiddly. One option is to let the spade "hang" on the back alongside the basket, or to add a sling slot later.
3. **Improvised stage ceiling 40.** This makes every improvised tool Crude at best: the hammerstone and the improvised stick both read Crude 40. If a naturally good hammerstone should be able to reach Fair, the hammerstone could be classed "basic", or the improvised ceiling raised to about 50.
4. **Quality affects speed only (±20%).** Durability and failure (for example, a punky haft snapping) seem the natural next step, but I left them out because they weren't in M1's scope.

## Notes

- **Godot quirk found:** a static function called `is_tool` on a `class_name` script is shadowed by Godot's built-in `Script.is_tool()`. Calling `ToolDefs.is_tool(x)` fails with "Expected 0 arguments". I renamed it `is_tool_item`.
- **Godot quirk found:** static variables of a `class_name` script can be re-initialised when another script first touches them. The data tables are therefore kept in engine metadata and read through accessor functions.
- **Performance is unchanged.** In this container: 1.86 ms CPU per chunk, ×3.6 on 4 threads with no debugger, 20 ms load, 73 MB static memory.
- The inventory and spawn panels are plain debug UI (buttons and text), with no icons or drag-and-drop. As agreed, the visual pass comes later.

**Next:** stopping here for your review.
