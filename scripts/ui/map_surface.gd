class_name MapSurface
extends RefCounted
## The material a map is made on, drawn behind MapCanvas (asked for by Block,
## 2026-12-20: early maps should look better), after his concept art
## (docs/concepts/map_tiers_stone_age.jpg): a rounded slab of pecked stone, a
## sheet of birch bark with torn ends, dark lenticels and a curled corner, a
## carved board with its grain, a knot and a cord through a hole, or boards
## bound to a pole spine. Static: MapCanvas paints it under the page.

const SURF := {1: Color(0.62, 0.59, 0.53), 2: Color(0.88, 0.85, 0.77), 3: Color(0.62, 0.46, 0.3), 4: Color(0.57, 0.42, 0.27)}
const EDGE := 0.07   # margin round the drawn page, as a share of the side


static func surf_color(t: int) -> Color:
	return SURF.get(t, SURF[3])


## Where the page's squares are drawn inside a control of size `sz`.
static func inner(sz: Vector2) -> Rect2:
	var side := minf(sz.x, sz.y)
	var m := roundf(side * EDGE)
	var s := side - m * 2.0
	return Rect2(((sz - Vector2(s, s)) * 0.5).round(), Vector2(s, s))


static func _h(i: int, salt: int) -> float:
	return WorldGenerator.hash3(i, salt, 11, 5)


static func paint(ci: CanvasItem, sz: Vector2, t: int, lw: float) -> void:
	var r := Rect2(Vector2.ZERO, sz)
	var surf := surf_color(t)
	match t:
		1:
			_stone(ci, r, surf, lw)
		2:
			_bark(ci, r, surf, lw)
		4:
			_bound(ci, r, surf, lw)
		_:
			_board(ci, r.grow(-minf(sz.x, sz.y) * 0.02), surf, lw, true)


## A rounded slab of fieldstone: speckled and pitted, a pecked rim, a crack.
static func _stone(ci: CanvasItem, r: Rect2, surf: Color, lw: float) -> void:
	var c := r.get_center()
	var a := r.size.x * 0.49
	var b := r.size.y * 0.49
	var pts := PackedVector2Array()
	var k := 56
	for i in k:
		var ang := TAU * i / k
		var cx := cos(ang)
		var sy := sin(ang)
		# A superellipse: a squarish slab with rounded corners, a little lumpy.
		var e := 2.0 / 4.0
		var px := signf(cx) * pow(absf(cx), e) * a
		var py := signf(sy) * pow(absf(sy), e) * b
		var j := 1.0 - _h(i, 1) * 0.035
		pts.append(c + Vector2(px, py) * j)
	ci.draw_colored_polygon(pts, surf.darkened(0.28))
	var inner_pts := PackedVector2Array()
	for p in pts:
		inner_pts.append(c + (p - c) * 0.975)
	ci.draw_colored_polygon(inner_pts, surf)
	# Speckle: grains and pits inside the slab.
	var n := int(r.size.x * r.size.y / 220.0)
	for i in n:
		var u := Vector2(_h(i, 2) * 2.0 - 1.0, _h(i, 3) * 2.0 - 1.0)
		if pow(absf(u.x), 4.0) + pow(absf(u.y), 4.0) > 0.85:
			continue
		var p := c + Vector2(u.x * a, u.y * b)
		var dark := _h(i, 4) < 0.62
		var col := surf.darkened(0.06 + _h(i, 5) * 0.12) if dark else surf.lightened(0.06 + _h(i, 5) * 0.1)
		ci.draw_rect(Rect2(p.round(), Vector2.ONE * maxf(1.0, roundf(lw * (0.5 + _h(i, 6))))), col)
	for i in n / 30:
		var u := Vector2(_h(i, 7) * 1.7 - 0.85, _h(i, 8) * 1.7 - 0.85)
		var p := c + Vector2(u.x * a, u.y * b)
		ci.draw_circle(p, lw * (1.0 + _h(i, 9) * 1.5), surf.darkened(0.16))
		ci.draw_circle(p + Vector2(0.5, 0.5) * lw, lw * (0.6 + _h(i, 9)), surf.lightened(0.08))
	ci.draw_polyline(_closed(inner_pts), surf.darkened(0.12), lw * 1.5)
	# A natural crack across one corner, like the concept art.
	var crack := PackedVector2Array()
	var s := c + Vector2(a * 0.35, -b * 0.95)
	for i in 9:
		crack.append(s + Vector2(a * 0.1 * i + (_h(i, 10) - 0.5) * a * 0.05, b * 0.17 * i))
	ci.draw_polyline(_shift(crack, lw * 0.6), surf.lightened(0.18), lw * 0.8)
	ci.draw_polyline(crack, surf.darkened(0.3), lw * 0.8)


