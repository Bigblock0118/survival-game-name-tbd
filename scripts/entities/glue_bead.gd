class_name GlueBead
extends RefCounted
## The glossy bead where glue or pitch was worked into a piece (Block,
## 2026-12-28: "a glossy bead when optional glue/pitch is applied"): beside
## the head where it meets the haft, or on top of a piece with no head of its
## own. Dark for pitch and tar, amber for hide glue. Looks only.

const PITCH := Color(0.13, 0.065, 0.025)
const GLUE := Color(0.62, 0.38, 0.1)


## Add the bead to `root` for piece `e` (a workpiece, or HandAssembly's
## moving piece), in the piece's own frame `frame`. Nothing when it has no
## glue. `cache` keeps the two materials.
static func add(root: Node3D, e: Dictionary, frame: Transform3D, cache: Dictionary) -> void:
	if not e.has("glued"):
		return
	var spots := _spots(e)
	var mat := _material(str(e.get("glued_with", "")), cache)
	for s in spots:
		var mi := VoxelShapes.cached_node("glue.bead", _mesh)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var k := float(s.w) / 0.012
		mi.transform = frame * Transform3D(Basis().scaled(Vector3(k, k, k)), Vector3(s.x, s.y, s.z))
		root.add_child(mi)


## Where the beads sit (w: how big), in the piece's frame.
static func _spots(e: Dictionary) -> Array:
	var h := HandMoveModels.head(e) if HandMoves.applies(e) or e.has("n") else {}
	if h.is_empty():
		return [Vector4(0.0, 0.055, 0.0, 0.016)]
	var xf: Transform3D = h["xf"]
	var bb := xf * (h["mesh"] as Mesh).get_aabb()
	var at := bb.get_center()
	var inward := -1.0 if at.x >= 0.0 else 1.0
	var r := maxf(0.012, at.y)   # the haft's radius
	var x := at.x + inward * (bb.size.x * 0.5 + r * 0.4)   # on the pale haft, clear of the head
	return [Vector4(x, r * 1.9, 0.0, r * 0.95), Vector4(x + inward * r * 0.8, r * 1.5, r * 0.75, r * 0.6),
		Vector4(x + inward * r * 0.2, r * 1.3, -r * 0.85, r * 0.6)]


static func _material(with: String, cache: Dictionary) -> Material:
	var col := PITCH if with.contains("pitch") or with.contains("tar") else GLUE
	var m: StandardMaterial3D = cache.get(col)
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.16
		m.metallic_specular = 0.6
		m.emission_enabled = true   # a glint that reads in shade
		m.emission = col * 0.12
		cache[col] = m
	return m


static func _mesh() -> Mesh:
	var g := VoxelShapes.new(0.006, true)
	g.ball(Vector3.ZERO, 0.012, Color.WHITE, Vector3(1.0, 0.7, 1.0))
	return g.mesh()
