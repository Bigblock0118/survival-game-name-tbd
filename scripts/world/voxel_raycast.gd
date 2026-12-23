class_name VoxelRaycast
extends RefCounted
## Grid traversal (Amanatides & Woo) at cell (0.5 m) resolution. Returns the first
## solid micro cell, the face normal it was entered through, and distance.
## With hit_water, a water cell also stops the ray (aiming to drink).
## With tide too, the sea's top cells that the tide has left (Sea.water_left)
## let it through, as air.


static func cast(world: VoxelWorld, origin: Vector3, dir: Vector3, max_dist: float, hit_water := false, tide := false) -> Dictionary:
	var d := dir.normalized()
	var o := origin * 2.0
	var cell := Vector3i(floori(o.x), floori(o.y), floori(o.z))
	var step := Vector3i(signi(int(signf(d.x))), signi(int(signf(d.y))), signi(int(signf(d.z))))
	var t_delta := Vector3(
		absf(1.0 / d.x) if d.x != 0.0 else INF,
		absf(1.0 / d.y) if d.y != 0.0 else INF,
		absf(1.0 / d.z) if d.z != 0.0 else INF)
	var t_max := Vector3(
		_first(o.x, d.x), _first(o.y, d.y), _first(o.z, d.z))
	var max_t := max_dist * 2.0
	var normal := Vector3i.ZERO
	var t := 0.0
	for _i in 512:
		var m := world.get_micro(cell.x, cell.y, cell.z)
		if world.is_solid_state(m) or (hit_water and m == VoxelDefs.WATER \
				and (not tide or Sea.water_left(world, cell.x, cell.y, cell.z))):
			return {"hit": true, "micro": cell, "normal": normal, "distance": t / 2.0,
				"material": m, "position": origin + d * (t / 2.0)}
		if world.is_shape_state(m):
			var bk := Vector3i(cell.x >> 1, cell.y >> 1, cell.z >> 1)
			var sh := _shape_hit(cell, m, bk, world.piece_boxes(bk.x, bk.y, bk.z, m), origin, d, max_dist)
			if not sh.is_empty():
				return sh
		elif (cell.y & 1) == 1:
			# The open upper half of a step a piece above reaches down into
			# (HalfSteps): a hit there is a hit on that piece's block.
			var pv := world.piece_over_step(cell.x >> 1, cell.y >> 1, cell.z >> 1)
			if not pv.is_empty():
				var pb: Vector3i = pv[0]
				var sh := _shape_hit(cell, int(pv[1]), pb, world.piece_boxes(pb.x, pb.y, pb.z, int(pv[1])), origin, d, max_dist)
				if not sh.is_empty():
					var hc: Vector3i = sh["micro"]
					sh["micro"] = Vector3i(hc.x, pb.y * 2, hc.z)
					return sh
		if t_max.x < t_max.y and t_max.x < t_max.z:
			cell.x += step.x
			t = t_max.x
			t_max.x += t_delta.x
			normal = Vector3i(-step.x, 0, 0)
		elif t_max.y < t_max.z:
			cell.y += step.y
			t = t_max.y
			t_max.y += t_delta.y
			normal = Vector3i(0, -step.y, 0)
		else:
			cell.z += step.z
			t = t_max.z
			t_max.z += t_delta.z
			normal = Vector3i(0, 0, -step.z)
		if t > max_t:
			break
	return {"hit": false}


## Ray against `boxes` (block-local) of the shape m at block `bk`, limited to
## the part inside `cell` (so each cell is tested once). Returns a hit on the
## cell the ray enters, with the box face's normal.
static func _shape_hit(cell: Vector3i, m: int, bk: Vector3i, boxes: Array[AABB], origin: Vector3, d: Vector3, max_dist: float) -> Dictionary:
	var block := Vector3(bk)
	var cbox := AABB(Vector3(cell) * 0.5, Vector3.ONE * 0.5)
	var best := INF
	var best_n := Vector3i.ZERO
	for sb in boxes:
		var box := AABB(block + sb.position, sb.size).intersection(cbox)
		if box.size.x <= 0.0 or box.size.y <= 0.0 or box.size.z <= 0.0:
			continue
		var r := _ray_box(origin, d, box)
		if r.size() == 2 and float(r[0]) < best:
			best = r[0]
			best_n = r[1]
	if best > max_dist:
		return {}
	var p := origin + d * best
	# The cell the hit point lies in (nudged inside the box).
	var inside := p - Vector3(best_n) * 0.001
	var hc := Vector3i(floori(inside.x * 2.0), floori(inside.y * 2.0), floori(inside.z * 2.0))
	return {"hit": true, "micro": hc, "normal": best_n, "distance": best, "material": m, "position": p, "shape": true}


## Slab test: [distance, outward normal of the entry face] or [].
static func _ray_box(o: Vector3, d: Vector3, box: AABB) -> Array:
	var tmin := -INF
	var tmax := INF
	var n := Vector3i.ZERO
	for i in 3:
		var lo := box.position[i]
		var hi := box.position[i] + box.size[i]
		if absf(d[i]) < 1e-9:
			if o[i] < lo or o[i] > hi:
				return []
			continue
		var t1 := (lo - o[i]) / d[i]
		var t2 := (hi - o[i]) / d[i]
		var face := -1 if d[i] > 0.0 else 1
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		if t1 > tmin:
			tmin = t1
			n = Vector3i.ZERO
			n[i] = face
		tmax = minf(tmax, t2)
		if tmin > tmax:
			return []
	if tmax < 0.0:
		return []
	return [maxf(tmin, 0.0), n]


static func _first(o: float, d: float) -> float:
	if d > 0.0:
		return (floorf(o) + 1.0 - o) / d
	if d < 0.0:
		return (o - floorf(o)) / -d
	return INF
