class_name LoadMarkers
extends Node3D
## How loaded a beam or rafter is, drawn on the beam (the building review's
## round 2, Block chose option B on question 95101, 2026-12-27): an outline
## round each block of a run in the "can" colour while its span is well within
## what its timber holds, amber near the limit and red (drawn twice in the
## colour-blind sets) past it. Shown on the run you aim at, and on every run
## within reach while you hold a beam or a rafter pole, so you can see which
## spans are tight before you lay the next one.
## Read only: it draws what `BuildHints` and `Beams` already know.

## Runs this close to the player (in blocks) are marked while a beam is held.
const NEAR_BLOCKS := 14.0
const MAX_RUNS := 24
const REFRESH := 0.5

var _mesh := ImmediateMesh.new()
var _node := MeshInstance3D.new()
var _sig := ""
var _t := 0.0


func _init() -> void:
	_node.mesh = _mesh
	_node.top_level = true
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = false
	_node.material_override = mat
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_node)


func _process(_delta: float) -> void:
	_node.position = -WorldOrigin.at()   # drawn in world coordinates, moved back by the floating origin


## "ok", "amber" or "red" for a run's share of what its timber holds.
static func level_of(rec: Dictionary) -> String:
	var limit := float(rec.get("limit_m", 0.0))
	if limit <= 0.0:
		return "ok"
	var share := float(rec.get("span_m", 0.0)) / limit
	if share > 1.0:
		return "red"
	return "amber" if share >= BuildHints.NEAR else "ok"


## The runs to mark: [[block, level], ...] for every block of the aimed run,
## or, holding a run item, of every run within NEAR_BLOCKS of `pos`.
static func plan(a: GameAuthority, held_item: String, target: Dictionary, pos: Vector3) -> Array:
	var out: Array = []
	var ids := {}
	if str(target.get("kind", "")) == "voxel" and target.has("micro"):
		var mc: Vector3i = target["micro"]
		var b := Vector3i(mc.x >> 1, mc.y >> 1, mc.z >> 1)
		var s := a.world.get_block(b.x, b.y, b.z)
		if VoxelDefs.is_shape(s) and Beams.is_run_state(s):
			var id := Beams.id_at(a.world, b)
			if a.beams.has(id):
				ids[id] = true
	if held_item != "" and Beams.is_run_item(held_item):
		var near: Array = []
		for id in a.beams:
			var blocks: Array = a.beams[id]["blocks"]
			if blocks.is_empty():
				continue
			var d := (Vector3(blocks[blocks.size() / 2]) + Vector3(0.5, 0.5, 0.5)).distance_to(pos)
			if d <= NEAR_BLOCKS:
				near.append([d, id])
		near.sort_custom(func(x, y): return x[0] < y[0])
		for i in mini(near.size(), MAX_RUNS):
			ids[near[i][1]] = true
	for id in ids:
		var rec: Dictionary = a.beams[id]
		var lv := level_of(rec)
		for bb in rec["blocks"]:
			out.append([bb, lv])
	return out


## Redraw when what is marked changes (checked at once when the aim or the
## held item changes, and every REFRESH seconds for the runs near you).
func update(a: GameAuthority, held_item: String, target: Dictionary, pos: Vector3, delta: float) -> void:
	_t -= delta
	var key := "%s|%s|%d" % [held_item, str(target.get("micro", "")), a.world.edit_count]
	if _t > 0.0 and key == _sig.get_slice("#", 0):
		return
	_t = REFRESH
	var marks := plan(a, held_item, target, pos)
	var sig := key + "#" + str(marks)
	if sig == _sig:
		return
	_sig = sig
	_mesh.clear_surfaces()
	if marks.is_empty():
		return
	var set := OutlineColours.current()
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for m in marks:
		var lv: String = m[1]
		var col: Color = set["ok"] if lv == "ok" else (set["risk_amber"] if lv == "amber" else set["risk_red"])
		var box := AABB(Vector3(m[0] as Vector3i), Vector3.ONE).grow(0.03)
		if lv == "red":
			for bb in OutlineColours.no_boxes(box, set):
				_box(bb as AABB, col)
		else:
			_box(box, col)
	_mesh.surface_end()


func _box(a: AABB, c: Color) -> void:
	var p := a.position
	var s := a.size
	var corners := []
	for i in 8:
		corners.append(p + Vector3(s.x * (i & 1), s.y * ((i >> 1) & 1), s.z * ((i >> 2) & 1)))
	for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
		_mesh.surface_set_color(c)
		_mesh.surface_add_vertex(corners[e[0]])
		_mesh.surface_set_color(c)
		_mesh.surface_add_vertex(corners[e[1]])
