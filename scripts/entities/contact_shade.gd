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
## (-x, +x, -z, +z, metres), so a disc never hangs out over a step's edge. The
## disc is flat, so its transform's height carries how much of it the foot of
## the thing covers: the dark starts there and not under the roots.

const FAR_M := 32.0
const TREE_REACH_M := 0.95    # the ring round a trunk, out from its roots
const STONE_REACH_M := 0.16   # round a stone
const LIFT_M := 0.012         # over the ground, so the two don't fight
const WALL_M := 4.0           # "no edge near"
## How much wider than its trunk (`radius`) a tree's foot is drawn, where the
## roots spread; smoke_damp_and_contact holds these to the models.
const FOOT := {"birch": 2.1, "oak": 2.1, "crab_apple": 2.0, "hornbeam": 1.85, "beech": 1.55, "linden": 1.6, "maple": 1.6,
	"ash": 1.45, "alder": 1.3, "yew": 1.3}
const FOOT_ELSE := 1.4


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
			spots.append([e["pos"], foot_r(e), TREE_REACH_M])
		for e in entities.within_xz(focus, FAR_M * 0.5 + slack, ["item"]):
			if str((GameData.item(str(e.get("item", ""))).get("look", {}) as Dictionary).get("shape", "")) == "rock":
				spots.append([e["pos"], 0.09, STONE_REACH_M])
	multimesh.instance_count = spots.size()
	for i in spots.size():
		var at: Vector3 = spots[i][0]
		var r: float = spots[i][1]
		var full: float = r + float(spots[i][2])
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(full, r / full, full)), at + Vector3(0, LIFT_M, 0)))
		var c := level_reach(world, at, full)
		# In shares of the disc's own radius, as the shader measures.
		multimesh.set_instance_custom_data(i, Color(c.x / full, c.y / full, c.z / full, c.w / full))


## How far a tree's or stump's foot reaches from its middle, metres.
static func foot_r(e: Dictionary) -> float:
	var r: float = e.get("radius", 0.2)
	return r * foot_of(str(e.get("species", ""))) if str(e["type"]) == "tree" else r


## How many times its trunk's radius a tree's foot is wide.
static func foot_of(species: String) -> float:
	return FOOT.get(species, FOOT_ELSE)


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
