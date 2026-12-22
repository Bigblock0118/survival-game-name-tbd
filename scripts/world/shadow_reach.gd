class_name ShadowReach
extends RefCounted
## Far things stop casting the sun's shadows (Block, question 1910,
## 2026-12-22): ground and models well past the shadow distance leave the
## sun's shadow map. The shadow map only covers the shadow distance, but the
## engine draws into it every caster in the long box toward the sun, so on
## the M8 (Radeon 660M) the shadow pass took half the graphics card's time,
## and a low sun drew about 1.7 times the triangles of a high one.
##
## A thing further than `reach` (the shadow distance plus MARGIN_M) from the
## camera, across the ground, goes on FAR_LAYER, which the sun's
## `shadow_caster_mask` leaves out; it is still drawn and lit as before.
## A thing toward the sun keeps casting while its shadow can reach that far:
## a low sun draws a tall thing's shadow hundreds of metres long (a 7 degree
## sun on High lost the shadow of a far hill on near ground without this),
## so its shadow's length (its top above the camera less DROP_M, over the
## sun's height, at most SWEEP_MAX_M) is laid toward the camera. Nearby
## shadows are the same.
##
## An instance (ChunkRenderer, EntityViews) walks its nodes a few at a time
## (`step`, against BUDGET_US a frame) whenever the camera has moved STEP_M
## or every RECHECK_S, so a frame never checks them all at once.

const FAR_LAYER := 1 << 14        # render layer of things that cast no sun shadow (not 16-19: held lights, rain, clouds)
const MARGIN_M := 32.0            # metres past the shadow distance that still cast
const STEP_M := 8.0               # camera movement that starts a new pass
const RECHECK_S := 2.0            # a new pass this often anyway (new nodes, standing still)
const BUDGET_US := 250            # time a pass takes a frame
const DROP_M := 24.0              # ground this far below the camera still gets shadows from far off
const SWEEP_MAX_M := 640.0        # longest shadow kept (a sun just over the horizon)
const SWEEP_PAD := 1.15           # shadows counted this much longer, for the sun moving between rechecks
const TURN_DEG := 0.5             # the sun turning this much starts a recheck
const META := "shadow_reach_light"   # Engine meta: [toward the light, version]

var _todo: Array = []             # nodes still to check this pass
var _cam := Vector3(INF, INF, INF)   # where this pass measures from
var _reach := 0.0
var _age := 0.0                   # seconds since the last pass started
var _light_v := -1                # light_version this pass used


## The layer mask the sun's shadows use: everything but FAR_LAYER.
static func sun_mask() -> int:
	return 0xFFFFFFFF & ~FAR_LAYER


## Metres from the camera that still cast, for a shadow distance; 0 (no
## limit) with shadows off.
static func reach_for(shadow_m: float, shadows: bool) -> float:
	return shadow_m + MARGIN_M if shadows else 0.0


## Metres across the ground from `cam` to the nearest point of the box
## from `lo` to `hi` (x and z).
static func xz_dist(cam: Vector3, lo: Vector2, hi: Vector2) -> float:
	var dx := maxf(0.0, maxf(lo.x - cam.x, cam.x - hi.x))
	var dz := maxf(0.0, maxf(lo.y - cam.z, cam.z - hi.y))
	return sqrt(dx * dx + dz * dz)


## Does something with world bounds `box` cast within `reach` of `cam`? A
## reach of 0 or less: everything casts. Past the reach it still casts when
## it lies toward the light and its shadow is long enough to come back
## within the reach.
static func casts(cam: Vector3, box: AABB, reach: float) -> bool:
	return casts_xz(cam, Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.end.z), box.end.y, reach)


## `casts` for a box from `lo` to `hi` across the ground whose top is at `top`.
static func casts_xz(cam: Vector3, lo: Vector2, hi: Vector2, top: float, reach: float) -> bool:
	if reach <= 0.0 or cam.x == INF:
		return true
	if xz_dist(cam, lo, hi) <= reach:
		return true
	var sweep := shadow_length(top - (cam.y - DROP_M))
	if sweep <= 0.0:
		return false
	var l := light()
	var dir := Vector2(l.x, l.z).normalized() * sweep
	var pad := Vector2(reach, reach)
	return _segment_hits(Vector2(cam.x, cam.z), dir, lo - pad, hi + pad)


