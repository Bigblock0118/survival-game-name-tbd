class_name HaulerMeshes
## How EntityViews draws haulers: the travois and the sledge (pack models or
## built ones), lashed logs and the bundle they carry. Moved out of
## entity_views.gd by the second code review (Block, 2026-12-18), like
## PieceMeshes. Each takes the EntityViews it builds for (`ev`).

## A pole travois, built facing +Z (toward whoever pulls it): two poles in a
## V, crossing at hand height in front, their butts dragging on the ground
## behind, with two crossbars and a woven withy deck; a bundle rides on it
## while it holds anything.
static func _travois_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	# Block's hauling sled pack: the pack's travois, its grip about 1 m ahead.
	var pack := _hauler_pack(ev, "travois", root, -0.4, [])
	if pack != null:
		if Storage.used(e) > 0:
			_hauler_bundle(ev, root, pack, 0.28, 0.3)
		return null
	var pole := ev._surf("bark.pine", Color(0.55, 0.45, 0.3), Color.WHITE, 6.0)
	var tip := Vector3(0, 0.95, 1.05)
	var lb := Vector3(-0.5, 0.03, -1.35)
	var rb := Vector3(0.5, 0.03, -1.35)
	root.add_child(EntityViews._stick_between(lb, tip + Vector3(-0.04, 0.08, 0.12), 0.04, pole))
	root.add_child(EntityViews._stick_between(rb, tip + Vector3(0.04, 0.08, 0.12), 0.04, pole))
	var bars: Array = []
	for t in [0.45, 0.82]:
		var l: Vector3 = tip.lerp(lb, t)
		var r: Vector3 = tip.lerp(rb, t)
		bars.append([l, r])
		root.add_child(EntityViews._stick_between(l + Vector3(-0.08, 0.04, 0), r + Vector3(0.08, 0.04, 0), 0.025, pole))
	var f: Vector3 = (bars[0][0] + bars[0][1]) * 0.5
	var k: Vector3 = (bars[1][0] + bars[1][1]) * 0.5
	var deck := BoxMesh.new()
	deck.size = Vector3((bars[1][1] - bars[1][0]).length() * 0.85, 0.03, f.distance_to(k))
	mi.mesh = deck
	mi.position = (f + k) * 0.5 + Vector3(0, 0.02, 0)
	mi.rotation.x = -atan2(f.y - k.y, f.z - k.z)
	mat.albedo_color = Color(0.6, 0.52, 0.34)
	if Storage.used(e) > 0:
		var bundle := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.3
		bundle.mesh = sm
		bundle.position = mi.position + Vector3(0, 0.15, 0)
		bundle.material_override = ev._surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.6, 0.52, 0.4), 6.0)
		root.add_child(bundle)
	return ev._surf("surface.weave", mat.albedo_color, Color.WHITE, 6.0)


## A plank sledge, built facing +Z: two runners turned up at the front, a
## lashed plank deck across them and two cord traces up to hand height; its
## load shows as a covered heap.
static func _sledge_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var wood := ev._surf("surface.wood", Color(0.6, 0.48, 0.32), Color(0.82, 0.76, 0.68), 6.0)
	var cord := ev._surf("surface.tinder", Color(0.72, 0.64, 0.46), Color(0.85, 0.8, 0.7), 8.0)
	# Block's hauling sled pack: the pack's sled with our own traces (its
	# short tow rope hidden) running about 2 m ahead to hand height.
	var pack := _hauler_pack(ev, "wooden_sled", root, 0.0, ["Tow_rope_preview", "Tow grip"])
	if pack != null:
		if not e.has("ox"):   # an ox's traces are drawn on its yoke (CattleModels)
			root.add_child(VoxelShapes.cached_node("hauler.traces", _traces_mesh))
		if Storage.used(e) > 0:
			var heap := VoxelShapes.cached_node("hauler.heap", _heap_mesh)
			heap.position = _cargo_at(ev, pack)
			root.add_child(heap)
		return null
	for x in [-0.36, 0.36]:
		var run := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.07, 0.1, 1.7)
		run.mesh = rb
		run.position = Vector3(x, 0.05, -0.05)
		run.material_override = wood
		root.add_child(run)
		var up := MeshInstance3D.new()
		var ub := BoxMesh.new()
		ub.size = Vector3(0.07, 0.1, 0.32)
		up.mesh = ub
		up.position = Vector3(x, 0.15, 0.88)
		up.rotation.x = -0.8
		up.material_override = wood
		root.add_child(up)
		root.add_child(EntityViews._stick_between(Vector3(x, 0.26, 0.98), Vector3(x * 0.2, 0.95, 2.0), 0.012, cord))
	var deck := BoxMesh.new()
	deck.size = Vector3(0.9, 0.05, 1.45)
	mi.mesh = deck
	mi.position = Vector3(0, 0.125, -0.1)
	mat.albedo_color = Color(0.62, 0.5, 0.34)
	if Storage.used(e) > 0:
		var heap := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.7, 0.3, 1.1)
		heap.mesh = hb
		heap.position = Vector3(0, 0.3, -0.12)
		heap.material_override = ev._surf("surface.hide", Color(0.55, 0.45, 0.33), Color(0.8, 0.72, 0.62), 4.0)
		root.add_child(heap)
	return ev._surf("surface.wood", mat.albedo_color, Color(0.85, 0.8, 0.72), 4.0)


