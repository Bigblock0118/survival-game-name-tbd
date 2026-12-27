class_name RemainsMeshes
extends RefCounted
## How a player's remains are drawn (Remains; Block, question 95501): their
## own body (PlayerModel, with their look and what they wore) lying on its
## back where they fell, and their gear heaped at its side: a low bundle with
## the models of the first few things on top.

## How high the lying body's back is lifted, so it rests on the ground.
const LIFT := 0.14
## Size of the bundle the heap lies on.
const BUNDLE := Vector3(0.5, 0.12, 0.42)
const BUNDLE_COLOUR := Color(0.42, 0.31, 0.2)


## The registry's mesh hook: builds the body and the heap under `root`.
static func mesh_hook(ev: EntityViews, e: Dictionary, root: Node3D, _mi: MeshInstance3D, _mat: StandardMaterial3D) -> Material:
	root.add_child(build(e, _bundle_material(ev)))
	return null


## The remains `e` as one node, its origin at the feet.
static func build(e: Dictionary, bundle_mat: Material) -> Node3D:
	var turn := Node3D.new()
	turn.name = "Remains"
	turn.rotation.y = float(e.get("yaw", 0.0))
	var worn: Dictionary = (e.get("worn", {}) as Dictionary).duplicate()
	var body := PlayerModel.build(worn, Callable(), str(e.get("body", "male")), e.get("look", {}))
	body.name = "Body"
	# Feet at the origin, head along -Z, face up.
	body.rotation.x = -PI * 0.5
	body.position.y = LIFT
	turn.add_child(body)
	turn.add_child(heap(Remains.gear(e), bundle_mat))
	return turn


## The heap beside the body: a bundle with up to Remains.SHOWN things on it.
static func heap(gear: Array, bundle_mat: Material) -> Node3D:
	var h := Node3D.new()
	h.name = "Heap"
	h.position = Remains.HEAP_AT
	var bundle := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = BUNDLE
	bundle.mesh = bm
	bundle.material_override = bundle_mat
	bundle.position.y = BUNDLE.y * 0.5
	h.add_child(bundle)
	var shown := 0
	for st in gear:
		if shown >= Remains.SHOWN:
			break
		var look := ItemDefs.look_id(st)
		if not VoxelItems.has_model(look):
			continue
		var m := VoxelItems.mesh(look)
		if m == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m
		var ang := shown * 2.4
		var r := 0.06 + 0.04 * float(shown % 3)
		var at := Vector3(cos(ang) * r, BUNDLE.y + 0.03 * float(shown / 2), sin(ang) * r)
		var b := Basis(Vector3.UP, ang)
		if VoxelItems.is_voxelized(look):   # made standing: laid flat on the heap
			b = b * Basis(Vector3.RIGHT, PI * 0.5)
			at.y += maxf(VoxelItems.lie(look), 0.0)
		mi.transform = Transform3D(b, at)
		h.add_child(mi)
		shown += 1
	return h


## One bundle material for every remains, kept on the view.
static func _bundle_material(ev: EntityViews) -> Material:
	if ev != null and ev.has_meta("remains_bundle"):
		return ev.get_meta("remains_bundle")
	var m := StandardMaterial3D.new()
	m.albedo_color = BUNDLE_COLOUR
	m.roughness = 1.0
	if ev != null:
		ev.set_meta("remains_bundle", m)
	return m
