class_name PieceForms
extends RefCounted
## The outlines pieces of stone, bone and antler are worked from and to
## (PieceMoveModels; plan approved by Block, 2026-12-28), as cells seen from
## above. A form is a list of parts in data/hand_moves/*.json "forms", in
## centimetres with the piece's middle at 0, 0: "oval" [x, z, half width, half
## depth], "rect" [x0, z0, x1, z1], "poly" [x, z, x, z ...] or "line" [x, z,
## x, z ...] "w" wide ("w2" at its far end). "h" is how high it stands, "round"
## falls off to its rim, "of" is the item or colour it is made of when that
## isn't the stock, "from" the first stage it is there in and "until" the last,
## and "cut" one that is sunk into what lies under it.

const META := "survival_piece_forms"
const SHAPES := ["oval", "rect", "poly", "line"]


static func parts(name: String) -> Array:
	return (HandMoves.cfg().get("forms", {}) as Dictionary).get(name, [])


## The cells of each part of a form: [{Vector2i: how far in from the rim, 0 to
## 1}], for cells of `v` metres; worked out once and kept.
static func cells(name: String, v: float) -> Array:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var kept: Dictionary = Engine.get_meta(META)
	var key := "%s:%.4f" % [name, v]
	if not kept.has(key):
		var out := []
		for p: Dictionary in parts(name):
			out.append(_cells(p, v * 100.0))
		kept[key] = out
	return kept[key]


## Every cell of a form, whichever part it is in.
static func all(name: String, v: float) -> Dictionary:
	var out := {}
	for p: Dictionary in cells(name, v):
		out.merge(p)
	return out


static func _cells(p: Dictionary, v: float) -> Dictionary:
	var box := _box(p)
	var out := {}
	for x in range(floori(box.position.x / v) - 1, ceili(box.end.x / v) + 1):
		for z in range(floori(box.position.y / v) - 1, ceili(box.end.y / v) + 1):
			var d := _depth(p, Vector2(x + 0.5, z + 0.5) * v)
			if d > 0.0:
				out[Vector2i(x, z)] = minf(1.0, d)
	return out


static func points(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		out.append(Vector2(float(flat[i]), float(flat[i + 1])))
	return out


static func _box(p: Dictionary) -> Rect2:
	if p.has("oval"):
		var o: Array = p["oval"]
		return Rect2(float(o[0]) - float(o[2]), float(o[1]) - float(o[3]), float(o[2]) * 2.0, float(o[3]) * 2.0)
	var pts := points(p["rect"] if p.has("rect") else p["poly"] if p.has("poly") else p["line"])
	var out := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		out = out.expand(q)
	return out.grow(maxf(float(p.get("w", 0.0)), float(p.get("w2", 0.0))) * 0.5)


## How far inside a part a place lies: 0 or less outside, 1 in its middle.
static func _depth(p: Dictionary, at: Vector2) -> float:
	if p.has("oval"):
		var o: Array = p["oval"]
		return 1.0 - Vector2((at.x - float(o[0])) / float(o[2]), (at.y - float(o[1])) / float(o[3])).length()
	if p.has("rect"):
		var r: Array = p["rect"]
		var half := minf(float(r[2]) - float(r[0]), float(r[3]) - float(r[1])) * 0.5
		return minf(minf(at.x - float(r[0]), float(r[2]) - at.x), minf(at.y - float(r[1]), float(r[3]) - at.y)) / half
	if p.has("poly"):
		var pts := points(p["poly"])
		if not Geometry2D.is_point_in_polygon(at, pts):
			return 0.0
		var near := INF
		for i in pts.size():
			near = minf(near, at.distance_to(Geometry2D.get_closest_point_to_segment(at, pts[i], pts[(i + 1) % pts.size()])))
		return maxf(0.001, near / (minf(_box(p).size.x, _box(p).size.y) * 0.5))
	var line := points(p["line"])
	var from := float(p.get("w", 2.0)) * 0.5
	var to := float(p.get("w2", p.get("w", 2.0))) * 0.5
	var best := -1.0
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])
		var t := (i + q.distance_to(line[i]) / maxf(0.001, line[i].distance_to(line[i + 1]))) / (line.size() - 1)
		best = maxf(best, 1.0 - at.distance_to(q) / maxf(0.1, lerpf(from, to, t)))
	return best


## `n` places spread evenly over several lines, each [x, z, x, z ...] in cm:
## the first line's, then the next one's. In metres.
static func along(lines: Array, n: int) -> Array:
	var out := []
	for i in lines.size():
		var here := roundi(float(n) * (i + 1) / lines.size()) - out.size()
		var pts := points(lines[i])
		var total := 0.0
		for j in pts.size() - 1:
			total += pts[j].distance_to(pts[j + 1])
		for k in here:
			var go := total * (k + 0.5) / here
			for j in pts.size() - 1:
				var step := pts[j].distance_to(pts[j + 1])
				if go <= step or j == pts.size() - 2:
					out.append(pts[j].lerp(pts[j + 1], clampf(go / maxf(0.001, step), 0.0, 1.0)) * 0.01)
					break
				go -= step
	return out


## How far a place (metres) is from the nearest of the lines, in metres.
static func off_lines(lines: Array, at: Vector2) -> float:
	var near := INF
	for l: Array in lines:
		var pts := points(l)
		for j in pts.size() - 1:
			near = minf(near, (at * 100.0).distance_to(Geometry2D.get_closest_point_to_segment(at * 100.0, pts[j], pts[j + 1])))
	return near * 0.01


## Every form is a list of parts that can be drawn; every craft that starts
## from one names forms that are there, and looks that fit.
static func validate(hm: Dictionary, rid: String, c: Dictionary, errors: Array[String]) -> void:
	var forms: Dictionary = hm.get("forms", {})
	var names := [str(c["piece"])]
	for l in c["stages"]:
		var d: Dictionary = l if l is Dictionary else {"look": l}
		var look := str(d.get("look", ""))
		if not PieceMoveModels.LOOKS.has(look):
			errors.append("hand_moves.json: %s has look '%s', which a piece can't show" % [rid, look])
			continue
		for k in ["form", "by"]:
			if d.has(k):
				names.append(str(d[k]))
		for k in PieceMoveModels.NEEDS.get(PieceMoveModels.LOOKS[look], []):
			if not d.has(k):
				errors.append("hand_moves.json: %s needs '%s' for look '%s'" % [rid, k, look])
	for f in names:
		if not forms.has(f):
			errors.append("hand_moves.json: %s has unknown form '%s'" % [rid, f])
			continue
		for p: Dictionary in forms[f]:
			if not SHAPES.any(func(s: String) -> bool: return p.has(s)):
				errors.append("hand_moves.json: form '%s' has a part with no shape" % f)
