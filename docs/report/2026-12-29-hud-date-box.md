# Date box beside the hotbar, and the hotbar's parts (Block, 2026-12-29)

At 1280×720 the date and time box sat above the hotbar, because the two didn't fit side by side.
Block asked for it beside the hotbar instead, then for the basket and off-hand to switch sides and the held-item message to be apart from the item boxes.

- `scripts/ui/hud_bottom.gd` (`HudBottom`) now places the item boxes, the held message and the date box.
- The leather plate holds the item boxes alone: off-hand, the numbered slots, basket, belt and load.
- What you hold and what it does is in a see-through box above the plate, and fades as before.
- In a narrower window the row slides right past the date box.
- With a belt's three extra slots the row shrinks a little if it has to, to no less than 85%.
- Only a very narrow window (800×600, say) still puts the date box above.
- The meters box, top left, is about a third of its former area (Block: "health bar box should take up less of the screen").

No save version bump and nothing changes in co-op.
Tested: `tests/smoke_hud_layout.gd` at 1600×900, 1280×720, 1152×720, 1280×720 with a belt, and 800×600.
Block OK'd the look from an in-game picture.
