# Craft key strip: one home for the keys that work a piece

First draft on branch `claude/project-thread-x5qw64`, part of [the HUD plan](../roadmap/hud-and-equipment.md) (look and choices by Block, 2026-12-28).
This is an early draft that may change; a branch that changes it updates this file.

## What the player sees

- While a piece on the ground or in the hands is aimed at, its keys show in a strip on a see-through dark pill above the item boxes, not in the crosshair box.
- The box keeps the piece's name, progress and quality and sits just above the strip for every craft, so it doesn't jump between them.
- A key that can't be used now is dimmed; a held key has a bar under it that fills with the work.
- Keys that lock after the first knapping strike (move, turn, mirror) leave the strip and strike gets a short gold flash.
  A clay key that lights as the other dims flashes too.
- The join cue ("Hold R: Join with ...") shows in the strip when nothing else is under the crosshair, and the make-again key (R) shows there.
- Weaving and cord twisting mark their two clicks with the marks' gold and blue.
- Knapping's mirror key is left off while a gamepad is in use.
- Keys that are not about a piece stay in the crosshair box: picking up, eating, setting down, laying stock down to craft with, and stations (fire, mortar, rack and the rest).

## How it is built

- `CraftKeys` (`scripts/ui/craft_keys.gd`): an action row with a fourth element is a craft key.
  `WorkpieceHints.fill` marks every row at a workpiece, `HandMoveHints.hands` and `InteractionHints` mark the hands' rows and the join cue, `TargetHints` marks make-again.
- `CraftKeyStrip` (`scripts/ui/craft_key_strip.gd`): draws the rows `HUD.set_target` hands it, wraps them between the date box and the tip card, and knows no recipe rules.
- `HUD.craft_box`: main sets it while a piece is aimed at or worked in the hands, which puts the box on the strip.
- A new craft mode writes its hint rows as before and marks them with `CraftKeys`.

## Tests

`tests/smoke_craft_strip.gd`.
