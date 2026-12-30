class_name CarcassSpots
extends RefCounted
## Where the places to cut lie on a carcass (ButcheryCuts; Block, 2026-12-29;
## docs/design/butchery.md), laid out over its body as CarcassShape measured
## it: along the belly, over the skin, across the back or round a joint. Kept
## once a species, step and count. Same frame as CarcassShape. Main thread only.

const TALL_M := 1.2         # a carcass as tall as this has no places along its top


## The places of the current step: {"pts", "norms", "owner" (the place each
## cell of the grid belongs to), "joints" (what comes away with each group),
## "shape" (CarcassShape.measure)}.
static func layout(e: Dictionary) -> Dictionary:
	return layout_as(e, str(ButcheryCuts.look(e).get("look", "dots")), maxi(1, ButcheryCuts.total(e)))


static func layout_as(e: Dictionary, lk: String, n: int) -> Dictionary:
	if WhaleCuts.has(e["species"]):
		return WhaleCuts.layout(e)
	var key := "%s|%d|%s|%d" % [AnimalModels.look_key(e), int(e.get("step", 0)), lk, n]
	var kept := CarcassShape.cache()
	if not kept.has(key):
		kept[key] = _one(e) if n == 1 else _lay_out(CarcassShape.measure(e), lk, n)
	return kept[key]


## A single cut, on a small fish or a jellyfish: the middle of what is aimed at.
static func _one(e: Dictionary) -> Dictionary:
	var b: AABB = AimShapes.animal(e)["bound"]
	var l := maxf(b.size.x, b.size.z)
	return {"pts": [Vector3(b.get_center().x, b.end.y, b.get_center().z)], "norms": [Vector3.UP], "joints": [], "owner": PackedInt32Array(),
		"shape": {"c": l / CarcassShape.ROWS, "l": l, "w": minf(b.size.x, b.size.z), "z0": b.position.z, "z1": b.end.z, "limbs": []}}


static func _lay_out(m: Dictionary, lk: String, n: int) -> Dictionary:
	var out := {"pts": [], "norms": [], "joints": [], "shape": m, "owner": PackedInt32Array()}
	var fill := [0, 0]   # the places that share the body's cells between them
	match lk:
		"skin":
			var line := ButcheryCuts.line_of(n)
			_cut_line(out, m, line, true)
			_patches(out, m, n - line, 0.78)
			fill = [line, n]
		"pluck":
			_patches(out, m, n, 1.0)
			fill = [0, n]
		"open":
			_cut_line(out, m, n, false)
		"strips":
			_strips(out, m, n)
			fill = [0, n]
		"joint":
			_joints(out, m, n)
		"ring":
			for k in n:
				var a := TAU * (k + 0.5) / n
				_put(out, m, mid_x(m) + cos(a) * float(m["w"]) * 0.36, mid_z(m) + sin(a) * float(m["l"]) * 0.36)
		"head":
			_head(out, m, n)
		_:
			for k in n:
				var z := lerpf(m["z1"], m["z0"], (k + 0.5) / n)
				_put(out, m, _across(m, z, 0.5), z)
	if int(fill[1]) > int(fill[0]):
		out["owner"] = _share(out["pts"], m, fill[0], fill[1])
	return out


static func mid_x(m: Dictionary) -> float:
	return _across(m, mid_z(m), 0.5)


static func mid_z(m: Dictionary) -> float:
	return (float(m["z0"]) + float(m["z1"])) * 0.5


## x at a share of the body's width in this row, 1 at the belly.
static func _across(m: Dictionary, z: float, f: float) -> float:
	var r := CarcassShape.row(m, z)
	return lerpf(r[0], r[1], f)


## x at a share of the way over the body in this row, up one side and down the
## other, 1 at the belly: on a big round one the places lie down its flanks.
static func _over(m: Dictionary, z: float, f: float) -> float:
	if float(m["top"]) > TALL_M:   # nobody sees over it: keep to its two flanks
		f = f * 0.6 if f < 0.5 else 1.0 - (1.0 - f) * 0.6
	var r := CarcassShape.row(m, z)
	var c: float = m["c"]
	var way := [0.0]
	var last := Vector2(float(r[0]) + c * 0.5, CarcassShape.height(m, float(r[0]) + c * 0.5, z))
	var xs := [last.x]
	while last.x + c < float(r[1]):
		var p := Vector2(last.x + c, CarcassShape.height(m, last.x + c, z))
		way.append(float(way[-1]) + minf(last.distance_to(p), c * 3.0))   # a fin on the way counts little
		xs.append(p.x)
		last = p
	for i in range(1, xs.size()):
		if float(way[i]) >= f * float(way[-1]):
			return lerpf(xs[i - 1], xs[i], inverse_lerp(way[i - 1], way[i], f * float(way[-1])))
	return xs[-1]


static func _put(out: Dictionary, m: Dictionary, x: float, z: float) -> void:
	(out["pts"] as Array).append(Vector3(x, CarcassShape.height(m, x, z), z))
	(out["norms"] as Array).append(CarcassShape.normal(m, x, z))


static func _put_at(out: Dictionary, p: Vector3) -> void:
	(out["pts"] as Array).append(p)
	(out["norms"] as Array).append(Vector3.UP)


## The upper leg at the front or the back, or {}.
static func leg(m: Dictionary, front: bool) -> Dictionary:
	var best := {}
	for l: Dictionary in m["limbs"]:
		if l["kind"] == "leg" and ((l["at"] as Vector3).z > mid_z(m)) == front and (best.is_empty() or (l["at"] as Vector3).y > (best["at"] as Vector3).y):
			best = l
	return best


