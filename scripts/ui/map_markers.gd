class_name MapMarkers
extends RefCounted
## Other players and your waypoints on both maps (asked for by Block,
## 2026-12-28): one that is off the part of the map shown sits at the edge
## on the side it is, with how far, so you can walk back to it. MapCanvas
## calls this after its own marks and arrows; Maps.view gives the data
## ("arrows" with a "name" for other players, "ways", "here", "back").

const WAY := Color(0.14, 0.36, 0.62)   # your waypoints: woad blue, apart from the camp's ochre
const GAP := Vector2(92.0, 30.0)       # room a label needs along a top or side edge


## The edge markers for this view, in the order drawn: {"kind": "you" |
## "player" | "way" | "back", "at": where on the edge, "to": the spot
## itself (canvas points), "text", "color", "icon"}. `taken` holds edge
## points already used (the camp's), so markers don't sit on each other.
static func edge_marks(canvas: MapCanvas, sz: Vector2, taken: Array = []) -> Array:
	var view: Dictionary = canvas.view
	var here: Variant = view.get("here")
	if not (here is Vector2):
		return []
	var r := MapSurface.inner(sz)
	var inset := inner_edge(canvas, sz)
	var from := canvas.to_local_pt(sz, (here as Vector2).x, (here as Vector2).y)
	var want := []
	for ar in view.get("arrows", []):
		var spot := Vector2(float(ar["x"]), float(ar["z"]))
		if bool(ar["now"]):
			want.append({"kind": "you", "world": spot, "text": "You", "color": ar["color"], "icon": ""})
		elif ar.has("name"):
			want.append({"kind": "player", "world": spot, "color": ar["color"], "icon": "",
				"text": "%s %s" % [str(ar["name"]), Units.length((here as Vector2).distance_to(spot), 0)]})
	for w in view.get("ways", []):
		var spot := Vector2(float(w["x"]), float(w["z"]))
		var label := str(w.get("name", ""))
		if label == "":
			label = MapSigns.sign_name(str(w["icon"]))
		want.append({"kind": "way", "world": spot, "color": WAY, "icon": str(w["icon"]),
			"text": "%s %s" % [label, Units.length((here as Vector2).distance_to(spot), 0)]})
	if view.get("back") is Vector2 and canvas.follow_m > 0.0:
		var spot: Vector2 = view["back"]
		want.append({"kind": "back", "world": spot, "color": MapCanvas.colors(view)["ink"], "icon": "",
			"text": "Map %s" % Units.length((here as Vector2).distance_to(spot), 0)})
	var out := []
	var used := taken.duplicate()
	if canvas.guides:
		used.append(Vector2(inset.position.x, inset.end.y))   # the scale bar's corner
	for m in want:
		var to := canvas.to_local_pt(sz, (m["world"] as Vector2).x, (m["world"] as Vector2).y)
		# The way back shows even while the mapped land is still in the window.
		if r.has_point(to) and str(m["kind"]) != "back":
			continue
		var at := MapCanvas.home_edge(inset, from, to)
		at = _clear_of(used, at, inset)
		used.append(at)
		m["at"] = at
		m["to"] = to
		out.append(m)
	return out


## Where edge markers sit: a little inside the page, and inside the compass
## points when those are drawn.
static func inner_edge(canvas: MapCanvas, sz: Vector2) -> Rect2:
	var ps := canvas.sign_px(sz)
	var by := maxf(16.0, ps * 10.0)
	return MapSurface.inner(sz).grow(-(maxf(by, 34.0) if canvas.guides else by))


## `at` slid along its edge until it is clear of the markers already there.
static func _clear_of(used: Array, at: Vector2, inset: Rect2) -> Vector2:
	var side_edge := minf(at.x - inset.position.x, inset.end.x - at.x) < minf(at.y - inset.position.y, inset.end.y - at.y)
	var axis := Vector2(0, 1) if side_edge else Vector2(1, 0)
	var gap := GAP.y if side_edge else GAP.x
	for k in 12:
		var step := float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0)
		var p := (at + axis * gap * step).clamp(inset.position, inset.end)
		var clear := true
		for u in used:
			var d := (p - (u as Vector2)).abs()
			if d.x < GAP.x and d.y < GAP.y:
				clear = false
				break
		if clear:
			return p
	return at