## A hauler from Block's sled pack (hand-built voxel scene "hauler.<file>"
## since question 702, in the pack's frame with its CargoPoint), turned
## to face +Z like the built ones (the pack faces -Z) and moved `back` along
## Z; `hide` names pack parts left out. Null when the file is missing.
static func _hauler_pack(ev: EntityViews, file: String, root: Node3D, back: float, hide: Array) -> Node3D:
	var n := ModelMeshes.instance(VoxelItems.PATH + "hauler." + file)
	if n == null:
		return null
	for c in n.get_children():
		if hide.has(str(c.name)):
			c.queue_free()
	n.rotation.y = PI
	n.position.z = back
	root.add_child(n)
	return n


## What a hauler shows besides moving: a load (1) and a lashed log (2).
static func _hauler_state(ev: EntityViews, e: Dictionary) -> int:
	return int(Storage.used(e) > 0) + (2 if e.has("log") else 0) + 4 * Lifting.cargo_of(e).size() + (64 if e.has("ox") else 0) + 128 * Carts.wheels_of(e).size()


## A log lashed onto a hauler (Haulers, question 151): lying along it, its
## butt dragging behind, with two cord lashings.
static func _hauler_log(_ev: EntityViews, lg: Dictionary, root: Node3D) -> void:
	var r := float(lg.get("radius", 0.2))
	var length := float(lg.get("length", 2.0))
	var sp := str(lg.get("species", "oak"))
	var key := "hauler.log.%s.%.2f.%.1f" % [sp, r, length]
	root.add_child(VoxelShapes.cached_node(key, _log_mesh.bind(sp, r, length)))


## A lashed log in voxel cubes (Block, question 961): lying along the hauler
## nose up a little, butt dragging behind, two cord bands round it.
static func _log_mesh(species: String, r: float, length: float) -> Mesh:
	var g := VoxelShapes.new(clampf(r * 0.25, 0.03, 0.06))
	var axis := Vector3(0.0, sin(0.12), cos(0.12))
	var c := Vector3(0, r + 0.12, 0.25 - length * 0.5)
	g.rod(c - axis * length * 0.5, c + axis * length * 0.5, r, TrapVoxels.LOG_BARK.get(species, TrapVoxels.LOG_BARK["pine"]))
	for z: float in [0.0, -0.6]:
		var at := c + axis * ((z - c.z) / axis.z)
		g.ring(at, axis, r + g.v * 0.5, g.v * 0.5, CORD_TONES)
	return g.mesh()


## Where the pack's CargoPoint sits in the hauler root's space.
static func _cargo_at(ev: EntityViews, pack: Node3D) -> Vector3:
	var cp := pack.get_node_or_null("CargoPoint") as Node3D
	var local := cp.position if cp != null else Vector3(0, 0.3, 0)
	return pack.transform * local


## A wrapped bundle riding on a hauler at its CargoPoint.
static func _hauler_bundle(ev: EntityViews, root: Node3D, pack: Node3D, r: float, h: float) -> void:
	var bundle := VoxelShapes.cached_node("hauler.bundle.%.2f.%.2f" % [r, h], _bundle_mesh.bind(r, h))
	bundle.position = _cargo_at(ev, pack) + Vector3(0, h * 0.4, 0)
	root.add_child(bundle)


# --- voxel parts (Block, 2026-12-20, question 961) --------------------------------

const CORD_TONES := [Color8(196, 164, 112), Color8(164, 132, 86)]
const WRAP_TONES := [Color8(150, 124, 88), Color8(132, 108, 76), Color8(164, 138, 100)]
const HIDE_TONES := [Color8(160, 128, 94), Color8(140, 110, 80), Color8(176, 146, 110)]


## The sledge's two cord traces running about 2 m ahead to hand height.
static func _traces_mesh() -> Mesh:
	var g := VoxelShapes.new(0.015)
	for x in [-0.3, 0.3]:
		g.rod(Vector3(x, 0.3, 1.05), Vector3(x * 0.25, 0.95, 2.0), 0.012, CORD_TONES)
	return g.mesh()


## A wrapped bundle r across and h tall round its middle, tied round twice.
static func _bundle_mesh(r: float, h: float) -> Mesh:
	var g := VoxelShapes.new(0.04)
	g.ball(Vector3.ZERO, r, WRAP_TONES, Vector3(1.0, h * 0.5 / r, 1.0))
	g.ring(Vector3.ZERO, Vector3.RIGHT, h * 0.5, 0.02, CORD_TONES)
	g.ring(Vector3.ZERO, Vector3.FORWARD, h * 0.5, 0.02, CORD_TONES)
	return g.mesh()


## A sledge's load under a hide cover lashed across, standing on y = 0.
static func _heap_mesh() -> Mesh:
	var g := VoxelShapes.new(0.05)
	g.box(Vector3(-0.35, 0.0, -0.55), Vector3(0.35, 0.25, 0.55), HIDE_TONES)
	g.box(Vector3(-0.25, 0.25, -0.45), Vector3(0.25, 0.3, 0.45), HIDE_TONES)
	for z in [-0.3, 0.2]:
		g.box(Vector3(-0.36, 0.0, z), Vector3(0.36, 0.31, z + 0.05), CORD_TONES)
	return g.mesh()
