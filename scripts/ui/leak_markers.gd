class_name LeakMarkers
extends Node3D
## Red outlines on the blocks where the room you stand in leaks (the building
## review's round 2, Block chose option B on question 95101, 2026-12-27).
## The HUD used to say only "Open gaps here: 2"; this marks which blocks:
## the room cells next to open sky, one box per opening (`Shelters.room_at`,
## "gaps"). Shown only in a roofed space with walls on three sides that
## isn't closed yet; a closed shelter's allowed gaps aren't marked.
## Read only: it draws what `Shelters.evaluate` already worked out.

var _mesh := ImmediateMesh.new()
var _node := MeshInstance3D.new()
var _sig := ""


func _init() -> void:
	_node.mesh = _mesh
	_node.top_level = true
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.no_depth_test = true   # seen through the wall pieces round the gap
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_node.material_override = mat
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_node)


func _process(_delta: float) -> void:
	_node.position = -WorldOrigin.at()   # drawn in world coordinates, moved back by the floating origin


## The boxes to mark for a structure result (`Shelters.evaluate`): [AABB],
## empty unless the player is in a partial shelter that leaks.
static func boxes_for(structure: Dictionary) -> Array:
	var out: Array = []
	if str(structure.get("class", "none")) != "partial":
		return out
	var room: Dictionary = structure.get("room", {})
	if room.is_empty() or bool(room.get("closed", false)) or bool(room.get("too_big", false)):
		return out
	for g in room.get("gaps", []):
		var lo: Vector3i = g["lo"]
		var hi: Vector3i = g["hi"]
		out.append(AABB(Vector3(lo), Vector3(hi - lo + Vector3i.ONE)))
	return out


## Redraw for a new structure result; does nothing while the boxes are the same.
func show_for(structure: Dictionary) -> void:
	var boxes := boxes_for(structure)
	var sig := str(boxes)
	if sig == _sig:
		return
	_sig = sig
	_mesh.clear_surfaces()
	if boxes.is_empty():
		return
	var col: Color = OutlineColours.no()
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for b in boxes:
		for bb in OutlineColours.no_boxes((b as AABB).grow(0.02)):   # drawn twice in the colour-blind sets
			_box(bb as AABB, col)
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
