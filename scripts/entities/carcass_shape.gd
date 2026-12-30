class_name CarcassShape
extends RefCounted
## The shape of a carcass as it lies, for the places to cut on it
## (CarcassSpots; docs/design/butchery.md): the upper side of its body as a
## grid of heights, and its limbs and where they join. Read from the drawn
## model itself, so a new or changed animal needs nothing here. Measured once
## a species and step, and kept. Main thread only.
##
## Everything is in the carcass's own frame at full size: head to +z, y up from
## the ground, and the belly to +x when it lies on its side.

const META := "survival_carcass_shapes"
const ROWS := 30            # cells along the body
const COLS := 44            # at most this many across
const FIN_ROWS := 9         # what is shorter than this along the body may be a fin
const NONE := -1000.0       # no body over this cell


static func cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)


## Where the carcass's frame stands in the world, as it is drawn.
static func place(e: Dictionary) -> Transform3D:
	var xf := AimShapes.animal_xf(e)
	return Transform3D(xf.basis.scaled(Vector3.ONE * Husbandry.scale_of(e)), xf.origin)


# --- the body ---------------------------------------------------------------

## The body's upper side: {"c" (cell, m), "o" (the grid's corner), "nx", "nz",
## "h" (heights, NONE off the body), "rows" ([x0, x1] of the body in each row
## or []), "all" (heights with the fins), "top" (its usual height), "z0", "z1" (its rows without the thin ends), "w", "l", "limbs",
## "flat" (it lies belly down)}.
static func measure(e: Dictionary) -> Dictionary:
	var key := "m|%s|%d" % [AnimalModels.look_key(e), int(e.get("step", 0))]
	var kept := cache()
	if kept.has(key):
		return kept[key]
	var trunk := PackedVector3Array()
	var bound: Array[AABB] = []
	var limbs := []
	var model := AnimalModels.build(e, Butchery.steps(e).size())
	if model != null:
		model.scale = Vector3.ONE
		var body: Node3D = model.get_node("Body")
		for i in body.get_child_count():
			var c := body.get_child(i) as Node3D
			if c == null or not c.visible:
				continue
			var kind := _kind(c)
			if kind == "":
				_faces(c, body.transform * c.transform, trunk, bound)
				continue
			var tris := PackedVector3Array()
			var lb: Array[AABB] = []
			_faces(c, body.transform * c.transform, tris, lb)
			if not tris.is_empty():
				limbs.append({"kind": kind, "at": body.transform * c.position, "child": i, "tris": tris, "box": _merged(lb)})
		model.free()
	if trunk.is_empty():
		trunk = _box_faces(Animals.size_of(e))
		var size := Animals.size_of(e)
		bound = [AABB(Vector3(-size.y * 0.5, 0, -size.x * 0.5), Vector3(size.y, size.z, size.x))]
	var out := _grid(trunk, _merged(bound))
	out["limbs"] = limbs
	out["flat"] = str(e.get("species", "")) in AnimalModels.LIE_FLAT
	kept[key] = out
	return out


## What a part of the model is: "" for the body itself.
static func _kind(c: Node3D) -> String:
	if c is MeshInstance3D:
		return ""
	var n := String(c.name)
	for k in [["Head", "head"], ["Neck", "head"], ["Ear", "head"], ["Tail", "tail"], ["Leg", "leg"], ["@", "leg"]]:
		if n.begins_with(k[0]):
			return k[1]
	return ""


static func _faces(n: Node3D, xf: Transform3D, out: PackedVector3Array, bound: Array[AABB]) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append_array(xf * (n as MeshInstance3D).mesh.get_faces())
		bound.append(xf * (n as MeshInstance3D).mesh.get_aabb())
	for c in n.get_children():
		if c is Node3D and (c as Node3D).visible:
			_faces(c, xf * (c as Node3D).transform, out, bound)


## An animal with no model: its size, lying on its side.
static func _box_faces(size: Vector3) -> PackedVector3Array:
	var b := BoxMesh.new()
	b.size = Vector3(size.y, size.z, size.x)
	return Transform3D(Basis.IDENTITY, Vector3(0, size.z * 0.5, 0)) * b.get_faces()


static func _merged(boxes: Array[AABB]) -> AABB:
	var out := boxes[0]
	for b in boxes:
		out = out.merge(b)
	return out


