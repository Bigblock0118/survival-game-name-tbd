class_name EntityViews
extends Node3D
## Visuals for entities. Standing trees are drawn with a few MultiMeshes per
## TILE (one draw call per part per tile, which matters on low-end GPUs).
## Items lying on the ground and plants (thousands after M2's scatter) are
## also MultiMeshes, one per shape per tile. Stumps, logs and workpieces are
## individual nodes (there are few).
## Streaming (world generation phase 2): with a `focus_node` (the player),
## only tiles within the view distance are built, nearest first, a few per
## frame, and tiles left far behind are freed; a change rebuilds only its
## tile. Without one (tests) every tile is built.
## Every tree is in leaf or needle (decided by Block); crown shapes follow the species.

var entities: EntityManager
var _nodes := {}                 # id -> Node3D
var _animals := {}               # ids of animal nodes moved every frame
var _hauler_look := {}           # hauler id -> 1 when it shows a load (Haulers)
var _tree_cache := {}            # tree id -> [shape signature, {part list: packed instance data}]
## Tree parts: trunks, branches, cones, clusters (dark cores of leaf and
## needle clumps), cards (the clumps' leaf cards) and sprays (spruce branch
## cards, one drooping branch each).
const TREE_PARTS := ["trunks", "branches", "cones", "clusters", "cards", "sprays"]
const SCATTER_SHAPES := ["rod", "rock", "flake", "bundle", "sheet", "cord", "log", "box", "pile", "plant", "pot", "bowl", "jar",
	"lamp", "lid", "water_jar", "tube", "whorl", "loom_weight", "antler_pick", "stone_maul", "plank_sluice"]
const TILE := 64.0               # metres per drawing tile
const TILE_BUDGET_US := 4000     # time a frame spends rebuilding tiles while streaming
var _part_mesh := {}             # tree part or scatter shape -> shared Mesh
## Tile key (Vector2i) -> {"mmi": {part or shape: MultiMeshInstance3D}};
## only built tiles are here.
var _tiles := {}
var _tile_ids := {}              # tile key -> {id: true} for trees and scatter
var _id_tile := {}               # id -> tile key
var _dirty_tiles := {}           # tile key -> true: rebuild when wanted
## The node tiles stream around (the local player); null builds every tile.
var focus_node: Node3D = null
var view_distance := 160.0
var _focus_tile := Vector2i(-99999, -99999)
var _material: ShaderMaterial
var _log_shader: Shader
var _surface_shader: Shader
var _flame_shader: Shader
var _surfaces := {}            # "key|tint|flat|tiles" -> Material, shared by built pieces
var shadows := true
var light_shadows := false   # Graphics "Firelight shadows"
const FIRELIGHT_GROUP := "firelight"
const RAISED_CACHE_DECK := 0.8   # how far up Block's raised cache model its platform is
var _impostors := {}             # pack species -> {"mesh", "material"} of its far view
var _model_mmis := {}            # model path -> MultiMeshInstance3D (art-pack crops and items)
var _focus := Vector3(INF, INF, INF)   # camera spot the model scatter was built around
var _models_dirty := false
const MODEL_NEAR_M := 14.0       # full-detail models within this, lighter ones out to MODEL_FAR_M
const MODEL_FAR_M := 40.0        # beyond it plants are sprites and items shapes again
const TREE_MODEL_M := 25.0       # standing trees with a pack model use it within this (Block), its baked far view beyond
const TREE_NEAR_M := 12.0        # full-detail tree model within this, its lighter one beyond
const TREE_FADE_M := 4.0         # the lighter model hands over to the far view over this, ending at TREE_MODEL_M
const TREE_NEAR_FADE_M := 2.0    # the full model hands over to the lighter one over this, ending at TREE_NEAR_M
const IMPOSTOR_PREFIX := "imp."  # tile MultiMesh key of a pack species' far views ("imp.birch")
const MODEL_REFOCUS_M := 6.0     # rebuild the near-camera models when the camera moves this far
# Felling (FellingViews): cut marks and chips on trees being chopped, and
# trees going over.
var _chopping := {}              # tree id -> its last state while it is being cut
var _cut_nodes := {}             # tree id -> Node3D with its cut marks and chips
var _cut_prof := {}              # tree id -> trunk profile at the cut ("model path|profile")
var _felled := {}                # felled tree's foot (Vector3i, cm) -> its last state, until its log comes
var _falls: Array = []           # trees going over: see _start_fall
var _clipped := {}               # "model path|cut" -> the tree model above the cut (falls)

## Game clock for plant growth stages (PlantGrowth); plants are redrawn once
## a game hour so stands move through their stages. Set by main.
var clock: GameClock
var _plant_hour := -1
const SCATTER_TYPES := ["item", "plant"]
const ENTITY_SHADER := "res://scripts/entities/entity_textured.gdshader"
const LOG_SHADER := "res://scripts/entities/log_textured.gdshader"
const SURFACE_SHADER := "res://scripts/entities/surface_textured.gdshader"
const FLAME_SHADER := "res://scripts/entities/fire_flame.gdshader"
## Weathered grey for stone pieces drawn with surface.stone.
const STONE_TINT := Color(0.66, 0.64, 0.61)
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
	trunk_mesh.top_radius = 0.9   # gentle, so joints on thick trunks don't step in
	trunk_mesh.bottom_radius = 1.0
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 7
	trunk_mesh.rings = 0
	trunk_mesh.cap_top = false      # every end is buried in the ground, a joint or leaves
	trunk_mesh.cap_bottom = false
	var branch_mesh := CylinderMesh.new()
	branch_mesh.top_radius = 0.3
	branch_mesh.bottom_radius = 1.0
	branch_mesh.height = 1.0
	branch_mesh.radial_segments = 5
	branch_mesh.rings = 0
	branch_mesh.cap_top = false
	branch_mesh.cap_bottom = false
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.0
	cone_mesh.bottom_radius = 1.0
	cone_mesh.height = 1.0
	cone_mesh.radial_segments = 10
	cone_mesh.rings = 0
	var cluster_mesh := SphereMesh.new()
	cluster_mesh.radius = 1.0
	cluster_mesh.height = 2.0
	cluster_mesh.radial_segments = 6
	cluster_mesh.rings = 2
	_part_mesh = {"trunks": trunk_mesh, "branches": branch_mesh, "cones": cone_mesh, "clusters": cluster_mesh,
		"cards": _card_clump(11, 9), "sprays": _branch_card()}
	for shape in SCATTER_SHAPES:
		_part_mesh[shape] = _shape_mesh(shape)
	e.entity_added.connect(_on_added)
	e.entity_removed.connect(_on_removed)
	e.entity_changed.connect(_on_changed)
	e.entities_reset.connect(_on_reset)
	e.generated_added.connect(func(ids: Array) -> void:
		for id in ids:
			_on_added(int(id), false))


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


# --- tiles (streaming) --------------------------------------------------------

static func tile_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.z / TILE))


func _streaming() -> bool:
	return focus_node != null and is_instance_valid(focus_node)


## Horizontal distance from p to the nearest point of tile k.
static func _tile_dist(k: Vector2i, p: Vector3) -> float:
	var dx := maxf(0.0, maxf(k.x * TILE - p.x, p.x - (k.x + 1) * TILE))
	var dz := maxf(0.0, maxf(k.y * TILE - p.z, p.z - (k.y + 1) * TILE))
	return sqrt(dx * dx + dz * dz)


## Keep the tile index of a tree or scatter entity current; marks the tiles
## it left and joined.
func _index(id: int, e: Dictionary) -> void:
	var k := tile_of(e["pos"])
	var old = _id_tile.get(id)
	if old != null and old != k:
		(_tile_ids[old] as Dictionary).erase(id)
		_dirty_tiles[old] = true
	if not _tile_ids.has(k):
		_tile_ids[k] = {}
	(_tile_ids[k] as Dictionary)[id] = true
	_id_tile[id] = k
	_dirty_tiles[k] = true


func _unindex(id: int) -> void:
	var old = _id_tile.get(id)
	if old == null:
		return
	(_tile_ids[old] as Dictionary).erase(id)
	_id_tile.erase(id)
	_tree_cache.erase(id)
	_dirty_tiles[old] = true


func _free_tile(k: Vector2i) -> void:
	# Its trees' packed parts are rebuilt when the tile comes back.
	for id in _tile_ids.get(k, {}):
		_tree_cache.erase(id)
	var t: Dictionary = _tiles.get(k, {})
	for mi in (t.get("mmi", {}) as Dictionary).values():
		(mi as Node).queue_free()
	_tiles.erase(k)


## Free tiles left far behind and mark the ones that came into range.
func _stream_tiles(p: Vector3) -> void:
	var k := tile_of(p)
	if k == _focus_tile:
		return
	_focus_tile = k
	var keep := view_distance + TILE * 1.5
	for t in _tiles.keys():
		if _tile_dist(t, p) > keep:
			_free_tile(t)
	var r := ceili(view_distance / TILE) + 1
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var t := k + Vector2i(dx, dz)
			if not _tiles.has(t) and _tile_ids.has(t) and _tile_dist(t, p) <= view_distance + TILE * 0.5:
				_dirty_tiles[t] = true


## Rebuild dirty tiles: all of them without a focus, else the nearest few
## in range (dirty tiles out of range wait until they come into it).
func _rebuild_tiles(all := false) -> void:
	if _dirty_tiles.is_empty():
		return
	if not _streaming():
		for k in _dirty_tiles.keys():
			_build_tile(k)
		_dirty_tiles.clear()
		return
	var p := focus_node.global_position
	var want: Array = []
	for k in _dirty_tiles.keys():
		if _tile_dist(k, p) <= view_distance + TILE * 0.5:
			want.append(k)
		elif _tiles.has(k):
			# A built tile out of range keeps its old look until freed.
			_dirty_tiles.erase(k)
	want.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _tile_dist(a, p) < _tile_dist(b, p))
	# Nearest first, until TILE_BUDGET_US has gone (always one): a fixed
	# count of tiles held some frames 30-60 ms where tiles are full.
	var t0 := Time.get_ticks_usec()
	for i in want.size():
		if not all and i > 0 and Time.get_ticks_usec() - t0 >= TILE_BUDGET_US:
			break
		_build_tile(want[i])
		_dirty_tiles.erase(want[i])


## Build every tile in range now (startup), instead of a few per frame.
func build_near_now() -> void:
	if _streaming():
		_focus_tile = Vector2i(-99999, -99999)
		_stream_tiles(focus_node.global_position)
	_rebuild_tiles(true)


func set_view_distance(d: float) -> void:
	view_distance = d
	_focus_tile = Vector2i(-99999, -99999)
	for t in _tiles.values():
		for mi in (t["mmi"] as Dictionary).values():
			(mi as GeometryInstance3D).visibility_range_end = d + TILE * 0.75


## Mark the tiles within r of p for redrawing (the models with them).
func _dirty_near(p: Vector3, r: float) -> void:
	for dz in range(floori((p.z - r) / TILE), floori((p.z + r) / TILE) + 1):
		for dx in range(floori((p.x - r) / TILE), floori((p.x + r) / TILE) + 1):
			var k := Vector2i(dx, dz)
			if _tile_ids.has(k):
				_dirty_tiles[k] = true
	_models_dirty = true


## Draw tile k's trees and scatter (an empty tile frees its MultiMeshes).
func _build_tile(k: Vector2i) -> void:
	if _focus.x != INF and _tile_dist(k, _focus) <= MODEL_FAR_M:
		_models_dirty = true
	var ids: Dictionary = _tile_ids.get(k, {})
	var trees: Array = []
	var imps := {}   # pack species -> its trees, drawn as far views
	var scatter: Array = []
	for id in ids:
		var e := entities.get_entity(id)
		if e.is_empty():
			continue
		if e["type"] == "tree":
			if _tree_pack(e).is_empty():
				trees.append(e)
			else:   # its baked far view here, the pack model near the camera (_rebuild_models)
				var sp := String(e["species"])
				if not imps.has(sp):
					imps[sp] = []
				(imps[sp] as Array).append(e)
		else:
			scatter.append(e)
	if trees.is_empty() and scatter.is_empty() and imps.is_empty():
		_free_tile(k)
		return
	if not _tiles.has(k):
		_tiles[k] = {"mmi": {}}
	var mmis: Dictionary = _tiles[k]["mmi"]
	var bufs := _tree_buffers(trees)
	for key in TREE_PARTS:
		_set_part(mmis, key, bufs[key])
	_set_impostors(mmis, imps)
	var lists := _scatter_lists(scatter)
	for shape in SCATTER_SHAPES:
		var list: Array = lists[shape]
		_set_part(mmis, shape, _pack(list) if not list.is_empty() else PackedFloat32Array())


## Put packed instance data into a tile's MultiMesh for one part, making it
## on first use and freeing it when empty.
func _set_part(mmis: Dictionary, key: String, buf: PackedFloat32Array) -> void:
	if buf.is_empty():
		if mmis.has(key):
			(mmis[key] as Node).queue_free()
			mmis.erase(key)
		return
	var mi: MultiMeshInstance3D = mmis.get(key)
	if mi == null:
		mi = _mmi(_part_mesh[key])
		mi.visibility_range_end = view_distance + TILE * 0.75
		var scatter := SCATTER_SHAPES.has(key)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows and not scatter else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmis[key] = mi
	var mm := mi.multimesh
	mm.instance_count = buf.size() / 20
	mm.buffer = buf


func _process(delta: float) -> void:
	if not _falls.is_empty():
		_step_falls(delta)
	# Animals move every frame: ease their nodes toward the authority's state.
	for id in _animals:
		var e := entities.get_entity(id)
		if e.is_empty() or not _nodes.has(id):
			continue
		var n: Node3D = _nodes[id]
		n.position = n.position.lerp(e["pos"], minf(1.0, delta * 12.0))
		n.rotation.y = lerp_angle(n.rotation.y, float(e.get("yaw", 0.0)), minf(1.0, delta * 8.0))
		n.scale = Vector3.ONE * Husbandry.scale_of(e)   # young are smaller, grow up in place
		var lie := str(e.get("state", "")) == "bed"
		for ch in n.get_children():
			if ch is AnimalRig and (ch as AnimalRig).lying != lie:
				(ch as AnimalRig).lying = lie   # bedded down (AnimalBeds)
				(ch as AnimalRig).lie_drop = Animals.size_of(e).y * 0.35
	if _streaming():
		_stream_tiles(focus_node.global_position)
	if clock != null and floori(clock.hours) != _plant_hour:
		_plant_hour = floori(clock.hours)
		# Plants move through their growth stages: redraw the built tiles.
		for k in _tiles:
			_dirty_tiles[k] = true
	# Art-pack models near the camera: when it moves, the tiles around the
	# old and new spots swap sprites and models.
	var cam: Camera3D = null
	if is_inside_tree():
		cam = get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_to(_focus) > MODEL_REFOCUS_M:
		if _focus.x != INF:
			_dirty_near(_focus, MODEL_FAR_M)
		_focus = cam.global_position
		_dirty_near(_focus, MODEL_FAR_M)
	_rebuild_tiles()
	if _models_dirty:
		_rebuild_models()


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
		"pot", "bowl", "jar", "lamp", "lid", "water_jar", "tube", "whorl", "loom_weight":
			return PotModels.mesh(shape)   # turned clay pieces, base at y = 0
		"antler_pick", "stone_maul", "plank_sluice":
			return MiningModels.mesh(shape)   # mining tools, box models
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


## A plant patch's sprite: its growth stage's look (a variant per stand) at
## its height now (PlantGrowth). Species without stage art keep the old
## single sprite, drawn low and dull while picked.
func _plant_instance(e: Dictionary, p: Vector3, yaw: float) -> Array:
	var sp := String(e.get("species", ""))
	var pc: Array = GameData.plant(sp).get("color", [0.27, 0.42, 0.2])
	var col := Color(float(pc[0]), float(pc[1]), float(pc[2]))
	var hours := clock.hours if clock != null else GameClock.START_HOUR
	var key := "plant.%s_%s" % [sp, PlantGrowth.stage(e, hours)]
	var nv := BlockTextures.entity_variants(key)
	if nv > 0:
		var hm := PlantGrowth.height(e, hours)   # sprite quads are 0.6 m
		var w := sqrt(hm / 0.6) * (0.9 + 0.2 * PlantGrowth.stand_hash(e, 9))
		var pb := Basis(Vector3.UP, yaw).scaled(Vector3(w, hm / 0.6, w))
		var tint := 0.92 + 0.16 * PlantGrowth.stand_hash(e, 11)
		var layer := BlockTextures.entity_layer(key) + PlantGrowth.variant(e, nv)
		return [Transform3D(pb, p + Vector3(0, hm * 0.5, 0)), Color(col.r * tint, col.g * tint, col.b * tint),
			Color(float(layer), 1.0, 1.0, 0.0)]
	var hm0 := PlantGrowth.full_height(e)
	var pb0 := Basis(Vector3.UP, yaw).scaled(Vector3(sqrt(hm0 / 0.6), hm0 / 0.6, sqrt(hm0 / 0.6)))
	var picked := Gathering.plant_picked(e)
	if picked:   # picked: low and dull until it regrows
		pb0 = pb0.scaled(Vector3(0.8, 0.35, 0.8))
		col = col.lerp(Color(0.45, 0.4, 0.28), 0.5)
	return [Transform3D(pb0, p + Vector3(0, hm0 * (0.175 if picked else 0.5), 0)), col, tex_data("plant." + sp, 1)]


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