## `n` places along the belly from the chest to the tail; a skin's go on down
## the inside of the legs.
static func _cut_line(out: Dictionary, m: Dictionary, n: int, legs: bool) -> void:
	var fore := leg(m, true)
	var hind := leg(m, false)
	var each := 0
	if legs and n >= 5 and not fore.is_empty() and not hind.is_empty() and not bool(m["flat"]):
		each = 2 if n >= 8 else 1
	var belly := n - 2 * each
	var f := 0.5 if bool(m["flat"]) else 0.86
	for k in belly:
		var z := lerpf(m["z1"], m["z0"], (k + 0.5) / belly)
		_put(out, m, _over(m, z, f), z)
	for l: Dictionary in [fore, hind]:
		for k in each:
			var p: Vector3 = l["at"] + ((l["box"] as AABB).get_center() - (l["at"] as Vector3)) * (0.55 + 0.6 * k)
			_put_at(out, Vector3(p.x, CarcassShape.top_at(l["tris"], p.x, p.z, p.y), p.z))


## `n` patches spread evenly over the body, from its back to `to` of the way
## to the belly.
static func _patches(out: Dictionary, m: Dictionary, n: int, to: float) -> void:
	if n <= 0:
		return
	var lanes := clampi(roundi(sqrt(n * float(m["w"]) * to / maxf(float(m["l"]), 0.001))), 1, n)
	var at := 0
	for r in lanes:
		var size := n / lanes + (1 if r < n % lanes else 0)
		for k in size:
			var t := (k + 0.5) / size
			var z := lerpf(m["z1"], m["z0"], t if r % 2 == 0 else 1.0 - t)   # there and back, so a sweep runs on
			_put(out, m, _over(m, z, to * (1.0 - (r + 0.5) / lanes)), z)
		at += size


## Strips cut over the body from one side to the other, one beside the next.
static func _strips(out: Dictionary, m: Dictionary, n: int) -> void:
	var gs := ButcheryCuts.groups("strips", n)
	for i in gs.size():
		var size := int(gs[i][1]) - int(gs[i][0])
		var z := lerpf(m["z1"], m["z0"], (i + 0.5) / gs.size())
		for k in size:
			_put(out, m, _over(m, z, lerpf(0.9, 0.1, 0.5 if size == 1 else float(k) / (size - 1))), z)


## The joints: the neck, the shoulders, the hips (a tail where there are no
## legs) and then across the back, each a short row of cuts.
static func _joints(out: Dictionary, m: Dictionary, n: int) -> void:
	var gs := ButcheryCuts.groups("joint", n)
	var js := []
	for l: Dictionary in m["limbs"]:
		if l["kind"] == "head" and js.is_empty():
			js.append(["head", 0.0])
	for front in [true, false]:
		if not leg(m, front).is_empty():
			js.append(["fore" if front else "hind", 0.0])
	if leg(m, false).is_empty():
		for l: Dictionary in m["limbs"]:
			if l["kind"] == "tail":
				js.append(["tail", 0.0])
				break
	js = js.slice(0, gs.size())
	var backs := gs.size() - js.size()
	for b in backs:
		js.append(["back", (b + 1.0) / (backs + 1.0)])
	for i in gs.size():
		var size := int(gs[i][1]) - int(gs[i][0])
		var at := float(js[i][1])
		for k in size:
			var t := (k + 0.5) / size
			match str(js[i][0]):
				"head", "tail", "back":
					var f := 0.03 if js[i][0] == "head" else 0.97 if js[i][0] == "tail" else lerpf(0.16, 0.84, at)
					var z := lerpf(m["z1"], m["z0"], f)
					_put(out, m, _over(m, z, lerpf(0.88, 0.12, t)), z)
				_:
					var p: Vector3 = leg(m, js[i][0] == "fore")["at"]
					var z2 := clampf(p.z + (0.5 - t) * float(m["l"]) * 0.26, m["z0"], m["z1"])
					var r := CarcassShape.row(m, z2)
					_put(out, m, clampf(p.x, lerpf(r[0], r[1], 0.3), lerpf(r[0], r[1], 0.9)), z2)
		(out["joints"] as Array).append(js[i][0])


## Round the root of each tusk, on the front of the head.
static func _head(out: Dictionary, m: Dictionary, n: int) -> void:
	var head := {}
	for l: Dictionary in m["limbs"]:
		if l["kind"] == "head":
			head = l
	if head.is_empty():
		_joints(out, m, n)
		return
	var b: AABB = head["box"]
	for g: Array in ButcheryCuts.groups("head", n):
		var size := int(g[1]) - int(g[0])
		var side := 0.68 if int(g[0]) == 0 else 0.42
		for k in size:
			var x := lerpf(b.position.x, b.end.x, side)
			var z := lerpf(b.end.z, b.position.z, 0.12 + 0.5 * (k + 0.5) / size)
			_put_at(out, Vector3(x, CarcassShape.top_at(head["tris"], x, z, b.get_center().y), z))


## Which of places `a` up to `b` each cell of the body is nearest to, -1 off it.
static func _share(pts: Array, m: Dictionary, a: int, b: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var nx: int = m["nx"]
	var nz: int = m["nz"]
	var h: PackedFloat32Array = m["h"]
	out.resize(nx * nz)
	out.fill(-1)
	for j in nz:
		for i in nx:
			var x: float = (m["o"] as Vector3).x + (i + 0.5) * float(m["c"])
			if h[j * nx + i] <= CarcassShape.NONE:
				continue
			var z: float = (m["o"] as Vector3).z + (j + 0.5) * float(m["c"])
			var best := INF
			for k in range(a, b):
				var p: Vector3 = pts[k]
				var d := Vector2(p.x - x, p.z - z).length_squared()
				if d < best:
					best = d
					out[j * nx + i] = k
	return out