## Rings round the waypoints on the shown part, and the edge markers for
## everything off it.
static func draw(ci: CanvasItem, canvas: MapCanvas, sz: Vector2, taken: Array = []) -> void:
	var view: Dictionary = canvas.view
	var col := MapCanvas.colors(view)
	var ink: Color = col["ink"]
	var halo: Color = col["halo"]
	var surf: Color = col["surf"]
	var font := canvas.get_theme_default_font()
	var r := MapSurface.inner(sz)
	var ps := canvas.sign_px(sz)
	var fs := clampi(roundi(ps * 6.0), 11, 15)
	for w in view.get("ways", []):
		var p := canvas.to_local_pt(sz, float(w["x"]), float(w["z"]))
		if r.has_point(p):
			MapSigns.draw(ci, str(w["icon"]), p, ps, ink, ink.lerp(surf, 0.3), Color(halo, 0.9))
			ci.draw_arc(p, ps * 8.5, 0, TAU, 24, Color(halo, 0.9), maxf(3.5, ps * 2.0), true)
			ci.draw_arc(p, ps * 8.5, 0, TAU, 24, WAY, maxf(2.0, ps), true)
	for m in edge_marks(canvas, sz, taken):
		var at: Vector2 = m["at"]
		var dir := ((m["to"] as Vector2) - at).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.UP
		var sd := Vector2(-dir.y, dir.x)
		var ln := maxf(16.0, ps * 9.0)
		var c: Color = m["color"]
		ci.draw_circle(at, ln * 0.62, Color(halo, 0.92))
		var icon := str(m["icon"])
		if icon != "":
			MapSigns.draw(ci, icon, at, maxf(1.0, ps * 0.8), ink, ink.lerp(surf, 0.3), Color(halo, 0.9))
			ci.draw_arc(at, ln * 0.66, 0, TAU, 24, c, maxf(2.0, ps), true)
			# A point past the ring, on the side it is.
			var tip := PackedVector2Array([at + dir * ln * 1.15, at + dir * ln * 0.66 + sd * ln * 0.3, at + dir * ln * 0.66 - sd * ln * 0.3])
			ci.draw_colored_polygon(tip, c)
		else:
			var pts := PackedVector2Array([at + dir * ln * 0.9, at - dir * ln * 0.4 + sd * ln * 0.48, at - dir * ln * 0.1, at - dir * ln * 0.4 - sd * ln * 0.48])
			ci.draw_colored_polygon(pts, c)
			pts.append(pts[0])
			ci.draw_polyline(pts, ink, 1.6, true)
		# On a side edge the words go under the marker, clear of the middle of the map.
		var words := at + Vector2(0, ln * 0.6 + fs * 0.6) if absf(dir.x) > absf(dir.y) else at - dir * ln * 1.5
		_text(ci, font, str(m["text"]), words, fs, r, ink, halo)


## A name under another player's arrow on the shown part.
static func name_tag(ci: CanvasItem, canvas: MapCanvas, sz: Vector2, at: Vector2, text: String) -> void:
	var col := MapCanvas.colors(canvas.view)
	var ps := canvas.sign_px(sz)
	_text(ci, canvas.get_theme_default_font(), text, at + Vector2(0, maxf(18.0, ps * 10.0)),
		clampi(roundi(ps * 6.0), 11, 15), MapSurface.inner(sz), col["ink"], col["halo"])


## Text centred on `at`, kept inside the page.
static func _text(ci: CanvasItem, font: Font, text: String, at: Vector2, fs: int, r: Rect2, ink: Color, halo: Color) -> void:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := at - Vector2(tw * 0.5, -fs * 0.35)
	tp = Vector2(clampf(tp.x, r.position.x + 2.0, maxf(r.position.x + 2.0, r.end.x - tw - 2.0)), clampf(tp.y, r.position.y + fs, r.end.y - 2.0)).round()
	ci.draw_string_outline(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(halo, 0.95))
	ci.draw_string(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
