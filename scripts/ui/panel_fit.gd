class_name PanelFit
## In a window too small for the whole inventory, the panel is drawn smaller
## so the hotbar stays on the screen (1280×720 cut it off, 2026-12-28).
## Past LEAST the text gets too small to read, and the rest scrolls instead.

## What the inventory wants with a small pack, in interface pixels.
const DESIGN := Vector2(1490.0, 810.0)
const LEAST := 0.75


## How large to draw it in `room` pixels: 1.0 when it fits as it is.
static func factor(room: Vector2) -> float:
	return clampf(minf(room.x / DESIGN.x, room.y / DESIGN.y), LEAST, 1.0)