## Scatter instances ([Transform3D, colour, custom data]) by shape for these
## item and plant entities.
func _scatter_lists(scatter: Array) -> Dictionary:
	var lists := {}
	for shape in SCATTER_SHAPES:
		lists[shape] = []
	for e in scatter:
		var t: String = e["type"]
		var p: Vector3 = e["pos"]
		var yaw := float(int(e["id"]) * 2654435761 % 6283) / 1000.0
		if _model_path(e, p) != "":
			continue   # drawn as an art-pack model near the camera (_rebuild_models)
		if t == "plant":
			lists["plant"].append(_plant_instance(e, p, yaw))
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
			"pot", "bowl", "jar", "lamp", "lid", "water_jar", "whorl", "loom_weight":
				lift = 0.0
			"tube":
				basis = basis * Basis(Vector3.FORWARD, PI * 0.5)   # a tube hive lies on its side
				lift = 0.11
			"antler_pick", "stone_maul":
				basis = basis * Basis(Vector3.FORWARD, PI * 0.5)   # a tool lies on its side
				lift = 0.04
			"plank_sluice":
				lift = 0.0
		lists[shape].append([Transform3D(basis, p + Vector3(0, lift, 0)), item_color(e),
			tex_data("detail." + ground_detail(e["item"]), 2, 1.25)])
	return lists


## Art-pack models for the plants and ground items within MODEL_FAR_M of the
## camera (the tiles leave those out of their sprites and shapes).
func _rebuild_models() -> void:
	_models_dirty = false
	var models := {}   # model path -> [Transform3D]
	if _focus.x != INF:
		for e in entities.within_xz(_focus, MODEL_FAR_M, SCATTER_TYPES):
			var p: Vector3 = e["pos"]
			var mp := _model_path(e, p)
			if mp == "":
				continue
			if not models.has(mp):
				models[mp] = []
			var yaw := float(int(e["id"]) * 2654435761 % 6283) / 1000.0
			var ms := 1.0
			if e["type"] == "plant":
				ms = 0.92 + 0.16 * PlantGrowth.stand_hash(e, 9)
			var b := Basis(Vector3.UP, yaw).scaled(Vector3(ms, ms, ms))
			var at := p
			if e["type"] == "item":
				var md := BlockTextures.model("item." + str(e.get("item", "")))
				if md.has("lie"):   # made standing: laid flat on the ground
					b = b * Basis(Vector3.RIGHT, PI * 0.5)
					at.y += float(md["lie"])
			(models[mp] as Array).append(Transform3D(b, at))
		# Pack trees: every one the dithered hand-over could show before the
		# camera next moves MODEL_REFOCUS_M (the shaders pick by distance).
		for e in entities.within_xz(_focus, TREE_MODEL_M + MODEL_REFOCUS_M, ["tree"]):
			var m := _tree_pack(e)
			if m.is_empty():
				continue
			var d := (e["pos"] as Vector3).distance_to(_focus)
			var xf := _tree_model_xf(e)
			for base in _tree_paths_at(m, d, MODEL_REFOCUS_M):
				var mp := _girth_path(e, m, base, xf)
				if not models.has(mp):
					models[mp] = []
				(models[mp] as Array).append(xf)
	for mp in _model_mmis:
		if not models.has(mp) and _model_mmis[mp] != null:
			(_model_mmis[mp] as MultiMeshInstance3D).multimesh.instance_count = 0
	for mp in models:
		var mi := _model_mmi(mp)
		if mi == null:
			continue
		var xs: Array = models[mp]
		mi.multimesh.instance_count = xs.size()
		for i in xs.size():
			mi.multimesh.set_instance_transform(i, xs[i])


## The art-pack model to draw a plant or ground item with ("" = its sprite
## or shape): only near the camera, full detail closest, lighter further.
func _model_path(e: Dictionary, p: Vector3) -> String:
	if _focus.x == INF:
		return ""
	var d := p.distance_to(_focus)
	if d > MODEL_FAR_M:
		return ""
	var m: Dictionary
	var v := 0
	if e["type"] == "plant":
		var hours := clock.hours if clock != null else GameClock.START_HOUR
		m = BlockTextures.model("plant.%s_%s" % [e.get("species", ""), PlantGrowth.stage(e, hours)])
		if m.is_empty():
			return ""
		v = PlantGrowth.variant(e, (m["near"] as Array).size())
	else:
		if VesselModels.has_model(str(e.get("item", ""))):
			return VesselModels.PATH + str(e["item"])   # built in code, one mesh
		m = BlockTextures.model("item." + str(e.get("item", "")))
		if m.is_empty():
			return ""
	var list: Array = m["near"] if d <= MODEL_NEAR_M else m["far"]
	return str(list[mini(v, list.size() - 1)])


## Block's pack tree model for a standing tree (`tree.<species>` in
## data/textures.json "models": near and far lists and its baked far view,
## "impostor"), or {} when it is built by TreeModels: species without a pack
## or without a far view, and wild bee trees, which keep their built look so
## the hollow shows. Not by distance: a pack tree is the same tree at any
## range (Block: trees shouldn't change as you get closer).
func _tree_pack(e: Dictionary) -> Dictionary:
	var m := BlockTextures.model("tree." + str(e.get("species", "")))
	if m.is_empty() or not m.has("impostor") or Bees.has_hive(e):
		return {}
	return m


## The model file a pack tree is drawn with at distance d ("" = built by
## TreeModels): the full model within TREE_NEAR_M, the lighter one beyond.
## Felling uses it for the cut and the fall.
func _tree_model_path(e: Dictionary) -> String:
	var m := _tree_pack(e)
	if m.is_empty():
		return ""
	var d := 0.0
	if _focus.x != INF:
		d = (e["pos"] as Vector3).distance_to(_focus)
	var list: Array = m["near"] if d <= TREE_NEAR_M else m["far"]
	return _girth_path(e, m, str(list[0]), _tree_model_xf(e))


## A pack model path for this tree's own trunk thickness: the model's copy
## widened or slimmed toward its radius (TreeGirth; Kyle chose oak and
## birch trunks that follow the trunk size, 2026-12-18).
func _girth_path(e: Dictionary, m: Dictionary, base: String, xf: Transform3D) -> String:
	return TreeGirth.path_for(base, str((m["near"] as Array)[0]), m.get("girth", []), float(e.get("radius", 0.3)), xf.basis.get_scale().y)


## The pack model files that may show a tree at distance d, give or take
## slack metres: the full one up to TREE_NEAR_M, the lighter one from where
## it fades in to TREE_MODEL_M (the far view takes over there).
static func _tree_paths_at(m: Dictionary, d: float, slack: float) -> Array[String]:
	var out: Array[String] = []
	var near := str((m["near"] as Array)[0])
	var far := str((m["far"] as Array)[0])
	if d <= TREE_NEAR_M + slack:
		out.append(near)
	if far != near and d >= TREE_NEAR_M - TREE_NEAR_FADE_M - slack and d <= TREE_MODEL_M + slack:
		out.append(far)
	elif far == near and d <= TREE_MODEL_M + slack and not out.has(near):
		out.append(near)
	return out


## Where a pack tree stands: scaled to the tree's height (by the full model,
## so the lighter one and the far view match it exactly), turned by its id
## (so the one shape doesn't repeat the same way round) and leaned by its
## recorded lean, like the built trees.
func _tree_model_xf(e: Dictionary, _mp: String = "") -> Transform3D:
	var top := 10.0
	var m := _tree_pack(e)
	if not m.is_empty():
		var mesh := ModelMeshes.merged(str((m["near"] as Array)[0]))
		if mesh != null:
			var ab := mesh.get_aabb()
			top = maxf(1.0, ab.position.y + ab.size.y)
	var sc := float(e["height"]) / top
	var yaw := float(int(e["id"]) * 2654435761 % 6283) / 1000.0
	var lean := deg_to_rad(float(e.get("lean", 0.0)))
	var ld := float(e.get("lean_dir", 0.0))
	var tilt := Basis.IDENTITY
	if lean > 0.0:
		tilt = Basis(Vector3.UP.cross(Vector3(cos(ld), 0, sin(ld))).normalized(), lean)
	return Transform3D(tilt * Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), e["pos"])


## Load every art-pack model the world draws (trees, plants, ground items)
## now, behind the loading screen: loaded the first time one came near the
## camera, each held that frame for 50-150 ms.
static func prewarm_models() -> void:
	for key in BlockTextures.model_keys():
		var k := String(key)
		if not (k.begins_with("tree.") or k.begins_with("plant.") or k.begins_with("item.")):
			continue
		var m := BlockTextures.model(k)
		for list in [m.get("near", []), m.get("far", [])]:
			for p in list:
				if k.begins_with("tree."):
					ModelMeshes.merged(str(p))
				else:
					ModelMeshes.mesh(str(p))


## The far views of a tile's pack trees: one MultiMesh of quads per species
## (key IMPOSTOR_PREFIX + species), placed like the pack model would be.
func _set_impostors(mmis: Dictionary, imps: Dictionary) -> void:
	for key in mmis.keys():
		if String(key).begins_with(IMPOSTOR_PREFIX) and not imps.has(String(key).trim_prefix(IMPOSTOR_PREFIX)):
			(mmis[key] as Node).queue_free()
			mmis.erase(key)
	for sp in imps:
		var key: String = IMPOSTOR_PREFIX + String(sp)
		var list: Array = imps[sp]
		var mi: MultiMeshInstance3D = mmis.get(key)
		if mi == null:
			var look := _impostor_look(String(sp))
			if look.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = look["mesh"]
			mi = MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = look["material"]
			mi.visibility_range_end = view_distance + TILE * 0.75
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			mmis[key] = mi
		mi.multimesh.instance_count = list.size()
		for i in list.size():
			mi.multimesh.set_instance_transform(i, _tree_model_xf(list[i]))


## A pack species' far view: a unit quad (UV 0..1; the shader turns and sizes
## it) with an AABB round the whole tree, and its material. Cached per species.
func _impostor_look(sp: String) -> Dictionary:
	if _impostors.has(sp):
		return _impostors[sp]
	var m := BlockTextures.model("tree." + sp)
	var look := {}
	if m.has("impostor"):
		var imp: Dictionary = m["impostor"]
		var hw := float(imp["half_w"])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0), Vector3(-1, 0, 0)])
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.custom_aabb = AABB(Vector3(-hw, float(imp["y0"]), -hw), Vector3(hw * 2.0, float(imp["y1"]) - float(imp["y0"]), hw * 2.0))
		var mat := ShaderMaterial.new()
		mat.shader = load("res://scripts/entities/tree_impostor.gdshader")
		mat.set_shader_parameter("albedo_tex", load(String(imp["albedo"])))
		mat.set_shader_parameter("normal_tex", load(String(imp["normal"])))
		for k in ["frames", "cols", "half_w", "y0", "y1"]:
			mat.set_shader_parameter(k, float(imp[k]))
		mat.set_shader_parameter("shade", float(imp.get("shade", 1.0)))
		mat.set_shader_parameter("fade_in", Vector2(TREE_MODEL_M - TREE_FADE_M, TREE_MODEL_M))
		look = {"mesh": mesh, "material": mat}
	_impostors[sp] = look
	return look


## A pack tree model as drawn standing: the merged model with its materials
## swapped for pack_tree.gdshader ones that fade it in and out by distance
## (the full model out toward TREE_NEAR_M, the lighter one in there and out
## toward TREE_MODEL_M). The merged mesh itself stays as it is for felling.
func _faded_tree_mesh(path: String) -> Mesh:
	var src := ModelMeshes.merged(path)
	if src == null:
		return null
	var fade_in := Vector2(-2.0, -1.0)
	var fade_out := Vector2(100000.0, 100001.0)
	var is_near := false
	var is_far := false
	for sp in ["birch", "oak", "elm", "pine", "spruce", "yew"]:
		var m := BlockTextures.model("tree." + sp)
		if m.is_empty():
			continue
		is_near = is_near or (m["near"] as Array).has(TreeGirth.base_of(path))
		is_far = is_far or (m["far"] as Array).has(TreeGirth.base_of(path))
	if is_near and not is_far:
		fade_out = Vector2(TREE_NEAR_M - TREE_NEAR_FADE_M, TREE_NEAR_M)
	else:
		fade_out = Vector2(TREE_MODEL_M - TREE_FADE_M, TREE_MODEL_M)
		if is_far and not is_near:
			fade_in = Vector2(TREE_NEAR_M - TREE_NEAR_FADE_M, TREE_NEAR_M)
	var out := ArrayMesh.new()
	var shader: Shader = load("res://scripts/entities/pack_tree.gdshader")
	for s in src.get_surface_count():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
		var mat := ShaderMaterial.new()
		mat.shader = shader
		var bm := src.surface_get_material(s) as BaseMaterial3D
		if bm != null:
			mat.set_shader_parameter("albedo_tex", bm.albedo_texture)
			mat.set_shader_parameter("has_tex", bm.albedo_texture != null)
			mat.set_shader_parameter("albedo_color", bm.albedo_color)
			mat.set_shader_parameter("scissor", bm.alpha_scissor_threshold if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.5)
			mat.set_shader_parameter("roughness_v", bm.roughness)
		mat.set_shader_parameter("fade_in", fade_in)
		mat.set_shader_parameter("fade_out", fade_out)
		out.surface_set_material(s, mat)
	return out


func _model_mmi(path: String) -> MultiMeshInstance3D:
	if _model_mmis.has(path):
		return _model_mmis[path]
	var is_tree := path.contains("/trees/")
	var mesh := _faded_tree_mesh(path) if is_tree else ModelMeshes.mesh(path)
	if path.begins_with(VesselModels.PATH):
		mesh = VesselModels.mesh(path.trim_prefix(VesselModels.PATH))
	if mesh == null:
		_model_mmis[path] = null
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows and (is_tree or not path.contains("_lod1")) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_model_mmis[path] = mi
	return mi


## Which neutral detail texture (detail.<name>) an item lying on the ground
## gets under its own colour: stone, wood, fibre or soft (food, soil, sheets).
static func ground_detail(item_id: String) -> String:
	var d := GameData.item(item_id)
	if String(d.get("category", "")) == "food":
		return "soft"
	var mat := String(d.get("material", ""))
	if mat in ["chert", "granite", "limestone", "stone", "flint"]:
		return "stone"
	var shape := shape_of(item_id)
	if shape in ["rock", "flake"]:
		return "stone"
	if shape in ["rod", "log"]:
		return "wood"
	if shape in ["bundle", "cord"]:
		return "fibre"
	return "soft"


## A shared material for a built piece: the texture layer `key`
## (surface.wood, bark.birch, ...) projected from three sides and multiplied
## by tint, or the flat colour when there is no art for it.
func _surf(key: String, flat: Color, tint := Color.WHITE, tiles := 3.0) -> Material:
	var ck := "%s|%s|%s|%s" % [key, tint.to_html(), flat.to_html(), tiles]
	if _surfaces.has(ck):
		return _surfaces[ck]
	var layer := BlockTextures.entity_layer(key)
	var m: Material
	if layer < 0:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = flat
		sm.roughness = 1.0
		m = sm
	else:
		if _surface_shader == null:
			_surface_shader = load(SURFACE_SHADER)
		var w := ShaderMaterial.new()
		w.shader = _surface_shader
		w.set_shader_parameter("textures", _material.get_shader_parameter("textures"))
		w.set_shader_parameter("layer", float(layer))
		w.set_shader_parameter("tint", tint)
		w.set_shader_parameter("flat_colour", flat)
		w.set_shader_parameter("tiles", tiles)
		m = w
	_surfaces[ck] = m
	return m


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
		if d.has("greenware"):
			col = col.darkened(0.3 * (1.0 - Pottery.dryness(st)))   # wet clay is darker; it pales as it dries
		return col
	if not st.get("state", {}).get("parts", []).is_empty():
		return ItemSlot._part_color(st, 0)
	return ItemDefs.color(st.get("item", ""))


## Graphics "Firelight shadows": burning fires cast shadows (WorldLighting).
func set_light_shadows(on: bool) -> void:
	light_shadows = on
	for l in get_tree().get_nodes_in_group(FIRELIGHT_GROUP):
		(l as OmniLight3D).shadow_enabled = on


