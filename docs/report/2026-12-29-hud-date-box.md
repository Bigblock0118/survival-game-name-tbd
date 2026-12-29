# Date box beside the hotbar (Block, 2026-12-29)

At 1280×720 the date and time box sat above the hotbar, because the two didn't fit side by side.
Block asked for it beside the hotbar instead.

- `scripts/ui/hud_bottom.gd` (`HudBottom`) now places the hotbar row and the date box together.
- In a narrower window the line about the held item wraps to two lines and the row slides right past the box.
- With a belt's three extra slots the row shrinks a little if it has to, to no less than 85%.
- Only a very narrow window (800×600, say) still puts the box above the hotbar.
- A wide window looks as before.

No save version bump and nothing changes in co-op.
Tested: `tests/smoke_hud_layout.gd` at 1600×900, 1280×720, 1152×720, 1280×720 with a belt, and 800×600.