## Metres across the ground of the shadow a thing `height` metres tall
## throws now (0 with no light known or straight overhead).
static func shadow_length(height: float) -> float:
	var l := light()
	var flat := Vector2(l.x, l.z).length()
	if height <= 0.0 or l.y <= 0.0 or flat < 0.0001:
		return 0.0
	return minf(SWEEP_MAX_M, height * flat / l.y * SWEEP_PAD)


## Does the segment from `p` to `p + d` touch the box from `lo` to `hi`?
static func _segment_hits(p: Vector2, d: Vector2, lo: Vector2, hi: Vector2) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	for ax in 2:
		if absf(d[ax]) < 0.000001:
			if p[ax] < lo[ax] or p[ax] > hi[ax]:
				return false
			continue
		var a := (lo[ax] - p[ax]) / d[ax]
		var b := (hi[ax] - p[ax]) / d[ax]
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
		if t0 > t1:
			return false
	return true


## Tell the reach where the shadow-casting light is (a unit vector toward
## the sun or moon; WorldLighting each frame). A turn of TURN_DEG or more
## since the last one kept bumps light_version, so passes check again.
static func set_light(toward: Vector3) -> void:
	var cur: Array = Engine.get_meta(META) if Engine.has_meta(META) else [Vector3.ZERO, 0]
	var was: Vector3 = cur[0]
	if was != Vector3.ZERO and rad_to_deg(was.angle_to(toward)) < TURN_DEG:
		return
	Engine.set_meta(META, [toward.normalized(), int(cur[1]) + 1])


## The shadow-casting light's direction as last kept (ZERO: none known, so
## nothing past the reach casts).
static func light() -> Vector3:
	return (Engine.get_meta(META) as Array)[0] if Engine.has_meta(META) else Vector3.ZERO


## Bumped each time the kept light direction changes.
static func light_version() -> int:
	return int((Engine.get_meta(META) as Array)[1]) if Engine.has_meta(META) else 0


## Put `vi` on FAR_LAYER (no sun shadow) or back on the usual layer.
static func set_far(vi: VisualInstance3D, far: bool) -> void:
	var was := vi.layers
	var want := (was & ~(FAR_LAYER | 1)) | (FAR_LAYER if far else 1)
	if want != was:
		vi.layers = want


## Is `vi` on FAR_LAYER now?
static func is_far(vi: VisualInstance3D) -> bool:
	return (vi.layers & FAR_LAYER) != 0


## Bring `vi` to the side of the reach it is on (one node at once, such as a
## node just made).
static func place(vi: VisualInstance3D, cam: Vector3, reach: float) -> void:
	set_far(vi, not casts(cam, vi.global_transform * vi.get_aabb(), reach))


## Start a new pass at once (the reach changed).
func restart() -> void:
	_todo.clear()
	_cam = Vector3(INF, INF, INF)


## Once a frame: carry on the pass, or start one from `nodes` (a Callable
## returning an Array of VisualInstance3D) when the camera has moved STEP_M
## or RECHECK_S has passed. A reach of 0 puts everything back to casting.
func step(cam: Vector3, reach: float, nodes: Callable, delta: float, budget_us := BUDGET_US) -> void:
	_age += delta
	if _todo.is_empty():
		var moved := _cam.x == INF or cam.distance_to(_cam) >= STEP_M
		if not moved and _age < RECHECK_S and is_equal_approx(reach, _reach) and _light_v == light_version():
			return
		_todo = nodes.call()
		_cam = cam
		_reach = reach
		_age = 0.0
		_light_v = light_version()
	var t0 := Time.get_ticks_usec()
	while not _todo.is_empty():
		var n = _todo.pop_back()
		if is_instance_valid(n) and (n as Node).is_inside_tree():
			var vi := n as VisualInstance3D
			set_far(vi, not casts(_cam, vi.global_transform * vi.get_aabb(), _reach))
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break


## Nodes left in this pass (tests).
func pending() -> int:
	return _todo.size()
