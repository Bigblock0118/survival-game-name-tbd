class_name VoxelRaycast
extends RefCounted
## Grid traversal (Amanatides & Woo) at cell (0.5 m) resolution. Returns the first
## solid micro cell, the face normal it was entered through, and distance.
## With hit_water, a water cell also stops the ray (aiming to drink).


static func cast(world: VoxelWorld, origin: Vector3, dir: Vector3, max_dist: float, hit_water := false) -> Dictionary:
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
		if world.is_solid_state(m) or (hit_water and m == VoxelDefs.WATER):
			return {"hit": true, "micro": cell, "normal": normal, "distance": t / 2.0,
				"material": m, "position": origin + d * (t / 2.0)}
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


static func _first(o: float, d: float) -> float:
	if d > 0.0:
		return (floorf(o) + 1.0 - o) / d
	if d < 0.0:
		return (o - floorf(o)) / -d
	return INF