static func _grid(tris: PackedVector3Array, b: AABB) -> Dictionary:
	var c := maxf(maxf(b.size.z / ROWS, b.size.x / COLS), 0.002)
	var nx := maxi(1, ceili(b.size.x / c))
	var nz := maxi(1, ceili(b.size.z / c))
	var o := Vector3(b.get_center().x - nx * c * 0.5, 0.0, b.get_center().z - nz * c * 0.5)
	var h := PackedFloat32Array()
	h.resize(nx * nz)
	h.fill(NONE)
	for i in range(0, tris.size(), 3):
		var p := tris[i]
		var q := tris[i + 1]
		var r := tris[i + 2]
		var det := (q.x - p.x) * (r.z - p.z) - (r.x - p.x) * (q.z - p.z)
		if absf(det) < 1e-9:
			continue   # upright
		var lo_x := minf(p.x, minf(q.x, r.x))
		var hi_x := maxf(p.x, maxf(q.x, r.x))
		var lo_z := minf(p.z, minf(q.z, r.z))
		var hi_z := maxf(p.z, maxf(q.z, r.z))
		# Half a level block's top (most are): all of it at once, and any cell a
		# good part of it lies over, so blocks smaller than a cell count too.
		var level := absf(p.y - q.y) < 0.0001 and absf(p.y - r.y) < 0.0001 and absf(det) > (hi_x - lo_x) * (hi_z - lo_z) * 0.99
		var slack := 0.3 if level else 0.0
		var i0 := maxi(0, ceili((lo_x - o.x) / c - 0.501 - slack))
		var i1 := mini(nx - 1, floori((hi_x - o.x) / c - 0.499 + slack))
		var j0 := maxi(0, ceili((lo_z - o.z) / c - 0.501 - slack))
		var j1 := mini(nz - 1, floori((hi_z - o.z) / c - 0.499 + slack))
		for j in range(j0, j1 + 1):
			var z := o.z + (j + 0.5) * c - p.z
			for k in range(i0, i1 + 1):
				if level:
					if p.y > h[j * nx + k]:
						h[j * nx + k] = p.y
					continue
				var x := o.x + (k + 0.5) * c - p.x
				var u := (x * (r.z - p.z) - (r.x - p.x) * z) / det
				var v := ((q.x - p.x) * z - x * (q.z - p.z)) / det
				if u >= -0.001 and v >= -0.001 and u + v <= 1.002:
					h[j * nx + k] = maxf(h[j * nx + k], p.y + u * (q.y - p.y) + v * (r.y - p.y))
	var out := {"c": c, "o": o, "nx": nx, "nz": nz, "h": h, "w": 0.0, "l": 0.0}
	_no_fins(out)
	_rows(out)
	return out


## Takes big upright and sideways fins off the grid: what stands well above
## (or outside) the body and is shorter along it than FIN_ROWS.
static func _no_fins(m: Dictionary) -> void:
	var nx: int = m["nx"]
	var nz: int = m["nz"]
	if nz <= FIN_ROWS * 2:
		return
	var h: PackedFloat32Array = m["h"]
	m["all"] = h
	var tops := Array(h).filter(func(y: float) -> bool: return y > 0.0)
	if tops.is_empty():
		return
	tops.sort()
	var step: float = tops[tops.size() / 2] * 0.3
	var own := h.duplicate()
	for i in nx:
		var least := PackedFloat32Array()   # the lowest of the FIN_ROWS from each row on
		for j in nz - FIN_ROWS + 1:
			var y := INF
			for k in FIN_ROWS:
				y = minf(y, h[(j + k) * nx + i])
			least.append(y)
		for j in nz:
			var body := NONE
			for k in range(maxi(0, j - FIN_ROWS + 1), mini(least.size(), j + 1)):
				body = maxf(body, least[k])
			if h[j * nx + i] > maxf(body, 0.0) + step:
				own[j * nx + i] = body if body > 0.0 else NONE   # the body goes on under it
	m["h"] = own


