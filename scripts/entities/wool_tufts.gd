class_name WoolTufts
extends RefCounted
## The loose tufts of a moulting sheep (WoolPluck; docs/design/
## farm-work-by-hand.md): where they lie on its flanks and back, how they and the
## short coat under them look, which one a look line is on, and their marks.
## Drawn from what the sheep keeps, so every player sees the same. Looks only.

const REACH_M := 3.2
const SNAP_M := 0.085
const ROWS := [0.66, 0.51]             # heights up the flank
const COLS := [0.21, 0.0, -0.21]       # along the body, shoulder to rump
const BACK := [0.24, 0.08, -0.08, -0.24]
const FLANK_X := 0.2
const BACK_Y := 0.785
## The sheep's own red-brown, a little paler where it lifts off (Block, 2026-12-29:
## "sheep wool should match the sheeps color"), and darker where it is gone.
const LOOSE := [Color(0.55, 0.35, 0.21), Color(0.48, 0.3, 0.18), Color(0.61, 0.4, 0.26)]
const SHORT := Color(0.3, 0.19, 0.12)
const UNDER := Color(0.4, 0.25, 0.15)


static func count() -> int:
	return ROWS.size() * COLS.size() * 2 + BACK.size()


## Tuft `k`'s middle on the sheep, in its own frame: one flank, the other, the back.
static func spot(k: int) -> Vector3:
	var side := ROWS.size() * COLS.size()
	if k >= side * 2:
		return Vector3(0, BACK_Y, BACK[k - side * 2])
	var i := k % side
	return Vector3(FLANK_X * (1.0 if k < side else -1.0), ROWS[i / COLS.size()], COLS[i % COLS.size()])


## Which way the coat faces there.
static func out(k: int) -> Vector3:
	var p := spot(k)
	return Vector3.UP if is_zero_approx(p.x) else Vector3(signf(p.x), 0, 0)


static func place(e: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), e["pos"])


static func nearest(free: Array, k: int) -> int:
	var best := int(free[0])
	for i: int in free:
		if spot(i).distance_to(spot(k)) < spot(best).distance_to(spot(k)):
			best = i
	return best


## The tuft a look line is on: {"spot", "pos", "bare"}, bare where the wool is
## gone; {} when on none.
static func aim(e: Dictionary, origin: Vector3, dir: Vector3) -> Dictionary:
	var xf := place(e)
	var free := WoolPluck.open(e)
	var best := {}
	var best_d := INF
	for k in count():
		var p := xf * spot(k)
		if (origin - p).dot(xf.basis * out(k)) <= 0.0 or origin.distance_to(p) > REACH_M:
			continue   # on the far side
		var d := CarcassMarks._off(origin, dir, p)
		if d > SNAP_M * (1.0 if free.has(k) else 0.7) or d >= best_d:
			continue
		best_d = d
		best = {"spot": k, "pos": p, "bare": not free.has(k)}
	return best


static func near(e: Dictionary, origin: Vector3, dir: Vector3) -> bool:
	return origin.distance_to(e["pos"]) < REACH_M and EntityManager.aabb_of(e).grow(0.2).intersects_ray(origin, dir) != null


## Marks on the tufts this side: gold, white under the aim.
static func draw_marks(im: ImmediateMesh, e: Dictionary, eye: Vector3, aimed: int) -> void:
	var xf := place(e)
	var seen := WoolPluck.open(e).filter(func(k: int) -> bool: return (eye - xf * spot(k)).dot(xf.basis * out(k)) > 0.0)
	if seen.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in seen:
		var n := xf.basis * out(k)
		CarcassMarks.square(im, xf * spot(k) + n * 0.045, n, xf.basis.z, 0.018, true, k == aimed)
	im.surface_end()


## What of the sheep's look the wool changes, for AnimalModels.look_key.
static func look(e: Dictionary) -> String:
	if not e.has(WoolPluck.MOULT):
		return ""
	var did := WoolPluck.done(e).duplicate()
	did.sort()
	return "|moult" + ",".join(did)


## Loose tufts hanging off the coat of sheep model `body`, and the short dark
## coat where they are gone.
static func dress(body: Node3D, e: Dictionary) -> void:
	if not e.has(WoolPluck.MOULT):
		return
	var free := WoolPluck.open(e)
	for s: float in [-1.0, 1.0]:   # the winter coat lies over its pale saddle patch until it is plucked
		AnimalModels.box(body, Vector3((FLANK_X + 0.003) * s, (ROWS[0] + ROWS[1]) * 0.5, 0), Vector3(0.012, 0.3, 0.62), AnimalModels._flat(UNDER))
	for k in count():
		var n := out(k)
		var p := spot(k)
		var flat := Vector3(0.17, 0.012, 0.15) if n == Vector3.UP else Vector3(0.012, 0.14, 0.19)
		if not free.has(k):
			AnimalModels.box(body, p + n * 0.012, flat, AnimalModels._flat(SHORT if k % 2 == 0 else SHORT.lightened(0.06)))
			continue
		for i in 3:
			var along := (i - 1) * 0.055
			var drop := 0.03 * ((k + i) % 3 - 1)
			var at := p + n * (0.012 + 0.012 * ((k + i) % 2)) + Vector3(0, 0.0 if n == Vector3.UP else drop, along)
			if n == Vector3.UP:
				at.x += drop
			AnimalModels.box(body, at, Vector3(0.07, 0.045, 0.05) if n == Vector3.UP else Vector3(0.045, 0.075, 0.05), AnimalModels._flat(LOOSE[(k + i) % 3]))
