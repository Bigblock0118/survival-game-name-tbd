class_name VoxelMover
extends RefCounted
## Axis-separated AABB movement against micro voxels and entity colliders.
## Deterministic and physics-engine free, so a co-op server can re-run it.
## Auto-steps up ledges up to STEP_HEIGHT (one 0.5 m cell).

const STEP_HEIGHT := 0.5
const MAX_SUBSTEP := 0.2

var world: VoxelWorld
var entities: EntityManager
var half_width := 0.3
var height := 1.75


func _init(w: VoxelWorld, e: EntityManager) -> void:
	world = w
	entities = e


func collides(pos: Vector3) -> bool:
	var lo := Vector3(pos.x - half_width, pos.y, pos.z - half_width)
	var hi := Vector3(pos.x + half_width, pos.y + height, pos.z + half_width)
	var x0 := floori(lo.x * 2.0)
	var y0 := floori(lo.y * 2.0)
	var z0 := floori(lo.z * 2.0)
	var x1 := floori(hi.x * 2.0 - 0.0001)
	var y1 := floori(hi.y * 2.0 - 0.0001)
	var z1 := floori(hi.z * 2.0 - 0.0001)
	var body := AABB(lo, hi - lo)
	for my in range(y0, y1 + 1):
		for mz in range(z0, z1 + 1):
			for mx in range(x0, x1 + 1):
				if world.cell_blocks_box(mx, my, mz, body):
					return true
	if entities != null:
		var box := AABB(lo, hi - lo)
		for a in entities.colliders_near(pos):
			if box.intersects(a):
				return true
	return false


## Moves `pos` by `motion`. Returns {pos, on_floor, hit_ceiling, blocked_h,
## stepped}, `stepped` being how far steps up lifted it.
func move(pos: Vector3, motion: Vector3, allow_step: bool) -> Dictionary:
	if collides(pos):
		pos = _unstick(pos)
	var steps := maxi(1, int(ceil(maxf(absf(motion.x), maxf(absf(motion.y), absf(motion.z))) / MAX_SUBSTEP)))
	var part := motion / float(steps)
	var on_floor := false
	var hit_ceiling := false
	var blocked_h := false
	var lifted := 0.0
	for _s in steps:
		# Horizontal first (with step-up), then vertical.
		for axis in [0, 2]:
			var r := _axis(pos, axis, part[axis])
			if r[1]:
				if allow_step:
					var stepped := _try_step(pos, axis, part[axis])
					if stepped != pos:
						lifted += maxf(stepped.y - pos.y, 0.0)
						pos = stepped
						continue
				blocked_h = true
			pos = r[0]
		var ry := _axis(pos, 1, part.y)
		pos = ry[0]
		if ry[1]:
			if part.y < 0.0:
				on_floor = true
			else:
				hit_ceiling = true
	if not on_floor and motion.y <= 0.0:
		on_floor = collides(pos + Vector3(0, -0.02, 0))
	return {"pos": pos, "on_floor": on_floor, "hit_ceiling": hit_ceiling, "blocked_h": blocked_h, "stepped": lifted}


func _axis(pos: Vector3, axis: int, delta: float) -> Array:
	if delta == 0.0:
		return [pos, false]
	var np := pos
	np[axis] += delta
	if not collides(np):
		return [np, false]
	# Binary search for the furthest free fraction.
	var lo := 0.0
	var hi := 1.0
	for _i in 10:
		var mid := (lo + hi) * 0.5
		var tp := pos
		tp[axis] += delta * mid
		if collides(tp):
			hi = mid
		else:
			lo = mid
	var out := pos
	out[axis] += delta * lo
	return [out, true]


func _try_step(pos: Vector3, axis: int, delta: float) -> Vector3:
	# Only step when standing on something.
	if not collides(pos + Vector3(0, -0.05, 0)):
		return pos
	var up := _axis(pos, 1, STEP_HEIGHT)
	var raised: Vector3 = up[0]
	if raised.y - pos.y < 0.05:
		return pos
	var fwd := _axis(raised, axis, delta)
	var moved: Vector3 = fwd[0]
	if absf(moved[axis] - pos[axis]) < absf(delta) * 0.5:
		return pos
	var down := _axis(moved, 1, -(STEP_HEIGHT + 0.05))
	return down[0]


func _unstick(pos: Vector3) -> Vector3:
	var p := pos
	for _i in 64:
		if not collides(p):
			return p
		p.y += 0.5
	return p
