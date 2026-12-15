class_name EntityViews
extends Node3D
## Visuals for entities. Standing trees are drawn with a few MultiMeshes (one
## draw call per part for the whole forest, which matters on low-end GPUs).
## Stumps, logs and dropped items are individual nodes (there are few).
## Early spring: oak and birch are bare (trunk + branches), conifers are green.

var entities: EntityManager
var _nodes := {}                 # id -> Node3D
var _trees_dirty := true
var _trunks: MultiMeshInstance3D
var _branches: MultiMeshInstance3D
var _cones: MultiMeshInstance3D
var _material: StandardMaterial3D
var shadows := true


func _init(e: EntityManager) -> void:
	name = "EntityViews"
	entities = e
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 1.0
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.8
	trunk_mesh.bottom_radius = 1.0
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 7
	trunk_mesh.rings = 1
	var branch_mesh := CylinderMesh.new()
	branch_mesh.top_radius = 0.3
	branch_mesh.bottom_radius = 1.0
	branch_mesh.height = 1.0
	branch_mesh.radial_segments = 5
	branch_mesh.rings = 1
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.0
	cone_mesh.bottom_radius = 1.0
	cone_mesh.height = 1.0
	cone_mesh.radial_segments = 8
	cone_mesh.rings = 1
	_trunks = _mmi(trunk_mesh)
	_branches = _mmi(branch_mesh)
	_cones = _mmi(cone_mesh)
	e.entity_added.connect(_on_added)
	e.entity_removed.connect(_on_removed)
	e.entity_changed.connect(_on_changed)
	e.entities_reset.connect(_on_reset)


func _mmi(mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _material
	add_child(mi)
	return mi


func _process(_delta: float) -> void:
	if _trees_dirty:
		_rebuild_trees()


func set_shadows(on: bool) -> void:
	shadows = on
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in [_trunks, _branches, _cones]:
		mi.cast_shadow = mode


func _on_added(id: int, animate: bool) -> void:
	var e := entities.get_entity(id)
	if e["type"] == "tree":
		_trees_dirty = true
	else:
		_spawn_node(e, animate)


func _on_removed(id: int) -> void:
	if _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)
	else:
		_trees_dirty = true


func _on_changed(id: int) -> void:
	var e := entities.get_entity(id)
	if _nodes.has(id) and e["type"] == "item":
		(_nodes[id] as Node3D).position = e["pos"]


func _on_reset() -> void:
	for n in _nodes.values():
		n.queue_free()
	_nodes.clear()
	for e in entities.entities.values():
		if e["type"] != "tree":
			_spawn_node(e, false)
	_trees_dirty = true


func _rebuild_trees() -> void:
	_trees_dirty = false
	var trees := entities.of_type("tree")
	var trunks := []
	var branches := []
	var cones := []
	for e in trees:
		var sp: Dictionary = TreeLogic.SPECIES[e["species"]]
		var p: Vector3 = e["pos"]
		var h: float = e["height"]
		var r: float = e["radius"]
		var bark: Color = sp["bark"]
		trunks.append([Transform3D(Basis.from_scale(Vector3(r, h, r)), p + Vector3(0, h * 0.5, 0)), bark])
		var rng := RandomNumberGenerator.new()
		rng.seed = int(e["id"]) * 7919
		if sp["conifer"]:
			var green := Color(0.17, 0.30, 0.19) if e["species"] == "spruce" else Color(0.24, 0.34, 0.20)
			var w := h * (0.22 if e["species"] == "spruce" else 0.17)
			cones.append([Transform3D(Basis.from_scale(Vector3(w, h * 0.55, w)), p + Vector3(0, h * 0.55, 0)), green])
			cones.append([Transform3D(Basis.from_scale(Vector3(w * 0.7, h * 0.4, w * 0.7)), p + Vector3(0, h * 0.82, 0)), green.lightened(0.05)])
		else:
			# Bare early-spring crown: 5 angled branches.
			for k in 5:
				var yaw := k * TAU / 5.0 + rng.randf() * 0.8
				var tilt := 0.55 + rng.randf() * 0.35
				var length := h * (0.28 + rng.randf() * 0.12)
				var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
				basis = basis * Basis.from_scale(Vector3(r * 0.45, length, r * 0.45))
				var origin := p + Vector3(0, h * (0.55 + 0.08 * k), 0) + basis.y * 0.5
				branches.append([Transform3D(basis, origin), bark.darkened(0.05)])
	_fill(_trunks, trunks)
	_fill(_branches, branches)
	_fill(_cones, cones)


func _fill(mi: MultiMeshInstance3D, list: Array) -> void:
	var mm := mi.multimesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, list[i][1])


func _spawn_node(e: Dictionary, animate: bool) -> void:
	var root := Node3D.new()
	root.position = e["pos"]
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.roughness = 1.0
	match e["type"]:
		"stump":
			var m := CylinderMesh.new()
			m.top_radius = e["radius"]
			m.bottom_radius = e["radius"] * 1.1
			m.height = e["height"]
			m.radial_segments = 8
			mi.mesh = m
			mi.position.y = e["height"] * 0.5
			mat.albedo_color = (TreeLogic.SPECIES[e["species"]]["bark"] as Color).lerp(Color(0.8, 0.7, 0.5), 0.3)
		"log":
			var m := CylinderMesh.new()
			m.top_radius = e["radius"] * 0.85
			m.bottom_radius = e["radius"]
			m.height = e["length"]
			m.radial_segments = 8
			mi.mesh = m
			mi.position.y = e["length"] * 0.5
			mat.albedo_color = TreeLogic.SPECIES[e["species"]]["bark"]
			var dir: Vector3 = e["dir"]
			var axis := Vector3.UP.cross(dir).normalized()
			var lying := Quaternion(axis, PI * 0.5)
			if animate:
				var tw := root.create_tween()
				tw.tween_method(func(t: float): root.quaternion = Quaternion.IDENTITY.slerp(lying, t),
					0.0, 1.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			else:
				root.quaternion = lying
			# Lying logs rest at radius height above the cut.
			root.position = (e["pos"] as Vector3)
		"item":
			var m := BoxMesh.new()
			m.size = Vector3(0.3, 0.22, 0.3)
			mi.mesh = m
			mi.position.y = 0.11
			mat.albedo_color = ItemDefs.color(e["item"])
	mi.material_override = mat
	root.add_child(mi)
	add_child(root)
	_nodes[e["id"]] = root
