class_name GhostPart
extends RefCounted
## A faint outline of the part a piece lying on the ground needs for the stage
## it is on, resting where the work goes (Block, 2026-12-28: players should see
## what a half-finished piece wants next; docs/design/craft-cues.md). Drawn
## from the part's own ground model, so it has the part's shape. Shown only
## with Tip help on (question 114402).

const MATERIAL_META := "ghost_part_material"
const GROUP := "ghost_part"
const COLOR := Color(1.0, 0.93, 0.62, 0.36)
const LIFT := 0.035     # m above the piece
const GAP := 0.2        # m between two ghosts
const MOST := 3


## The items the piece's current stage takes (liquids have no shape to show).
## None for clay formed by hand, which shows its next piece in gold itself.
static func needs(e: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if str(Crafting.recipe_of(e).get("kind", "")) != "steps" or ClayForm.applies(e):
		return out
	for k: String in Crafting.current_stage(e).get("uses", {}):
		if GameData.items().has(k) and out.size() < MOST:
			out.append(k)
	return out


static func material() -> StandardMaterial3D:
	if Engine.has_meta(MATERIAL_META):
		return Engine.get_meta(MATERIAL_META)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = COLOR
	Engine.set_meta(MATERIAL_META, m)
	return m


## Under `root`, which already holds the piece's own meshes.
static func add(views: EntityViews, e: Dictionary, root: Node3D) -> void:
	var parts := needs(e)
	if parts.is_empty():
		return
	var top := 0.0
	for c in root.get_children():
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh != null:
			top = maxf(top, (mi.transform * mi.mesh.get_aabb()).end.y)
	var along := Basis(Vector3.UP, GroundLook.turn(int(e.get("id", 0)))) * Vector3.RIGHT
	for i in parts.size():
		var from := root.get_child_count()
		var at := along * (GAP * (i - (parts.size() - 1) * 0.5)) + Vector3(0, top + LIFT, 0)
		if not views._stock_model(Quality.make_stack(parts[i]), root, int(e.get("id", 0)) * 11 + i, 1.0, at):
			continue
		for k in range(from, root.get_child_count()):
			var mi := root.get_child(k) as MeshInstance3D
			mi.material_override = material()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = StepGuide.helping()
			mi.add_to_group(GROUP)


## Tip help was switched: the outlines already built follow it.
static func show_all(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group(GROUP):
		(n as MeshInstance3D).visible = StepGuide.helping()