## A sheet of birch bark: pale with dark lenticels across it, torn ends, a
## curled corner, a stained rim.
static func _bark(ci: CanvasItem, r: Rect2, surf: Color, lw: float) -> void:
	var m := r.size.x * 0.025
	var x0 := r.position.x + m
	var x1 := r.end.x - m
	var y0 := r.position.y + r.size.y * 0.03
	var y1 := r.end.y - r.size.y * 0.03
	var pts := PackedVector2Array()
	var steps := 14
	for i in steps:   # top edge: nearly straight
		pts.append(Vector2(lerpf(x0, x1, float(i) / steps), y0 + (_h(i, 11) - 0.5) * m * 0.6))
	for i in steps:   # right end: torn
		pts.append(Vector2(x1 - _h(i, 12) * m * 1.6, lerpf(y0, y1, float(i) / steps)))
	for i in steps:
		pts.append(Vector2(lerpf(x1, x0, float(i) / steps), y1 + (_h(i, 13) - 0.5) * m * 0.6))
	for i in steps:   # left end: torn
		pts.append(Vector2(x0 + _h(i, 14) * m * 1.6, lerpf(y1, y0, float(i) / steps)))
	ci.draw_colored_polygon(pts, surf.darkened(0.22))
	var c := r.get_center()
	var inner_pts := PackedVector2Array()
	for p in pts:
		inner_pts.append(c + (p - c) * Vector2(0.985, 0.975))
	ci.draw_colored_polygon(inner_pts, surf)
	# Bands of tone along the sheet.
	var bands := 9
	for i in bands:
		var y := lerpf(y0, y1, (i + _h(i, 15)) / bands)
		ci.draw_rect(Rect2(Vector2(x0 + m * 1.5, y), Vector2(x1 - x0 - m * 3.0, r.size.y * 0.03 * _h(i, 16))), Color(surf.darkened(0.12), 0.35))
	# Lenticels: dark dashes across the grain.
	var n := int(r.size.x * r.size.y / 4200.0)
	for i in n:
		var p := Vector2(lerpf(x0 + m * 2.0, x1 - m * 3.0, _h(i, 17)), lerpf(y0 + m, y1 - m, _h(i, 18)))
		var ln := r.size.x * (0.015 + _h(i, 19) * 0.06)
		var th := maxf(1.0, lw * (0.4 + _h(i, 20) * 0.6))
		ci.draw_rect(Rect2(p.round(), Vector2(roundf(ln), roundf(th))), Color(0.36, 0.32, 0.28, 0.28 + _h(i, 21) * 0.22))
	# A few darker patches near the ends, where it was peeled.
	for i in 6:
		var left := i % 2 == 0
		var p := Vector2(x0 + m * 3.0 if left else x1 - m * 4.0, lerpf(y0, y1, _h(i, 22)))
		ci.draw_circle(p, r.size.x * (0.012 + _h(i, 23) * 0.015), Color(0.45, 0.38, 0.3, 0.45))
	# The curled corner (top right): the tan inner bark shows.
	var cs := r.size.x * 0.11
	var tip := Vector2(x1, y0)
	var curl := PackedVector2Array([tip + Vector2(-cs, 0), tip + Vector2(0, cs), tip + Vector2(-cs * 0.8, cs * 0.8)])
	ci.draw_colored_polygon(PackedVector2Array([curl[0] + Vector2(lw, lw) * 2.0, curl[1] + Vector2(lw, lw) * 2.0, curl[2] + Vector2(lw, lw) * 2.0]), Color(0.3, 0.24, 0.18, 0.35))
	ci.draw_colored_polygon(curl, Color(0.74, 0.52, 0.33))
	ci.draw_line(curl[0], curl[1], Color(0.5, 0.34, 0.2), lw)
	ci.draw_polyline(_closed(inner_pts), surf.darkened(0.1), lw)


