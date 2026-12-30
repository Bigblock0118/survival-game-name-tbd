class_name PanelFit
## The inventory never scrolls (Block, 2026-12-28): when all of it is bigger
## than the window, the whole panel is drawn smaller until it fits.


## How large to draw a panel `want` big in `room`: 1.0 when it fits as it is.
static func factor(want: Vector2, room: Vector2) -> float:
	return clampf(minf(room.x / maxf(1.0, want.x), room.y / maxf(1.0, want.y)), 0.05, 1.0)
