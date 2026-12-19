# Knapping and carving in the world (2026-12-19)

Asked for by Block in his 2026-12-19 playtest: "knapping and carving systems are supposed to be in world but in the window".
Block chose how recipes are picked (question 780: a short list by the crosshair).
Branch `claude/project-thread-0m92i6`.

## What changed

- E on a workpiece no longer opens the crafting window for knapping, carving or assembly.
  It opens a short list beside the crosshair (`CraftPicker`, rows from `CraftInWorld.rows`): what the stock can become (makeable first, the rest greyed with why), then "Pick it back up", "Take it apart" or "Abandon it".
  The mouse stays captured; scroll or move the mouse to pick, left click (on release) or E takes it, G opens the highlighted recipe's guide page, right click, Esc or Q closes.
  While a knapping or carving recipe is highlighted, its outline is drawn on the stone, inside the blank's edge.
- The outline to keep is a dashed gold line on the piece itself (`WorkpieceModels.outline_lines`), drawn while you aim at it.
- Before the first strike, R turns the outline a quarter turn and Shift+R mirrors it, sliding it to the nearest place it fits; right-clicking a cell moves the outline's middle there, or as near as it fits (`Crafting` orient ops `turn_fit`, `flip_fit`, `at:X,Y`; no new `request_*`, so co-op clients use the existing `request_craft_orient`).
- The crosshair box at a knapping or carving piece carries what the window used to: cells left, mistakes, flaws, "If finished now" with what moves the quality, the aimed cell's fracture risk, and the keys (`CraftInWorld.pattern_target`).
  It sits lower while you aim at such a piece (`HUD.target_low`), so it doesn't cover the stone.
- G at a piece opens its recipe's field guide page.
- Weaving and coil pots still open the crafting window after they are chosen from the list (question 781).
- Recipes, outlines, flaws, risk, mistakes and quality are unchanged: only where the input comes from moved.

## Tests

- New smoke step `smoke_craft_world` (`tests/smoke_craft_world.gd`): world outline moves, the drawn outline, the pick list's rows and preview, the crosshair box, the picker choosing through the authority.
- The boot test now drives the in-world flow through real input: E opens the list, the wheel picks, a left click release takes it without striking, Shift+R mirrors, G and Esc go to and from the guide.

## Previews

`/mnt/project-files/previews/craft-world/` (rendered in the real game under xvfb).
