class_name ContactShade
extends MultiMeshInstance3D
## The soft dark ring on the ground round the foot of a tree, a stump or a
## stone lying about (asked for by Block, 2026-12-28), so they stand on the
## ground instead of on a flat carpet. Blocks get theirs from the mesher
## (corner shading) and everything gets a little from ambient occlusion on
## Medium and High; this is on every preset. One MultiMesh of flat discs for
## the things within FAR_M of the camera, so one draw call, placed again by
## EntityViews when the camera has moved a few metres. The four numbers of an
## instance's custom data are how far the level ground reaches from its middle
## (-x, +x, -z, +z, metres), so a disc never hangs out over a step's edge.

const FAR_M := 32.0
const TREE_REACH_M := 0.60    # the ring round a trunk
const STONE_REACH_M := 0.14   # round a stone
const LIFT_M := 0.012         # over the ground, so the two don't fight
const WALL_M := 4.0           # "no edge near"


func _init() -> void:
	name = "ContactShade"
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/entities/contact_shade.gdshader")
	mat.set_shader_parameter("far_m", FAR_M)
	mat.render_priority = -1   # under water, smoke and everything else see-through
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Place the discs for what stands within reach of `focus` before the camera
## next moves `slack` metres.
func place(world: VoxelWorld, entities: EntityManager, focus: Vector3, slack: float) -> void:
	var spots: Array = []
	if world != null:
		for e in entities.within_xz(focus, FAR_M + slack, ["tree", "stump"]):
			spots.append([e["pos"], float(e.get("radius", 0.2)), TREE_REACH_M])
		for e in entities.within_xz(focus, FAR_M * 0.5 + slack, ["item"]):
			if str((GameData.item(str(e.get("item", ""))).get("look", {}) as Dictionary).get("shape", "")) == "rock":
				spots.append([e["pos"], 0.09, STONE_REACH_M])
	multimesh.instance_count = spots.size()
	for i in spots.size():
		var at: Vector3 = spots[i][0]
		var r: float = spots[i][1]
		var full: float = r + float(spots[i][2])
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(full, 1.0, full)), at + Vector3(0, LIFT_M, 0)))
		var c := level_reach(world, at, full)
		# In shares of the disc's own radius, as the shader measures.
		multimesh.set_instance_custom_data(i, Color(c.x / full, c.y / full, c.z / full, c.w / full))


## How far the ground stays level from `at` toward -x, +x, -z and +z, looked at
## in half-metre cells out to `r` (WALL_M where it doesn't end).
static func level_reach(world: VoxelWorld, at: Vector3, r: float) -> Vector4:
	var out := Vector4(WALL_M, WALL_M, WALL_M, WALL_M)
	var y := at.y - 0.25   # in the cell it stands on
	for k in 4:
		var dir := Vector3(-1.0 if k == 0 else (1.0 if k == 1 else 0.0), 0.0, -1.0 if k == 2 else (1.0 if k == 3 else 0.0))
		var along := at.x if k < 2 else at.z
		var far := along + r * (dir.x + dir.z)
		var edge := floorf(along * 2.0) * 0.5 + (0.5 if k % 2 == 1 else 0.0)
		while (edge < far) if k % 2 == 1 else (edge > far):
			var p := Vector3(at.x, y, at.z) + dir * (absf(edge - along) + 0.25)
			if not world.is_solid_micro(floori(p.x * 2.0), floori(p.y * 2.0), floori(p.z * 2.0)):
				out[k] = absf(edge - along)
				break
			edge += 0.5 if k % 2 == 1 else -0.5
	return out
