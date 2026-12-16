class_name EntityViews
extends Node3D
## Visuals for entities. Standing trees are drawn with a few MultiMeshes (one
## draw call per part for the whole forest, which matters on low-end GPUs).
## Items lying on the ground and plants (thousands after M2's scatter) are
## also MultiMeshes, one per shape. Stumps, logs and workpieces are
## individual nodes (there are few).
## Early spring: oak and birch are bare (trunk + branches), conifers are green.

var entities: EntityManager
var _nodes := {}                 # id -> Node3D
var _trees_dirty := true
var _trunks: MultiMeshInstance3D
var _branches: MultiMeshInstance3D
var _cones: MultiMeshInstance3D
var _material: ShaderMaterial
var shadows := true
var _scatter := {}               # shape -> MultiMeshInstance3D
var _scatter_dirty := true
const SCATTER_TYPES := ["item", "plant"]
const ENTITY_SHADER := "res://scripts/entities/entity_textured.gdshader"
const UNTEXTURED := Color(-1.0, 0.0, 1.0, 0.0)   # instance custom data: no texture


func _init(e: EntityManager) -> void:
	name = "EntityViews"
	entities = e
	# Bark, needles and plant sprites from BlockTextures' array; anything
	# without a texture keeps its flat instance colour (see the shader).
	_material = ShaderMaterial.new()
	_material.shader = load(ENTITY_SHADER)
	_material.set_shader_parameter("textures", BlockTextures.texture_array())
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
	for shape in ["rod", "rock", "flake", "bundle", "sheet", "cord", "log", "box", "pile", "plant"]:
		_scatter[shape] = _mmi(_shape_mesh(shape))
	e.entity_added.connect(_on_added)
	e.entity_removed.connect(_on_removed)
	e.entity_changed.connect(_on_changed)
	e.entities_reset.connect(_on_reset)


