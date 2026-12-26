class_name WorldOrigin
extends RefCounted
## The floating origin (Block, 2026-12-26: a world that feels endless;
## `docs/design/world-origin.md`). Godot's official builds keep positions in
## single precision, which its documentation calls fine on foot only within
## about 8 km of the origin. So the drawn world is kept centred on the camera:
## `main` (the parent of every world node) is moved by minus `at()` whenever
## the camera strays more than SHIFT_M from it.
##
## Game state, saves and every node's own `position` stay in world
## coordinates; only `global_position` (what is drawn) is shifted. So:
## - code that reads a `global_position` as a place in the world uses
##   `world_of(node)`, and code that puts a node at a place in the world by
##   its global position uses `place(node, at)`;
## - shaders that read world positions add the `world_origin` shader global
##   (`project.godot`). The origin is always a whole multiple of STEP, so a
##   texture that repeats every metre (or any power of two up to STEP) reads
##   the same from the shifted position, and adding the origin back to a
##   node's or a vertex's shifted position gives the same float as before.
##
## The origin lives in Engine metadata (static vars on class_name scripts can
## be re-initialised), and only ever moves in x and z: heights are left alone,
## so height fog and everything read by height stay as they are.

## The origin moves in whole steps of this many metres (a region).
const STEP := 512
## The camera may stray this far (m, in x or z) from the origin before it moves.
const SHIFT_M := 1024.0
const META := "world_origin"


## The origin, in world coordinates (y always 0).
static func at() -> Vector3:
	return Engine.get_meta(META) if Engine.has_meta(META) else Vector3.ZERO


## Where `n` is in the world (its global position with the origin added back).
static func world_of(n: Node3D) -> Vector3:
	return n.global_position + at()


## Put `n` at the world position `p` by its global position.
static func place(n: Node3D, p: Vector3) -> void:
	n.global_position = p - at()


## A world position turned into the shifted, drawn one.
static func drawn(p: Vector3) -> Vector3:
	return p - at()


## The origin the camera at world position `p` should have: the current one
## while `p` is within SHIFT_M of it in x and z, else `p` rounded to STEP.
static func origin_for(p: Vector3, current: Vector3) -> Vector3:
	if absf(p.x - current.x) <= SHIFT_M and absf(p.z - current.z) <= SHIFT_M:
		return current
	return Vector3(roundi(p.x / STEP) * STEP, 0.0, roundi(p.z / STEP) * STEP)


## Move the origin to `o` (whole STEPs, y 0): `root` (main) is moved by minus
## it and shaders are told. Returns true if it moved.
static func set_origin(root: Node3D, o: Vector3) -> bool:
	var was := at()
	if o == was:
		return false
	Engine.set_meta(META, o)
	if root != null:
		root.position = -o
	RenderingServer.global_shader_parameter_set("world_origin", o)
	return true


## Once a frame: keep the origin near `camera` (world nodes under `root`).
static func follow(root: Node3D, camera: Node3D) -> bool:
	if camera == null or not camera.is_inside_tree():
		return false
	var cur := at()
	return set_origin(root, origin_for(camera.global_position + cur, cur))


## Back to no shift (a new world, the start screen, tests).
static func reset(root: Node3D = null) -> void:
	Engine.set_meta(META, Vector3.ZERO)
	if root != null:
		root.position = Vector3.ZERO
	RenderingServer.global_shader_parameter_set("world_origin", Vector3.ZERO)