## How wide the body is in each row, leaving fins and thin edges out, and where
## it is broad enough to work.
static func _rows(m: Dictionary) -> void:
	var nx: int = m["nx"]
	var h: PackedFloat32Array = m["h"]
	var rows := []
	var tops := []
	var widest := 0.0
	for j in int(m["nz"]):
		var hs := []
		for i in nx:
			if h[j * nx + i] > NONE:
				hs.append(h[j * nx + i])
		if hs.is_empty():
			rows.append([])
			tops.append(0.0)
			continue
		hs.sort()
		var level: float = hs[hs.size() / 2] * 0.45
		tops.append(hs[hs.size() / 2])
		var best := [0, -1]
		var from := -1
		for i in nx + 1:
			var on := i < nx and h[j * nx + i] >= level
			if on and from < 0:
				from = i
			elif not on and from >= 0:
				if i - from > int(best[1]) - int(best[0]) + 1:
					best = [from, i - 1]
				from = -1
		var x0: float = (m["o"] as Vector3).x + int(best[0]) * float(m["c"])
		var x1: float = (m["o"] as Vector3).x + (int(best[1]) + 1) * float(m["c"])
		rows.append([x0, x1])
		widest = maxf(widest, x1 - x0)
	var j0 := rows.size() - 1
	var j1 := 0
	for j in rows.size():
		if not (rows[j] as Array).is_empty() and float(rows[j][1]) - float(rows[j][0]) >= widest * 0.45:
			j0 = mini(j0, j)
			j1 = maxi(j1, j)
	m["rows"] = rows
	# Fins and flippers standing up or spread out are not worked: the body goes
	# on under them. "all" still knows how high they are.
	if not m.has("all"):
		m["all"] = h
	var usual := tops.filter(func(y: float) -> bool: return y > 0.0)
	usual.sort()
	var tall: float = usual[usual.size() / 2] if not usual.is_empty() else 0.0
	var own := h.duplicate()
	for j in rows.size():
		var most := minf(tops[j], tall * 1.2) * 1.5
		for i in nx:
			var x: float = (m["o"] as Vector3).x + (i + 0.5) * float(m["c"])
			if (rows[j] as Array).is_empty() or x < float(rows[j][0]) or x > float(rows[j][1]) or h[j * nx + i] > most:
				own[j * nx + i] = NONE
	m["h"] = own
	m["top"] = tall
	m["z0"] = (m["o"] as Vector3).z + j0 * float(m["c"])
	m["z1"] = (m["o"] as Vector3).z + (j1 + 1) * float(m["c"])
	m["w"] = widest
	m["l"] = float(m["z1"]) - float(m["z0"])


static func row(m: Dictionary, z: float) -> Array:
	var rows: Array = m["rows"]
	var j := clampi(floori((z - (m["o"] as Vector3).z) / float(m["c"])), 0, rows.size() - 1)
	for d in rows.size():
		for k in [j + d, j - d]:
			if k >= 0 and k < rows.size() and not (rows[k] as Array).is_empty():
				return rows[k]
	return [0.0, 0.0]


## The body's height over (x, z), of the nearest cell that has any.
static func height(m: Dictionary, x: float, z: float) -> float:
	var nx: int = m["nx"]
	var nz: int = m["nz"]
	var h: PackedFloat32Array = m["h"]
	var i := clampi(floori((x - (m["o"] as Vector3).x) / float(m["c"])), 0, nx - 1)
	var j := clampi(floori((z - (m["o"] as Vector3).z) / float(m["c"])), 0, nz - 1)
	for d in 9:
		var best := NONE
		for dj in range(-d, d + 1):
			for di in range(-d, d + 1):
				if i + di >= 0 and i + di < nx and j + dj >= 0 and j + dj < nz:
					best = maxf(best, h[(j + dj) * nx + i + di])
		if best > NONE:
			return best
	return 0.0


static func normal(m: Dictionary, x: float, z: float) -> Vector3:
	var d := float(m["c"]) * 2.0
	return Vector3(height(m, x - d, z) - height(m, x + d, z), d * 2.0, height(m, x, z - d) - height(m, x, z + d)).normalized()


## How high a limb's own faces reach over (x, z), or `other` beside it.
static func top_at(tris: PackedVector3Array, x: float, z: float, other: float) -> float:
	var best := NONE
	for i in range(0, tris.size(), 3):
		var p := tris[i]
		var q := tris[i + 1]
		var r := tris[i + 2]
		var det := (q.x - p.x) * (r.z - p.z) - (r.x - p.x) * (q.z - p.z)
		if absf(det) < 1e-9:
			continue
		var u := ((x - p.x) * (r.z - p.z) - (r.x - p.x) * (z - p.z)) / det
		var v := ((q.x - p.x) * (z - p.z) - (x - p.x) * (q.z - p.z)) / det
		if u >= 0.0 and v >= 0.0 and u + v <= 1.0:
			best = maxf(best, p.y + u * (q.y - p.y) + v * (r.y - p.y))
	return best if best > NONE else other
