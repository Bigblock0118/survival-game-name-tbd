class_name MapCanvas
extends Control
## Draws one map page from Maps.view (the full map panel and the off-hand
## minimap). Each tier has its own surface and marks, after Block's concept
## art (docs/concepts/map_tiers_stone_age.jpg): pecked grey stone, scratched
## birch bark, carved wood with ochre accents, bound wooden boards. Symbols
## follow it too: peaks for hills, little trees for forest, wavy lines for
## water, stipple for ground you have seen, a sun-like star for a fire. A
## lower-quality map draws its symbols less exactly. North is up (-Z).
## Each player's arrow is in their own colour; a recorded (not live) arrow
## is drawn paler.

var view := {}

const SURFACE := {1: Color(0.6, 0.57, 0.5), 2: Color(0.86, 0.82, 0.71), 3: Color(0.6, 0.45, 0.29), 4: Color(0.55, 0.41, 0.26)}
const INK := {1: Color(0.3, 0.28, 0.25), 2: Color(0.36, 0.27, 0.18), 3: Color(0.25, 0.16, 0.09), 4: Color(0.24, 0.15, 0.08)}
const OCHRE := Color(0.74, 0.3, 0.14)
const WATER_TINT := {1: Color(0.42, 0.42, 0.42, 0.35), 2: Color(0.45, 0.52, 0.6, 0.3), 3: Color(0.3, 0.24, 0.2, 0.35), 4: Color(0.3, 0.24, 0.2, 0.35)}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_view(v: Dictionary) -> void:
	view = v
	queue_redraw()


static func _h(i: int, salt: int) -> float:
	return WorldGenerator.hash3(i, salt, 7, 3)


func _draw() -> void:
	if view.is_empty():
		return
	var tier := int(view["tier"])
	var rect := Rect2(Vector2.ZERO, size)
	var surf: Color = SURFACE.get(tier, SURFACE[3])
	var ink: Color = INK.get(tier, INK[3])
	var wear := float(view.get("wear", 0.0))   # age wear (Block, Q73): marks blur into the surface
	ink = ink.lerp(surf, wear * 0.45)
	_draw_surface(rect, tier, surf, ink)
	if not bool(view.get("anchored", false)):
		var f := get_theme_default_font()
		draw_string(f, Vector2(12, size.y * 0.5), "Blank: hold R to mark it", HORIZONTAL_ALIGNMENT_CENTER, size.x - 24, 14, ink)
		return
	var n := int(view["n"])
	var cs := minf(size.x, size.y) / n
	var sy := maxf(cs, 9.0)   # symbol size: never smaller than legible
	var g: PackedByteArray = view["grid"]
	var h: PackedByteArray = view["h"]
	var recs: Array = view["records"]
	var hill_y := int(view["hill_y"])
	var sloppy := (1.0 - clampf(float(view["q"]) / 100.0, 0.0, 1.0)) * 0.35 + wear * 0.15
	var accent := OCHRE if bool(view.get("ochre", false)) else ink
	var lw := maxf(1.2, cs * (0.12 if tier == 1 else 0.07))
	for i in g.size():
		var k := g[i]
		if k == Maps.UNKNOWN:
			continue
		var cell := Vector2(i % n, i / n) * cs
		var jit := Vector2(_h(i, 1) - 0.5, _h(i, 2) - 0.5) * cs * sloppy
		var mid := cell + Vector2(cs, cs) * 0.5 + jit
		match k:
			Maps.WATER:
				draw_rect(Rect2(cell, Vector2(cs, cs)), WATER_TINT.get(tier, WATER_TINT[3]))
				for r in 2:
					var y := cell.y + cs * (0.33 + 0.34 * r) + jit.y * 0.3
					var pts := PackedVector2Array()
					for s in 5:
						pts.append(Vector2(cell.x + cs * (0.12 + 0.19 * s), y + (cs * 0.07 if s % 2 == 0 else -cs * 0.07)))
					draw_polyline(pts, ink, lw)
			Maps.ROCK:
				for d in 3:
					draw_circle(cell + Vector2(_h(i, 10 + d), _h(i, 20 + d)) * cs, maxf(1.0, cs * 0.07), ink)
			Maps.FOREST:
				var tc := ink if tier <= 2 else accent.lerp(ink, 0.55)
				var tw := sy * 0.22
				draw_line(mid + Vector2(0, sy * 0.3), mid + Vector2(0, -sy * 0.05), tc, lw)
				draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -sy * 0.32), mid + Vector2(-tw, sy * 0.1), mid + Vector2(tw, sy * 0.1)]), tc)
			_:
				if _h(i, 3) < 0.45:
					draw_circle(cell + Vector2(_h(i, 4), _h(i, 5)) * cs, maxf(0.8, cs * 0.04), Color(ink, 0.55))
		if recs.has("hills") and int(h[i]) >= hill_y and k != Maps.WATER:
			var hc := accent if tier >= 3 else ink
			var pw := sy * 0.32
			draw_polyline(PackedVector2Array([mid + Vector2(-pw, sy * 0.22), mid + Vector2(0, -sy * 0.26), mid + Vector2(pw, sy * 0.22)]), hc, lw)
	_draw_trails(n, cs, g, ink.lerp(surf, 0.25))
	var origin := Vector2(float(view["c"][0]), float(view["c"][1])) - Vector2.ONE * float(view["side"]) * 0.5
	var px := minf(size.x, size.y) / float(view["side"])
	for m in view.get("marks", []):
		var p := (Vector2(float(m[0]), float(m[1])) - origin) * px
		match str(m[2]):
			"fire":
				draw_circle(p, sy * 0.2, accent)
				for r in 8:
					var a := TAU * r / 8.0
					draw_line(p + Vector2(cos(a), sin(a)) * sy * 0.3, p + Vector2(cos(a), sin(a)) * sy * 0.5, accent, lw)
			"store":
				draw_rect(Rect2(p - Vector2.ONE * sy * 0.3, Vector2.ONE * sy * 0.6), ink, false, lw)
			"trap":
				draw_line(p - Vector2.ONE * sy * 0.3, p + Vector2.ONE * sy * 0.3, ink, lw)
				draw_line(p + Vector2(-sy, sy) * 0.3, p + Vector2(sy, -sy) * 0.3, ink, lw)
	for ar in view.get("arrows", []):
		var p := (Vector2(float(ar["x"]), float(ar["z"])) - origin) * px
		var yaw := float(ar["yaw"])
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var sd := Vector2(-fwd.y, fwd.x)
		var ln := clampf(cs * 0.9, 14.0, 24.0)
		var col: Color = ar["color"]
		if not bool(ar["now"]):
			col = col.lerp(surf, 0.35)
		var tri := PackedVector2Array([p + fwd * ln * 0.6, p - fwd * ln * 0.45 + sd * ln * 0.38, p - fwd * ln * 0.2, p - fwd * ln * 0.45 - sd * ln * 0.38])
		draw_colored_polygon(tri, col)
		tri.append(tri[0])
		draw_polyline(tri, ink, 1.5)

	_draw_wear(tier, wear, surf)