func set_shadows(on: bool) -> void:
	shadows = on
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for t in _tiles.values():
		for key in t["mmi"]:
			(t["mmi"][key] as MultiMeshInstance3D).cast_shadow = mode if TREE_PARTS.has(key) or String(key).begins_with(IMPOSTOR_PREFIX) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mp in _model_mmis:   # pack trees follow the setting (the other models keep theirs)
		if _model_mmis[mp] != null and String(mp).contains("/trees/"):
			(_model_mmis[mp] as MultiMeshInstance3D).cast_shadow = mode


func _on_added(id: int, animate: bool) -> void:
	var e := entities.get_entity(id)
	if e["type"] == "tree" or e["type"] in SCATTER_TYPES:
		_index(id, e)
		if e["type"] == "tree" and int(e.get("chops", 0)) > 0:
			_update_cuts(id, e)
	else:
		_spawn_node(e, animate)


func _on_removed(id: int) -> void:
	_animals.erase(id)
	if _cut_nodes.has(id):
		(_cut_nodes[id] as Node).queue_free()
		_cut_nodes.erase(id)
	_cut_prof.erase(id)
	if _chopping.has(id):
		# Felled, most likely: keep it until its log arrives (Felling adds
		# the stump and log right after), to draw it going over.
		var t: Dictionary = _chopping[id]
		_chopping.erase(id)
		_felled[_foot_key(t["pos"])] = t
	_hauler_look.erase(id)
	if _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)
	else:
		_unindex(id)


func _on_changed(id: int) -> void:
	var e := entities.get_entity(id)
	if e.is_empty():
		return
	if e["type"] in SCATTER_TYPES or e["type"] == "tree":
		_index(id, e)
		if e["type"] == "tree" and int(e.get("chops", 0)) > 0:
			_chopping[id] = e.duplicate(true)
			_update_cuts(id, e)
	elif _nodes.has(id) and Haulers.is_hauler(e) and _hauler_look.get(id, -1) == _hauler_state(e):
		return   # a dragged hauler only moved: _process eases it along
	elif _nodes.has(id) and e["type"] in ["log", "workpiece", "fire", "woodpile", "vessel", "rack", "mortar", "storage", "carcass", "trap", "beehive", Compost.TYPE, "sluice"]:
		_nodes[id].queue_free()
		_nodes.erase(id)
		_spawn_node(e, false)


func _on_reset() -> void:
	for n in _nodes.values():
		n.queue_free()
	_nodes.clear()
	for n in _cut_nodes.values():
		(n as Node).queue_free()
	_cut_nodes.clear()
	_cut_prof.clear()
	_chopping.clear()
	_felled.clear()
	for f in _falls:
		(f["node"] as Node).queue_free()
	_falls.clear()
	_animals.clear()
	_hauler_look.clear()
	for k in _tiles.keys():
		_free_tile(k)
	_tile_ids.clear()
	_id_tile.clear()
	_dirty_tiles.clear()
	for e in entities.entities.values():
		if e["type"] != "tree" and not e["type"] in SCATTER_TYPES:
			_spawn_node(e, false)
		else:
			_index(int(e["id"]), e)
			if e["type"] == "tree" and int(e.get("chops", 0)) > 0:
				_update_cuts(int(e["id"]), e)


## Packed instance data per tree part for these trees.
func _tree_buffers(trees: Array) -> Dictionary:
	# Each tree's parts are built once and kept as packed instance data, so
	# felling one tree only joins the kept arrays of its tile.
	var kept: Array = []
	for e in trees:
		var id := int(e["id"])
		var sig := "%s|%s|%s|%s|%s|%s" % [e["species"], e["height"], e["radius"], e.get("lean", 0.0), e.get("lean_dir", 0.0), e["pos"]]
		var cached: Array = _tree_cache.get(id, [])
		if cached.is_empty() or String(cached[0]) != sig:
			var lists := {}
			for key in TREE_PARTS:
				lists[key] = []
			_tree_parts(e, lists)
			var packed := {}
			for key in TREE_PARTS:
				packed[key] = _pack(lists[key])
			cached = [sig, packed]
			_tree_cache[id] = cached
		kept.append(cached[1])
	var out := {}
	for key in TREE_PARTS:
		var buf := PackedFloat32Array()
		for pk in kept:
			buf.append_array((pk as Dictionary)[key])
		out[key] = buf
	return out


## Instance parts ([Transform3D, colour, custom data]) as a MultiMesh buffer:
## 12 floats of transform (row by row), 4 of colour, 4 of custom data.
static func _pack(list: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(list.size() * 20)
	var i := 0
	for part in list:
		var t: Transform3D = part[0]
		var c: Color = part[1]
		var d: Color = part[2] if (part as Array).size() > 2 else UNTEXTURED
		var b := t.basis
		out[i] = b.x.x; out[i + 1] = b.y.x; out[i + 2] = b.z.x; out[i + 3] = t.origin.x
		out[i + 4] = b.x.y; out[i + 5] = b.y.y; out[i + 6] = b.z.y; out[i + 7] = t.origin.y
		out[i + 8] = b.x.z; out[i + 9] = b.y.z; out[i + 10] = b.z.z; out[i + 11] = t.origin.z
		out[i + 12] = c.r; out[i + 13] = c.g; out[i + 14] = c.b; out[i + 15] = c.a
		out[i + 16] = d.r; out[i + 17] = d.g; out[i + 18] = d.b; out[i + 19] = d.a
		i += 20
	return out


## The parts of one standing tree: its shape comes from `TreeModels` (by
## species, modelled on the real trees, varied per tree by its id); here the
## clumps get their leaf cards, a wild bee tree its hollow, and the tree its
## recorded lean (the one felling uses) before it is moved into place.
func _tree_parts(e: Dictionary, lists: Dictionary) -> void:
	var species := String(e["species"])
	var h: float = e["height"]
	var r: float = e["radius"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(e["id"]) * 4447 + 29
	# Built upright at the origin, then leaned and moved into place.
	var local := TreeModels.build(e)
	var core_scale: float = (local["core"] as Array)[0]
	local.erase("core")
	# Leaf and needle clumps are leaf cards (cut-out sprays at many angles,
	# so the outline is ragged) round a smaller, darker core that hides the
	# gaps. Without card art a clump stays a plain textured blob.
	var card_tex := tex_data("card." + species, 1)
	if card_tex != UNTEXTURED:
		var cores := []
		var odd := false
		for part in local["clusters"]:
			var t: Transform3D = part[0]
			var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
			# The clump's light (TreeModels shades it by its place in the crown).
			var lit := (part[2] as Color).b
			var tint := card_tex
			tint.b = lit * rng.randf_range(0.96, 1.04)
			local["cards"].append([Transform3D(t.basis * turn, t.origin), part[1], tint])
			# A dark core behind every other clump hides the gaps between them.
			odd = not odd
			if odd:
				continue
			var core := _crown_tint(part[2], 0.5 * lit)
			cores.append([Transform3D(t.basis.scaled(Vector3.ONE * core_scale), t.origin), (part[1] as Color).darkened(0.3), core])
		local["clusters"] = cores
	if Bees.has_hive(e):
		# The hollow of a wild bee tree: a dark hole low on the trunk with
		# comb showing inside.
		var ha := float(int(e["id"]) % 628) / 100.0
		var hp := Vector3(cos(ha) * r * 0.92, h * 0.14, sin(ha) * r * 0.92)
		var hb := Basis(Vector3.UP, -ha).scaled(Vector3(r * 0.25, r * 0.55, r * 0.45))
		local["clusters"].append([Transform3D(hb, hp), Color(0.07, 0.05, 0.04), UNTEXTURED])
		local["clusters"].append([Transform3D(hb.scaled(Vector3(0.7, 0.75, 0.7)), hp + Vector3(cos(ha), 0, sin(ha)) * r * 0.06), Color(0.62, 0.42, 0.12), UNTEXTURED])
	# Lean the whole tree by its recorded lean, then move it into place.
	var lean := deg_to_rad(float(e.get("lean", 0.0)))
	var ld := float(e.get("lean_dir", 0.0))
	var tilt_basis := Basis.IDENTITY
	if lean > 0.0:
		tilt_basis = Basis(Vector3.UP.cross(Vector3(cos(ld), 0, sin(ld))).normalized(), lean)
	var xf := Transform3D(tilt_basis, e["pos"])
	for key in local:
		for part in local[key]:
			lists[key].append([xf * (part[0] as Transform3D), part[1], part[2]])


## One crown clump of leaf cards: `count` quads at fixed pseudo-random
## angles within a unit sphere. Normals point out from the centre, so the
## clump shades like a rounded mass while its edges stay ragged.
static func _card_clump(count: int, seed_n: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in count:
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-1.2, 1.2))
		var c := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.2, 0.25), rng.randf_range(-0.3, 0.3))
		var size := rng.randf_range(0.85, 1.1)
		var b := v.size()
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var q: Vector2 = corner
			var pos := c + basis * Vector3(q.x * size, q.y * size, 0)
			v.append(pos)
			n.append((pos + Vector3(0, 0.3, 0)).normalized())
			uv.append(Vector2((q.x + 1) * 0.5, (1 - q.y) * 0.5))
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


## One spruce branch card: a quad running out from the trunk (x 0 to 1),
## its twig near the top edge so the needle sprays hang below it. Normals
## lean up and out so the whorl lights like a skirt of foliage.
static func _branch_card() -> ArrayMesh:
	var v := PackedVector3Array([Vector3(0, -0.75, 0), Vector3(1, -0.75, 0), Vector3(1, 0.25, 0), Vector3(0, 0.25, 0)])
	var uv := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var nrm := Vector3(0.5, 0.8, 0).normalized()
	var n := PackedVector3Array([nrm, nrm, nrm, nrm])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## A limb from a to b as a tapered branch cylinder.
## Trunks use the trunk mesh (slight taper), limbs the branch mesh (strong taper).
func _limb(a: Vector3, b: Vector3, thick: float, bark: Color, tex: Color, lists: Dictionary, trunk := false) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.01:
		return
	var y := d / length
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var basis := Basis(x * thick, y * length, z * thick)
	if trunk:
		lists["trunks"].append([Transform3D(basis, (a + b) * 0.5), bark, tex])
	else:
		lists["branches"].append([Transform3D(basis, (a + b) * 0.5), bark.darkened(0.05), tex])


## The crown's texture data with its brightness varied a little per clump.
static func _crown_tint(tex: Color, bright: float) -> Color:
	if tex == UNTEXTURED:
		return tex
	var t := tex
	t.b = bright
	return t


func _spawn_node(e: Dictionary, animate: bool) -> void:
	var root := Node3D.new()
	root.position = e["pos"]
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.roughness = 1.0
	var wood: Material = null   # textured bark and end grain for logs and stumps
	match e["type"]:
		"stump":
			var m := CylinderMesh.new()
			m.top_radius = e["radius"]
			m.bottom_radius = e["radius"] * 1.2
			m.height = e["height"]
			m.radial_segments = 14
			mi.mesh = m
			mi.position.y = e["height"] * 0.5
			mat.albedo_color = (TreeLogic.SPECIES[e["species"]]["bark"] as Color).lerp(Color(0.8, 0.7, 0.5), 0.3)
			if bool(e.get("burned", false)):   # left by a fire (FireSpread): charred black
				mat.albedo_color = Color(0.12, 0.1, 0.09)
			else:
				wood = _wood_material(e["species"], m, mat.albedo_color)
			_add_marks(root, WorldClues.stump_marks(e))   # the notch and back cut it was felled by
			_add_marks(root, FellingViews.stump_extras(e))   # hinge splinters, root buttresses
			if not bool(e.get("burned", false)):   # no axe chips round a stump fire left
				_add_marks(root, FellingViews.chips_mesh(FellingViews.stump_chips(e), float(e["radius"]),
					FellingViews.stump_chip_sides(e), _foot_seed(e["pos"])))
		"log":
			var m := CylinderMesh.new()
			m.top_radius = e["radius"] * 0.85
			m.bottom_radius = e["radius"]
			m.height = e["length"]
			m.radial_segments = 12
			mi.mesh = m
			mi.position.y = e["length"] * 0.5
			mat.albedo_color = TreeLogic.SPECIES[e["species"]]["bark"]
			wood = _wood_material(e["species"], m, mat.albedo_color)
			_add_marks(root, WorldClues.log_marks(e))   # the lines it splits along
			_add_marks(root, FellingViews.log_stubs(e))   # broken-off limbs
			var dir: Vector3 = e["dir"]
			var axis := Vector3.UP.cross(dir).normalized()
			var lying := Quaternion(axis, PI * 0.5)
			var felled: Dictionary = _felled.get(_foot_key((e["pos"] as Vector3) - Vector3(0, FellingViews.CUT_Y, 0)), {})
			if animate and not felled.is_empty():
				# The whole tree goes over (_start_fall); the log shows once it lands.
				_felled.erase(_foot_key((e["pos"] as Vector3) - Vector3(0, FellingViews.CUT_Y, 0)))
				root.quaternion = lying
				root.visible = false
				_start_fall(felled, e, root)
			elif animate:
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
		"woodpile":
			_woodpile_mesh(e, root, mat)
			_clamp_mesh(e, root)
		"vessel":
			wood = _vessel_mesh(e, root, mi, mat)
		"rack":
			_rack_mesh(e, root, mat)
		"storage":
			wood = _storage_mesh(e, root, mi, mat)
		"mortar":
			wood = _mortar_mesh(e, root, mi, mat)
		"sluice":
			_sluice_mesh(e, root, mat)
		Compost.TYPE:
			wood = _compost_mesh(e, root, mi, mat)
		"animal":
			_animal_mesh(e, root, mi, mat, false)
			root.rotation.y = float(e.get("yaw", 0.0))
			_animals[e["id"]] = true
		"carcass":
			_animal_mesh(e, root, mi, mat, true)
			root.rotation.y = float(e.get("yaw", 0.0))
		"trap":
			wood = _trap_mesh(e, root, mi, mat)
		"beehive":
			wood = null if _pack_hive(e, root, mi) else _hive_mesh(e, root, mi, mat)
		"light":
			_light_mesh(e, root)
		"blood":
			_blood_mesh(e, mi, mat)
	mi.material_override = wood if wood != null else mat
	root.add_child(mi)
	add_child(root)
	_nodes[e["id"]] = root


## A blood drop from a wounded animal (Wounds): one of the four patterns in
## Block's blood decal atlas (tools/fx/blood_art.py; question 219), flat on
## the ground, turned and picked by its id, bigger where it bled more, darker
## and browner the older it is when drawn. Falls back to plain splashes if the
## atlas is missing.
const BLOOD_ATLAS := "res://assets/textures/fx/blood_drops_2x2.png"