func _mmi(mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _material
	add_child(mi)
	return mi


func _process(_delta: float) -> void:
	if _trees_dirty:
		_rebuild_trees()
	if _scatter_dirty:
		_rebuild_scatter()


static func _shape_mesh(shape: String) -> Mesh:
	match shape:
		"rod", "bundle", "log", "cord":
			var m := CylinderMesh.new()
			m.radial_segments = 6
			m.rings = 1
			m.top_radius = {"rod": 0.025, "bundle": 0.06, "log": 0.12, "cord": 0.06}[shape]
			m.bottom_radius = m.top_radius
			m.height = {"rod": 0.9, "bundle": 0.55, "log": 0.5, "cord": 0.05}[shape]
			return m
		"rock":
			var m := SphereMesh.new()
			m.radius = 0.075
			m.height = 0.1
			m.radial_segments = 7
			m.rings = 4
			return m
		"flake":
			var m := BoxMesh.new()
			m.size = Vector3(0.07, 0.015, 0.05)
			return m
		"sheet":
			var m := BoxMesh.new()
			m.size = Vector3(0.3, 0.02, 0.2)
			return m
		"pile":
			var m := CylinderMesh.new()
			m.top_radius = 0.05
			m.bottom_radius = 0.16
			m.height = 0.12
			m.radial_segments = 7
			m.rings = 1
			return m
		"plant":
			return _cross_quads(0.6, 0.6)
	var b := BoxMesh.new()
	b.size = Vector3(0.3, 0.22, 0.3)
	return b


## Two crossed vertical quads (w wide, h tall, centred on the origin) for a
## cut-out plant sprite. Normals point up so both sides light evenly.
static func _cross_quads(w: float, h: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in 2:
		var dir := Vector3(w * 0.5, 0, 0) if k == 0 else Vector3(0, 0, w * 0.5)
		var b := v.size()
		v.append_array([-dir + Vector3(0, -h * 0.5, 0), dir + Vector3(0, -h * 0.5, 0), dir + Vector3(0, h * 0.5, 0), -dir + Vector3(0, h * 0.5, 0)])
		uv.append_array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		for i in 4:
			n.append(Vector3.UP)
		idx.append_array([b, b + 2, b + 1, b, b + 3, b + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Instance custom data for an entity texture ("bark.oak"): layer, mode
## (0 cylinder wrap, 1 sprite), brightness. UNTEXTURED when there is no art.
static func tex_data(key: String, mode := 0, bright := 1.0) -> Color:
	var layer := BlockTextures.entity_layer(key)
	if layer < 0:
		return UNTEXTURED
	return Color(float(layer), float(mode), bright, 0.0)


static func shape_of(item_id: String) -> String:
	var d := GameData.item(item_id)
	if d.has("look"):
		return d["look"].get("shape", "box")
	match d.get("category", ""):
		"bulk":
			return "pile"
		"tool":
			return "rod"
	return "box"


func _rebuild_scatter() -> void:
	_scatter_dirty = false
	var lists := {}
	for shape in _scatter:
		lists[shape] = []
	for e in entities.entities.values():
		var t: String = e["type"]
		if not t in SCATTER_TYPES:
			continue
		var p: Vector3 = e["pos"]
		var yaw := float(int(e["id"]) * 2654435761 % 6283) / 1000.0
		if t == "plant":
			lists["plant"].append([Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.3, 0)), Color(0.27, 0.42, 0.2),
				tex_data("plant." + String(e.get("species", "")), 1)])
			continue
		var shape := shape_of(e["item"])
		var basis := Basis(Vector3.UP, yaw)
		var lift := 0.06
		match shape:
			"rod", "bundle", "log":
				basis = basis * Basis(Vector3.FORWARD, PI * 0.5)
				lift = {"rod": 0.025, "bundle": 0.06, "log": 0.12}[shape]
			"rock":
				basis = basis.scaled(Vector3(1.0, 0.7, 0.85))
				lift = 0.035
			"flake", "sheet":
				lift = 0.01
			"cord":
				lift = 0.025
			"box":
				lift = 0.11
		lists[shape].append([Transform3D(basis, p + Vector3(0, lift, 0)), item_color(e)])
	for shape in _scatter:
		_fill(_scatter[shape], lists[shape])


## Colour of a stack on the ground: its look colour, else its material.
static func item_color(st: Dictionary) -> Color:
	var d := GameData.item(st.get("item", ""))
	if d.has("look") and d["look"].has("color"):
		var c: Array = d["look"]["color"]
		var col := Color(float(c[0]), float(c[1]), float(c[2]))
		var parts: Array = st.get("state", {}).get("parts", [])
		if not parts.is_empty() and parts[0]["condition"] in ["green", "fresh"]:
			col = col.lerp(Color(0.45, 0.55, 0.25), 0.35)
		elif not parts.is_empty() and parts[0]["condition"] == "punky":
			col = col.darkened(0.3)
		return col
	if not st.get("state", {}).get("parts", []).is_empty():
		return ItemSlot._part_color(st, 0)
	return ItemDefs.color(st.get("item", ""))


func set_shadows(on: bool) -> void:
	shadows = on
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in [_trunks, _branches, _cones]:
		mi.cast_shadow = mode
	for mi in _scatter.values():
		(mi as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _on_added(id: int, animate: bool) -> void:
	var e := entities.get_entity(id)
	if e["type"] == "tree":
		_trees_dirty = true
	elif e["type"] in SCATTER_TYPES:
		_scatter_dirty = true
	else:
		_spawn_node(e, animate)


func _on_removed(id: int) -> void:
	if _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)
	else:
		_trees_dirty = true
		_scatter_dirty = true


func _on_changed(id: int) -> void:
	var e := entities.get_entity(id)
	if e.is_empty():
		return
	if e["type"] in SCATTER_TYPES:
		_scatter_dirty = true
	elif _nodes.has(id) and e["type"] in ["log", "workpiece", "fire"]:
		_nodes[id].queue_free()
		_nodes.erase(id)
		_spawn_node(e, false)


func _on_reset() -> void:
	for n in _nodes.values():
		n.queue_free()
	_nodes.clear()
	for e in entities.entities.values():
		if e["type"] != "tree" and not e["type"] in SCATTER_TYPES:
			_spawn_node(e, false)
	_trees_dirty = true
	_scatter_dirty = true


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
		var bark_tex := tex_data("bark." + String(e["species"]))
		var branch_tex := tex_data("bark." + String(e["species"]), 0, 0.92)
		var crown_tex := tex_data("foliage." + String(e["species"]))
		trunks.append([Transform3D(Basis.from_scale(Vector3(r, h, r)), p + Vector3(0, h * 0.5, 0)), bark, bark_tex])
		var rng := RandomNumberGenerator.new()
		rng.seed = int(e["id"]) * 7919
		if sp["conifer"]:
			var green := Color(0.17, 0.30, 0.19) if e["species"] == "spruce" else Color(0.24, 0.34, 0.20)
			var w := h * (0.22 if e["species"] == "spruce" else 0.17)
			cones.append([Transform3D(Basis.from_scale(Vector3(w, h * 0.55, w)), p + Vector3(0, h * 0.55, 0)), green, crown_tex])
			var top_tex := crown_tex
			if top_tex != UNTEXTURED:
				top_tex.b = 1.06
			cones.append([Transform3D(Basis.from_scale(Vector3(w * 0.7, h * 0.4, w * 0.7)), p + Vector3(0, h * 0.82, 0)), green.lightened(0.05), top_tex])
		else:
			# Bare early-spring crown: 5 angled branches.
			for k in 5:
				var yaw := k * TAU / 5.0 + rng.randf() * 0.8
				var tilt := 0.55 + rng.randf() * 0.35
				var length := h * (0.28 + rng.randf() * 0.12)
				var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
				basis = basis * Basis.from_scale(Vector3(r * 0.45, length, r * 0.45))
				var origin := p + Vector3(0, h * (0.55 + 0.08 * k), 0) + basis.y * 0.5
				branches.append([Transform3D(basis, origin), bark.darkened(0.05), branch_tex])
	_fill(_trunks, trunks)
	_fill(_branches, branches)
	_fill(_cones, cones)


func _fill(mi: MultiMeshInstance3D, list: Array) -> void:
	var mm := mi.multimesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, list[i][1])
		mm.set_instance_custom_data(i, list[i][2] if list[i].size() > 2 else UNTEXTURED)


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
		"workpiece":
			_workpiece_mesh(e, root, mat)
		"fire":
			_fire_mesh(e, root, mat)
	mi.material_override = mat
	root.add_child(mi)
	add_child(root)
	_nodes[e["id"]] = root


## A workpiece: its stock as a slab, and for pattern work one small cube per
## cell still present (so the shape you are making shows in the world).
func _workpiece_mesh(e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	var col := item_color(e["src"])
	mat.albedo_color = col
	var r := Crafting.recipe_of(e)
	if r.is_empty() or r["kind"] != "pattern":
		var mi := MeshInstance3D.new()
		mi.mesh = _shape_mesh(shape_of(e["src"]["item"]))
		var m2 := StandardMaterial3D.new()
		m2.albedo_color = col
		mi.material_override = m2
		var shape := shape_of(e["src"]["item"])
		if shape in ["rod", "bundle", "log"]:
			mi.rotation = Vector3(0, 0, PI * 0.5)
			mi.position.y = {"rod": 0.025, "bundle": 0.06, "log": 0.12}[shape]
		else:
			mi.position.y = 0.04
		root.add_child(mi)
		return
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := 0.42 / float(maxi(w, h))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3.ONE * cs * 0.96
	mm.mesh = box
	var cells := []
	for y in h:
		for x in w:
			if Crafting.cell(e, x, y) == "#":
				cells.append(Vector3((x - w * 0.5 + 0.5) * cs, cs * 0.5, (y - h * 0.5 + 0.5) * cs))
	mm.instance_count = cells.size()
	for i in cells.size():
		mm.set_instance_transform(i, Transform3D(Basis(), cells[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m3 := StandardMaterial3D.new()
	m3.albedo_color = col
	m3.roughness = 0.8
	mmi.material_override = m3
	root.add_child(mmi)


## A fire: a ring of stones, the wood laid or burning on it, a flame (or a
## glow for embers) and a light whose radius follows the stage (fire.json).
func _fire_mesh(e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	mat.albedo_color = Color(0.2, 0.18, 0.16)   # ash bed (the root mesh)
	var stone := _shape_mesh("rock")
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.45, 0.44, 0.42)
	sm.roughness = 1.0
	for k in 7:
		var r := MeshInstance3D.new()
		r.mesh = stone
		r.material_override = sm
		var ang := k * TAU / 7.0
		r.position = Vector3(cos(ang) * 0.3, 0.03, sin(ang) * 0.3)
		r.rotation.y = ang
		root.add_child(r)
	var stage: String = e["stage"]
	var wood := (e.get("lay", []) as Array).size()
	if stage in ["kindling", "fuel"]:
		wood += 3
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.32, 0.22, 0.14) if stage in ["kindling", "fuel", "embers"] else Color(0.55, 0.42, 0.28)
	for k in mini(wood, 8):
		var w := MeshInstance3D.new()
		w.mesh = _shape_mesh("rod")
		w.material_override = wm
		var ang := k * TAU / maxf(1.0, mini(wood, 8)) + 0.3
		w.basis = Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, 1.1)
		w.position = Vector3(cos(ang) * 0.08, 0.1, sin(ang) * 0.08)
		root.add_child(w)
	if not (e.get("tinder", {}) as Dictionary).is_empty():
		var t := MeshInstance3D.new()
		t.mesh = _shape_mesh("bundle")
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.82, 0.74, 0.55)
		t.material_override = tm
		t.position.y = 0.04
		root.add_child(t)
	if not stage in Fires.BURNING and stage != "embers":
		return
	var glow := Color(1.0, 0.55, 0.15) if stage != "embers" else Color(0.9, 0.25, 0.05)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = glow
	fm.emission_enabled = true
	fm.emission = glow
	fm.emission_energy_multiplier = 3.0
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color.a = 0.85
	var flame := MeshInstance3D.new()
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.material_override = fm
	if stage == "embers":
		var em := SphereMesh.new()
		em.radius = 0.15
		em.height = 0.08
		flame.mesh = em
		flame.position.y = 0.04
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		var big := {"tinder": 0.35, "kindling": 0.6, "fuel": 1.0}[stage] as float
		cm.bottom_radius = 0.18 * big
		cm.height = 0.7 * big
		cm.radial_segments = 6
		flame.mesh = cm
		flame.position.y = 0.06 + cm.height * 0.5
		var tw := flame.create_tween().set_loops()
		tw.tween_property(flame, "scale", Vector3(0.9, 1.15, 0.9), 0.25)
		tw.tween_property(flame, "scale", Vector3(1.05, 0.9, 1.05), 0.3)
	root.add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.omni_range = Fires.light_m(e)
	light.light_energy = 0.6 if stage == "embers" else 1.6
	light.shadow_enabled = false
	light.position.y = 0.5
	root.add_child(light)