## Worn trails (Block, question 72): dashed lines joining neighbouring trail
## squares, heavier where the ground is packed; a lone square gets a dash.
func _draw_trails(n: int, cs: float, g: PackedByteArray, col: Color) -> void:
	var tr: PackedByteArray = view.get("tr", PackedByteArray())
	if tr.size() != n * n:
		return
	for i in tr.size():
		if tr[i] == 0 or g[i] == Maps.UNKNOWN:
			continue
		var cx := i % n
		var cz := i / n
		var mid := (Vector2(cx, cz) + Vector2(0.5, 0.5)) * cs
		var joined := false
		# Right, down and the two down diagonals: each pair is drawn once.
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
			var nx: int = cx + d.x
			var nz: int = cz + d.y
			if nx < 0 or nz >= n or nx >= n:
				continue
			var j := nz * n + nx
			if tr[j] == 0 or g[j] == Maps.UNKNOWN:
				continue
			# Skip a diagonal when the corner is already joined squarely.
			if d.x != 0 and d.y != 0 and (tr[cz * n + nx] != 0 or tr[nz * n + cx] != 0):
				continue
			joined = true
			var wd := 2.6 if mini(tr[i], tr[j]) == 2 else 1.6
			draw_dashed_line(mid, (Vector2(nx, nz) + Vector2(0.5, 0.5)) * cs, col, wd, maxf(3.0, cs * 0.28))
		if not joined:
			var lone := true
			for d in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]:
				var nx: int = cx + d.x
				var nz: int = cz + d.y
				if nx >= 0 and nz >= 0 and nx < n and tr[nz * n + nx] != 0:
					lone = false
			if lone:
				draw_line(mid - Vector2(cs * 0.25, 0), mid + Vector2(cs * 0.25, 0), col, 2.6 if tr[i] == 2 else 1.6)


## Age wear on top: bark cracks along its grain, stone pits and chips.
func _draw_wear(tier: int, wear: float, surf: Color) -> void:
	if wear <= 0.0:
		return
	var n := roundi(wear * 10.0)
	for i in n:
		var p := Vector2(_h(i, 61), _h(i, 62)) * size
		if tier == 2:
			var ln := (0.15 + _h(i, 63) * 0.3) * size.x
			var pts := PackedVector2Array([p])
			for s in 4:
				pts.append(p + Vector2(ln * (s + 1) / 4.0, (_h(i * 7 + s, 64) - 0.5) * 8.0))
			draw_polyline(pts, Color(0.18, 0.14, 0.1, 0.75), 1.5)
		else:
			for j in 6:
				var q := p + Vector2(_h(i * 9 + j, 65) - 0.5, _h(i * 9 + j, 66) - 0.5) * 30.0
				draw_circle(q, 1.5 + _h(i * 9 + j, 67) * 3.0, surf.lightened(0.12))


## The material: speckled stone, bark with dark lenticels and a curl, wood
## grain, or two bound boards with a spine.
func _draw_surface(rect: Rect2, tier: int, surf: Color, ink: Color) -> void:
	draw_rect(rect, surf)
	var n := 140
	match tier:
		1:
			for i in n * 2:
				var p := Vector2(_h(i, 31), _h(i, 32)) * rect.size
				draw_circle(p, 1.0 + _h(i, 33) * 1.6, surf.darkened(0.08 + _h(i, 34) * 0.12))
			draw_rect(rect.grow(-3), ink.lerp(surf, 0.5), false, 3.0)   # pecked border
		2:
			for i in n / 2:
				var p := Vector2(_h(i, 41), _h(i, 42)) * rect.size
				draw_line(p, p + Vector2(6 + _h(i, 43) * 14, 0), Color(0.25, 0.22, 0.18, 0.35), 1.5)
			draw_rect(rect, Color(0.55, 0.45, 0.32, 0.6), false, 4.0)
		3, 4:
			for i in 40:
				var y := (i + _h(i, 51) * 0.6) / 40.0 * rect.size.y
				draw_line(Vector2(0, y), Vector2(rect.size.x, y + (_h(i, 52) - 0.5) * 6.0), surf.darkened(0.12), 1.0)
			draw_rect(rect, surf.darkened(0.35), false, 3.0)
			if tier == 4:
				draw_line(Vector2(rect.size.x * 0.5, 0), Vector2(rect.size.x * 0.5, rect.size.y), surf.darkened(0.4), 2.0)