func _blood_mesh(e: Dictionary, mi: MeshInstance3D, mat: StandardMaterial3D) -> void:
	var amount := float(e.get("amount", 0.5))
	var id := int(e.get("id", 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat.roughness = 0.45
	var tex: Texture2D = load(BLOOD_ATLAS) if ResourceLoader.exists(BLOOD_ATLAS) else null
	if tex == null:
		_blood_splashes(e, mi, mat)
		return
	var v := int(WorldGenerator.hash3(id, 3, 0, 8811) * 4.0) % 4
	var u0 := 0.5 * float(v % 2)
	var v0 := 0.5 * float(v / 2)
	var half := 0.18 + 0.14 * clampf(amount, 0.0, 1.0)
	var ang := WorldGenerator.hash3(id, 4, 0, 8811) * TAU
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var pts := []
	for c in corners:
		var r := (c as Vector2).rotated(ang) * half
		pts.append([Vector3(r.x, 0.02, r.y), Vector2(u0 + (c.x + 1.0) * 0.25, v0 + (c.y + 1.0) * 0.25)])
	for tri in [[0, 2, 1], [0, 3, 2]]:
		for k in tri:
			st.set_uv(pts[k][1])
			st.add_vertex(pts[k][0])
	mi.mesh = st.commit()
	var fresh := 1.0
	if clock != null:
		fresh = clampf(1.0 - (clock.hours - float(e.get("h", 0.0))) / maxf(0.01, float(Wounds.cfg().get("fade_h", 24.0))), 0.0, 1.0)
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1).lerp(Color(0.55, 0.42, 0.36), 1.0 - fresh)
	mat.albedo_color.a = lerpf(0.55, 1.0, fresh)


func _blood_splashes(e: Dictionary, mi: MeshInstance3D, mat: StandardMaterial3D) -> void:
	var amount := float(e.get("amount", 0.5))
	var id := int(e.get("id", 0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in 3 + int(amount * 3.0):
		var ang := WorldGenerator.hash3(id, k, 0, 8811) * TAU
		var off := WorldGenerator.hash3(id, k, 1, 8811) * 0.18 * (0.5 + amount)
		var r := 0.025 + WorldGenerator.hash3(id, k, 2, 8811) * 0.05 * (0.5 + amount)
		var c := Vector3(cos(ang) * off, 0.02, sin(ang) * off)
		for j in 6:   # a small hexagon fan per splash
			var a0 := TAU * j / 6.0
			var a1 := TAU * (j + 1) / 6.0
			st.add_vertex(c)
			st.add_vertex(c + Vector3(cos(a1), 0, sin(a1)) * r)
			st.add_vertex(c + Vector3(cos(a0), 0, sin(a0)) * r)
	mi.mesh = st.commit()
	mat.albedo_color = Color(0.32, 0.03, 0.03)


## World clues on a stump or log (Block's progression aid 5): marks drawn
## over the wood (WorldClues.stump_marks / log_marks).
func _add_marks(root: Node3D, m: ArrayMesh) -> void:
	if m == null:
		return
	var mk := MeshInstance3D.new()
	mk.mesh = m
	mk.material_override = WorldClues.marks_material()
	mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mk.name = "Marks"
	root.add_child(mk)


## Bark round the sides and end grain on the cut faces of a log or stump
## (log_textured.gdshader); null when the species has no bark art, so the
## flat colour stays.
func _wood_material(species: String, m: CylinderMesh, flat: Color) -> Material:
	var bark := BlockTextures.entity_layer("bark." + species)
	if bark < 0:
		return null
	if _log_shader == null:
		_log_shader = load(LOG_SHADER)
	var w := ShaderMaterial.new()
	w.shader = _log_shader
	w.set_shader_parameter("textures", _material.get_shader_parameter("textures"))
	w.set_shader_parameter("bark_layer", float(bark))
	w.set_shader_parameter("end_layer", float(BlockTextures.entity_layer("endgrain." + species)))
	w.set_shader_parameter("top_radius", m.top_radius)
	w.set_shader_parameter("bottom_radius", m.bottom_radius)
	w.set_shader_parameter("flat_colour", flat)
	return w


## A workpiece: its stock as a slab, and for pattern work the stock shaped as
## it stands now (thick in the middle, thin at the edges) with the struck-off
## flakes or shavings lying round it, so the shape you are making shows.
func _workpiece_mesh(e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	var col := item_color(e["src"])
	mat.albedo_color = col
	var r := Crafting.recipe_of(e)
	if r.is_empty() or r["kind"] != "pattern":
		var mi := MeshInstance3D.new()
		mi.mesh = _shape_mesh(shape_of(e["src"]["item"]))
		mi.material_override = _surf("detail." + ground_detail(e["src"]["item"]), col, col * 1.25, 4.0)
		var shape := shape_of(e["src"]["item"])
		if shape in ["rod", "bundle", "log"]:
			mi.rotation = Vector3(0, 0, PI * 0.5)
			mi.position.y = {"rod": 0.025, "bundle": 0.06, "log": 0.12}[shape]
		else:
			mi.position.y = 0.04
		root.add_child(mi)
		return
	# Pattern work: the stock as one shaped piece, and what was struck off
	# lying round it (WorkpieceModels).
	var kind := CraftLook.kind_of(e)
	var surf := _surf("detail." + ground_detail(e["src"]["item"]), col, WorkpieceModels.tint_of(e), 4.0)
	var mi := MeshInstance3D.new()
	mi.mesh = WorkpieceModels.mesh(e)
	mi.material_override = surf
	root.add_child(mi)
	var bits := WorkpieceModels.debitage(e)
	if bits.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = WorkpieceModels.chip_mesh(kind == "stone")
	mm.instance_count = bits.size()
	for i in bits.size():
		var s := float(bits[i][2])
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(bits[i][1])).scaled(Vector3(s, s, s)), bits[i][0]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = surf
	root.add_child(mmi)


## A woodpile: rows of split wood lying crosswise, as high as the wood in it.
## Green wood shows paler, seasoned wood greyer and darker.
func _woodpile_mesh(e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	mat.albedo_color = Color(0.3, 0.24, 0.18)   # bearers on the ground (the root mesh)
	var bark := _surf("bark.pine", Color(0.3, 0.24, 0.18), Color.WHITE, 4.0)
	for z in [-0.18, 0.18]:   # two poles laid on the ground under the wood
		var bearer := MeshInstance3D.new()
		bearer.mesh = _shape_mesh("rod")
		bearer.material_override = bark
		bearer.rotation = Vector3(0, 0, PI * 0.5)
		bearer.position = Vector3(0, 0.02, z)
		root.add_child(bearer)
	var rows := maxi(1, roundi(Woodpiles.height(e) / 0.1))
	var dry := 0
	var total := 0
	for st in e.get("stacks", []):
		total += int(st["count"])
		if Fires.stack_dry(st):
			dry += int(st["count"])
	var seasoned := snappedf(float(dry) / maxf(1.0, total), 0.25)   # few shared materials
	var flat := Color(0.66, 0.52, 0.34).lerp(Color(0.5, 0.42, 0.33), seasoned)
	var wm := _surf("surface.wood", flat, Color(0.85, 0.82, 0.78).lerp(Color(0.66, 0.64, 0.63), seasoned))
	var rod := _shape_mesh("bundle")
	for r in rows:
		for k in 5:
			var w := MeshInstance3D.new()
			w.mesh = rod
			w.material_override = wm
			w.rotation = Vector3(PI * 0.5, 0, 0)
			w.position = Vector3(-0.3 + k * 0.15, 0.06 + r * 0.11, 0.0)
			root.add_child(w)


## A charcoal clamp (Charcoal): the woodpile under a low mound of earth, as
## much as has been heaped on, smoking while it chars.
func _clamp_mesh(e: Dictionary, root: Node3D) -> void:
	if not Charcoal.has_cover(e):
		return
	var share := clampf(float(Charcoal.cover_loads(e)) / maxf(1.0, float(e.get("cover_need_seen", 0))), 0.35, 1.0) if e.has("cover_need_seen") else 1.0
	var mound := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.62
	sm.height = 2.0 * (Woodpiles.height(e) + 0.15) * share
	sm.radial_segments = 12
	sm.rings = 6
	sm.is_hemisphere = true
	mound.mesh = sm
	var lit := Charcoal.lit(e) and not bool(e.get("charred", false))
	mound.material_override = _surf("surface.ash", Color(0.4, 0.31, 0.22), Color(0.55, 0.42, 0.3) if not lit else Color(0.45, 0.36, 0.28))
	mound.scale = Vector3(1.0, 1.0, 0.75)
	root.add_child(mound)
	if lit and FireModels.has_fx():
		var sp := FireModels.smoke(0.8, float(int(e.get("id", 0)) % 97))
		sp.position.y = Woodpiles.height(e) + 0.1
		root.add_child(sp)


## A bark tub set down on the ground: pale bark walls, the water surface
## (steaming white when it boils) and any spent stones in it.
func _vessel_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	if HotStones.is_pit_liner(str(e["stack"]["item"])):
		return _liner_mesh(e, root, mi, mat)
	var vid := str(e["stack"]["item"])
	if VesselModels.has_model(vid):
		# Block's voxel pail, trough and waterskin, holding what it holds.
		var fill := Liquids.amount(e["stack"]) / maxf(Liquids.capacity(e["stack"]), 0.001)
		mi.mesh = null
		root.add_child(VesselModels.build(vid, fill, HotStones.boiling(e)))
		return null
	if _pack_vessel(e, root, mi):
		return null
	match str(GameData.item(str(e["stack"]["item"])).get("vessel_look", "")):
		"bucket":
			return _bucket_mesh(e, root, mi, mat)
		"trough":
			return _trough_mesh(e, root, mi, mat)
	var m := CylinderMesh.new()
	m.top_radius = 0.2
	m.bottom_radius = 0.17
	m.height = 0.26
	m.radial_segments = 10
	mi.mesh = m
	mi.position.y = 0.13
	mat.albedo_color = Color(0.86, 0.84, 0.76)
	var cap := WaterContainers.capacity(e["stack"]["item"])
	var fill := WaterContainers.water_l(e["stack"]) / cap if cap > 0.0 else 0.0
	if fill > 0.01:
		var w := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.18
		wm.bottom_radius = 0.18
		wm.height = 0.01
		w.mesh = wm
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.85, 0.88, 0.9) if HotStones.boiling(e) else Color(0.2, 0.3, 0.35)
		w.material_override = wmat
		w.position.y = 0.02 + 0.22 * fill
		root.add_child(w)
	return _surf("bark.birch", mat.albedo_color, Color(0.85, 0.85, 0.85), 4.0)


## A set-down vessel from Block's container pack (`item.<id>` in
## data/textures.json "models"): the empty model, or with water in it its
## `_full` model, whose Water_Surface is lowered to the level held (steaming
## white when it boils). False when the item has no pack model.
func _pack_vessel(e: Dictionary, root: Node3D, mi: MeshInstance3D) -> bool:
	var m := BlockTextures.model("item." + str(e["stack"]["item"]))
	if m.is_empty():
		return false
	var path := str((m["near"] as Array)[0])
	var fill := Liquids.amount(e["stack"]) / maxf(Liquids.capacity(e["stack"]), 0.001)
	var full := path.trim_suffix(".glb") + "_full.glb"
	if fill > 0.01 and ResourceLoader.exists(full):
		path = full
	var inst := ModelMeshes.instance(path)
	if inst == null:
		return false
	mi.mesh = null
	root.add_child(inst)
	var w := inst.find_child("Water_Surface", true, false) as MeshInstance3D
	if w != null:
		var top := w.position.y + w.get_aabb().get_center().y
		w.position.y -= top * 0.8 * (1.0 - clampf(fill, 0.0, 1.0))   # empty would be near the floor
		if HotStones.boiling(e):
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color(0.85, 0.88, 0.9)
			w.material_override = wm
	return true


## The water surface in a set-down vessel, `fill` of the way from y0 to y1
## (steaming white when it boils).
func _water_surface(e: Dictionary, root: Node3D, mesh: Mesh, y: float) -> void:
	var w := MeshInstance3D.new()
	w.mesh = mesh
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.85, 0.88, 0.9) if HotStones.boiling(e) else Color(0.2, 0.3, 0.35)
	w.material_override = wmat
	w.position.y = y
	root.add_child(w)


## A birch-bark bucket set down (water carriers): a tall bark body, its
## water level and a bent withy handle over the top.
func _bucket_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var m := CylinderMesh.new()
	m.top_radius = 0.15
	m.bottom_radius = 0.13
	m.height = 0.32
	m.radial_segments = 10
	mi.mesh = m
	mi.position.y = 0.16
	mat.albedo_color = Color(0.86, 0.84, 0.76)
	var wooden := str(e["stack"]["item"]) == "log_pail"   # hollowed from a log (question 253)
	if wooden:
		m.top_radius = 0.16
		m.bottom_radius = 0.15
		mat.albedo_color = Color(0.62, 0.48, 0.31)
	var fill := Liquids.amount(e["stack"]) / maxf(Liquids.capacity(e["stack"]), 0.001)
	if fill > 0.01:
		var wm := CylinderMesh.new()
		wm.top_radius = 0.135
		wm.bottom_radius = 0.135
		wm.height = 0.01
		_water_surface(e, root, wm, 0.02 + 0.28 * fill)
	var handle := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.135
	tm.outer_radius = 0.15
	tm.rings = 16
	tm.ring_segments = 4
	handle.mesh = tm
	handle.rotation = Vector3(PI * 0.5, 0, 0)
	handle.position.y = 0.32
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.47, 0.38, 0.24)
	handle.material_override = hm
	root.add_child(handle)
	if wooden:
		return _surf("surface.wood", mat.albedo_color, Color(0.85, 0.85, 0.85), 4.0)
	return _surf("bark.birch", mat.albedo_color, Color(0.85, 0.85, 0.85), 4.0)


## A hollowed log trough set down (water carriers): a long half log lying
## along x with its hollow and water level.
func _trough_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	# A dugout trough hollowed where its log lay (Hollowing) keeps the log's
	# length, thickness and direction; the hewn trough is 1 m along x.
	var length := float(e.get("length", 1.0))
	var r := float(e.get("radius", 0.21))
	var h := r * 1.4
	if e.has("dir"):
		var d: Vector3 = e["dir"]
		root.rotation.y = atan2(-d.z, d.x)
	var m := BoxMesh.new()
	m.size = Vector3(length, h, r * 2.0)
	mi.mesh = m
	mi.position.y = h * 0.5
	mat.albedo_color = Color(0.6, 0.47, 0.3)
	var hollow := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(length - 0.16, 0.02, r * 1.45)
	hollow.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.5, 0.38, 0.24) if not e.has("dir") else Color(0.33, 0.26, 0.19)
	hollow.material_override = hmat
	hollow.position.y = h + 0.005
	root.add_child(hollow)
	var fill := Liquids.amount(e["stack"]) / maxf(Liquids.capacity(e["stack"]), 0.001)
	if fill > 0.01:
		var wm := BoxMesh.new()
		wm.size = Vector3(length - 0.16, 0.01, r * 1.45)
		_water_surface(e, root, wm, h + 0.01 + 0.005 * fill)
	return _surf("bark.oak", mat.albedo_color, Color(0.85, 0.85, 0.85), 3.0)


## A rawhide liner pegged into a pit (M4.1 leftovers): a hide bowl filling
## the pit from its floor (the entity's pos) up to the rim, with pegs at the
## rim and the water level inside.
func _liner_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var depth := HotStones.PIT_DEPTH_M
	var m := CylinderMesh.new()
	m.top_radius = 0.24
	m.bottom_radius = 0.16
	m.height = depth
	m.radial_segments = 12
	m.cap_top = false
	mi.mesh = m
	mi.position.y = depth * 0.5
	mat.albedo_color = Color(0.8, 0.7, 0.5)
	var peg_mat := StandardMaterial3D.new()
	peg_mat.albedo_color = Color(0.55, 0.42, 0.28)
	for k in 4:
		var peg := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.015
		pm.bottom_radius = 0.008
		pm.height = 0.12
		peg.mesh = pm
		var ang := k * PI * 0.5 + 0.4
		peg.position = Vector3(cos(ang) * 0.27, depth + 0.03, sin(ang) * 0.27)
		peg.material_override = peg_mat
		root.add_child(peg)
	var cap := WaterContainers.capacity(e["stack"]["item"])
	var fill := WaterContainers.water_l(e["stack"]) / cap if cap > 0.0 else 0.0
	if fill > 0.01:
		var w := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		var r := lerpf(0.16, 0.24, fill)
		wm.top_radius = r
		wm.bottom_radius = r
		wm.height = 0.01
		w.mesh = wm
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.85, 0.88, 0.9) if HotStones.boiling(e) else Color(0.2, 0.3, 0.35)
		w.material_override = wmat
		w.position.y = 0.02 + (depth - 0.04) * fill
		root.add_child(w)
	var surf := _surf("surface.hide", mat.albedo_color, Color(0.9, 0.82, 0.68), 3.0)
	# The inside of the bowl: the same cylinder mirrored, so its inner faces
	# face the viewer looking down into the pit.
	var inner := MeshInstance3D.new()
	inner.mesh = m
	inner.scale = Vector3(-0.98, 1.0, 0.98)
	inner.position.y = depth * 0.5
	inner.material_override = surf
	root.add_child(inner)
	return surf


## Placed storage: a basket or box sized by its container "model" (radius
## and height in metres), its surface art from assets/textures/storage/
## <item>.png wrapped round it (flat colour if there is none).
func _storage_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	# Bark boxes and lined pits have their own built models.
	if Storage.is_pit(e) or String(e["item"]["item"]) == "bark_box":
		return _store_mesh(e, root, mi, mat)
	var item: String = e["item"]["item"]
	if Storage.rack_of(e) != "":
		# Clothes and tool racks: a pole frame with what is stored on it (RackModels).
		root.rotation.y = float(e.get("yaw", 0.0))
		root.add_child(RackModels.build(e))
		mi.mesh = null
		return null
	if not Haulers.is_hauler(e) and _pack_storage(e, root, mi):
		return null
	if item == "raised_cache":
		return _raised_cache_mesh(e, root, mi, mat)
	if Haulers.is_hauler(e):
		root.rotation.y = float(e.get("yaw", 0.0))
		_animals[e["id"]] = true   # eased along like an animal while dragged
		_hauler_look[e["id"]] = _hauler_state(e)
		if e.has("log"):
			_hauler_log(e["log"], root)
		return _travois_mesh(e, root, mi, mat) if item == "travois" else _sledge_mesh(e, root, mi, mat)
	var md: Array = Storage.cdef(item).get("model", [0.18, 0.3])
	var r := float(md[0])
	var h := float(md[1])
	if PotModels.has_shape(str(Storage.cdef(item).get("shape", ""))):
		# A clay storage jar: the box jar with a bark or clay lid over its mouth.
		mi.mesh = PotModels.mesh(str(Storage.cdef(item)["shape"]))
		mat.albedo_color = item_color(e["item"])
		var lid := MeshInstance3D.new()
		if (e["item"] as Dictionary).has("lid"):   # closed with a clay lid (question 445)
			lid.mesh = PotModels.mesh("lid")
			lid.scale = Vector3(0.75, 0.75, 0.75)
			lid.position.y = 0.42
			var lc := item_color(e["item"]["lid"])
			lid.material_override = _surf("detail.soft", lc, lc * 1.2, 4.0)
		else:   # a square of bark tied over its mouth
			var lm := BoxMesh.new()
			lm.size = Vector3(0.18, 0.015, 0.18)
			lid.mesh = lm
			lid.position.y = 0.4275
			lid.material_override = _surf("bark.birch", Color(0.86, 0.84, 0.76), Color(0.85, 0.85, 0.85), 4.0)
		root.add_child(lid)
		return _surf("detail.soft", mat.albedo_color, mat.albedo_color * 1.2, 4.0)
	if bool(Storage.cdef(item).get("box", false)):
		var b := BoxMesh.new()
		b.size = Vector3(r * 2.0, h, r * 1.4)
		mi.mesh = b
	else:
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r * 0.85
		m.height = h
		m.radial_segments = 12
		m.rings = 1
		mi.mesh = m
	mi.position.y = h * 0.5
	mat.albedo_color = item_color(e["item"])
	var path := "res://assets/textures/storage/%s.png" % item
	if ResourceLoader.exists(path):
		mat.albedo_color = Color.WHITE
		mat.albedo_texture = load(path)
		mat.uv1_scale = Vector3(maxf(1.0, roundf(TAU * r / 0.4)), 1.0, 1.0)
		if bool(Storage.cdef(item).get("box", false)):
			mat.uv1_scale = Vector3(3.0, 2.0, 1.0)   # BoxMesh lays its six faces out 3 x 2
	return null


