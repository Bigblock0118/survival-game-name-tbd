class_name MapGuides
## What makes the minimap readable at a glance (Block, 2026-12-28): soft
## washes under the carved marks for water, woods and rock, a halo under your
## arrow, the compass points and a scale bar. MapCanvas draws them when its
## `washes` and `guides` are on.

const WASH := {Maps.WATER: Color(0.20, 0.42, 0.62, 0.72), Maps.FOREST: Color(0.22, 0.38, 0.12, 0.42), Maps.ROCK: Color(0.55, 0.55, 0.55, 0.55)}
const SCALE_M := 50.0
const PALE := Color(1.0, 0.93, 0.74)
const DARK := Color(0.15, 0.09, 0.04)


## Colour under the squares in `rect` of a page `n` squares a side.
static func wash(ci: CanvasItem, origin: Vector2, n: int, cs: float, g: PackedByteArray, rect: Rect2i) -> void:
	for cz in range(rect.position.y, rect.end.y):
		for cx in range(rect.position.x, rect.end.x):
			var k := g[cz * n + cx]
			if WASH.has(k):
				ci.draw_rect(Rect2(origin + Vector2(cx, cz) * cs, Vector2(cs, cs)), WASH[k])


static func halo(ci: CanvasItem, at: Vector2) -> void:
	ci.draw_circle(at, 16.0, Color(PALE, 0.7))
	ci.draw_arc(at, 16.0, 0, TAU, 32, Color(DARK, 0.8), 1.5, true)


## N, E, S and W on the page's edges and a scale bar in its corner. `r` is the
## page area and `px_per_m` how large a metre is drawn.
static func compass_and_scale(ci: CanvasItem, font: Font, r: Rect2, px_per_m: float) -> void:
	for spec in [["N", Vector2(r.get_center().x, r.position.y + 11.0)], ["S", Vector2(r.get_center().x, r.end.y - 11.0)],
			["W", Vector2(r.position.x + 11.0, r.get_center().y)], ["E", Vector2(r.end.x - 11.0, r.get_center().y)]]:
		var at: Vector2 = spec[1]
		var north: bool = spec[0] == "N"
		ci.draw_circle(at, 10.0 if north else 8.5, Color(DARK, 0.85 if north else 0.6))
		var fs := 15 if north else 12
		ci.draw_string(font, at + Vector2(-10, fs * 0.36).round(), spec[0], HORIZONTAL_ALIGNMENT_CENTER, 20, fs,
			Color(1.0, 0.86, 0.5) if north else Color(0.93, 0.89, 0.8))
	var ln := SCALE_M * px_per_m
	var a := Vector2(r.position.x + 9.0, r.end.y - 9.0)
	for off in [[Color(PALE, 0.9), 5.0], [DARK, 2.0]]:
		ci.draw_line(a, a + Vector2(ln, 0), off[0], off[1])
		ci.draw_line(a + Vector2(0, -4), a + Vector2(0, 4), off[0], off[1])
		ci.draw_line(a + Vector2(ln, -4), a + Vector2(ln, 4), off[0], off[1])
	var words := Units.length(SCALE_M, 0)
	ci.draw_string_outline(font, a + Vector2(0, -7), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(PALE, 0.9))
	ci.draw_string(font, a + Vector2(0, -7), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DARK)