## A carved board: grain flowing round a knot, a bevelled rim, and (on the
## slab) a hole with a cord through it at the left.
static func _board(ci: CanvasItem, r: Rect2, surf: Color, lw: float, cord: bool) -> void:
	var rad := r.size.x * 0.05
	var pts := _round_rect(r, rad)
	ci.draw_colored_polygon(pts, surf.darkened(0.35))
	var top := _round_rect(r.grow(-lw * 1.5), rad * 0.9)
	ci.draw_colored_polygon(top, surf)
	var knot := r.position + r.size * Vector2(0.82, 0.12)
	var kr := r.size.x * 0.018
	var lines := int(r.size.y / maxf(4.0, lw * 3.0))
	for i in lines:
		var y := r.position.y + (i + 0.5 + (_h(i, 24) - 0.5) * 0.5) / lines * r.size.y
		var line := PackedVector2Array()
		var segs := 24
		for s in segs + 1:
			var x := lerpf(r.position.x + rad * 0.4, r.end.x - rad * 0.4, float(s) / segs)
			var p := Vector2(x, y + sin(x * 0.02 + i) * lw * 0.6)
			var d := p - knot
			var push := kr * 3.0 - d.length()
			if push > 0.0:   # the grain bends round the knot
				p.y += signf(d.y if absf(d.y) > 0.01 else 1.0) * push * 0.6
			line.append(p)
		var col := surf.darkened(0.09 + _h(i, 25) * 0.1)
		ci.draw_polyline(line, col, maxf(1.0, lw * 0.5))
	for k in 3:
		ci.draw_arc(knot, kr * (1.0 + k * 0.6), 0, TAU, 20, surf.darkened(0.2 + 0.05 * (2 - k)), maxf(1.0, lw * 0.6))
	ci.draw_circle(knot, kr * 0.7, surf.darkened(0.3))
	# Bevel: light along the top and left, dark along the bottom and right.
	ci.draw_line(r.position + Vector2(rad, lw * 2.0), Vector2(r.end.x - rad, r.position.y + lw * 2.0), surf.lightened(0.18), lw)
	ci.draw_line(Vector2(r.position.x + rad, r.end.y - lw * 2.0), r.end - Vector2(rad, lw * 2.0), surf.darkened(0.2), lw)
	if cord:
		var hole := Vector2(r.position.x + r.size.x * 0.035, r.position.y + r.size.y * 0.5)
		ci.draw_circle(hole, r.size.x * 0.016, surf.darkened(0.5))
		var cc := Color(0.66, 0.55, 0.36)
		var loop := PackedVector2Array()
		for s in 9:
			var tt := float(s) / 8.0
			loop.append(hole + Vector2(-r.size.x * 0.02 - sin(tt * PI) * r.size.x * 0.012, (tt - 0.5) * r.size.y * 0.12 + sin(tt * PI * 2.0) * 2.0))
		ci.draw_polyline(loop, cc.darkened(0.3), lw * 1.6)
		ci.draw_polyline(loop, cc, lw * 0.9)


## Bound boards: two boards side by side, lashed to a pole spine at the left.
static func _bound(ci: CanvasItem, r: Rect2, surf: Color, lw: float) -> void:
	var spine := r.size.x * 0.055
	var br := Rect2(r.position + Vector2(spine * 0.7, r.size.y * 0.01), Vector2(r.size.x - spine * 0.7, r.size.y * 0.98))
	_board(ci, br, surf, lw, false)
	ci.draw_line(Vector2(br.position.x + br.size.x * 0.5, br.position.y + lw * 2), Vector2(br.position.x + br.size.x * 0.5, br.end.y - lw * 2), surf.darkened(0.45), lw * 1.5)
	ci.draw_line(Vector2(br.position.x + br.size.x * 0.5 + lw * 1.5, br.position.y + lw * 2), Vector2(br.position.x + br.size.x * 0.5 + lw * 1.5, br.end.y - lw * 2), surf.lightened(0.12), lw * 0.8)
	var pole := Rect2(r.position + Vector2(0, -r.size.y * 0.005), Vector2(spine, r.size.y * 1.0))
	var wood := Color(0.48, 0.36, 0.24)
	var bands := 6
	for i in bands:
		var t := float(i) / bands
		var shade := 0.25 * absf(t - 0.35) * 2.0
		ci.draw_rect(Rect2(pole.position + Vector2(pole.size.x * t, 0), Vector2(pole.size.x / bands + 0.5, pole.size.y)), wood.darkened(shade))
	var cord := Color(0.66, 0.55, 0.36)
	for k in 4:
		var y := pole.position.y + pole.size.y * (0.12 + 0.25 * k)
		for j in 3:
			var yy := y + j * lw * 2.2
			ci.draw_line(Vector2(pole.position.x - lw, yy), Vector2(pole.end.x + spine * 0.6, yy + lw), cord.darkened(0.25), lw * 1.6)
			ci.draw_line(Vector2(pole.position.x - lw, yy), Vector2(pole.end.x + spine * 0.6, yy + lw), cord, lw * 0.8)


static func _round_rect(r: Rect2, rad: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners := [r.position + Vector2(r.size.x - rad, rad), r.position + Vector2(rad, rad), r.position + Vector2(rad, r.size.y - rad), r.end - Vector2(rad, rad)]
	for q in 4:
		var cc: Vector2 = corners[q]
		for s in 6:
			var ang := -PI * 0.5 * q - PI * 0.5 * float(s) / 5.0
			out.append(cc + Vector2(cos(ang), sin(ang)) * rad)
	return out


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


static func _shift(pts: PackedVector2Array, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + Vector2(d, d))
	return out