## Placed storage from Block's item pack (`item.<id>` in data/textures.json),
## at the pack's own size; a raised cache shows a bundle on its platform while
## it holds anything. False when the container has no pack model.
func _pack_storage(e: Dictionary, root: Node3D, mi: MeshInstance3D) -> bool:
	var m := BlockTextures.model("item." + str(e["item"]["item"]))
	if m.is_empty():
		return false
	var inst := ModelMeshes.instance(str((m["near"] as Array)[0]))
	if inst == null:
		return false
	mi.mesh = null
	root.add_child(inst)
	if str(e["item"]["item"]) == "raised_cache" and Storage.used(e) > 0:
		var bundle := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, 0.16, 0.26)
		bundle.mesh = bm
		bundle.position = Vector3(0, ModelMeshes.top_of(inst) * RAISED_CACHE_DECK + 0.08, 0)
		bundle.material_override = _surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.6, 0.52, 0.4), 6.0)
		root.add_child(bundle)
	return true


## A raised food cache: three poles lashed at the top, a woven withy
## platform hung high inside them, and a bundle on it while food is stored.
func _raised_cache_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var pole := _surf("bark.pine", Color(0.55, 0.45, 0.3), Color.WHITE, 6.0)
	var top := Vector3(0, 2.3, 0)
	for i in 3:
		var ang := TAU * float(i) / 3.0
		root.add_child(_stick_between(Vector3(cos(ang) * 0.7, 0.0, sin(ang) * 0.7), top, 0.035, pole))
	var b := BoxMesh.new()
	b.size = Vector3(0.6, 0.05, 0.6)
	mi.mesh = b
	mi.position = Vector3(0, 1.75, 0)
	mat.albedo_color = Color(0.55, 0.5, 0.32)
	if Storage.used(e) > 0:
		var bundle := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.3
		bundle.mesh = sm
		bundle.position = Vector3(0, 1.92, 0)
		bundle.material_override = _surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.6, 0.52, 0.4), 6.0)
		root.add_child(bundle)
	return _surf("surface.weave", mat.albedo_color, Color.WHITE, 6.0)


## A pole travois, built facing +Z (toward whoever pulls it): two poles in a
## V, crossing at hand height in front, their butts dragging on the ground
## behind, with two crossbars and a woven withy deck; a bundle rides on it
## while it holds anything.
func _travois_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	# Block's hauling sled pack: the pack's travois, its grip about 1 m ahead.
	var pack := _hauler_pack("travois", root, -0.4, [])
	if pack != null:
		if Storage.used(e) > 0:
			_hauler_bundle(root, pack, 0.28, 0.3)
		return null
	var pole := _surf("bark.pine", Color(0.55, 0.45, 0.3), Color.WHITE, 6.0)
	var tip := Vector3(0, 0.95, 1.05)
	var lb := Vector3(-0.5, 0.03, -1.35)
	var rb := Vector3(0.5, 0.03, -1.35)
	root.add_child(_stick_between(lb, tip + Vector3(-0.04, 0.08, 0.12), 0.04, pole))
	root.add_child(_stick_between(rb, tip + Vector3(0.04, 0.08, 0.12), 0.04, pole))
	var bars: Array = []
	for t in [0.45, 0.82]:
		var l: Vector3 = tip.lerp(lb, t)
		var r: Vector3 = tip.lerp(rb, t)
		bars.append([l, r])
		root.add_child(_stick_between(l + Vector3(-0.08, 0.04, 0), r + Vector3(0.08, 0.04, 0), 0.025, pole))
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
		bundle.material_override = _surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.6, 0.52, 0.4), 6.0)
		root.add_child(bundle)
	return _surf("surface.weave", mat.albedo_color, Color.WHITE, 6.0)


## A plank sledge, built facing +Z: two runners turned up at the front, a
## lashed plank deck across them and two cord traces up to hand height; its
## load shows as a covered heap.
func _sledge_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var wood := _surf("surface.wood", Color(0.6, 0.48, 0.32), Color(0.82, 0.76, 0.68), 6.0)
	var cord := _surf("surface.tinder", Color(0.72, 0.64, 0.46), Color(0.85, 0.8, 0.7), 8.0)
	# Block's hauling sled pack: the pack's sled with our own traces (its
	# short tow rope hidden) running about 2 m ahead to hand height.
	var pack := _hauler_pack("wooden_sled", root, 0.0, ["Tow_rope_preview", "Tow grip"])
	if pack != null:
		for x in [-0.3, 0.3]:
			root.add_child(_stick_between(Vector3(x, 0.3, 1.05), Vector3(x * 0.25, 0.95, 2.0), 0.012, cord))
		if Storage.used(e) > 0:
			var heap := MeshInstance3D.new()
			var hb := BoxMesh.new()
			hb.size = Vector3(0.7, 0.3, 1.1)
			heap.mesh = hb
			heap.position = _cargo_at(pack) + Vector3(0, 0.15, 0)
			heap.material_override = _surf("surface.hide", Color(0.55, 0.45, 0.33), Color(0.8, 0.72, 0.62), 4.0)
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
		root.add_child(_stick_between(Vector3(x, 0.26, 0.98), Vector3(x * 0.2, 0.95, 2.0), 0.012, cord))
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
		heap.material_override = _surf("surface.hide", Color(0.55, 0.45, 0.33), Color(0.8, 0.72, 0.62), 4.0)
		root.add_child(heap)
	return _surf("surface.wood", mat.albedo_color, Color(0.85, 0.8, 0.72), 4.0)


## A hauler from Block's sled pack (assets/models/haulers/<file>.glb), turned
## to face +Z like the built ones (the pack faces -Z) and moved `back` along
## Z; `hide` names pack parts left out. Null when the file is missing.
func _hauler_pack(file: String, root: Node3D, back: float, hide: Array) -> Node3D:
	var n := ModelMeshes.instance("res://assets/models/haulers/%s.glb" % file)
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
func _hauler_state(e: Dictionary) -> int:
	return int(Storage.used(e) > 0) + (2 if e.has("log") else 0)


## A log lashed onto a hauler (Haulers, question 151): lying along it, its
## butt dragging behind, with two cord lashings.
func _hauler_log(lg: Dictionary, root: Node3D) -> void:
	var r := float(lg.get("radius", 0.2))
	var length := float(lg.get("length", 2.0))
	var lm := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = length
	cm.radial_segments = 10
	lm.mesh = cm
	lm.rotation.x = PI * 0.5 - 0.12
	lm.position = Vector3(0, r + 0.12, 0.25 - length * 0.5)
	lm.material_override = _surf("bark.%s" % str(lg.get("species", "oak")), Color(0.5, 0.4, 0.3), Color.WHITE, 2.0)
	root.add_child(lm)
	var cord := _surf("surface.tinder", Color(0.72, 0.64, 0.46), Color(0.85, 0.8, 0.7), 8.0)
	for z in [0.0, -0.6]:
		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r
		tm.outer_radius = r + 0.02
		band.mesh = tm
		band.rotation.x = PI * 0.5
		band.position = Vector3(0, r + 0.12, z)
		band.material_override = cord
		root.add_child(band)


## Where the pack's CargoPoint sits in the hauler root's space.
func _cargo_at(pack: Node3D) -> Vector3:
	var cp := pack.get_node_or_null("CargoPoint") as Node3D
	var local := cp.position if cp != null else Vector3(0, 0.3, 0)
	return pack.transform * local


## A wrapped bundle riding on a hauler at its CargoPoint.
func _hauler_bundle(root: Node3D, pack: Node3D, r: float, h: float) -> void:
	var bundle := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	bundle.mesh = sm
	bundle.position = _cargo_at(pack) + Vector3(0, h * 0.4, 0)
	bundle.material_override = _surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.6, 0.52, 0.4), 6.0)
	root.add_child(bundle)


## A plank sluice in a stream (Sluices): a trough of three boards, head into
## the current, with stick riffles across the bottom, and gravel (green when
## it is crushed ore) behind them while it washes.
func _sluice_mesh(e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	mat.albedo_color = Color(0.5, 0.4, 0.28)
	var f: Array = e.get("facing", [0.0, 1.0])
	root.rotation.y = atan2(float(f[0]), float(f[1]))
	var wm := _surf("surface.wood", Color(0.62, 0.5, 0.34), Color(0.9, 0.86, 0.8))
	var boards := [[Vector3(0, 0.06, 0), Vector3(0.36, 0.03, 1.2)], [Vector3(-0.19, 0.14, 0), Vector3(0.03, 0.2, 1.2)],
		[Vector3(0.19, 0.14, 0), Vector3(0.03, 0.2, 1.2)], [Vector3(0, 0.16, -0.58), Vector3(0.36, 0.2, 0.03)]]
	for b in boards:
		var m := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = b[1]
		m.mesh = bx
		m.position = b[0]
		m.material_override = wm
		root.add_child(m)
	var bark := _surf("bark.birch", Color(0.45, 0.36, 0.26), Color.WHITE, 2.0)
	for k in 4:
		var r := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.34, 0.025, 0.025)
		r.mesh = rb
		r.position = Vector3(0, 0.09, -0.3 + k * 0.22)
		r.material_override = bark
		root.add_child(r)
	if int(e.get("loads", 0)) + int(e.get("ore_loads", 0)) > 0 or int(e.get("grains", 0)) > 0:
		var g := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = Vector3(0.33, 0.03, 0.5)
		g.mesh = gb
		g.position = Vector3(0, 0.09, -0.25)
		var ore := int(e.get("ore_loads", 0)) > 0
		g.material_override = _surf("surface.stone", Color(0.42, 0.5, 0.4) if ore else Color(0.5, 0.48, 0.44), Color(0.7, 0.85, 0.72) if ore else Color(0.75, 0.73, 0.7))
		root.add_child(g)


## A stone mortar: a squat, slightly tapered stone with a darker worn
## hollow; food in it shows as a heap of meal (coarse while still loaded,
## fine and pale once ground).
func _mortar_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.21
	cyl.bottom_radius = 0.25
	cyl.height = 0.2
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.position = Vector3(0, 0.1, 0)
	mat.albedo_color = Color(0.58, 0.56, 0.53)
	# Rounded rim so the top doesn't read as a sawn disc.
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.15
	rm.outer_radius = 0.215
	rm.rings = 16
	rm.ring_segments = 8
	rim.mesh = rm
	rim.scale = Vector3(1, 0.55, 1)
	rim.position = Vector3(0, 0.2, 0)
	rim.material_override = _surf("surface.stone", mat.albedo_color, STONE_TINT, 4.0)
	root.add_child(rim)
	# The ground-down hollow: smoother and darker than the outside.
	var hollow := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.155
	hc.bottom_radius = 0.155
	hc.height = 0.01
	hc.radial_segments = 16
	hollow.mesh = hc
	hollow.material_override = _surf("surface.stone", Color(0.3, 0.29, 0.28), STONE_TINT.darkened(0.45), 6.0)
	hollow.position = Vector3(0, 0.198, 0)
	root.add_child(hollow)
	var ground := not (e["done"] as Array).is_empty()
	if Mortars.loaded(e) > 0 or ground:
		var heap := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.11
		sm.height = 0.06
		heap.mesh = sm
		var tint := Color(0.8, 0.74, 0.6) if ground else Color(0.5, 0.38, 0.24)
		heap.material_override = _surf("detail.soft" if ground else "detail.stone", tint, tint, 3.0)
		heap.position = Vector3(0, 0.2, 0)
		root.add_child(heap)
	return _surf("surface.stone", mat.albedo_color, STONE_TINT, 3.0)


## A compost bin (Compost, Q128): a ring of stakes woven round with withies,
## open at the top, with a dark heap inside that rises as it fills and goes
## crumbly brown once it has rotted.
func _compost_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var r := 0.36
	var h := 0.42
	# The floor of the bin, then the woven wall as 12 thin panels (seen from
	# inside and out: the bin is open at the top).
	var floor_m := CylinderMesh.new()
	floor_m.top_radius = r
	floor_m.bottom_radius = r
	floor_m.height = 0.02
	floor_m.radial_segments = 12
	mi.mesh = floor_m
	mi.position = Vector3(0, 0.01, 0)
	mat.albedo_color = Color(0.5, 0.42, 0.28)
	var weave := _surf("surface.weave", mat.albedo_color, Color(0.78, 0.7, 0.56), 6.0)
	for i in 12:
		var ang := TAU * (float(i) + 0.5) / 12.0
		var pan := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(2.0 * r * sin(PI / 12.0) + 0.01, h, 0.03)
		pan.mesh = pb
		pan.material_override = weave
		pan.position = Vector3(cos(ang) * r, h * 0.5, sin(ang) * r)
		pan.rotation.y = -ang + PI * 0.5
		root.add_child(pan)
	var stake_m := _surf("surface.wood", Color(0.52, 0.42, 0.28), Color(0.8, 0.72, 0.6), 4.0)
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var st := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.045, h + 0.12, 0.045)
		st.mesh = sb
		st.material_override = stake_m
		st.position = Vector3(cos(ang) * (r + 0.01), (h + 0.12) * 0.5, sin(ang) * (r + 0.01))
		root.add_child(st)
	var units := Compost.held_units(e)
	if units > 0:
		var fill := clampf(float(units) / float(Compost.cfg().get("capacity", 48)), 0.1, 1.0)
		var heap := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = r * 0.85
		hm.bottom_radius = r * 0.95
		hm.height = h * fill
		hm.radial_segments = 12
		heap.mesh = hm
		heap.position = Vector3(0, h * fill * 0.5, 0)
		var rotted := Compost.ready_count(e) > 0 and (e.get("loads", []) as Array).is_empty()
		var tint := Color(0.26, 0.19, 0.12) if rotted else Color(0.42, 0.4, 0.22)
		heap.material_override = _surf("detail.soft" if rotted else "detail.fibre", tint, tint, 4.0)
		root.add_child(heap)
	return weave


## A kept hive from Block's item pack (`item.<id>` in data/textures.json),
## with a few bees at its entrance while a colony lives in it. False when the
## hive has no pack model (then _hive_mesh builds it).
func _pack_hive(e: Dictionary, root: Node3D, mi: MeshInstance3D) -> bool:
	var m := BlockTextures.model("item." + str(e["stack"]["item"]))
	if m.is_empty():
		return false
	var inst := ModelMeshes.instance(str((m["near"] as Array)[0]))
	if inst == null:
		return false
	mi.mesh = null
	root.add_child(inst)
	if bool(e.get("bees", false)):
		var bee_mat := StandardMaterial3D.new()
		bee_mat.albedo_color = Color(0.2, 0.15, 0.06)
		var bee_mesh := BoxMesh.new()
		bee_mesh.size = Vector3(0.009, 0.007, 0.014)
		for i in 6:
			var bee := MeshInstance3D.new()
			bee.mesh = bee_mesh
			bee.material_override = bee_mat
			var ang := -0.9 + 0.36 * i
			var rr := 0.3 + 0.03 * (i % 3)
			bee.position = Vector3(sin(ang) * rr, 0.06 + 0.035 * ((i * 7) % 4), cos(ang) * rr)
			bee.rotation.y = ang * 2.0
			root.add_child(bee)
	return true


## A kept hive standing upright. The log hive is a hollowed length of raw
## timber in its own bark; the bark hive a roll of birch bark with an
## overlapping seam. Both carry a birch-bark lid lashed down with spruce root
## and a dark entrance at the foot; an occupied hive has bees about the door
## and a honey-stained entrance.
func _hive_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var st: Dictionary = e["stack"]
	if str(GameData.item(str(st["item"])).get("beehive", {}).get("look", "")) == "tube":
		# A fired clay tube hive (question 244) lying on its side, its open
		# end stopped with a clay plug that has the entrance hole.
		mi.mesh = PotModels.mesh("tube")
		mi.rotation = Vector3(0, 0, PI * 0.5)
		mi.position = Vector3(0.225, 0.115, 0)
		mat.albedo_color = Color(0.72, 0.5, 0.36)
		var plug := MeshInstance3D.new()
		var pm := BoxMesh.new()   # square, like the box-model tube
		pm.size = Vector3(0.02, 0.19, 0.19)
		plug.mesh = pm
		plug.position = Vector3(-0.215, 0.115, 0)
		var plm := StandardMaterial3D.new()
		plm.albedo_color = Color(0.6, 0.42, 0.3)
		plug.material_override = plm
		root.add_child(plug)
		var hole := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.012, 0.03, 0.05)
		hole.mesh = hm
		hole.position = Vector3(-0.228, 0.07, 0)
		var holm := StandardMaterial3D.new()
		holm.albedo_color = Color(0.3, 0.2, 0.07) if bool(e.get("bees", false)) else Color(0.06, 0.045, 0.03)
		hole.material_override = holm
		root.add_child(hole)
		return null
	var log_hive := str(st["item"]) == "log_hive"
	var species := "oak"
	for p: Dictionary in st.get("parts", []):
		if BlockTextures.entity_layer("bark." + str(p.get("material", ""))) >= 0:
			species = str(p["material"])
			break
	var r := 0.17 if log_hive else 0.14
	var h := 0.55 if log_hive else 0.5
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r * (1.04 if log_hive else 1.0)
	cyl.height = h
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.position = Vector3(0, h * 0.5, 0)
	mat.albedo_color = Color(0.45, 0.35, 0.24) if log_hive else Color(0.86, 0.82, 0.72)
	var body: Material
	if log_hive:
		body = _surf("bark." + species, mat.albedo_color, Color(0.74, 0.68, 0.6), 7.0)
	else:
		body = _surf("bark.birch", mat.albedo_color, Color(0.7, 0.67, 0.6), 5.0)
	var lid_bark := _surf("bark.birch", Color(0.84, 0.8, 0.7), Color(0.66, 0.63, 0.57), 5.0)
	var root_cord := _surf("surface.tinder", Color(0.5, 0.36, 0.24), Color(0.6, 0.44, 0.32), 10.0)
	# Lid: a bark disc a little wider than the body.
	var lid := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = r * 1.12
	lm.bottom_radius = r * 1.14
	lm.height = 0.025
	lm.radial_segments = 14
	lid.mesh = lm
	lid.position = Vector3(0, h + 0.012, 0)
	lid.rotation.y = 0.4
	lid.material_override = lid_bark
	root.add_child(lid)
	if log_hive:
		# Two root lashings cross the lid and run down the sides to a band.
		for a: float in [0.0, PI * 0.5]:
			var strap := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(r * 2.26, 0.012, 0.014)
			strap.mesh = sm
			strap.position = Vector3(0, h + 0.03, 0)
			strap.rotation.y = a
			strap.material_override = root_cord
			root.add_child(strap)
			for side: float in [-1.0, 1.0]:
				var drop := MeshInstance3D.new()
				var dm2 := BoxMesh.new()
				dm2.size = Vector3(0.012, 0.13, 0.014)
				drop.mesh = dm2
				drop.position = Vector3(cos(a) * side * (r + 0.008), h - 0.04, -sin(a) * side * (r + 0.008))
				drop.material_override = root_cord
				root.add_child(drop)
		var band := MeshInstance3D.new()
		var bt := TorusMesh.new()
		bt.inner_radius = r * 1.02
		bt.outer_radius = r * 1.02 + 0.014
		band.mesh = bt
		band.position = Vector3(0, h - 0.1, 0)
		band.material_override = root_cord
		root.add_child(band)
	else:
		# The overlapping seam of the rolled bark, and two root lashings.
		var seam := MeshInstance3D.new()
		var sem := BoxMesh.new()
		sem.size = Vector3(0.06, h * 0.98, 0.016)
		seam.mesh = sem
		seam.position = Vector3(r * 0.5, h * 0.5, r * 0.87)
		seam.rotation.y = PI / 6.0
		seam.material_override = body
		root.add_child(seam)
		for y: float in [0.12, h - 0.1, h + 0.006]:
			var band := MeshInstance3D.new()
			var bt := TorusMesh.new()
			var br := r * (1.12 if y > h else 1.01)
			bt.inner_radius = br
			bt.outer_radius = br + 0.013
			band.mesh = bt
			band.position = Vector3(0, y, 0)
			band.material_override = root_cord
			root.add_child(band)
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.07, 0.04, 0.012)
	door.mesh = dm
	var doorm := StandardMaterial3D.new()
	doorm.albedo_color = Color(0.06, 0.045, 0.03)
	doorm.roughness = 1.0
	var bees := bool(e.get("bees", false))
	if bees:
		doorm.albedo_color = Color(0.3, 0.2, 0.07)   # busy, honey-stained entrance
		doorm.roughness = 0.5
	door.material_override = doorm
	door.position = Vector3(0, 0.07, r + 0.001)
	root.add_child(door)
	if bees:
		var bee_mat := StandardMaterial3D.new()
		bee_mat.albedo_color = Color(0.2, 0.15, 0.06)
		var bee_mesh := BoxMesh.new()
		bee_mesh.size = Vector3(0.009, 0.007, 0.014)
		for i in 6:
			var bee := MeshInstance3D.new()
			bee.mesh = bee_mesh
			bee.material_override = bee_mat
			var ang := -0.9 + 0.36 * i
			bee.position = Vector3(sin(ang) * (r + 0.05 + 0.03 * (i % 3)), 0.06 + 0.035 * ((i * 7) % 4), cos(ang) * (r + 0.05 + 0.03 * (i % 3)))
			bee.rotation.y = ang * 2.0
			root.add_child(bee)
	return body


## A set trap: a snare (stake and cord noose), a deadfall (a flat stone
## propped on a figure-4 of sticks), a basket fish trap (woven withies with a
## dark funnel mouth), a gorge line (stake and line into the water), a
## fishing net (float line, mesh and sinkers) or a pit cover (stick lattice
## under leaf litter). A
## catch lies beside it as the animal's carcass model.
func _trap_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var body: Material = null
	var stick := _surf("bark.pine", Color(0.55, 0.44, 0.3), Color.WHITE, 6.0)
	var cord := _surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.6, 0.52, 0.4), 10.0)
	match str(e["kind"]):
		"fish_trap":
			var c := CylinderMesh.new()
			c.top_radius = 0.12
			c.bottom_radius = 0.22
			c.height = 0.8
			c.radial_segments = 14
			mi.mesh = c
			mi.rotation.z = PI * 0.5
			mat.albedo_color = Color(0.55, 0.5, 0.32)
			body = _surf("surface.weave", mat.albedo_color, Color.WHITE, 6.0)
			var mouth := MeshInstance3D.new()
			var mm := CylinderMesh.new()
			mm.top_radius = 0.04
			mm.bottom_radius = 0.2
			mm.height = 0.25
			mouth.mesh = mm
			mouth.rotation.z = PI * 0.5
			mouth.position = Vector3(0.28, 0, 0)
			var dm := StandardMaterial3D.new()
			dm.albedo_color = Color(0.16, 0.13, 0.1)
			mouth.material_override = dm
			root.add_child(mouth)
			root.add_child(_stick_between(Vector3(-0.44, -0.25, 0), Vector3(-0.44, 0.35, 0), 0.02, stick))
		"fishing_net":
			# A set net: a float line with birch-bark floats, knotted cord
			# mesh hanging below it, stone sinkers along the foot.
			var top := BoxMesh.new()
			top.size = Vector3(1.6, 0.014, 0.014)
			mi.mesh = top
			mat.albedo_color = Color(0.62, 0.58, 0.44)
			body = cord
			var drop := 0.5
			var foot := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(1.6, 0.012, 0.012)
			foot.mesh = fm
			foot.position = Vector3(0, -drop, 0)
			foot.material_override = cord
			root.add_child(foot)
			# Diamond mesh: crossing diagonals between float line and foot line.
			var net_cord := _surf("surface.tinder", Color(0.55, 0.5, 0.4), Color(0.62, 0.58, 0.48), 12.0)
			var cells := 16
			var w := 1.6 / cells
			for i in cells:
				var x0 := -0.8 + w * i
				# Each column of meshes zig-zags down: diamonds a cell wide.
				for k in 4:
					var y0 := -drop * k / 4.0
					var y1 := -drop * (k + 1) / 4.0
					var xa := x0 if k % 2 == 0 else x0 + w
					var xb := x0 + w if k % 2 == 0 else x0
					root.add_child(_stick_between(Vector3(xa, y0, 0), Vector3(xb, y1, 0), 0.003, net_cord))
					root.add_child(_stick_between(Vector3(xb, y0, 0), Vector3(xa, y1, 0), 0.003, net_cord))
			var float_bark := _surf("bark.birch", Color(0.84, 0.8, 0.7), Color(0.76, 0.73, 0.67), 8.0)
			for i in 5:
				var fl := MeshInstance3D.new()
				var flm := CylinderMesh.new()
				flm.top_radius = 0.028
				flm.bottom_radius = 0.028
				flm.height = 0.09
				flm.radial_segments = 8
				fl.mesh = flm
				fl.rotation.z = PI * 0.5
				fl.position = Vector3(-0.7 + 0.35 * i, 0.012, 0)
				fl.material_override = float_bark
				root.add_child(fl)
			var sinker := _surf("surface.stone", Color(0.5, 0.48, 0.46), STONE_TINT, 6.0)
			for i in 4:
				var sk := MeshInstance3D.new()
				var skm := SphereMesh.new()
				skm.radius = 0.035
				skm.height = 0.05
				skm.radial_segments = 8
				skm.rings = 4
				sk.mesh = skm
				sk.position = Vector3(-0.6 + 0.4 * i, -drop - 0.02, 0)
				sk.material_override = sinker
				root.add_child(sk)
		"pit_cover":
			# A lattice of sticks laid over the pit mouth, hidden under a
			# scatter of leaf litter.
			var leaves := BoxMesh.new()
			leaves.size = Vector3(0.96, 0.015, 0.96)
			mi.mesh = leaves
			mi.position = Vector3(0, -0.006, 0)
			mat.albedo_color = Color(0.36, 0.3, 0.2)
			body = _surf("surface.tinder", mat.albedo_color, Color(0.46, 0.38, 0.26), 3.0)
			for i in 3:
				var o := -0.32 + 0.32 * i
				root.add_child(_stick_between(Vector3(-0.55, -0.028, o + 0.03 * (i - 1)), Vector3(0.55, -0.028, o - 0.04 * (i - 1)), 0.014, stick))
				root.add_child(_stick_between(Vector3(o - 0.03, -0.05, -0.55), Vector3(o + 0.05, -0.05, 0.55), 0.014, stick))
			var litter := _surf("surface.tinder", Color(0.45, 0.36, 0.22), Color(0.56, 0.44, 0.28), 5.0)
			for i in 6:
				var clump := MeshInstance3D.new()
				var cm := BoxMesh.new()
				cm.size = Vector3(0.22 + 0.05 * (i % 3), 0.012, 0.16 + 0.04 * (i % 2))
				clump.mesh = cm
				clump.position = Vector3(-0.3 + 0.3 * (i % 3) + 0.05 * (i % 2), 0.008 + 0.002 * i, -0.2 + 0.4 * (i / 3) + 0.06 * (i % 3 - 1))
				clump.rotation.y = 0.5 * i
				clump.material_override = litter
				root.add_child(clump)
		"box_trap":
			# A long plank box, its drop door held up on a figure-4 trigger;
			# shut (and the animal unseen inside) once it has caught.
			var bx := BoxMesh.new()
			bx.size = Vector3(0.75, 0.3, 0.32)
			mi.mesh = bx
			mi.position = Vector3(0, 0.15, 0)
			mat.albedo_color = Color(0.6, 0.48, 0.32)
			body = _surf("surface.wood", mat.albedo_color, Color(0.8, 0.72, 0.62), 4.0)
			var shut := str(e.get("catch", "")) != ""
			var door := MeshInstance3D.new()
			var dm := BoxMesh.new()
			dm.size = Vector3(0.03, 0.3, 0.32)
			door.mesh = dm
			door.material_override = body
			if shut:
				door.position = Vector3(0.39, 0.15, 0)
			else:
				door.position = Vector3(0.39, 0.42, 0)
			root.add_child(door)
			var dark := MeshInstance3D.new()
			var km := BoxMesh.new()
			km.size = Vector3(0.01, 0.24, 0.26)
			dark.mesh = km
			dark.position = Vector3(0.376, 0.15, 0)
			var kmat := StandardMaterial3D.new()
			kmat.albedo_color = Color(0.12, 0.1, 0.08)
			dark.material_override = kmat
			if not shut:
				root.add_child(dark)
			root.add_child(_stick_between(Vector3(0.39, 0.3, 0.0), Vector3(0.39, 0.62, 0.0), 0.008, cord))
			root.add_child(_stick_between(Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.5, 0.0), 0.01, stick))
			root.add_child(_stick_between(Vector3(-0.12, 0.31, 0.0), Vector3(0.39, 0.62, 0.0), 0.009, stick))
		"deadfall":
			var b := BoxMesh.new()
			b.size = Vector3(0.4, 0.08, 0.3)
			mi.mesh = b
			mi.position = Vector3(0, 0.12, -0.04)
			mi.rotation.x = 0.55
			mat.albedo_color = Color(0.55, 0.53, 0.5)
			body = _surf("surface.stone", mat.albedo_color, STONE_TINT, 4.0)
			# Figure-4 trigger under the raised edge: upright, diagonal, bait bar.
			root.add_child(_stick_between(Vector3(0.0, 0.0, 0.1), Vector3(0.0, 0.2, 0.1), 0.01, stick))
			root.add_child(_stick_between(Vector3(-0.12, 0.02, 0.02), Vector3(0.02, 0.24, 0.12), 0.009, stick))
			root.add_child(_stick_between(Vector3(-0.16, 0.06, 0.06), Vector3(0.14, 0.06, 0.06), 0.008, stick))
		"gorge_line":
			var c := CylinderMesh.new()
			c.top_radius = 0.015
			c.bottom_radius = 0.02
			c.height = 0.5
			mi.mesh = c
			mi.position = Vector3(0, 0.25, 0)
			mi.rotation.z = -0.35
			mat.albedo_color = Color(0.55, 0.44, 0.3)
			body = stick
			root.add_child(_stick_between(Vector3(0.18, 0.46, 0), Vector3(0.55, -0.3, 0.0), 0.003, cord))
		_:
			# Snare: a stake with a cord noose held open beside it.
			var c := CylinderMesh.new()
			c.top_radius = 0.015
			c.bottom_radius = 0.02
			c.height = 0.35
			mi.mesh = c
			mi.position = Vector3(0, 0.17, 0)
			mat.albedo_color = Color(0.55, 0.44, 0.3)
			body = stick
			root.add_child(_stick_between(Vector3(0, 0.3, 0), Vector3(0.1, 0.18, 0), 0.004, cord))
			var loop := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.07
			tm.outer_radius = 0.078
			tm.rings = 16
			tm.ring_segments = 4
			loop.mesh = tm
			loop.rotation.z = PI * 0.5
			loop.position = Vector3(0.1, 0.1, 0)
			loop.material_override = cord
			root.add_child(loop)
	if str(e.get("catch", "")) != "" and str(e["kind"]) != "box_trap":
		var cm := AnimalModels.build({"type": "carcass", "species": e["catch"], "step": 0, "spoil": 0.0})
		if cm != null:
			cm.position = Vector3(0.0, 0.0, 0.35)
			root.add_child(cm)
	return body


## A simple body and head per animal (M4.1 first draft, flat colour);
## a carcass lies on its side, darker, smaller as it is butchered.
func _animal_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D, dead: bool) -> void:
	# Jointed, textured model (AnimalModels) when the species has one.
	var model := AnimalModels.build(e, Butchery.steps(e).size() if dead else 0)
	if model != null:
		root.add_child(model)
		return
	var sp := Animals.spec(e["species"])
	var size := Animals.size_of({"species": e["species"]})
	var c: Array = sp.get("color", [0.5, 0.45, 0.4])
	mat.albedo_color = Color(float(c[0]), float(c[1]), float(c[2]))
	var body := CapsuleMesh.new()
	body.radius = size.z * 0.5
	body.height = maxf(size.x, size.z + 0.01)
	mi.mesh = body
	mi.rotation.x = PI * 0.5
	mi.position = Vector3(0, size.y * 0.55, 0)
	if dead:
		mat.albedo_color = mat.albedo_color.darkened(0.25)
		mi.position.y = size.z * 0.5
		mi.rotation.z = PI * 0.5 * 0.3
		var left := 1.0 - float(e.get("step", 0)) / maxf(1.0, float(Butchery.steps(e).size()))
		mi.scale = Vector3.ONE * lerpf(0.6, 1.0, left)
		return
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = size.z * 0.45
	hm.height = size.z * 0.9
	head.mesh = hm
	head.material_override = mat
	head.position = Vector3(0, size.y * 0.75, size.x * 0.5)
	root.add_child(head)


## A bark box or a lined storage pit (placed storage). Box: a birch-bark box with an overhanging lid tied down by
## two cord bands (a dark pitch line along the lid seam once sealed). Pit: a
## lining of overlapping bark sheets or a mat of cut grass on the pit floor,
## with a few wrapped bundles of food on it when stocked.
func _store_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var bm := BoxMesh.new()
	mi.mesh = bm
	var cord := _surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.56, 0.47, 0.36), 8.0)
	if not Storage.is_pit(e):
		bm.size = Vector3(0.34, 0.2, 0.26)
		mi.position = Vector3(0, 0.1, 0)
		mat.albedo_color = Color(0.84, 0.8, 0.7)
		var bark := _surf("bark.birch", mat.albedo_color, Color(0.76, 0.73, 0.67), 4.0)
		var lid := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.37, 0.045, 0.29)
		lid.mesh = lm
		lid.position = Vector3(0, 0.222, 0)
		lid.material_override = bark
		root.add_child(lid)
		for x: float in [-0.1, 0.1]:
			var band := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.018, 0.255, 0.3)
			band.mesh = cm
			band.position = Vector3(x, 0.125, 0)
			band.material_override = cord
			root.add_child(band)
		if bool((e["item"] as Dictionary).get("sealed", false)):
			var seam := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.35, 0.014, 0.27)
			seam.mesh = sm
			seam.position = Vector3(0, 0.193, 0)
			var pm := StandardMaterial3D.new()
			pm.albedo_color = Color(0.22, 0.14, 0.07)
			pm.roughness = 0.35
			seam.material_override = pm
			root.add_child(seam)
		return bark
	# Pit lining on the pit floor.
	var used := Storage.used(e)
	var stocked := used > 0
	var lining: Material
	if e["pit"] == "birch_bark":
		mat.albedo_color = Color(0.86, 0.84, 0.76)
		lining = _surf("bark.birch", mat.albedo_color, Color(0.74, 0.71, 0.65), 4.0)
		bm.size = Vector3(0.44, 0.02, 0.44)
		mi.position = Vector3(0, 0.01, 0)
		# Overlapping sheets, each a little turned.
		for i in 3:
			var sh := MeshInstance3D.new()
			var shm := BoxMesh.new()
			shm.size = Vector3(0.3, 0.012, 0.2)
			sh.mesh = shm
			sh.position = Vector3(-0.07 + 0.07 * i, 0.024 + 0.006 * i, -0.11 + 0.11 * i)
			sh.rotation.y = [0.3, -0.2, 0.15][i]
			sh.material_override = lining
			root.add_child(sh)
	else:
		mat.albedo_color = Color(0.6, 0.62, 0.36)
		lining = _surf("surface.tinder", mat.albedo_color, Color(0.5, 0.56, 0.34), 6.0)
		bm.size = Vector3(0.46, 0.04, 0.46)
		mi.position = Vector3(0, 0.02, 0)
	if stocked:
		var wrap := _surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.55, 0.48, 0.38), 6.0)
		for i in mini(4, used + 1):
			var b := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.07
			sp.height = 0.08
			b.mesh = sp
			b.position = Vector3([-0.1, 0.09, -0.06, 0.1][i], 0.07, [-0.08, -0.06, 0.1, 0.09][i])
			b.material_override = wrap
			root.add_child(b)
	return lining


## A drying rack: two A-frame legs, a crossbar, and the bark hung over it.
func _rack_mesh(e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	mat.albedo_color = Color(0.55, 0.45, 0.32)
	var wood := _surf("bark.pine", Color(0.55, 0.45, 0.32), Color.WHITE, 4.0)
	var hung := bool(e.get("hung", false))
	if hung:
		# A cord hung from a beam (Smokehouses): a loop tied round the beam
		# and a short crossbar knot the pieces hang from.
		var cord := StandardMaterial3D.new()
		cord.albedo_color = Color(0.6, 0.52, 0.36)
		cord.roughness = 1.0
		root.add_child(_stick_between(Vector3(-0.17, 0.85, 0), Vector3(0.17, 0.85, 0), 0.008, cord))
		root.add_child(_stick_between(Vector3(-0.17, 0.85, 0), Vector3(0, 0.98, 0), 0.007, cord))
		root.add_child(_stick_between(Vector3(0.17, 0.85, 0), Vector3(0, 0.98, 0), 0.007, cord))
	for side in ([] if hung else [-0.45, 0.45]):
		for lean in [-0.25, 0.25]:
			var leg := MeshInstance3D.new()
			leg.mesh = _shape_mesh("rod")
			leg.material_override = wood
			leg.rotation = Vector3(lean, 0, 0)
			leg.position = Vector3(side, 0.43, 0.0)
			root.add_child(leg)
	if not hung:
		var bar := MeshInstance3D.new()
		bar.mesh = _shape_mesh("rod")
		bar.material_override = wood
		bar.rotation = Vector3(0, 0, PI * 0.5)
		bar.position = Vector3(0, 0.85, 0)
		bar.scale = Vector3(1.0, 1.1, 1.0)
		root.add_child(bar)
	# Each hung piece is drawn as what it is, left to right along the bar.
	var span := 0.17 if hung else 0.42
	var x := -span + 0.02
	var row := 0
	for st in e["stacks"]:
		var item := String(st["item"])
		var look := _rack_look(item)
		var size: Vector3 = look[0]
		for k in int(st["count"]):
			if x + size.x > span:
				x = -span + 0.02
				row += 1
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = size
			b.mesh = bm
			b.material_override = look[1]
			b.position = Vector3(x + size.x * 0.5, 0.85 - 0.02 - size.y * 0.5, 0.035 * row)
			b.rotation.y = 0.12 if k % 2 == 0 else -0.08
			root.add_child(b)
			x += size.x + 0.012


## How one piece on a drying rack looks: [size, material]. Fish hang split
## open, meat in strips, roots and nettle in small bundles, pelts and hides
## as sheets over the bar; dried food darker, smoked browner.
func _rack_look(item: String) -> Array:
	var tint := Color.WHITE
	if item.contains("smoked"):
		tint = Color(0.62, 0.5, 0.38)
	elif item.contains("dried") or item.contains("dry"):
		tint = Color(0.72, 0.64, 0.56)
	if item.contains("fish"):
		return [Vector3(0.07, 0.24, 0.012), _surf("surface.skin_trout", Color(0.5, 0.48, 0.38), Color(0.74, 0.68, 0.52) * tint, 7.0)]
	if item.contains("meat"):
		return [Vector3(0.05, 0.2, 0.01), _surf("surface.flesh", Color(0.45, 0.2, 0.18), Color(0.6, 0.53, 0.5) * tint, 6.0)]
	if item.contains("cattail"):
		return [Vector3(0.04, 0.2, 0.03), _surf("detail.wood", Color(0.66, 0.58, 0.46), Color(0.7, 0.62, 0.5) * tint, 8.0)]
	if item.contains("nettle"):
		return [Vector3(0.07, 0.18, 0.03), _surf("surface.tinder", Color(0.3, 0.42, 0.2), Color(0.34, 0.46, 0.24) * tint, 8.0)]
	if item.contains("wolf") and item.contains("pelt"):
		return [Vector3(0.36, 0.5, 0.015), _surf("surface.fur_wolf", Color(0.42, 0.4, 0.37), Color(0.72, 0.7, 0.68), 3.5)]
	if item.contains("pelt"):
		return [Vector3(0.14, 0.3, 0.012), _surf("surface.fur_hare", Color(0.55, 0.47, 0.36), Color.WHITE, 7.0)]
	if item.contains("hide") or item.contains("rawhide") or item.contains("leather"):
		return [Vector3(0.3, 0.42, 0.01), _surf("detail.soft", Color(0.7, 0.6, 0.46), Color(0.8, 0.68, 0.5), 4.0)]
	return [Vector3(0.06, 0.3, 0.01), _surf("bark.birch", Color(0.88, 0.86, 0.8), Color(0.85, 0.85, 0.85), 4.0)]


## A stick from a to b (local positions) with radius r.
static func _stick_between(a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.85
	cm.bottom_radius = r
	cm.height = a.distance_to(b)
	cm.radial_segments = 6
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	return mi


## A torch pushed into the ground (upright, its foot sunk a little) or a fat
## lamp set down, with its flame and light when lit (Lights, LightViews).
func _light_mesh(e: Dictionary, root: Node3D) -> void:
	var st: Dictionary = e["stack"]
	var model := HeldModels.build(str(st["item"]), PlayerModel.material)
	if model == null:
		return
	model.rotation = Vector3.ZERO
	model.position.y = 0.16 if Lights.is_torch(str(st["item"])) else 0.022
	root.add_child(model)
	LightViews.set_lit(LightViews.anchor(model), Lights.glow_of(st))


## Material for fire_flame.gdshader: kind 0 flame, 1 smoke, 2 glowing coals.
func _flame_material(kind: int, seed: float, strength: float) -> ShaderMaterial:
	if _flame_shader == null:
		_flame_shader = load(FLAME_SHADER)
	var m := ShaderMaterial.new()
	m.shader = _flame_shader
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("strength", strength)
	if kind < 2:
		m.render_priority = 1
	return m


## A fire: a ring of stones, the wood laid or burning on it, a flame (or a
## glow for embers) and a light whose radius follows the stage (fire.json).
func _fire_mesh(e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	mat.albedo_color = Color(0.2, 0.18, 0.16)   # ash bed (the root mesh)
	if FireSpread.is_wild(e):
		_wild_fire_mesh(e, root)
		return
	var sm := _surf("surface.stone", Color(0.45, 0.44, 0.42), Color(0.85, 0.85, 0.85), 4.0)
	# Block's fireplace pack: the ring, ash and wood that fit this stage
	# (FireModels.parts); the built ring below only when the pack is missing.
	var look := FireModels.parts(e)
	var pack := FireModels.build(look)
	if pack != null:
		root.add_child(pack)
	else:
		_fire_ring(root, sm)
	_fire_rest(e, root, sm, look, pack != null)


## The built stone ring and ash bed (used when the fire pack is missing).
func _fire_ring(root: Node3D, sm: Material) -> void:
	var stone := _shape_mesh("rock")
	var bed := MeshInstance3D.new()   # the ash bed inside the ring
	var bm := CylinderMesh.new()
	bm.top_radius = 0.27
	bm.bottom_radius = 0.29
	bm.height = 0.02
	bm.radial_segments = 12
	bed.mesh = bm
	bed.material_override = _surf("surface.ash", Color(0.2, 0.18, 0.16), Color(0.55, 0.53, 0.5), 3.0)
	bed.position.y = 0.01
	root.add_child(bed)
	for k in 7:
		var r := MeshInstance3D.new()
		r.mesh = stone
		r.material_override = sm
		var ang := k * TAU / 7.0
		r.position = Vector3(cos(ang) * 0.3, 0.03, sin(ang) * 0.3)
		r.rotation.y = ang
		root.add_child(r)


## The lay, tinder, tools, pot and stones on a fire, then its flames, smoke
## and light while it burns.
func _fire_rest(e: Dictionary, root: Node3D, sm: Material, look: Dictionary, packed: bool) -> void:
	var stage: String = e["stage"]
	# The lay: each piece of wood as a short stick leaning into a small teepee
	# inside the ring (kindling thin, fuel thicker). Burning wood is charred,
	# and by the embers stage it has collapsed into a low heap of coals.
	var radii: Array[float] = []
	for st in e.get("lay", []):
		var iid := String((st as Dictionary).get("item", ""))
		radii.append(0.012 if iid in ["kindling", "stick", "wood_scraps"] else 0.024)
	if stage in ["kindling", "fuel"] and radii.size() < 3:
		radii.append_array([0.014, 0.014, 0.014])
	radii.sort()   # alternate thin and thick round the circle so the teepee stays even
	var mixed: Array[float] = []
	while not radii.is_empty():
		mixed.append(radii.pop_front())
		if not radii.is_empty():
			mixed.append(radii.pop_back())
	radii = mixed
	var n := mini(radii.size(), 9) if bool(look["sticks"]) or not packed else 0
	var wm: Material
	if stage in ["kindling", "fuel", "embers"]:
		wm = _surf("surface.char", Color(0.32, 0.22, 0.14), Color.WHITE, 6.0)
	else:
		wm = _surf("surface.wood", Color(0.55, 0.42, 0.28), Color(0.75, 0.68, 0.6), 6.0)
	for k in n:
		var ang := k * TAU / maxf(1.0, n) + 0.3 + 0.25 * float(k % 2)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var a: Vector3
		var b: Vector3
		if stage == "embers":   # collapsed: short charred pieces lying in the middle
			a = dir * 0.15 + Vector3(0, 0.03, 0)
			b = -dir.rotated(Vector3.UP, 0.6) * 0.05 + Vector3(0, 0.03 + 0.012 * (k % 3), 0)
		else:
			var spread := 0.2 if radii[k] > 0.02 else 0.15
			a = dir * spread + Vector3(0, radii[k], 0)
			b = dir * 0.015 + Vector3(0, 0.32 if radii[k] > 0.02 else 0.25, 0)
		root.add_child(_stick_between(a, b, radii[k], wm))
	if not (e.get("tinder", {}) as Dictionary).is_empty():   # a loose nest of tinder in the middle
		var t := MeshInstance3D.new()
		var nest := SphereMesh.new()
		nest.radius = 0.08
		nest.height = 0.07
		nest.radial_segments = 8
		nest.rings = 4
		t.mesh = nest
		t.material_override = _surf("surface.tinder", Color(0.82, 0.74, 0.55), Color(0.85, 0.85, 0.85), 4.0)
		t.position.y = 0.03
		root.add_child(t)
	for i in FireHardening.list(e).size():   # digging sticks with their points in the embers
		var hs := MeshInstance3D.new()
		hs.mesh = _shape_mesh("rod")
		hs.material_override = _surf("surface.wood", Color(0.5, 0.4, 0.28), Color(0.8, 0.72, 0.62), 6.0)
		hs.rotation = Vector3(0, i * 1.2, PI * 0.42)
		hs.position = Vector3(0.3 - 0.1 * i, 0.12, 0.1 * i)
		root.add_child(hs)
	if Boiling.has_pot(e) and Boiling.fireproof(e["pot"]["stack"]):   # a fired clay pot sat in the fire
		var cp := MeshInstance3D.new()
		cp.mesh = PotModels.mesh("pot")
		var pc := item_color(e["pot"]["stack"])
		cp.material_override = _surf("detail.soft", pc, pc * 1.2, 4.0)
		cp.position.y = 0.03
		root.add_child(cp)
	elif Boiling.has_pot(e):
		var pm := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.22, 0.14, 0.16)
		pm.mesh = box
		pm.material_override = _surf("bark.birch", Color(0.86, 0.84, 0.76), Color(0.85, 0.85, 0.85), 4.0)
		pm.position.y = 0.12
		root.add_child(pm)
	var pots := Pottery.pieces(e)
	for i in pots.size():   # pots set in the pit to be fired, mouth down, packed in grass
		var fp := MeshInstance3D.new()
		var st: Dictionary = pots[i]["stack"]
		var fired := str(pots[i].get("fired", ""))
		fp.mesh = PotModels.mesh(EntityViews.shape_of(st["item"]) if PotModels.has_shape(EntityViews.shape_of(st["item"])) else "pot")
		var col := item_color(st)
		if fired == "fired":
			col = item_color({"item": Pottery.gdef(st["item"]).get("fires_into", st["item"])})
		elif fired == "cracked":
			col = Color(0.45, 0.34, 0.28)
		fp.material_override = _surf("detail.soft", col, col * 1.2, 4.0)
		var ang := TAU * float(i) / maxf(1.0, pots.size()) + 0.4
		fp.position = Vector3(cos(ang) * 0.14, 0.24, sin(ang) * 0.14) if pots.size() > 1 else Vector3(0, 0.24, 0)
		fp.rotation = Vector3(PI, ang, 0.0)   # turned mouth down, as pots are set in a firing
		fp.scale = Vector3.ONE * 0.85
		root.add_child(fp)
		if bool(pots[i].get("packed", false)) and fired == "":
			var gm := MeshInstance3D.new()
			var gs := SphereMesh.new()
			gs.radius = 0.13
			gs.height = 0.16
			gs.radial_segments = 8
			gs.rings = 4
			gm.mesh = gs
			gm.position = fp.position + Vector3(0, -0.1, 0)
			gm.material_override = _surf("surface.tinder", Color(0.55, 0.55, 0.3), Color(0.65, 0.62, 0.4), 4.0)
			root.add_child(gm)
	for i in (e.get("stones", []) as Array).size():   # stones heating in it
		var stm := MeshInstance3D.new()
		stm.mesh = _shape_mesh("rock")
		stm.scale = Vector3.ONE * 0.7
		if bool(e["stones"][i]["hot"]):
			stm.material_override = _surf("surface.stone", Color(0.75, 0.3, 0.15), Color(1.0, 0.45, 0.3), 4.0)
		else:
			stm.material_override = sm
		stm.position = Vector3(-0.12 + 0.08 * (i % 4), 0.05, -0.06 + 0.12 * (i / 4))
		root.add_child(stm)
	if not stage in Fires.BURNING and stage != "embers":
		return
	var big := {"tinder": 0.35, "kindling": 0.6, "fuel": 1.0, "embers": 0.0}.get(stage, 0.0) as float
	var seed := float(int(e["id"]) % 97)
	var fx := packed and FireModels.has_fx()
	# Glowing coals under the flames (the whole fire once it is down to embers);
	# the pack's models bring their own ember bed from kindling on.
	if not packed or stage == "tinder":
		_fire_coals(root, stage, seed)
	if big > 0.0 and fx:
		_pack_flames(root, big, seed)
	elif big > 0.0:
		_drawn_flames(root, big, seed)
	if fx:   # smoke puffs rising, and sparks off a fire on its fuel
		var sp := FireModels.smoke(1.0 - big * 0.6 if stage != "embers" else 0.3, seed)
		sp.position.y = 0.3 + 0.3 * big
		root.add_child(sp)
		if stage == "fuel":
			var sk := FireModels.sparks(seed)
			sk.position.y = 0.25
			root.add_child(sk)
	else:
		_drawn_smoke(root, big, seed)
	_fire_light(e, root, stage)


## A spot set alight by a spreading fire (FireSpread): flames only, no ring
## or lay, as tall as its flame_m (a burning tree's run up its trunk). Only
## some grass patches carry a light, so a wide grass fire doesn't add
## hundreds of lights.
func _wild_fire_mesh(e: Dictionary, root: Node3D) -> void:
	var stage := str(e["stage"])
	if not stage in Fires.BURNING:
		return
	var seed := float(int(e["id"]) % 97)
	var flame := maxf(0.3, float(e.get("flame_m", 1.0)))
	var fx := FireModels.has_fx()
	var levels := maxi(1, int(ceil(flame / 1.2)))
	for i in levels:
		var g := Node3D.new()
		var s := flame / float(levels) * 1.4
		g.scale = Vector3(s, s, s)
		g.position.y = float(i) * flame / float(levels)
		if fx:
			_pack_flames(g, 1.0, seed + i * 11.0)
		else:
			_drawn_flames(g, 1.0, seed + i * 11.0)
		root.add_child(g)
	if fx:
		var sp := FireModels.smoke(0.8, seed)
		sp.position.y = flame + 0.2
		root.add_child(sp)
	else:
		var sm := Node3D.new()
		sm.position.y = flame * 0.6
		_drawn_smoke(sm, 1.0, seed)
		root.add_child(sm)
	if str(e.get("wild", "")) != "grass" or int(e["id"]) % 5 == 0:
		_fire_light(e, root, stage)


func _fire_coals(root: Node3D, stage: String, seed: float) -> void:
	var coals := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.13 if stage == "embers" else 0.09
	dome.height = 0.07 if stage == "embers" else 0.04
	dome.radial_segments = 12
	dome.rings = 4
	coals.mesh = dome
	coals.material_override = _flame_material(2, seed, 1.0 if stage == "embers" else 0.7)
	coals.position.y = 0.02
	coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(coals)


## Flame tongues from the pack's flipbook: a few camera-facing quads of
## different heights round the middle, each at its own frame.
func _pack_flames(root: Node3D, big: float, seed: float) -> void:
	var tongues := 1 + roundi(big * 2.0)
	for k in tongues:
		var fl := MeshInstance3D.new()
		var q := QuadMesh.new()
		var hgt := (0.8 - 0.22 * float(k % 3)) * (0.35 + 0.65 * big)
		q.size = Vector2(hgt * 0.8, hgt)
		fl.mesh = q
		var m := _flame_material(3, seed + k * 7.3, big)
		m.set_shader_parameter("flipbook", FireModels.flame_texture())
		m.set_shader_parameter("fps", 16.0 + 4.0 * float(k % 2))
		fl.material_override = m
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := k * 2.4
		var off := 0.0 if k == 0 else 0.07
		fl.position = Vector3(cos(ang) * off, 0.05 + q.size.y * 0.5, sin(ang) * off)
		root.add_child(fl)


## Flame tongues drawn by the shader alone (when the fire pack is missing).
func _drawn_flames(root: Node3D, big: float, seed: float) -> void:
	var tongues := 2 + roundi(big * 3.0)
	for k in tongues:
		var fl := MeshInstance3D.new()
		var q := QuadMesh.new()
		var hgt := (0.75 - 0.25 * float(k % 3)) * big
		q.size = Vector2(0.32 * (0.6 + 0.4 * big), maxf(0.15, hgt))
		fl.mesh = q
		fl.material_override = _flame_material(0, seed + k * 7.3, big)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := k * 2.4
		var off := 0.0 if k == 0 else 0.06
		fl.position = Vector3(cos(ang) * off, 0.04 + q.size.y * 0.5, sin(ang) * off)
		root.add_child(fl)


## Smoke rising above it: thin over a full fire, thicker from tinder and embers.
func _drawn_smoke(root: Node3D, big: float, seed: float) -> void:
	var smoke := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.9, 1.6)
	smoke.mesh = sq
	smoke.material_override = _flame_material(1, seed, 0.6 if big >= 1.0 else 0.9)
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position.y = (0.15 + 0.4 * big) + sq.size.y * 0.5
	root.add_child(smoke)


func _fire_light(e: Dictionary, root: Node3D, stage: String) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.omni_range = Fires.light_m(e)
	light.light_energy = 0.6 if stage == "embers" else 1.6
	light.shadow_enabled = light_shadows
	light.shadow_blur = 2.0
	light.add_to_group(FIRELIGHT_GROUP)
	light.position.y = 0.5
	root.add_child(light)
	# Flicker: a loop of small random changes in brightness (look only).
	var base := light.light_energy
	var tw := light.create_tween().set_loops()
	for i in 6:
		tw.tween_property(light, "light_energy", base * randf_range(0.75, 1.15), randf_range(0.06, 0.16))


# --- felling (FellingViews) ------------------------------------------------

static func _foot_key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0))


static func _foot_seed(p: Vector3) -> int:
	return roundi(absf(p.x * 73.0 + p.z * 131.0)) + 1


## The tilt a standing tree is drawn with (its recorded lean).
static func _lean_basis(e: Dictionary) -> Basis:
	var lean := deg_to_rad(float(e.get("lean", 0.0)))
	if lean <= 0.0:
		return Basis.IDENTITY
	var ld := float(e.get("lean_dir", 0.0))
	return Basis(Vector3.UP.cross(Vector3(cos(ld), 0, sin(ld))).normalized(), lean)


## The trunk's shape at the cut for this tree as it is drawn now (an art-pack
## model near the camera, else the built tree), in its upright frame.
func _trunk_profile(id: int, e: Dictionary) -> PackedFloat32Array:
	var mp := _tree_model_path(e)
	var cached: Array = _cut_prof.get(id, [])
	if not cached.is_empty() and String(cached[0]) == mp:
		return cached[1]
	var prof := PackedFloat32Array()
	if mp != "":
		var xf := _tree_model_xf(e, mp)
		xf.origin = Vector3.ZERO
		xf = Transform3D(_lean_basis(e).inverse(), Vector3.ZERO) * xf
		prof = FellingViews.model_profile(ModelMeshes.merged(mp), xf, FellingViews.CUT_Y, 64, float(e["radius"]) * 2.0)
	else:
		var corners := PackedVector3Array()
		var verts: PackedVector3Array = (_part_mesh["trunks"] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in verts:
			if v.y < -0.49 and Vector2(v.x, v.z).length() > 0.5:
				var c := Vector3(v.x, 0.0, v.z).normalized()
				var dup := false
				for o in corners:
					dup = dup or o.distance_to(c) < 0.01
				if not dup:
					corners.append(c)
		prof = FellingViews.trunk_profile(TreeModels.build(e)["trunks"], FellingViews.CUT_Y, 360, corners)
	_cut_prof[id] = [mp, prof]
	return prof


## Redraw the cuts and chips on a tree being chopped.
func _update_cuts(id: int, e: Dictionary) -> void:
	if _cut_nodes.has(id):
		(_cut_nodes[id] as Node).queue_free()
		_cut_nodes.erase(id)
	var cut := FellingViews.cut_mesh(e, _trunk_profile(id, e))
	if cut == null:
		return
	var root := Node3D.new()
	root.position = e["pos"]
	var marks := MeshInstance3D.new()
	marks.mesh = cut
	marks.basis = _lean_basis(e)
	var mm := WorldClues.marks_material()
	mm.disable_receive_shadows = true   # a hair outside the bark: the trunk's own shadow would streak it
	marks.material_override = mm
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(marks)
	_add_marks(root, FellingViews.chips_mesh(mini(int(e["chops"]) * 3, 90), float(e["radius"]), e["cuts"], _foot_seed(e["pos"])))
	add_child(root)
	_cut_nodes[id] = root


## Start drawing tree `t` (its last state) going over toward its log `lg`
## (the log's node `log_root` stays hidden until it lands): a copy of the
## tree pivoting on its hinge, stepped by _step_falls.
func _start_fall(t: Dictionary, lg: Dictionary, log_root: Node3D) -> void:
	var dir: Vector3 = lg["dir"]
	dir.y = 0.0
	dir = dir.normalized()
	var foot: Vector3 = t["pos"]
	var hinge := foot + Vector3(0, FellingViews.CUT_Y, 0) + dir * float(t["radius"]) * 0.1
	var node := Node3D.new()
	node.position = hinge
	add_child(node)
	var to_local := Transform3D(Basis.IDENTITY, -hinge)
	var trunk: Array = []
	var crown: Array = []
	var mat: ShaderMaterial = null
	var mp := _tree_model_path(t)
	var mesh: Mesh = null
	var mxf := Transform3D.IDENTITY
	if mp != "":
		mxf = _tree_model_xf(t, mp)
		mesh = _model_above_cut(mp, FellingViews.CUT_Y / maxf(mxf.basis.get_scale().y, 0.01))
	if mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.transform = to_local * mxf
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
		crown.append(mi)
	else:
		var lists := {}
		for key in TREE_PARTS:
			lists[key] = []
		_tree_parts(t, lists)
		# The parts' bark and leaves stay put on them as the tree turns
		# (entity_textured.gdshader's `anchor`).
		mat = _material.duplicate()
		for key in TREE_PARTS:
			var list: Array = []
			for part in lists[key]:
				var xf: Transform3D = part[0]
				if key == "trunks" and xf.origin.y + absf(xf.basis.y.y) * 0.5 < hinge.y:
					continue   # below the cut: the stump
				list.append([to_local * xf, part[1], part[2]])
			if list.is_empty():
				continue
			var mmi := _mmi(_part_mesh[key])
			remove_child(mmi)
			node.add_child(mmi)
			mmi.material_override = mat
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var buf := _pack(list)
			mmi.multimesh.instance_count = buf.size() / 20
			mmi.multimesh.buffer = buf
			if key == "trunks":
				trunk.append(mmi)
			else:
				crown.append(mmi)
	_falls.append({"node": node, "trunk": trunk, "crown": crown, "mat": mat, "t": 0.0,
		"axis": Vector3.UP.cross(dir).normalized(), "dir": dir, "hinge": hinge,
		"length": float(t["height"]), "log": log_root, "landed": -1.0, "species": str(t["species"])})


## Step the trees going over: turn each on its hinge (FellingViews.fall_angle),
## and once down show the log, raise dust and leaves, and sink the crown.
func _step_falls(delta: float) -> void:
	var done: Array = []
	for f in _falls:
		var node: Node3D = f["node"]
		f["t"] = float(f["t"]) + delta
		var a := FellingViews.fall_angle(float(f["t"]), float(f["length"]), PI * 0.5)
		node.basis = Basis(f["axis"], a.x)
		if a.y > 0.0 and float(f["landed"]) < 0.0:
			f["landed"] = float(f["t"])
			var lg: Node3D = f["log"]
			if is_instance_valid(lg):
				lg.visible = true
			for mmi in f["trunk"]:
				(mmi as Node).queue_free()
			f["trunk"] = []
			_landing_burst(f)
		if float(f["landed"]) >= 0.0:
			var since := float(f["t"]) - float(f["landed"]) - FellingViews.SETTLE_S
			if since > 0.0:
				var k := since / FellingViews.CROWN_FADE_S
				node.position = (f["hinge"] as Vector3) - Vector3(0, k * k * 2.5, 0)
				if k >= 1.0:
					done.append(f)
		if f["mat"] != null:
			(f["mat"] as ShaderMaterial).set_shader_parameter("anchor",
				Transform3D(Basis.IDENTITY, f["hinge"]) * node.transform.affine_inverse())
	for f in done:
		(f["node"] as Node).queue_free()
		_falls.erase(f)


## Dust along the trunk and leaves (or needles) from the crown where a
## felled tree lands.
func _landing_burst(f: Dictionary) -> void:
	var dir: Vector3 = f["dir"]
	var hinge: Vector3 = f["hinge"]
	var length := float(f["length"])
	var green: Color = TreeModels.GREEN.get(f["species"], Color(0.27, 0.38, 0.21))
	for spec in [[hinge + dir * length * 0.35, Vector3(length * 0.3, 0.1, 0.6), Color(0.55, 0.49, 0.38, 0.6), 0.8, 36, 1.8, -0.3],
			[hinge + dir * length * 0.8, Vector3(length * 0.2, 1.0, 2.0), green, 0.07, 60, 2.6, 1.4]]:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.85
		p.amount = int(spec[4])
		p.lifetime = float(spec[5])
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = spec[1]
		p.direction = Vector3.UP
		p.spread = 70.0
		p.initial_velocity_min = 0.6
		p.initial_velocity_max = 2.2
		p.gravity = Vector3(0, -9.8 * float(spec[6]) * 0.2, 0)
		p.damping_min = 1.0
		p.damping_max = 2.5
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		var q := QuadMesh.new()
		q.size = Vector2.ONE * float(spec[3])
		var m := StandardMaterial3D.new()
		m.albedo_color = spec[2]
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if float(spec[3]) > 0.2 else BaseMaterial3D.BILLBOARD_DISABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if (spec[2] as Color).a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		if float(spec[3]) > 0.2:
			# Dust: soft round puffs that fade out.
			var gt := GradientTexture2D.new()
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.0, 0.5)
			gt.width = 32
			gt.height = 32
			var gr := Gradient.new()
			gr.set_color(0, Color(1, 1, 1, 1))
			gr.set_color(1, Color(1, 1, 1, 0))
			gt.gradient = gr
			m.albedo_texture = gt
			m.vertex_color_use_as_albedo = true
			var ramp := Gradient.new()
			ramp.set_color(0, Color(1, 1, 1, 1))
			ramp.set_color(1, Color(1, 1, 1, 0))
			p.color_ramp = ramp
		q.material = m
		p.mesh = q
		p.angle_max = 180.0
		p.position = spec[0]
		# Turn the box along the trunk.
		p.basis = Basis(Vector3.UP, -atan2(dir.z, dir.x))
		p.emitting = true
		add_child(p)
		if is_inside_tree():
			get_tree().create_timer(float(spec[5]) + 0.5).timeout.connect(p.queue_free)


## A tree model without what lies below `y_min` in its own frame (the
## stump's part and the roots), kept per model and cut height (a pack tree
## is one shape, scaled per tree).
func _model_above_cut(mp: String, y_min: float) -> Mesh:
	var key := "%s|%d" % [mp, roundi(y_min * 50.0)]
	if _clipped.has(key):
		return _clipped[key]
	var src := ModelMeshes.merged(mp)
	if src == null:
		return null
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var kept := FellingViews.keep_above(a[Mesh.ARRAY_VERTEX], idx, y_min)
		if kept.is_empty():
			continue
		a[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
	_clipped[key] = out
	return out
