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
var _far := FarNodes.new()       # logs, stumps, fire pits and traps beyond the view, not made until their tile comes in range (question 1602)
var _animals := {}               # ids of animal nodes moved every frame
var _blood := BloodViews.new()   # shared blood drop quads and materials
var _bloods := {}                # blood drop id -> its MeshInstance3D (BloodViews, aged hourly)
var _in_flight := {}             # item id -> true: still in the air (ThrownViews), not drawn on the ground yet
var _hauler_look := {}           # hauler id -> 1 when it shows a load (Haulers)
var _sys_views := {}             # view script -> its helper, one per registered system view (Systems.view_scripts: mills, shafts and machines)
var _tree_cache := {}            # tree id -> [shape signature, {part list: packed instance data}]
var _looks := PlantLooks.new(self)   # how each plant near the camera is drawn, kept until the hour turns or it changes
var _warm_key := NO_TILE           # the tile _warm_tile is finding looks for, for which game hour, its things and how far it is
var _warm_hour := 0
var _warm_ids: Array = []
var _warm_at := 0
var _looks_left: Array[int] = []   # ids of near plants whose looks are still to be found (_step_looks)
var _warm_left: Array = []       # ids of built trees still to have their shapes built ahead of the camera (_step_warm_trees)

## Most layers a pile on the ground is drawn in (_pile_xfs; GroundSpots).
const PILE_LAYERS := GroundSpots.PILE_LAYERS

## Tree parts: trunks, branches, cones, clusters (dark cores of leaf and
## needle clumps), cards (the clumps' leaf cards) and sprays (spruce branch
## cards, one drooping branch each).
const TREE_PARTS := ["trunks", "branches", "cones", "clusters", "cards", "sprays"]
const SCATTER_SHAPES := ["rod", "rock", "flake", "bundle", "sheet", "cord", "log", "box", "pile", "plant", "pot", "bowl", "jar",
	"lamp", "lid", "water_jar", "tube", "whorl", "loom_weight", "crucible", "brick", "antler_pick", "stone_maul", "plank_sluice",
	"copper_awl", "copper_blade", "copper_bead", "copper_fishhook", "copper_hook_line", "leather_bellows", "axe_mould", "chisel_mould", "knife_mould", "hoe_mould", "clay_mould", "cast_axe_head", "cast_chisel", "cast_knife_blade", "cast_hoe_blade", "copper_axe", "copper_chisel", "copper_knife", "copper_hoe",
	"pick_mould", "adze_mould", "tong_jaws_mould", "cast_pick_head", "cast_adze_head", "cast_tong_jaws", "copper_pick", "copper_adze", "copper_tongs", "furnace_lining", "tuyere", "furnace_shaft", "copper_cake", "tin_cake", "tin_piece"]
const TILE := 64.0               # metres per drawing tile
const TILE_BUDGET_US := 4000     # time a frame spends rebuilding tiles while streaming
const TREES_FIRST_US := 4000     # time a frame spends drawing the far trees of tiles still waiting for the rest
const TREES_FIRST_MIN_US := 3000 # and at least this in a frame that builds no whole tile, which took longer than that
const TILE_CLOSE_M := 64.0       # tiles nearer than this always get TILE_BUDGET_US
const NEAR_NOW_PASSES := 400     # the most passes build_near_now makes to draw the models close by (each makes at least one)
const LOG_BUDGET_US := 2000      # time a frame spends joining the blocks of batched logs
const NEW_TILE_MIN_US := 3000    # and at least this on a tile not drawn yet, whose plants' looks are found first (PlantLooks)
const NO_TILE := Vector2i(-99999, -99999)
const LOOKS_MIN_US := 1000       # time a frame spends at least on the looks of near plants (PlantLooks)
const MODEL_BUDGET_US := 3000    # time a frame spends building the meshes of near models not drawn before
var _tile_budget_us := TILE_BUDGET_US   # this frame's share for tiles (FrameBudget.take)
var _part_mesh := {}             # tree part or scatter shape -> shared Mesh
## Tile key (Vector2i) -> true for built tiles; their packed parts are
## drawn a block of tiles at a time by `_batches` (TileBatches).
var _tiles := {}
var _batches: TileBatches
## The world's lying logs drawn a block of ground at a time (LogBatches, question 1551).
var _log_batches: LogBatches
var _log_material: ShaderMaterial   # the batched logs' shared bark material
var _tile_ids := {}              # tile key -> {id: true} for trees and scatter
var _tree_tiles := {}            # tiles whose far trees are drawn before the rest of them (_trees_first)
var _id_tile := {}               # id -> tile key
var _dirty_tiles := {}           # tile key -> true: rebuild when wanted
## Dirty tiles whose things are all as they were, only drawn again for the
## hour (plant stages) or the tide (seaweed): their rebuild doesn't ask for
## the near models again, which the hour or tide did once already. Every
## built tile turning dirty on the hour used to find every model near the
## camera again for each near tile, about 10 ms a frame for the first few
## frames after the hour (the tree stutter in Block's F10 run, 2026-12-25).
var _restyle_tiles := {}
var _waiting_tiles := {}         # tile key -> true: not built, marked while out of range (_rebuild_tiles)
var _waiting_from := Vector3(INF, INF, INF)   # focus spot the waiting tiles were last looked at from
const WAIT_RECHECK_M := 4.0      # focus movement that looks at the waiting tiles again
## The node tiles stream around (the local player); null builds every tile.
var focus_node: Node3D = null
var view_distance := 160.0
var _focus_tile := Vector2i(-99999, -99999)
var _material: ShaderMaterial
## The scatter's copies of it (plant sprites, item shapes), which fade by
## distance (fade_dither.gdshaderinc): out toward the edge of the view, and
## the second also in where a near model hands over to its sprite or shape.
var _scatter_material: ShaderMaterial
var _scatter_fade_material: ShaderMaterial
var _plain_fade := {}            # ModelFade's swapped materials, shared between models
var _tree_meshes := {}           # pack tree model path -> its faded mesh, shared by every trunk step (TreeGirth)
var _item_pairs := {}            # item id -> its models (_model_pair), found once
var _ground_scales := {}         # near model path -> how much larger it is drawn on the ground (GroundLook)
var _long_x := {}                # item id -> its ground model is longer across x than z (_long_on_x)
var _modelled := {}              # plant species -> true when a stage of it has a model
var _log_shader: Shader
var _surface_shader: Shader
var _flame_shader: Shader
var _surfaces := {}            # "key|tint|flat|tiles" -> Material, shared by built pieces
var _glue_mats := {}           # GlueBead's two materials
## Logs, stumps and their marks share their materials (Kyle, 2026-12-20): a
## material each for the thousands of generated logs used up the graphics
## card's descriptor heap on a long run, and then new trees, water and
## tiles stopped being drawn. Each log's own radii are instance uniforms.
var _woods := {}               # "species|flat colour" -> ShaderMaterial (log_textured.gdshader)
var _marks_mat: StandardMaterial3D
var _cut_marks_mat: StandardMaterial3D
var shadows := true
var light_shadows := false   # Graphics "Firelight shadows"
var heat_shimmer := true   # Graphics "Bloom and heat shimmer": heat haze over hot fires (question 3740)
var _shimmer_mat: ShaderMaterial   # one heat haze material shared by every fire (FireMeshes._shimmer)
const FIRELIGHT_GROUP := "firelight"
const SHIMMER_GROUP := "fire_shimmer"   # heat haze quads over hot fires (set_heat_shimmer)
const SHIMMER_SHADER := "res://scripts/entities/heat_shimmer.gdshader"
const RAISED_CACHE_DECK := 0.8   # how far up Block's raised cache model its platform is
var _built_far := false          # a camera is known: built trees take the near parts / far view split
var _tree_near_mat: ShaderMaterial   # the parts of built trees near the camera, fading out toward BUILT_NEAR_M
var _contact: ContactShade       # the dark ring on the ground round trunks and stones near the camera
var _near_trees := {}            # part key -> MultiMeshInstance3D of the built trees within _built_near_m of the camera
var _built_near_m := BUILT_NEAR_M   # where built trees hand over to their far view now (set_tree_distance)
var _tree_model_m := TREE_MODEL_M   # where tree models hand over to their far view now (set_tree_distance)
var _tree_full_m := TREE_NEAR_M     # and where the full model hands over to the lighter one
var _animal_draw_m := 160.0   # animals further than this from the camera aren't drawn (set_animal_distance)
var _impostors := {}             # pack species -> {"mesh", "material"} of its far view
var _model_mmis := {}            # model path -> MultiMeshInstance3D holding a near model's mesh and settings (art-pack trees, crops and items), drawn by _model_nodes
var _model_nodes: ModelNodes      # what the near models draw: a node per pack tree, a MultiMesh per 16 m square of plants and items (question 3500)
var _focus := Vector3(INF, INF, INF)   # camera spot the model scatter was built around
var _models_dirty := false
const MODEL_NEAR_M := 14.0       # full-detail models within this, lighter ones out to MODEL_FAR_M
const MODEL_FAR_M := 40.0        # beyond it plants are sprites and items shapes again
## Plants and ground items hand over by a dither instead of swapping (Block,
## 2026-12-19: plants popped in), each at its own distance.
const MODEL_FADE_M := 5.0        # a model hands over to its sprite or shape over this, ending at MODEL_FAR_M
const MODEL_NEAR_FADE_M := 2.0   # the full model hands over to the lighter one over this, ending at MODEL_NEAR_M
const MODEL_JITTER_M := 1.5      # how far either way one plant's or item's hand-over is moved (fade_dither.gdshaderinc's FADE_INSTANCE_JITTER)
const EDGE_FADE_M := 24.0        # sprites and shapes thin out over this, ending at the view distance
const EDGE_JITTER_M := 6.0       # and each at its own distance, this far either way
const FADE_PREFIX := "fade."     # tile MultiMesh key of the sprites or shapes of things with a near model ("fade.plant")
const TREE_MODEL_M := 25.0       # standing trees with a pack model use it within this (Block), its baked far view beyond
const TRUNK_SURFACE_Y := 1.0         # a model surface reaching down below this (model units) is the trunk, not the crown
const TREE_NEAR_M := 12.0        # full-detail tree model within this, its lighter one beyond
const TREE_FADE_M := 2.0         # the lighter model hands over to the far view over this, ending at TREE_MODEL_M
const TREE_NEAR_FADE_M := 2.0    # the full model hands over to the lighter one over this, ending at TREE_NEAR_M
# Each hand-over overlaps (Block, 2026-12-28: dotted leaves): the next look
# fades in first, while the one before is still whole, and only then does that
# one fade out. Faded across each other, pixels where the two differ in shape
# showed the sky through, a fine dot pattern over every crown in the band.
const TREE_FAR_IN_M := 1.5       # the far view fades in over this, before the model starts to fade out
## Built trees (pine, spruce, elm, yew: TreeModels) are drawn from their parts
## only near the camera and as a baked far view (data/far_art.json "far_trees",
## tools/trees/bake_built_impostors.gd) beyond: a far tree is 2 triangles
## against 1,400 to 4,900 (Block, question 1122).
const BUILT_NEAR_M := 60.0       # built trees are drawn from their parts within this, a far view beyond (the Graphics option "Tree detail distance" moves it: Low 30 m, question 1612)
const BUILT_FADE_M := 6.0        # the parts hand over to the far view over this, ending at BUILT_NEAR_M (less on a shorter hand-over: built_fade; 14 m until 2026-12-26, question 88500)
const BUILT_WARM_M := 40.0       # shapes are built this much further out, ahead of the camera
const BUILT_BUDGET_US := 3000    # time a frame spends building the shapes of built trees not drawn before
const IMPOSTOR_PREFIX := "imp."  # tile MultiMesh key of a pack species' far views ("imp.birch")
const MODEL_REFOCUS_M := 6.0     # rebuild the near-camera models when the camera moves this far
# Felling (FellingViews): cut marks and chips on trees being chopped, and
# trees going over.
var _chopping := {}              # tree id -> its last state while it is being cut
var _cut_nodes := {}             # tree id -> Node3D with its cut marks and chips
var _cut_prof := {}              # tree id -> trunk profile at the cut ("model path|profile")
var _felled := {}                # felled tree's foot (Vector3i, cm) -> its last state, until its log comes
var _falls: Array = []           # trees going over: see _start_fall
var _clipped := {}               # "model path|cut" -> [trunk, crown] meshes of the tree model above the cut (falls)

## Game clock for plant growth stages (PlantGrowth); plants are redrawn once
## a game hour so stands move through their stages. Set by main.
var clock: GameClock
var _plant_hour := -1
## The world, for the water over seaweed (Sea.plant_reach: it stands no
## higher than the water). Set by WorldStart; null in tests that draw none.
var world: VoxelWorld
var _tide_drawn := 0.0           # the tide the sea plants were last drawn at
var _tide_tiles := {}            # tile key -> true: built tiles holding seaweed the tide moves
var _tide_seen := false          # the tile being built holds such seaweed (_tide_leaned)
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
	for v in Systems.view_scripts():
		_sys_views[v] = v.new()   # one view helper per registered system view, in registry order
	# Bark, needles and plant sprites from BlockTextures' array; anything
	# without a texture keeps its flat instance colour (see the shader).
	_material = ShaderMaterial.new()
	_material.shader = load(ENTITY_SHADER)
	BlockTextures.bind_entity_pages(_material, BlockTextures.entity_texture_pages())
	_scatter_material = _material.duplicate()
	_scatter_material.set_shader_parameter("fade_jitter", EDGE_JITTER_M)
	_scatter_fade_material = _material.duplicate()
	_scatter_fade_material.set_shader_parameter("fade_in", Vector2(MODEL_FAR_M - MODEL_FADE_M, MODEL_FAR_M))
	_scatter_fade_material.set_shader_parameter("fade_jitter", MODEL_JITTER_M)
	_tree_near_mat = _material.duplicate()
	_tree_near_mat.set_shader_parameter("fade_out", Vector2(_built_near_m - built_fade(_built_near_m), _built_near_m))
	_set_edge_fade()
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
	_batches = TileBatches.new(self)
	_model_nodes = ModelNodes.new(self)
	_log_batches = LogBatches.new(self, null, marks_material())
	_contact = ContactShade.new()
	add_child(_contact)
	_batches.set_range(view_distance + TILE * 0.75)
	for key in TREE_PARTS:
		_batches.looks[key] = {"mesh": _part_mesh[key], "material": _material, "stride": 20,
			"shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_ON}
	for shape in SCATTER_SHAPES:
		_batches.looks[shape] = {"mesh": _part_mesh[shape], "material": _scatter_material, "stride": 20,
			"shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF}
		_batches.looks[FADE_PREFIX + shape] = {"mesh": _part_mesh[shape], "material": _scatter_fade_material, "stride": 20,
			"shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF}
	e.entity_added.connect(_on_added)
	e.entity_removed.connect(_on_removed)
	e.entity_changed.connect(_on_changed)
	e.entities_reset.connect(_on_reset)
	e.generated_added.connect(func(ids: Array) -> void:
		for id in ids:
			_on_added(int(id), false))
	e.generated_unloaded.connect(_on_unloaded)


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
		_restyle_tiles.erase(old)
	if not _tile_ids.has(k):
		_tile_ids[k] = {}
	(_tile_ids[k] as Dictionary)[id] = true
	_id_tile[id] = k
	_dirty_tiles[k] = true
	_restyle_tiles.erase(k)


func _unindex(id: int) -> void:
	var old = _id_tile.get(id)
	if old == null:
		return
	(_tile_ids[old] as Dictionary).erase(id)
	_id_tile.erase(id)
	_tree_cache.erase(id)
	_looks.forget(id)
	_dirty_tiles[old] = true
	_restyle_tiles.erase(old)


## Generated entities of a far region let go (FarEntities): out of the tile
## index without marking their tiles for a rebuild (they are far out of
## range, so a tile would only wait), and an empty tile's entry goes too.
func _on_unloaded(ids: Array) -> void:
	for id in ids:
		if _nodes.has(id) or _far.is_parked(id):
			_on_removed(int(id))
			continue
		var old = _id_tile.get(id)
		if old == null:
			continue
		var in_tile: Dictionary = _tile_ids[old]
		in_tile.erase(id)
		if in_tile.is_empty():
			_tile_ids.erase(old)
		_id_tile.erase(id)
		_tree_cache.erase(id)
		_looks.forget(int(id))
		if _tiles.has(old):
			_dirty_tiles[old] = true
			_restyle_tiles.erase(old)


func _free_tile(k: Vector2i) -> void:
	# Its trees' packed parts are rebuilt when the tile comes back.
	for id in _tile_ids.get(k, {}):
		_tree_cache.erase(id)
		_looks.forget(int(id))
	if _tiles.has(k) or _tree_tiles.has(k):
		_batches.drop_tile(k)
	_tiles.erase(k)
	_tree_tiles.erase(k)
	_tide_tiles.erase(k)
	_restyle_tiles.erase(k)


## Free tiles left far behind and mark the ones that came into range.
func _stream_tiles(p: Vector3) -> void:
	var k := tile_of(p)
	if k == _focus_tile:
		return
	_focus_tile = k
	var keep := view_distance + TILE * 1.5
	for t in _tiles.keys() + _tree_tiles.keys():
		if _tile_dist(t, p) > keep:
			_free_tile(t)
	_park_far_nodes(p, keep)
	var r := ceili(view_distance / TILE) + 1
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var t := k + Vector2i(dx, dz)
			if _far.parked.has(t) and _tile_dist(t, p) <= view_distance + TILE * 0.5:
				_far.wake_tile(t)
			if not _tiles.has(t) and _tile_ids.has(t) and _tile_dist(t, p) <= view_distance + TILE * 0.5:
				_dirty_tiles[t] = true
				_waiting_tiles.erase(t)


## Free the nodes of logs (and take batched logs out of their block), stumps, fire pits and traps further than `keep`
## from p and park them until their tile comes back (FarNodes).
func _park_far_nodes(p: Vector3, keep: float) -> void:
	for id in _nodes.keys():
		var e := entities.get_entity(id)
		if e.is_empty() or not FarNodes.streams(e):
			continue
		var t := tile_of(e["pos"])
		if _tile_dist(t, p) > keep:
			(_nodes[id] as Node).queue_free()
			_nodes.erase(id)
			_far.park(id, t)
	for id in _log_batches.ids():   # logs drawn by a block's batch go the same way
		var t := tile_of(_log_batches.pos_of(id))
		if _tile_dist(t, p) > keep:
			_log_batches.remove(id)
			_far.park(id, t)


## True when a parked kind of node at `pos` is drawn now: within the view
## distance, as the tiles are, or always without a focus (tests).
func _node_in_range(pos: Vector3) -> bool:
	return not _streaming() or _tile_dist(tile_of(pos), WorldOrigin.world_of(focus_node)) <= view_distance + TILE * 0.5


func _spawn_parked(e: Dictionary) -> void:
	_spawn_node(e, false)


## Rebuild dirty tiles: all of them without a focus, else the nearest few
## in range (dirty tiles out of range wait until they come into it).
func _rebuild_tiles(all := false) -> void:
	if _dirty_tiles.is_empty() and _waiting_tiles.is_empty():
		return
	if not _streaming():
		_dirty_tiles.merge(_waiting_tiles)
		_waiting_tiles.clear()
		for k in _dirty_tiles.keys():
			_build_tile(k)
		_dirty_tiles.clear()
		return
	var p := WorldOrigin.world_of(focus_node)
	# Tiles marked while out of range wait apart and are looked at again only
	# once the focus has moved WAIT_RECHECK_M: new land marks hundreds of
	# them, and looking at all of them every frame cost about 0.5 ms (the
	# draw call pass, 2026-12-21).
	if not _waiting_tiles.is_empty() and p.distance_to(_waiting_from) >= WAIT_RECHECK_M:
		_waiting_from = p
		for k in _waiting_tiles.keys():
			if _tile_dist(k, p) <= view_distance + TILE * 0.5:
				_dirty_tiles[k] = true
				_waiting_tiles.erase(k)
	var want: Array = []
	for k in _dirty_tiles.keys():
		if _tile_dist(k, p) <= view_distance + TILE * 0.5:
			want.append(k)
		elif _tiles.has(k):
			# A built tile out of range keeps its old look until freed.
			_dirty_tiles.erase(k)
			_restyle_tiles.erase(k)
		else:
			_waiting_tiles[k] = true
			_dirty_tiles.erase(k)
			_restyle_tiles.erase(k)
	want.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _tile_dist(a, p) < _tile_dist(b, p))
	if not all and not want.is_empty():
		var close := _tile_dist(want[0], p) < TILE_CLOSE_M
		if _trees_first(want, FrameBudget.CALL_MIN_US if close else TREES_FIRST_MIN_US) and not close:
			return
	# Nearest first, until TILE_BUDGET_US has gone (always one): a fixed
	# count of tiles held some frames 30-60 ms where tiles are full.
	var t0 := Time.get_ticks_usec()
	_tile_budget_us = FrameBudget.take(TILE_BUDGET_US)   # from the frame's shared background budget
	if not want.is_empty() and _tile_dist(want[0], p) < TILE_CLOSE_M:
		_tile_budget_us = TILE_BUDGET_US   # trees missing right by the player don't wait for what the land left over
	elif not want.is_empty() and not _tiles.has(want[0]):
		_tile_budget_us = maxi(_tile_budget_us, NEW_TILE_MIN_US)   # nor do the plants of land not drawn yet
	for i in want.size():
		if all:
			LoadProgress.at(float(i) / want.size())
		if not all and i > 0 and Time.get_ticks_usec() - t0 >= _tile_budget_us:
			break
		# A tile of trees not drawn before builds each tree's shape first
		# (a full tile held a frame 40-70 ms): against the same budget, the
		# tile following once they are all in (the frame hitches pass, 2026-12-19).
		if not all and not _warm_tile(want[i], t0):
			break
		_build_tile(want[i])
		_dirty_tiles.erase(want[i])
	FrameBudget.spend(t0)


## Draws the far trees of tiles not drawn yet ahead of everything else on them:
## a tile full of plants can take a whole frame, so after a jump the woods came
## in a tile a frame, long after their ground (Kyle, 2026-12-28: "trees are
## slow"). `want` is the tiles in range, nearest first.
## Spends at least `least` microseconds; true when it drew any.
func _trees_first(want: Array, least: int) -> bool:
	var t0 := Time.get_ticks_usec()
	var budget := 0
	for k: Vector2i in want:
		if _tiles.has(k) or _tree_tiles.has(k):
			continue
		if budget == 0:
			budget = maxi(least, FrameBudget.take(TREES_FIRST_US))
		elif Time.get_ticks_usec() - t0 >= budget:
			break
		_tree_tiles[k] = true
		var imps := {}
		var mid := Vector3((k.x + 0.5) * TILE, 0.0, (k.y + 0.5) * TILE)
		for e in entities.within_xz(mid, TILE * 0.71, ["tree"]):
			if tile_of(e["pos"]) != k or _tree_pack(e).is_empty():
				continue
			var sp := TreeBark.pack_key(e).trim_prefix("tree.")
			if not imps.has(sp):
				imps[sp] = []
			(imps[sp] as Array).append(e)
		_set_impostors(k, imps)
	if budget > 0:
		FrameBudget.spend(t0)
	return budget > 0


## The node thing `id` is drawn as now, or null.
func node_of(id: int) -> Node3D:
	return _nodes.get(id)


## Build every tile in range now (startup), instead of a few per frame.
func build_near_now() -> void:
	if _streaming():
		_focus_tile = Vector2i(-99999, -99999)
		_stream_tiles(WorldOrigin.world_of(focus_node))
	_rebuild_tiles(true)
	_far.spawn_some(entities, -1, _spawn_parked)
	# The models close by too, or the first second of a game had none.
	if _streaming():
		_focus = WorldOrigin.world_of(focus_node)
		_models_dirty = true
		for i in NEAR_NOW_PASSES:
			if not _models_dirty and _looks_left.is_empty():
				break
			_rebuild_models()   # each pass finds more of the plants' looks (PlantLooks) too


## The scatter thins out toward the view distance, where the ground ends.
## The band is at least as far out as the models' hand-over; the things with
## a near model keep that hand-over's jitter, so the two looks still match.
func _set_edge_fade() -> void:
	var to := maxf(view_distance, MODEL_FAR_M + EDGE_FADE_M)
	_scatter_material.set_shader_parameter("fade_out", Vector2(to - EDGE_FADE_M + EDGE_JITTER_M, to - EDGE_JITTER_M))
	_scatter_fade_material.set_shader_parameter("fade_out", Vector2(to - EDGE_FADE_M + MODEL_JITTER_M, to - MODEL_JITTER_M))


## How many metres the parts of a built tree hand over to its far view over,
## for a hand-over distance: BUILT_FADE_M from 20 m on, less on a nearer one so
## the tree still looks whole close up (question 1612).
static func built_fade(near_m: float) -> float:
	return minf(BUILT_FADE_M, near_m * 0.3)


## The Graphics option "Tree detail distance" (Block, question 1612): where
## built trees (pine, spruce, elm, yew) hand over from their parts to their
## baked far view: Low 30 m, Medium and High 60 m. Tree models (the voxel
## trees, Block's older pack trees) have far more triangles and hand over at
## the same share of TREE_MODEL_M: 25 m at 60, 19 at 45, 12.5 at 30.
## How far from the camera animals are drawn (the Graphics option "Animal
## distance": Low 96 m, Medium 128 m, High 160 m; asked for by Block,
## 2026-12-23, to save cost). Further off an animal's node is hidden and its
## body isn't animated or eased; the authority still steps it, so hunting,
## herds and co-op are as before. Visual only.
func set_animal_distance(m: float) -> void:
	_animal_draw_m = maxf(m, AnimalFar.FAR_M)


## Is the animal at `at` drawn (within the animal distance of the camera)?
func animal_drawn(at: Vector3, cam: Vector3) -> bool:
	return not is_finite(cam.x) or at.distance_squared_to(cam) <= _animal_draw_m * _animal_draw_m


func set_tree_distance(m: float) -> void:
	m = clampf(m, BUILT_NEAR_M * 0.4, BUILT_NEAR_M)
	if is_equal_approx(m, _built_near_m):
		return
	_built_near_m = m
	_tree_model_m = TREE_MODEL_M * m / BUILT_NEAR_M
	_tree_full_m = minf(TREE_NEAR_M, _tree_model_m * 0.6)
	for path: String in _tree_meshes:
		_set_tree_fades(path, _tree_meshes[path])
	var fade := Vector2(m - built_fade(m), m)
	_tree_near_mat.set_shader_parameter("fade_out", fade)
	for sp: String in _impostors:
		var look: Dictionary = _impostors[sp]
		if look.has("material"):
			(look["material"] as ShaderMaterial).set_shader_parameter("fade_in", fade if sp.contains("#") else _tree_far_in())
	_models_dirty = true   # the near trees are drawn again for the new distance


func set_view_distance(d: float) -> void:
	view_distance = d
	_set_edge_fade()
	_focus_tile = Vector2i(-99999, -99999)
	_batches.set_range(d + TILE * 0.75)   # each tile's parts shown this far from the middle of their bounds


## Draw tile k's trees and scatter (an empty tile frees its MultiMeshes).
func _build_tile(k: Vector2i) -> void:
	if not _restyle_tiles.has(k) and _focus.x != INF and _tile_dist(k, _focus) <= maxf(MODEL_FAR_M, _built_near_m) + MODEL_REFOCUS_M + MODEL_JITTER_M:
		_models_dirty = true
	_restyle_tiles.erase(k)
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
				var fv := _far_variants(e)
				if fv.is_empty():
					trees.append(e)
				else:   # a built tree: its far view here, its parts near the camera (_rebuild_near_trees)
					var fkey := "%s#%d" % [e["species"], _far_pick(e, fv.size())]
					if not imps.has(fkey):
						imps[fkey] = []
					(imps[fkey] as Array).append(e)
			else:   # its baked far view here, the pack model near the camera (_rebuild_models)
				var sp := TreeBark.pack_key(e).trim_prefix("tree.")
				if not imps.has(sp):
					imps[sp] = []
				(imps[sp] as Array).append(e)
		else:
			scatter.append(e)
	if trees.is_empty() and scatter.is_empty() and imps.is_empty():
		_free_tile(k)
		return
	_tiles[k] = true
	_tree_tiles.erase(k)
	var bufs := _tree_buffers(trees)
	for key in TREE_PARTS:
		_set_part(k, key, bufs[key])
	_set_impostors(k, imps)
	_tide_seen = false
	var lists := _scatter_lists(scatter)
	if _tide_seen:
		_tide_tiles[k] = true
	else:
		_tide_tiles.erase(k)
	for shape in SCATTER_SHAPES:
		for key in [shape, FADE_PREFIX + shape]:
			var list: Array = lists.get(key, [])
			if list.is_empty():
				_set_part(k, key, PackedFloat32Array())
			else:
				_batches.set_part(k, key, _pack(list), FloatingItems.slots(list))


## Put tile k's packed instance data for one part into the batches (empty:
## the tile has none).
func _set_part(k: Vector2i, key: String, buf: PackedFloat32Array) -> void:
	_batches.set_part(k, key, buf)


## Instances of each part tile k draws, {part key: count} (tests).
func tile_parts(k: Vector2i) -> Dictionary:
	return _batches.parts_of(k)


## The material a part key is drawn with (tests).
func part_material(key: String) -> Material:
	var look: Dictionary = _batches.looks.get(key, {})
	return look.get("material")


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_step(delta)
	FrameTimes.add("trees and things (EntityViews)", t0)   # F10 report: where frame time goes


## This view's helper for a registered system's view script (MillViews,
## DriveViews; Systems, question 1603).
func system_view(script: Script) -> RefCounted:
	return _sys_views[script]


## Turn the registered systems' moving parts near the camera (mills'
## wheels and sails, shafts and machines).
func _process_system_views(delta: float) -> void:
	for v in _sys_views.values():
		if v.is_empty():
			continue
		var vc: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
		v.process(delta, entities, WorldOrigin.world_of(vc) if vc != null else Vector3.ZERO, vc != null)


func _process_step(delta: float) -> void:
	if not _falls.is_empty():
		_step_falls(delta)
	# Animals move every frame: ease their nodes toward the authority's state.
	var cam_at := WorldOrigin.world_of(focus_node) if focus_node != null and focus_node.is_inside_tree() else Vector3(INF, INF, INF)
	for id in _animals:
		var e := entities.get_entity(id)
		if e.is_empty() or not _nodes.has(id):
			continue
		var n: Node3D = _nodes[id]
		var to: Vector3 = e["pos"]
		var yaw := float(e.get("yaw", 0.0))
		# Past the animal distance: hidden, its body not animated or eased.
		var shown := animal_drawn(to, cam_at)
		if shown != n.visible:
			n.visible = shown
			for ch in n.get_children():
				if ch is AnimalRig:
					ch.set_process(shown)
			if shown:
				n.position = to   # where it is now, not eased from where it was hidden
				n.rotation.y = yaw
		if not shown:
			continue
		var canoe := world != null and Canoes.is_canoe(e)
		if canoe:
			# At sea it rises, falls and leans with the waves (Kyle, 2026-12-23).
			var ride := Canoes.ride(world, e)
			to.y += float(ride["lift"])
			n.rotation.x = lerp_angle(n.rotation.x, -float(ride["pitch"]), minf(1.0, delta * 8.0))
			n.rotation.z = lerp_angle(n.rotation.z, float(ride["roll"]), minf(1.0, delta * 8.0))
		elif str(e.get("type", "")) == "animal":
			to.y += SeaWaves.lift_of(e)   # sea animals ride the waves, so a trough leaves none in the air
		elif e.has("ox") and world != null and Carts.is_cart(e):
			to.y = Carts.drawn_y(world, e)   # heaved over a step, not jumping up it
		if e.has("rider") and to.distance_to(cam_at) < 2.5:
			n.position = to   # the canoe you sit in stays under you, not eased behind (Canoes)
			var own: Variant = _own_boat_heading(e, id) if canoe else null
			if own != null:
				# The boat you steer turns with you each frame, not when the
				# heading is next sent (every 0.2 s; Kyle, 2026-12-26: turns "very snappy").
				yaw = float(own)
				n.rotation.y = yaw
		# One still for good: nothing to move (the trim pass, 2026-12-20).
		if not n.position.is_equal_approx(to) or not is_equal_approx(n.rotation.y, yaw):
			n.position = n.position.lerp(to, minf(1.0, delta * 12.0))
			n.rotation.y = lerp_angle(n.rotation.y, yaw, minf(1.0, delta * 8.0))
		var sc := Vector3.ONE * Husbandry.scale_of(e)   # young are smaller, grow up in place
		if not n.scale.is_equal_approx(sc):
			n.scale = sc
		_animal_far(n, e, to, cam_at)
		if str(e.get("species", "")) in LandModels.POSED:
			for ch in n.get_children():
				if ch is AnimalRig:
					LandModels.pose(ch as AnimalRig, e)   # flying, or up a trunk
		if str(e.get("type", "")) == "animal":
			WoundLook.apply(entities, n, e)   # flinch and limp
		var lie := str(e.get("state", "")) == "bed"
		var tucked := ShoreLife.hidden(e)
		if bool(n.get_meta("lie", false)) == lie and n.has_meta("lie") and bool(n.get_meta("tucked", false)) == tucked:
			continue
		n.set_meta("lie", lie)
		n.set_meta("tucked", tucked)
		for ch in n.get_children():
			if ch is AnimalRig:
				(ch as AnimalRig).tucked = tucked   # a hermit crab in its shell (ShoreLife)
			if ch is AnimalRig and (ch as AnimalRig).lying != lie:
				(ch as AnimalRig).lying = lie   # bedded down (AnimalBeds)
				(ch as AnimalRig).lie_drop = Animals.size_of(e).y * 0.35
	if _streaming():
		_stream_tiles(WorldOrigin.world_of(focus_node))
	if not _far.queue.is_empty():
		var tf := Time.get_ticks_usec()
		_far.spawn_some(entities, FrameBudget.take(FarNodes.SPAWN_BUDGET_US), _spawn_parked)
		FrameBudget.spend(tf)
	_process_system_views(delta)
	# The tide moves seaweed (Sea.plant_reach): redrawn each tenth of a metre.
	# Only the tiles that hold such seaweed: every built tile, inland too,
	# was drawn again each time (the coast stutter, Kyle, 2026-12-23).
	if world != null and absf(world.tide_m - _tide_drawn) >= 0.1:
		_tide_drawn = world.tide_m
		if not _tide_tiles.is_empty():
			_models_dirty = true
		for k in _tide_tiles:
			if not _dirty_tiles.has(k):
				_restyle_tiles[k] = true
			_dirty_tiles[k] = true
	if clock != null and floori(clock.hours) != _plant_hour:
		_plant_hour = floori(clock.hours)
		_blood.refresh(_bloods, entities, clock.hours)   # drops dry darker as they age
		# Plants move through their growth stages: redraw the built tiles,
		# and the near models once (a tile already dirty for a change of its
		# things still asks for them again when it is built).
		_models_dirty = true
		for k in _tiles:
			if not _dirty_tiles.has(k):
				_restyle_tiles[k] = true
			_dirty_tiles[k] = true
	# Art-pack models near the camera: when it moves, the set of models is
	# found again around the new spot. The tiles stay as they are: the
	# shaders hand over between a model and its sprite or shape by distance.
	var cam: Camera3D = null
	if is_inside_tree():
		cam = get_viewport().get_camera_3d()
	if cam != null and WorldOrigin.world_of(cam).distance_to(_focus) > MODEL_REFOCUS_M:
		_focus = WorldOrigin.world_of(cam)
		_models_dirty = true
		if not _built_far:
			# A camera is known: built trees take the near parts / far view
			# split, so the tiles drawn so far are drawn again.
			_built_far = true
			for k in _tiles:
				_dirty_tiles[k] = true
	_rebuild_tiles()
	# The tiles' parts drawn a block at a time, each within its own range of
	# the camera (TileBatches; the draw call pass, 2026-12-21).
	_batches.update(WorldOrigin.world_of(cam) if cam != null else null)
	var lt0 := Time.get_ticks_usec()
	_log_batches.update(FrameBudget.take(LOG_BUDGET_US))
	FrameBudget.spend(lt0)
	if _models_dirty:
		_rebuild_models()
	elif not _looks_left.is_empty():
		_step_looks()
	elif not _warm_left.is_empty():
		_step_warm_trees()
	FloatingItems.draw_waves(world, _batches.riders)
	FloatingItems.draw_waves(world, _model_nodes.riders)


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
		"pot", "bowl", "jar", "lamp", "lid", "water_jar", "tube", "whorl", "loom_weight", "crucible", "brick":
			return PotModels.mesh(shape)   # turned clay pieces, base at y = 0
		"antler_pick", "stone_maul", "plank_sluice":
			return MiningModels.mesh(shape)   # mining tools, box models
	if CopperModels.has_model(shape):
		return CopperModels.mesh(shape)   # copper working, box models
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
		var layer0 := BlockTextures.entity_layer(key) + PlantGrowth.variant(e, nv)
		# A sprite, and one in fruit keeps the fruit's colour on a dreary day.
		var mode := 1.25 if DrearyDays.keep_of(key) > 0.0 else 1.0
		# A far sprite baked from the plant's voxel model (tools/plants/
		# far_sprites.py, data/far_art.json) is drawn the model's own size,
		# the size its near model is drawn (_scatter_model_xf), so the two
		# match as the camera comes close (Block, question 1152).
		var frame := BlockTextures.entity_frame(key, PlantGrowth.variant(e, nv))
		if frame > 0.0:
			var ms := 0.92 + 0.16 * PlantGrowth.stand_hash(e, 9)
			var k := frame * ms / 0.6   # sprite quads are 0.6 m
			var hs := _one_look_height(e, hours)
			return [_tide_leaned(e, Basis(Vector3.UP, yaw).scaled(Vector3(k, k * hs, k)), p, frame * ms * hs * 0.5, yaw, frame * ms * hs),
				Color(col.r, col.g, col.b), Color(float(layer0), mode, 1.0, 0.0)]
		var hm := PlantGrowth.height(e, hours)   # sprite quads are 0.6 m
		var w := sqrt(hm / 0.6) * (0.9 + 0.2 * PlantGrowth.stand_hash(e, 9))
		var pb := Basis(Vector3.UP, yaw).scaled(Vector3(w, hm / 0.6, w))
		var tint := 0.92 + 0.16 * PlantGrowth.stand_hash(e, 11)
		return [_tide_leaned(e, pb, p, hm * 0.5, yaw, hm), Color(col.r * tint, col.g * tint, col.b * tint),
			Color(float(layer0), mode, 1.0, 0.0)]
	var hm0 := PlantGrowth.full_height(e)
	var pb0 := Basis(Vector3.UP, yaw).scaled(Vector3(sqrt(hm0 / 0.6), hm0 / 0.6, sqrt(hm0 / 0.6)))
	var picked := Gathering.plant_picked(e)
	if picked:   # picked: low and dull until it regrows
		pb0 = pb0.scaled(Vector3(0.8, 0.35, 0.8))
		col = col.lerp(Color(0.45, 0.4, 0.28), 0.5)
	return [Transform3D(pb0, p + Vector3(0, hm0 * (0.175 if picked else 0.5), 0)), col, tex_data("plant." + sp, 1)]


## How much of its full height a plant with one look at every stage (sphagnum's
## moss cushion) is drawn at now: low while picked,
## its near model and its far sprite alike. 1 for a species with stages, whose
## looks show their own height.
static func _one_look_height(e: Dictionary, hours: float) -> float:
	if GameData.plant(str(e.get("species", ""))).has("stages"):
		return 1.0
	return clampf(PlantGrowth.height(e, hours) / maxf(PlantGrowth.full_height(e), 0.01), 0.3, 1.0)


## How tall (metres) model `mp` stands drawn with transform xf: its mesh's
## top times the drawn height scale (1 m until the mesh is loaded).
func _model_top(mp: String, xf: Transform3D) -> float:
	var m: Mesh = null
	if mp.begins_with(VoxelItems.PATH):
		m = VoxelItems.mesh(mp.trim_prefix(VoxelItems.PATH))
	else:
		m = ModelMeshes.mesh(mp)
	var top := m.get_aabb().end.y if m != null else 1.0
	return maxf(top * xf.basis.get_scale().y, 0.01)


## A plant's transform with its foot at p and its middle `half` above it,
## seaweed tipped over so its top stays under the water (Sea.plant_reach).
func _tide_leaned(e: Dictionary, b: Basis, p: Vector3, half: float, yaw: float, height_m: float) -> Transform3D:
	if e.has("wall"):   # on the side of a boulder (a boulder reef)
		var wb := PlantPlacement.wall_basis(e)
		return Transform3D(wb * b, p + wb * Vector3(0, half, 0))
	if not Sea.tide_plant(e):
		return Transform3D(b, p + Vector3(0, half, 0))
	_tide_seen = true
	var lean := Sea.plant_lean(Sea.plant_reach(world, e), height_m)
	if lean <= 0.0:
		return Transform3D(b, p + Vector3(0, half, 0))
	return Transform3D(Sea.lean_basis(b, yaw, lean), p + Sea.lean_basis(Basis(), yaw, lean) * Vector3(0, half, 0))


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


## How far (radians) scatter entity `id`'s sprite or shape is turned.
static func scatter_yaw(id: int) -> float:
	return float(id * 2654435761 % 6283) / 1000.0


## Scatter instances ([Transform3D, colour, custom data]) by shape for these
## item and plant entities.
func _scatter_lists(scatter: Array) -> Dictionary:
	var lists := {}
	for shape in SCATTER_SHAPES:
		lists[shape] = []
	for e in scatter:
		var t: String = e["type"]
		var p: Vector3 = e["pos"]
		if t == "plant":
			var look := _looks.far(e)
			var key := String(look[1])
			if key != "":
				if not lists.has(key):
					lists[key] = []
				(lists[key] as Array).append(look[2])
			continue
		var yaw := scatter_yaw(int(e["id"]))
		# Something with an art-pack model is drawn as that near the camera
		# (_rebuild_models); its sprite or shape fades in where it ends.
		var pre := "" if _model_pair(e).is_empty() else FADE_PREFIX
		if _in_flight.has(int(e["id"])):
			continue   # a thrown spear still on its way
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
			"pot", "bowl", "jar", "lamp", "lid", "water_jar", "whorl", "loom_weight", "crucible", "brick":
				lift = 0.0
			"tube":
				basis = basis * Basis(Vector3.FORWARD, PI * 0.5)   # a tube hive lies on its side
				lift = 0.11
			"antler_pick", "stone_maul":
				basis = basis * Basis(Vector3.FORWARD, PI * 0.5)   # a tool lies on its side
				lift = 0.04
			"plank_sluice":
				lift = 0.0
			"copper_awl", "copper_blade", "copper_fishhook", "copper_axe", "copper_chisel", "copper_knife", "copper_hoe", "copper_pick", "copper_adze", "copper_tongs":
				basis = basis * Basis(Vector3.FORWARD, PI * 0.5)   # a tool lies on its side
				lift = 0.015
			"leather_bellows", "axe_mould", "chisel_mould", "knife_mould", "hoe_mould", "clay_mould", "copper_bead", "copper_hook_line", \
					"cast_axe_head", "cast_chisel", "cast_knife_blade", "cast_hoe_blade", "pick_mould", "adze_mould", "tong_jaws_mould", \
					"cast_pick_head", "cast_adze_head", "cast_tong_jaws", "furnace_lining", "tuyere", "furnace_shaft", "copper_cake", "tin_cake", "tin_piece":
				lift = 0.0
		if not lists.has(pre + shape):
			lists[pre + shape] = []
		lists[pre + shape].append([Transform3D(basis, p + Vector3(0, lift, 0)), item_color(e),
			tex_data("detail." + ground_detail(e["item"]), 2, 1.25), FloatingItems.wave_anchor(world, e)])
	return lists


## Art-pack models for the plants and ground items within MODEL_FAR_M of the
## camera, and every one the dithered hand-over could show before the camera
## next moves MODEL_REFOCUS_M: each carries its own band of distances
## (ModelFade.band) and the shaders show it by where the camera is now, as
## the tiles' sprites and shapes fade in beyond.
func _rebuild_models() -> void:
	_models_dirty = false
	var looks_t0 := Time.get_ticks_usec()
	var looks_budget := maxi(LOOKS_MIN_US, FrameBudget.take(MODEL_BUDGET_US)) if _streaming() else -1   # for plants not looked at yet, or not since the hour turned
	_looks_left.clear()
	var models := {}   # model path -> [Transform3D], or [[Transform3D, white, band]] (as _pack takes them) for plants and items
	if _focus.x != INF:
		var slack := MODEL_REFOCUS_M + MODEL_JITTER_M
		for e in entities.within_xz(_focus, MODEL_FAR_M + slack, SCATTER_TYPES):
			var p: Vector3 = e["pos"]
			if e["type"] == "plant":
				var look := _looks.near(int(e["id"]))
				if look.is_empty() or int(look[0]) != _looks.hour():
					if looks_budget < 0 or Time.get_ticks_usec() - looks_t0 < looks_budget:
						look = _looks.find_near(e)
					else:
						_looks_left.append(int(e["id"]))   # drawn as it was (or not yet), and found on the next frames
						if look.is_empty():
							continue
				_place_plant(e, look, p.distance_to(_focus), slack, models)
				continue
			var pair := _model_pair(e)
			if pair.is_empty() or _in_flight.has(int(e["id"])):
				continue
			var shown := model_paths_at(pair, p.distance_to(_focus), slack)
			if shown.is_empty():
				continue
			var xfs := _pile_xfs(e, pair)   # a pile is drawn growing
			var anchor := FloatingItems.wave_anchor(world, e)
			var look := MaterialLook.tint(e)   # green wood, wet clay
			for mp in shown:
				if not models.has(mp):
					models[mp] = []
				for xf in xfs:
					(models[mp] as Array).append([xf, look, model_band(pair, mp), anchor])
		if looks_budget >= 0:
			FrameBudget.spend(looks_t0)
		# Pack trees: every one the dithered hand-over could show before the
		# camera next moves MODEL_REFOCUS_M (the shaders pick by distance).
		for e in entities.within_xz(_focus, _tree_model_m + MODEL_REFOCUS_M, ["tree"]):
			var m := _tree_pack(e)
			if m.is_empty():
				continue
			var d := (e["pos"] as Vector3).distance_to(_focus)
			var xf := _tree_model_xf(e)
			var bases := _tree_paths_at(m, d, MODEL_REFOCUS_M, _tree_full_m, _tree_model_m)
			var light := str((m["far"] as Array)[0])
			if not bases.is_empty() and VoxelTrees.is_voxel(light) and not bases.has(light):
				bases.append(light)   # it throws the full model's shadow too
			for base in bases:
				var mp := _girth_path(e, m, base, xf)
				if not models.has(mp):
					models[mp] = []
				(models[mp] as Array).append(xf)
	for mp in _model_mmis:
		if not models.has(mp) and _model_mmis[mp] != null:
			(_model_mmis[mp] as MultiMeshInstance3D).multimesh.instance_count = 0
			if (_model_mmis[mp] as MultiMeshInstance3D).multimesh.use_custom_data:
				_model_nodes.place_cells(mp, _model_mmis[mp], [])
			else:
				_model_nodes.place(mp, _model_mmis[mp], [])
	# A model not drawn before has its mesh built first (a tree's trunk at a
	# new girth, a pack model's parts merged: up to ~80 ms for several in one
	# frame). While streaming, MODEL_BUDGET_US of them a frame (always one);
	# the rest follow on the next frames (the frame hitches pass, 2026-12-19).
	var t0 := Time.get_ticks_usec()
	var model_budget := FrameBudget.take(MODEL_BUDGET_US)   # from the frame's shared background budget
	var made := 0
	var making := 0   # only the making counts: placing a wood's trees again took the whole budget
	for mp in models:
		if not _model_mmis.has(mp):
			# A voxel tree's mesh is loaded already, and what is made here is
			# only the drawing's holder: all of them at once, or a wood walked
			# or jumped into filled up a tree a frame (Kyle, 2026-12-28).
			var ready := VoxelTrees.is_voxel(mp)
			if not ready and _streaming() and made > 0 and making >= model_budget:
				_models_dirty = true
				continue
			made += 0 if ready else 1
		var m0 := Time.get_ticks_usec()
		var mi := _model_mmi(mp)
		making += Time.get_ticks_usec() - m0
		if mi == null:
			continue
		var xs: Array = models[mp]
		# Drawn so each tree, or each 16 m square of plants and items, is
		# culled on its own (ModelNodes, question 3500); the model's own
		# MultiMesh holds its mesh and settings and draws nothing.
		mi.multimesh.instance_count = 0
		if mi.multimesh.use_custom_data:   # a plant or item: transform, white, band
			_model_nodes.place_cells(mp, mi, xs)
		else:
			_model_nodes.place(mp, mi, xs)
	if _focus.x != INF:
		_contact.place(world, entities, _focus, MODEL_REFOCUS_M)
	FrameBudget.spend(t0)
	_rebuild_near_trees()


## Find the looks the last _rebuild_models had no time for, a few a frame;
## the models are placed again once they are all in.
func _step_looks() -> void:
	var t0 := Time.get_ticks_usec()
	var budget := maxi(LOOKS_MIN_US, FrameBudget.take(MODEL_BUDGET_US))
	while not _looks_left.is_empty() and Time.get_ticks_usec() - t0 < budget:
		var e := entities.get_entity(_looks_left.pop_back())
		if not e.is_empty():
			_looks.find_near(e)
	FrameBudget.spend(t0)
	_models_dirty = _models_dirty or _looks_left.is_empty()


## Adds plant `e`, `d` metres from the focus, to `models` (_rebuild_models)
## by its kept look (PlantLooks.find_near).
func _place_plant(e: Dictionary, look: Array, d: float, slack: float, models: Dictionary) -> void:
	for part: Array in look[1]:
		if d < float(part[2]) - slack or d > float(part[3]) + slack:
			continue
		var mp: String = part[0]
		if look[2]:   # seaweed stands no higher than the water (SeaweedDroop)
			mp = _looks.drooped(e, part, snappedf(world.tide_m, 0.05) if world != null else 0.0)
		if not models.has(mp):
			models[mp] = []
		(models[mp] as Array).append(part[1])


## Where the near model of a plant or ground item `e` (its models `pair`)
## is drawn: turned by its id, a plant varied in size, an item laid flat
## when its model was made standing and drawn larger when small (GroundLook).
func _scatter_model_xf(e: Dictionary, pair: Array[String]) -> Transform3D:
	var p: Vector3 = e["pos"]
	var yaw := GroundLook.turn(int(e["id"]))
	if e.has("yaw"):   # set down on its spots: its long side the way it was set (GroundSpots)
		yaw = float(e["yaw"]) + (PI * 0.5 if _long_on_x(str(e.get("item", "")), pair) else 0.0)
	var ms := 1.0
	var hs := 1.0
	if e["type"] == "plant":
		ms = 0.92 + 0.16 * PlantGrowth.stand_hash(e, 9)
		hs = _one_look_height(e, clock.hours if clock != null else GameClock.START_HOUR)
	var b := Basis(Vector3.UP, yaw).scaled(Vector3(ms, ms * hs, ms))
	if e.has("wall"):
		b = PlantPlacement.wall_basis(e) * b
	var at := p
	if e["type"] == "item":
		var md := BlockTextures.model("item." + str(e.get("item", "")))
		var look := GroundLook.variant(ItemDefs.look_id(e), int(e.get("id", 0)))   # a flint nodule, an obsidian hand axe (StoneLooks); a cobble's egg twin
		var vlie := VoxelItems.lie(look) if pair[0].begins_with(VoxelItems.PATH) else -1.0
		# Small things are drawn larger on the ground (GroundLook).
		var gs := _ground_scale(pair[0])
		b = b.scaled(Vector3(gs, gs, gs))
		if VoxelItems.has_model(look) and not VoxelItems.is_voxelized(look):
			pass   # a voxel box model is built lying down already
		elif md.has("lie"):   # made standing: laid flat on the ground
			b = b * Basis(Vector3.RIGHT, PI * 0.5)
			at.y += float(md["lie"]) * gs
		elif vlie >= 0.0:   # a voxelized pack tool, laid flat the same way
			b = b * Basis(Vector3.RIGHT, PI * 0.5)
			at.y += vlie * gs
	return Transform3D(b, at)


## How much larger the ground item drawn with near model `mp` is shown
## (GroundLook.scale_for its longest side). A pack model whose mesh isn't
## built yet counts as life size until it is (the models are rebuilt then).
func _ground_scale(mp: String) -> float:
	if _ground_scales.has(mp):
		return _ground_scales[mp]
	if not _model_known(mp):
		_models_dirty = true
		return 1.0
	_ground_scales[mp] = GroundLook.scale_for(GroundLook.longest_of(_model_mesh(mp)))
	return _ground_scales[mp]


## True once the mesh of near model `mp` can be read (a pack model's after
## it is first built).
func _model_known(mp: String) -> bool:
	return mp.begins_with(VesselModels.PATH) or mp.begins_with(VoxelItems.PATH) or _model_mmis.has(mp)


## The mesh of near model `mp` (null when not built yet or none).
func _model_mesh(mp: String) -> Mesh:
	if mp.begins_with(VesselModels.PATH):
		return VesselModels.mesh(mp.trim_prefix(VesselModels.PATH))
	if mp.begins_with(VoxelItems.PATH):
		return VoxelItems.mesh(mp.trim_prefix(VoxelItems.PATH))
	if _model_mmis.has(mp) and _model_mmis[mp] != null:
		return (_model_mmis[mp] as MultiMeshInstance3D).multimesh.mesh
	return null


## True when `item` (near models `pair`), as laid on the ground at yaw 0,
## is longer across x than z (so a thing set down is turned to lie along
## its spots).
func _long_on_x(item: String, pair: Array[String]) -> bool:
	if not _long_x.has(item):
		var m := _model_mesh(pair[0])
		if m == null:
			_models_dirty = true
			return false
		var b := _scatter_model_xf({"type": "item", "item": item, "id": 0, "pos": Vector3.ZERO}, pair) * m.get_aabb()
		_long_x[item] = b.size.x > b.size.z + 0.001
	return _long_x[item]


## Where each thing of ground item `e`'s stack is drawn: one model for one,
## a pile for more (Block, 2026-12-20, "piles grow"). Laid in rows across
## the spots it takes (GroundSpots.extent), at least 2 a row where the thing
## is smaller than its spots (so they overlap a little, like a heap), each
## layer above one smaller; at most PILE_LAYERS layers and
## GroundSpots.max_shown things.
func _pile_xfs(e: Dictionary, pair: Array[String]) -> Array[Transform3D]:
	var one := _scatter_model_xf(e, pair)
	var out: Array[Transform3D] = [one]
	var n := mini(int(e.get("count", 1)), GroundSpots.max_shown())
	var m := _model_mesh(pair[0])
	if n <= 1 or m == null:
		return out
	var b := Transform3D(one.basis, Vector3.ZERO) * m.get_aabb()
	var size := Vector3(maxf(b.size.x, 0.02), maxf(b.size.y, 0.01), maxf(b.size.z, 0.02))
	var area := GroundSpots.extent(e)
	# Models a row holds, a little overlapped (a heap, not a shelf).
	var grid := GroundSpots.pile_grid(size, area)
	var cols := grid.x
	var rows := grid.y
	var step := Vector2(minf(area.x / cols, size.x * 0.85), minf(area.y / rows, size.z * 0.85))
	out.clear()
	var layer := 0
	var seed := int(e["id"]) * 2654435761
	while out.size() < n and layer < PILE_LAYERS:
		var lc := maxi(1, cols - layer)
		var lr := maxi(1, rows - layer)
		for r in lr:
			for c in lc:
				if out.size() >= n:
					break
				var k := out.size()
				var off := Vector3((c - (lc - 1) * 0.5) * step.x, layer * size.y * GroundSpots.PILE_RISE, (r - (lr - 1) * 0.5) * step.y)
				var turn := (float((seed + k * 7919) % 1000) / 1000.0 - 0.5) * 0.2   # a little untidy
				var bas := Basis(Vector3.UP, turn) * one.basis
				out.append(Transform3D(bas, one.origin + off))
		layer += 1
	return out


## The near model of ground item `e` and where each of its stack is drawn, for
## the start step's outline (StepGuide): [mesh, [Transform3D]], or [] when it
## has none built. Reads only.
func drawn_model(e: Dictionary) -> Array:
	var pair := _model_pair(e)
	if pair.is_empty():
		return []
	var m := _model_mesh(pair[0])
	return [] if m == null else [m, _pile_xfs(e, pair)]


## The art-pack model to draw a plant or ground item with ("" = its sprite
## or shape): only near the camera, full detail closest, lighter further.
## Where the two hand over, both are drawn (model_paths_at).
func _model_path(e: Dictionary, p: Vector3) -> String:
	if _focus.x == INF:
		return ""
	var d := p.distance_to(_focus)
	if d > MODEL_FAR_M:
		return ""
	var pair := _model_pair(e)
	if pair.is_empty():
		return ""
	return pair[0] if d <= MODEL_NEAR_M else pair[1]


## The art-pack models of a plant or ground item, whatever its distance:
## [full detail, lighter] (the same file twice when it has one), or [] when
## it is only ever its sprite or shape.
func _model_pair(e: Dictionary) -> Array[String]:
	var none: Array[String] = []
	var m: Dictionary
	var v := 0
	if e["type"] == "plant":
		var sp := str(e.get("species", ""))
		if not _species_modelled(sp):
			return none   # most species: a sprite at every stage
		var hours := clock.hours if clock != null else GameClock.START_HOUR
		m = BlockTextures.model("plant.%s_%s" % [sp, PlantGrowth.stage(e, hours)])
		if m.is_empty():
			return none
		v = PlantGrowth.variant(e, (m["near"] as Array).size())
	else:
		var item := GroundLook.variant(ItemDefs.look_id(e), int(e.get("id", 0)))   # its stone's own look (by_material, StoneLooks), a cobble's egg twin
		if _item_pairs.has(item):
			return _item_pairs[item]
		var one := ""
		if VesselModels.has_model(item):
			one = VesselModels.PATH + item   # built in code, one mesh
		elif VoxelItems.has_model(item):
			one = VoxelItems.PATH + item   # the box model of its voxel icon
		elif VoxelItems.item_scene(item) != "":
			one = VoxelItems.PATH + VoxelItems.item_scene(item)   # a hauler, as set down
		var found: Array[String] = []
		if one != "":
			found = [one, one]
		else:
			m = BlockTextures.model("item." + StoneLooks.split(item)[0])
			if not m.is_empty():
				found = [str((m["near"] as Array)[0]), str((m["far"] as Array)[0])]
		_item_pairs[item] = found
		return found
	var near: Array = m["near"]
	var far: Array = m["far"]
	var pair: Array[String] = [str(near[mini(v, near.size() - 1)]), str(far[mini(v, far.size() - 1)])]
	return pair


## The heading of boat `e` (id `id`) as the local player steering it has it
## this frame, or null when they aren't its steerer (Canoes; Kyle, 2026-12-26).
func _own_boat_heading(e: Dictionary, id: int) -> Variant:
	if focus_node == null or not is_instance_valid(focus_node):
		return null
	var bid: Variant = focus_node.get("_boat_id")
	var pid: Variant = focus_node.get("player_id")
	if not (bid is int and pid is int) or int(bid) != id or not Canoes.steers(e, int(pid)):
		return null
	return focus_node.get("_boat_heading")

## True when any growth stage of a plant species has an art-pack model.
func _species_modelled(sp: String) -> bool:
	if not _modelled.has(sp):
		var any := false
		for key in BlockTextures.model_keys():
			any = any or String(key).begins_with("plant.%s_" % sp)
		_modelled[sp] = any
	return _modelled[sp]


## Which of a plant's or item's models (`pair` from _model_pair) may show at
## distance d, give or take slack metres: the full one up to MODEL_NEAR_M,
## the lighter one from where it fades in to MODEL_FAR_M, where the sprite
## or shape takes over.
static func model_paths_at(pair: Array[String], d: float, slack: float) -> Array[String]:
	var out: Array[String] = []
	if d > MODEL_FAR_M + slack:
		return out
	if pair[0] == pair[1]:
		out.append(pair[0])
		return out
	if d <= MODEL_NEAR_M + slack:
		out.append(pair[0])
	if d >= MODEL_NEAR_M - MODEL_NEAR_FADE_M - slack:
		out.append(pair[1])
	return out


## The band of distances model `mp` of `pair` is shown over, as its
## instance's custom data (ModelFade.band).
static func model_band(pair: Array[String], mp: String) -> Color:
	var far_out := Vector2(MODEL_FAR_M - MODEL_FADE_M, MODEL_FAR_M)
	var near_swap := Vector2(MODEL_NEAR_M - MODEL_NEAR_FADE_M, MODEL_NEAR_M)
	if pair[0] == pair[1]:
		return ModelFade.band(ModelFade.NO_FADE_IN, far_out)
	if mp == pair[0]:
		return ModelFade.band(ModelFade.NO_FADE_IN, near_swap)
	return ModelFade.band(near_swap, far_out)


## Block's pack tree model for a standing tree (`tree.<species>` in
## data/textures.json "models": near and far lists and its baked far view,
## "impostor"), or {} when it is built by TreeModels: species without a pack
## or without a far view. A wild bee tree is a pack tree too: BeeNestViews
## draws its nest on the trunk (Kyle's honeycomb plan, 2026-12-21). Not by
## distance: a pack tree is the same tree at any range (Block: trees
## shouldn't change as you get closer).
func _tree_pack(e: Dictionary) -> Dictionary:
	return TreeBark.pack(e)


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
	var list: Array = m["near"] if d <= _tree_full_m else m["far"]
	return _girth_path(e, m, str(list[0]), _tree_model_xf(e))


## A pack model path for this tree's own trunk thickness: the model's copy
## widened or slimmed toward its radius (TreeGirth; Kyle chose oak and
## birch trunks that follow the trunk size, 2026-12-18).
func _girth_path(e: Dictionary, m: Dictionary, base: String, xf: Transform3D) -> String:
	return TreeGirth.path_for(base, str((m["near"] as Array)[0]), m.get("girth", []), float(e.get("radius", 0.3)), xf.basis.get_scale().y)


## The pack model files that may show a tree at distance d, give or take
## slack metres: the full one up to `full_m`, the lighter one from where
## it fades in to `far_m` (the far view takes over there).
static func _tree_paths_at(m: Dictionary, d: float, slack: float, full_m := TREE_NEAR_M, far_m := TREE_MODEL_M) -> Array[String]:
	var out: Array[String] = []
	var near := str((m["near"] as Array)[0])
	var far := str((m["far"] as Array)[0])
	if d <= full_m + slack:
		out.append(near)
	if far != near and d >= full_m - 2.0 * TREE_NEAR_FADE_M - slack and d <= far_m + slack:
		out.append(far)
	elif far == near and d <= far_m + slack and not out.has(near):
		out.append(near)
	return out


## Where a pack tree stands: scaled to the tree's height (by the full model,
## so the lighter one and the far view match it exactly), turned by its id
## (so the one shape doesn't repeat the same way round) and leaned by its
## recorded lean, like the built trees.
func _tree_model_xf(e: Dictionary, _mp: String = "") -> Transform3D:
	return TreeBark.model_xf(e)


## Load every art-pack model the world draws (trees, plants, ground items)
## now, behind the loading screen: loaded the first time one came near the
## camera, each held that frame for 50-150 ms.
static func prewarm_models() -> void:
	ModelCache.begin_batch()
	var cached_girth := ModelCache.load_tree_girth()
	if not Engine.has_meta(TreeGirth.POS_META):
		Engine.set_meta(TreeGirth.POS_META, {})
	var pos_cache: Dictionary = Engine.get_meta(TreeGirth.POS_META)
	var new_girth := {}
	var keys: Array = BlockTextures.model_keys()
	for i in keys.size():
		var k := String(keys[i])
		LoadProgress.at(0.5 * i / keys.size())
		if not (k.begins_with("tree.") or k.begins_with("plant.") or k.begins_with("item.")):
			continue
		if k.begins_with("item.") and VoxelItems.has_model(k.trim_prefix("item.")):
			continue   # drawn as its voxel model; the pack file is never loaded
		if k.begins_with("tree.") and not k.contains("~") and not BlockTextures.model(k + "~0").is_empty():
			continue   # drawn as its voxel trees; the older model is never loaded
		if k.begins_with("tree.") and k.contains("~") and not VoxelTrees.drawn(k):
			continue   # drawn as its card trees
		var m := BlockTextures.model(k)
		for list in [m.get("near", []), m.get("far", [])]:
			for p in list:
				if String(p).begins_with(VoxelItems.PATH):
					continue   # voxel models are built below
				if k.begins_with("tree."):
					var merged_mesh := ModelMeshes.merged(str(p))
					var sfc := merged_mesh.get_surface_count() if merged_mesh != null else 0
					for gp in ([] if VoxelTrees.is_voxel(str(p)) else TreeGirth.all_paths(str(p), m.get("girth", []))):
						LoadProgress.at(0.0)
						if not pos_cache.has(gp) and cached_girth.has(gp):
							var saved_pts: Variant = cached_girth[gp]
							if saved_pts is Array and (saved_pts as Array).size() == sfc and _valid_packed_vec3_list(saved_pts as Array):
								var typed: Array[PackedVector3Array] = []
								typed.assign(saved_pts as Array)
								pos_cache[gp] = typed
						var pts := TreeGirth.positions(gp)   # every trunk thickness's points, for the cut and the fall
						if not cached_girth.has(gp) and not pts.is_empty():
							var plain: Array = []
							for pv in pts:
								plain.append(pv)
							new_girth[gp] = plain
					if str(p) == str((m["near"] as Array)[0]):
						TreeBark.profile(str(p))   # the trunk's measure, for sap taps (question 1030)
				else:
					ModelMeshes.mesh(str(p))
	ModelCache.store_tree_girth(new_girth)
	VoxelItems.prewarm(VoxelItems.ids(), 0.5, 0.9)   # the voxel ground items, built from boxes on every thread (or read from ModelCache)
	ModelCache.end_batch()
	SeaModels.prewarm()   # the sea animals' voxel models, read from their files
	TrapVoxels.prewarm()   # set traps, built from voxel cubes (question 961)
	for v in Systems.view_scripts():
		LoadProgress.at(0.9)
		v.prewarm()   # registered systems' parts (mills, shafts, machines), built from voxel cubes
	AimShapes.prewarm()   # every animal's hit shape
	VoxelTrees.prewarm()   # the far pictures of the voxel trees
	FireModels.prewarm()   # the campfire's stages and its flame, smoke and spark pictures (the bug hunt, 2026-12-24)


static func _valid_packed_vec3_list(arr: Array) -> bool:
	for elem in arr:
		if not (elem is PackedVector3Array):
			return false
	return true


## The far views of a tile's pack trees: one MultiMesh of quads per species
## (key IMPOSTOR_PREFIX + species), placed like the pack model would be.
func _set_impostors(k: Vector2i, imps: Dictionary) -> void:
	for key in _batches.parts_of(k):
		if String(key).begins_with(IMPOSTOR_PREFIX) and not imps.has(String(key).trim_prefix(IMPOSTOR_PREFIX)):
			_batches.set_part(k, key, PackedFloat32Array())
	for sp in imps:
		var key: String = IMPOSTOR_PREFIX + String(sp)
		var list: Array = imps[sp]
		var look := _impostor_look(String(sp))
		if look.is_empty():
			continue
		if not _batches.looks.has(key):
			_batches.looks[key] = {"mesh": look["mesh"], "material": look["material"], "stride": 12,
				"shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF}
		var built: bool = String(sp).contains("#")
		var baked_h := float(look.get("h", 10.0))
		var buf := PackedFloat32Array()
		buf.resize(list.size() * 12)
		var i := 0
		for e in list:
			var t: Transform3D = _far_tree_xf(e, baked_h) if built else _tree_model_xf(e)
			var b := t.basis
			buf[i] = b.x.x; buf[i + 1] = b.y.x; buf[i + 2] = b.z.x; buf[i + 3] = t.origin.x
			buf[i + 4] = b.x.y; buf[i + 5] = b.y.y; buf[i + 6] = b.z.y; buf[i + 7] = t.origin.y
			buf[i + 8] = b.x.z; buf[i + 9] = b.y.z; buf[i + 10] = b.z.z; buf[i + 11] = t.origin.z
			i += 12
		_batches.set_part(k, key, buf)


## A pack species' far view: a unit quad (UV 0..1; the shader turns and sizes
## it) with an AABB round the whole tree, and its material. Cached per species.
func _impostor_look(sp: String) -> Dictionary:
	if _impostors.has(sp):
		return _impostors[sp]
	# "pine#1" is the second baked far view of the built pine; "pine~1" (a
	# voxel tree) or a bare species is a pack tree's (its model's "impostor").
	var species := sp.get_slice("#", 0).get_slice("~", 0)
	var built := sp.contains("#")
	var imp := {}
	if built:
		var views := BlockTextures.far_trees(species)
		var vi := int(sp.get_slice("#", 1))
		if vi < views.size():
			imp = views[vi]
	else:
		var m := BlockTextures.model("tree." + sp)
		if m.has("impostor"):
			imp = m["impostor"]
	var look := {}
	if not imp.is_empty():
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
		mat.set_shader_parameter("scissor", float(imp.get("scissor", 0.5)))
		var leaves := SeasonLook.leaf_params(species)
		if not leaves.is_empty():
			mat.set_shader_parameter("deciduous", true)
			mat.set_shader_parameter("autumn_col", leaves["autumn_col"])
			mat.set_shader_parameter("leaf_turn", leaves["turn"])
			mat.set_shader_parameter("spring_lift", SeasonLook.model_lift())
			if imp.has("bare"):
				mat.set_shader_parameter("bare_tex", load(String(imp["bare"])))
				mat.set_shader_parameter("has_bare", true)
		if built:
			mat.set_shader_parameter("fade_in", Vector2(_built_near_m - built_fade(_built_near_m), _built_near_m))
			# A built tree's crown takes the leaf cards' spring lift, not the
			# pack models': with the pack models' its far view was far darker
			# than its near parts in spring, and the hand-over dither showed
			# as bright dots across every crown in it (Block, 2026-12-26).
			mat.set_shader_parameter("spring_lift", SeasonLook.card_lift())
		else:
			mat.set_shader_parameter("fade_in", _tree_far_in())
			if sp.contains("~"):   # a voxel tree's shape
				# The voxel model's own light: matt, bending in the wind, and as
				# bright as its cells (data/voxel_trees.json "far_shade").
				mat.set_shader_parameter("specular_v", 0.1)
				mat.set_shader_parameter("sway", 1.0)
				mat.set_shader_parameter("shade", VoxelTrees.far_shade(sp))
		look = {"mesh": mesh, "material": mat, "h": float(imp.get("h", 10.0))}
	_impostors[sp] = look
	return look


## The baked far views a built tree may take (data/far_art.json), [] while it
## is drawn from its parts at every distance: no camera yet (tests, loading),
## a species without far views, or a pack tree.
func _far_variants(e: Dictionary) -> Array:
	if not _built_far or not _tree_pack(e).is_empty():
		return []
	return BlockTextures.far_trees(str(e.get("species", "")))


## Which of a species' baked far views a tree takes (by its id).
static func _far_pick(e: Dictionary, n: int) -> int:
	return posmod(int(e["id"]) * 7 + 3, n)


## Where a built tree's far view stands: the quad (baked at height baked_h)
## scaled to the tree's height and leaned by its recorded lean, like its parts.
func _far_tree_xf(e: Dictionary, baked_h: float) -> Transform3D:
	var sc := float(e["height"]) / maxf(baked_h, 0.1)
	var lean := deg_to_rad(float(e.get("lean", 0.0)))
	var ld := float(e.get("lean_dir", 0.0))
	var tilt := Basis.IDENTITY
	if lean > 0.0:
		tilt = Basis(Vector3.UP.cross(Vector3(cos(ld), 0, sin(ld))).normalized(), lean)
	return Transform3D(tilt * Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), e["pos"])


## The built trees within _built_near_m of the camera, drawn from their parts
## (one MultiMesh per part kind, fading out toward _built_near_m where their
## far view fades in). Shapes not built before are built first, nearest
## first, BUILT_BUDGET_US a frame while streaming (the nearest always): trees
## up to BUILT_WARM_M further out are built ahead of the camera, so they are
## ready when it comes near.
func _rebuild_near_trees() -> void:
	if not _built_far or _focus.x == INF:
		return
	var seen_r := _built_near_m + MODEL_REFOCUS_M + MODEL_JITTER_M
	var t0 := Time.get_ticks_usec()
	var budget := FrameBudget.take(BUILT_BUDGET_US)   # from the frame's shared background budget
	var streaming := _streaming()
	var packs: Array = []   # the packed parts of each tree to draw
	var warm: Array = []   # [distance, tree] not drawn yet, to be built ahead
	var pending := false
	var made := 0
	for e in entities.within_xz(_focus, _built_near_m + BUILT_WARM_M, ["tree"]):
		if not _tree_pack(e).is_empty() or BlockTextures.far_trees(str(e.get("species", ""))).is_empty():
			continue
		var d := (e["pos"] as Vector3).distance_to(_focus)
		var cached: Array = _tree_cache.get(int(e["id"]), [])
		var ready := not cached.is_empty() and String(cached[0]) == _tree_sig(e)
		if d > seen_r:
			if not ready:
				warm.append([d, e])
			continue
		if not ready:
			if streaming and made > 0 and Time.get_ticks_usec() - t0 >= budget:
				pending = true
				continue
			made += 1
		packs.append(_tree_packed(e))
	warm.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# The trees ahead of the camera are built as the budget allows, nearest
	# first, and the rest follow on later frames (`_step_warm_trees`) without
	# finding every model and tree around the camera again, which this used
	# to ask for each frame while any were left (about 10 ms a frame, for as
	# long as a few thousand took; question 1614).
	# The nearest one is always built, as `_step_warm_trees` does, so each
	# call moves on however long finding the trees took.
	_warm_left.clear()
	var warmed := 0
	for w in warm:
		if streaming and (not _warm_left.is_empty() or (warmed > 0 and Time.get_ticks_usec() - t0 >= budget)):
			_warm_left.append(int((w[1] as Dictionary)["id"]))
			continue
		_tree_packed(w[1])
		warmed += 1
	FrameBudget.spend(t0)
	if pending:
		_models_dirty = true
	for key in TREE_PARTS:
		var buf := PackedFloat32Array()
		for pk in packs:
			buf.append_array((pk as Dictionary)[key])
		var mi: MultiMeshInstance3D = _near_trees.get(key)
		if buf.is_empty():
			if mi != null:
				mi.multimesh.instance_count = 0
			continue
		if mi == null:
			mi = _mmi(_part_mesh[key])
			mi.material_override = _tree_near_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_near_trees[key] = mi
		mi.multimesh.instance_count = buf.size() / 20
		mi.multimesh.buffer = buf


## Build the shapes of the next built trees left ahead of the camera
## (`_warm_left`), BUILT_BUDGET_US of the frame's background budget at most
## and always one.
func _step_warm_trees() -> void:
	var t0 := Time.get_ticks_usec()
	var budget := FrameBudget.take(BUILT_BUDGET_US)
	var i := 0
	while i < _warm_left.size():
		var e := entities.get_entity(int(_warm_left[i]))
		i += 1
		if not e.is_empty() and e["type"] == "tree":
			_tree_packed(e)
		if Time.get_ticks_usec() - t0 >= budget:
			break
	_warm_left = _warm_left.slice(i)
	FrameBudget.spend(t0)


## A pack tree model as drawn standing: the merged model with its materials
## swapped for pack_tree.gdshader ones that fade it in and out by distance
## (the full model out toward TREE_NEAR_M, the lighter one in there and out
## toward TREE_MODEL_M). The merged mesh itself stays as it is for felling.
## Every trunk step of a model shares this one mesh: the shader pushes the
## trunk by the drawing's `girth_k` (TreeGirth; the video memory pass).
func _faded_tree_mesh(path: String) -> Mesh:
	path = TreeGirth.base_of(path)
	if _tree_meshes.has(path):
		return _tree_meshes[path]
	var src := ModelMeshes.merged(path)
	if src == null or VoxelTrees.is_voxel(path):   # a voxel tree's own materials fade
		_tree_meshes[path] = src
		_set_tree_fades(path, src)
		return src
	var girth_params := {}
	for sp in ["birch", "oak", "elm", "pine", "spruce", "yew"]:
		var gm := BlockTextures.model("tree." + sp)
		if not gm.is_empty() and (gm.get("girth", []) as Array).size() >= 2 \
				and ((gm["near"] as Array).has(path) or (gm["far"] as Array).has(path)):
			girth_params = TreeGirth.shader_params(path, gm["girth"])
	var leaves := {}
	for sp in ["birch", "oak", "elm"]:
		if path.contains(sp):
			leaves = SeasonLook.leaf_params(sp)
	var out := ArrayMesh.new()
	var shader: Shader = load("res://scripts/entities/pack_tree.gdshader")
	for s in src.get_surface_count():
		# A voxel tree's packed points stay packed (VoxelItems.PACKED).
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s), [], {}, src.surface_get_format(s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		var bm := src.surface_get_material(s) as BaseMaterial3D
		if bm != null:
			mat.set_shader_parameter("albedo_tex", bm.albedo_texture)
			mat.set_shader_parameter("has_tex", bm.albedo_texture != null)
			mat.set_shader_parameter("albedo_color", bm.albedo_color)
			mat.set_shader_parameter("scissor", bm.alpha_scissor_threshold if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.5)
			mat.set_shader_parameter("roughness_v", bm.roughness)
			# Leaves follow the season (question 202): the model's leaf texture.
			# A voxel tree's cells carry their colours (question 702); its
			# leaf part's material is named "leaf".
			mat.set_shader_parameter("use_vcol", bm.vertex_color_use_as_albedo)
			var leaf_part := bm.resource_name == "leaf" or (bm.albedo_texture != null and bm.albedo_texture.resource_path.contains("_leaf"))
			if not leaves.is_empty() and leaf_part:
				mat.set_shader_parameter("leafy", true)
				mat.set_shader_parameter("autumn_col", leaves["autumn_col"])
				mat.set_shader_parameter("leaf_turn", leaves["turn"])
				mat.set_shader_parameter("spring_lift", SeasonLook.model_lift())
		for k in girth_params:
			mat.set_shader_parameter(k, girth_params[k])
		out.surface_set_material(s, mat)
	_tree_meshes[path] = out
	_set_tree_fades(path, out)
	return out


## The span the tree models fade out over, at the far view.
func _tree_far_fade() -> Vector2:
	return Vector2(_tree_model_m - minf(TREE_FADE_M, _tree_model_m * 0.25), _tree_model_m)


## The span the far views fade in over: just before the models fade out, so
## the far view is whole behind a model that is going.
func _tree_far_in() -> Vector2:
	var out := _tree_far_fade()
	return Vector2(out.x - minf(TREE_FAR_IN_M, out.x * 0.25), out.x)


## Sets the distances the tree model at `path` is shown between: a full model
## out toward _tree_full_m, a lighter one in there and out into the far view.
func _set_tree_fades(path: String, mesh: Mesh) -> void:
	if mesh == null:
		return
	var is_near := false
	var is_far := false
	if VoxelTrees.is_voxel(path):
		is_far = bool(VoxelTrees.info(path).get("far", false))
		is_near = not is_far
	else:
		for sp in ["birch", "oak", "elm", "pine", "spruce", "yew"]:
			var m := BlockTextures.model("tree." + sp)
			if not m.is_empty():
				is_near = is_near or (m["near"] as Array).has(path)
				is_far = is_far or (m["far"] as Array).has(path)
	var full_out := Vector2(_tree_full_m - TREE_NEAR_FADE_M, _tree_full_m)
	var light_in := Vector2(full_out.x - TREE_NEAR_FADE_M, full_out.x)
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s) as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("fade_in", light_in if is_far and not is_near else Vector2(-2.0, -1.0))
			mat.set_shader_parameter("fade_out", full_out if is_near and not is_far else _tree_far_fade())


## True for a standing tree model's path: a pack .glb under trees/ or a voxel
## tree ("voxel:tree.<species>", question 702), girth copies included.
static func is_tree_path(path: String) -> bool:
	return path.contains("/trees/") or path.begins_with(VoxelItems.PATH + "tree.")


## A voxel tree close by leaves its shadow to its lighter copy, which has about
## a quarter of the triangles (voxel_tree.gdshaderinc; every other model throws
## its own).
static func _tree_throws_shadow(path: String) -> bool:
	return not VoxelTrees.is_voxel(path) or bool(VoxelTrees.info(path).get("far", false))


func _model_mmi(path: String) -> MultiMeshInstance3D:
	if _model_mmis.has(path):
		return _model_mmis[path]
	var dp := SeaweedDroop.split(path)   # seaweed drooped on the bed: its own model, bent
	var src: String = dp[0]
	var is_tree := is_tree_path(src)
	var mesh := _faded_tree_mesh(src) if is_tree else ModelMeshes.mesh(src)
	if src.begins_with(VesselModels.PATH):
		mesh = VesselModels.mesh(src.trim_prefix(VesselModels.PATH))
	elif src.begins_with(VoxelItems.PATH) and not is_tree:
		mesh = VoxelItems.mesh(src.trim_prefix(VoxelItems.PATH))
	if mesh == null:
		_model_mmis[path] = null
		return null
	if int(dp[1]) >= 0:
		mesh = SeaweedDroop.droop(mesh, SeaweedDroop.share_of(int(dp[1])))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if not is_tree:
		# A plant or item: each instance carries its band of distances.
		# (With custom data and no colours a model's vertex colour comes out
		# black, so the instances carry white.)
		mesh = ModelFade.mesh(mesh, _plain_fade)
		mm.use_custom_data = true
		mm.use_colors = true
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows and (_tree_throws_shadow(path) if is_tree else not path.contains("_lod1")) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := TreeGirth.parts_of(path)
	if is_tree and not g.is_empty():
		mi.set_instance_shader_parameter("girth_k", g[0])   # this trunk step, on the model's shared mesh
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
	if mat in ["chert", "granite", "limestone", "stone", "flint", "quartzite", "quartz", "basalt", "obsidian"]:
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
		BlockTextures.bind_entity_pages(w, BlockTextures.entity_pages_of(_material))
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
	var bm := ItemDefs.by_material(st)
	if bm.has("color"):   # a knapping stone of flint, quartz, obsidian...
		var bc: Array = bm["color"]
		return Color(float(bc[0]), float(bc[1]), float(bc[2]))
	if d.has("look") and d["look"].has("color"):
		var c: Array = d["look"]["color"]
		var col := Color(float(c[0]), float(c[1]), float(c[2]))
		var parts: Array = st.get("state", {}).get("parts", [])
		if not parts.is_empty() and parts[0]["condition"] in ["green", "fresh"]:
			col = col.lerp(Color(0.45, 0.55, 0.25), 0.35)
		elif not parts.is_empty() and parts[0]["condition"] == "punky":
			col = col.darkened(0.3)
		if d.has("greenware"):
			var wet_clay := MaterialLook.tint(st)   # wet clay is darker; it dries to pale buff
			col *= Color(wet_clay.r, wet_clay.g, wet_clay.b)
		return col
	if not st.get("state", {}).get("parts", []).is_empty():
		return ItemSlot._part_color(st, 0)
	return ItemDefs.color(st.get("item", ""))


## Graphics "Bloom and heat shimmer": the heat haze over hot fires
## (FireMeshes._shimmer; question 3740). Off on Low, which has no bloom.
func set_heat_shimmer(on: bool) -> void:
	heat_shimmer = on
	for n in get_tree().get_nodes_in_group(SHIMMER_GROUP):
		(n as Node3D).visible = on


## Graphics "Firelight shadows": burning fires cast shadows (WorldLighting).
func set_light_shadows(on: bool) -> void:
	light_shadows = on
	for l in get_tree().get_nodes_in_group(FIRELIGHT_GROUP):
		(l as OmniLight3D).shadow_enabled = on


func set_shadows(on: bool) -> void:
	shadows = on
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for key in _batches.looks:   # tree parts and far views cast shadows, the scatter never
		if TREE_PARTS.has(key) or String(key).begins_with(IMPOSTOR_PREFIX):
			_batches.set_shadow(key, mode)
	for mi in _near_trees.values():
		(mi as MultiMeshInstance3D).cast_shadow = mode
	for mp in _model_mmis:   # pack trees follow the setting (the other models keep theirs)
		if _model_mmis[mp] != null and is_tree_path(String(mp)) and _tree_throws_shadow(String(mp)):
			(_model_mmis[mp] as MultiMeshInstance3D).cast_shadow = mode
			_model_nodes.set_shadow(mp, mode)


func _on_added(id: int, animate: bool) -> void:
	var e := entities.get_entity(id)
	if e["type"] == "tree" or e["type"] in SCATTER_TYPES:
		_index(id, e)
		if e["type"] == "tree" and int(e.get("chops", 0)) > 0:
			_update_cuts(id, e)
	elif FarNodes.streams(e) and not _node_in_range(e["pos"]):
		_far.park(id, tile_of(e["pos"]))
	else:
		_spawn_node(e, animate)


## Keep a thrown item's entity undrawn while it is seen flying there
## (ThrownViews), and draw it again when it lands.
func set_in_flight(id: int, on: bool) -> void:
	if on == _in_flight.has(id):
		return
	if on:
		_in_flight[id] = true
	else:
		_in_flight.erase(id)
	if _id_tile.has(id):
		_dirty_tiles[_id_tile[id]] = true
	_models_dirty = true


func _on_removed(id: int) -> void:
	if _far.unpark(id):
		return
	_animals.erase(id)
	for v in _sys_views.values():
		v.forget(id)
	_bloods.erase(id)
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
	elif _log_batches.has(id):
		_log_batches.remove(id)
	else:
		_unindex(id)


func _on_changed(id: int) -> void:
	var e := entities.get_entity(id)
	if e.is_empty():
		return
	if _far.unpark(id):
		_on_added(id, false)   # parked far away: made now if it came into range
		return
	if e["type"] in SCATTER_TYPES or e["type"] == "tree":
		_looks.stale(id)
		_index(id, e)
		if e["type"] == "tree" and int(e.get("chops", 0)) > 0:
			_chopping[id] = e.duplicate(true)
			_update_cuts(id, e)
	elif e["type"] == "animal":
		if _nodes.has(id) and str(_nodes[id].get_meta("look", "")) != AnimalModels.look_key(e):
			_nodes[id].queue_free()   # grown up, or a halter or yoke put on or taken off
			_nodes.erase(id)
			_spawn_node(e, false)
	elif _nodes.has(id) and Haulers.is_hauler(e) and _hauler_look.get(id, -1) == HaulerMeshes._hauler_state(self, e):
		return   # a dragged hauler only moved: _process eases it along
	elif _nodes.has(id) and Systems.restyle(self, e):
		return   # a registered system's power or facing changed: only its speed and swing do (a mill, a machine)
	elif e["type"] == "log" and _log_batches.has(id):
		_spawn_node(e, false)   # joins its block again (or draws on its own if it can't)
	elif _nodes.has(id) and (e["type"] in ["log", "workpiece", "fire", "woodpile", "vessel", "rack", "mortar", "storage", "carcass", "trap", "beehive"] or Systems.flag(e["type"], "redraw")):
		_nodes[id].queue_free()
		_nodes.erase(id)
		_spawn_node(e, false)


func _on_reset() -> void:
	for n in _nodes.values():
		n.queue_free()
	_nodes.clear()
	_log_batches.clear()
	_far.clear()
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
	_bloods.clear()
	_hauler_look.clear()
	for v in _sys_views.values():
		v.clear()
	for k in _tiles.keys() + _tree_tiles.keys():
		_free_tile(k)
	_looks.clear()
	_looks_left.clear()
	_tile_ids.clear()
	_id_tile.clear()
	_dirty_tiles.clear()
	_restyle_tiles.clear()
	_waiting_tiles.clear()
	for mi in _near_trees.values():
		(mi as MultiMeshInstance3D).multimesh.instance_count = 0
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
		kept.append(_tree_packed(e))
	var out := {}
	for key in TREE_PARTS:
		var buf := PackedFloat32Array()
		for pk in kept:
			buf.append_array((pk as Dictionary)[key])
		out[key] = buf
	return out


static func _tree_sig(e: Dictionary) -> String:
	return "%s|%s|%s|%s|%s|%s" % [e["species"], e["height"], e["radius"], e.get("lean", 0.0), e.get("lean_dir", 0.0), e["pos"]]


## A built tree's packed instance data ({part list: buffer}), from the cache
## or built now.
func _tree_packed(e: Dictionary) -> Dictionary:
	var id := int(e["id"])
	var sig := _tree_sig(e)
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
	return cached[1]


## Build the shapes of tile k's trees, and find the looks of its plants
## (PlantLooks), that aren't kept yet, until TILE_BUDGET_US has gone since
## `t0` (always at least one). True when they are all in, so `_build_tile`
## only joins them. The next frame goes on where this one stopped: looking
## at every plant again first took a full tile's whole budget, leaving time
## for one new look a frame.
func _warm_tile(k: Vector2i, t0: int) -> bool:
	if k != _warm_key or _warm_hour != _looks.hour():
		_warm_key = k
		_warm_hour = _looks.hour()
		_warm_ids = (_tile_ids.get(k, {}) as Dictionary).keys()
		_warm_at = 0
	while _warm_at < _warm_ids.size():
		var id: int = _warm_ids[_warm_at]
		_warm_at += 1
		var e := entities.get_entity(id)
		if not e.is_empty() and e["type"] == "plant":
			if not _looks.far_ready(id):
				_looks.far(e)
				if Time.get_ticks_usec() - t0 >= _tile_budget_us:
					return false
			continue
		if e.is_empty() or e["type"] != "tree" or not _tree_pack(e).is_empty() or not _far_variants(e).is_empty():
			continue
		var cached: Array = _tree_cache.get(id, [])
		if not cached.is_empty() and String(cached[0]) == _tree_sig(e):
			continue
		_tree_packed(e)
		if Time.get_ticks_usec() - t0 >= _tile_budget_us:
			return false
	_warm_key = NO_TILE
	_warm_ids = []
	return true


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
			tint.a = minf((part[2] as Color).a, 0.0)   # deciduous code (season look)
			local["cards"].append([Transform3D(t.basis * turn, t.origin), part[1], tint])
			# A dark core behind every other clump hides the gaps between them.
			odd = not odd
			if odd:
				continue
			var core := _crown_tint(part[2], 0.5 * lit)
			cores.append([Transform3D(t.basis.scaled(Vector3.ONE * core_scale), t.origin), (part[1] as Color).darkened(0.3), core])
		local["clusters"] = cores
	# A wild bee tree's nest (its entrance, the opened hollow and its combs)
	# is drawn on the trunk by BeeNestViews (Kyle's honeycomb plan).
	# Lean the whole tree by its recorded lean, then move it into place.
	var lean := deg_to_rad(float(e.get("lean", 0.0)))
	var ld := float(e.get("lean_dir", 0.0))
	var tilt_basis := Basis.IDENTITY
	if lean > 0.0:
		tilt_basis = Basis(Vector3.UP.cross(Vector3(cos(ld), 0, sin(ld))).normalized(), lean)
	var xf := Transform3D(tilt_basis, e["pos"])
	var base: Vector3 = e["pos"]
	for key in local:
		for part in local[key]:
			var pt := xf * (part[0] as Transform3D)
			var col: Color = part[1]
			# Each part fades by its tree's distance, as the far view does,
			# not by its own (entity_textured.gdshader reads `fade_home`), so
			# the two cover every pixel once between them across a crown. A
			# trunk with a bark change keeps its colour's alpha for that.
			if col.r < 2.0:
				col.a = fade_home(base - pt.origin)
			lists[key].append([pt, col, part[2]])


## A built tree part's way back to its tree's base (`off`, in metres: x and z
## within 15.75, y within 31.75, to a quarter metre) packed into one negative
## number for its instance colour's alpha, which entity_textured.gdshader
## (`fade_home_origin`) reads to fade the part by its tree's distance.
## Exact as a 32-bit float (22 bits; Forward+ keeps instance colours as such).
static func fade_home(off: Vector3) -> float:
	var qx := clampi(roundi(off.x * 4.0), -63, 63) + 64
	var qz := clampi(roundi(off.z * 4.0), -63, 63) + 64
	var qy := clampi(roundi(off.y * 4.0), -127, 127) + 128
	return -1.0 - float(qx + qz * 128 + qy * 16384)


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


# Helpers fill this scratch material. Only cached materials reach the scene.
var _scratch := StandardMaterial3D.new()


func _flat(col: Color, tex: Texture2D = null, uv := Vector3.ONE, rough := 1.0) -> StandardMaterial3D:
	var key := ["flat", col, tex, uv, rough]
	if not _surfaces.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.albedo_texture = tex
		m.uv1_scale = uv
		m.roughness = rough
		_surfaces[key] = m
	return _surfaces[key]


func _spawn_node(e: Dictionary, animate: bool) -> void:
	if e["type"] == "log" and not animate and _batch_log(e):
		return
	var root := Node3D.new()
	root.position = e["pos"]
	var mi := MeshInstance3D.new()
	var mat := _scratch
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = null
	mat.uv1_scale = Vector3.ONE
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
				wood = _wood_material(e["species"], mat.albedo_color)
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
			wood = _wood_material(e["species"], mat.albedo_color)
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
			if Smithing.shaped(e):
				SmithModels.draw(e, root, animate, clock)   # metal being forged, in the shape it has now (Block, 2026-12-28)
				_assembly_parts(e, root)
			else:
				_workpiece_mesh(e, root, mat)
				IronGlow.apply(root, e)   # hot iron glows by its heat (question 99804)
			GhostPart.add(self, e, root)
		"fire":
			FireMeshes._fire_mesh(self, e, root, mat)
		"woodpile":
			_woodpile_mesh(e, root, mat)
			_clamp_mesh(e, root)
		"vessel":
			wood = StorageMeshes._vessel_mesh(self, e, root, mi, mat)
		"rack":
			StorageMeshes._rack_mesh(self, e, root, mat)
		"storage":
			wood = StorageMeshes._storage_mesh(self, e, root, mi, mat)
		"mortar":
			wood = PieceMeshes.mortar_mesh(self, e, root, mi, mat)
		"animal":
			_animal_mesh(e, root, mi, mat, false)
			root.set_meta("look", AnimalModels.look_key(e))
			root.rotation.y = float(e.get("yaw", 0.0))
			_animals[e["id"]] = true
		"carcass":
			_animal_mesh(e, root, mi, mat, true)
			root.rotation.y = float(e.get("yaw", 0.0))
		"trap":
			wood = PieceMeshes.trap_mesh(self, e, root, mi, mat)
		"beehive":
			wood = null if _pack_hive(e, root, mi) else PieceMeshes.hive_mesh(self, e, root, mi, mat)
		"light":
			FireMeshes._light_mesh(self, e, root)
		"blood":
			wood = _blood_mesh(e, mi, mat)
		_:
			wood = Systems.mesh(self, e, root, mi, mat)   # a registered system's look (mills, shafts, machines, the press)
	if wood != null:
		mi.material_override = wood
	elif mi.mesh != null:
		mi.material_override = _flat(mat.albedo_color, mat.albedo_texture, mat.uv1_scale)
	root.add_child(mi)
	add_child(root)
	_nodes[e["id"]] = root


## Draw the lying log `e` with its block's batch (LogBatches) instead of as a
## node of its own. False for a species without bark art, which keeps its flat
## colour on a plain material as a node.
func _batch_log(e: Dictionary) -> bool:
	var species: String = e["species"]
	var bark := BlockTextures.entity_layer("bark." + species)
	if bark < 0:
		return false
	if _log_material == null:
		_log_material = ShaderMaterial.new()
		if _log_shader == null:
			_log_shader = load(LOG_SHADER)
		_log_material.shader = _log_shader
		BlockTextures.bind_entity_pages(_log_material, BlockTextures.entity_pages_of(_material))
		_log_material.set_shader_parameter("batched", 1.0)
		_log_batches.material = _log_material
	_log_batches.add(e, TreeLogic.SPECIES[species]["bark"], bark,
		BlockTextures.entity_layer("endgrain." + species),
		WorldClues.log_marks(e), FellingViews.log_stubs(e))
	return true


## A blood drop from a wounded animal (Wounds): drawn by `BloodViews` (a
## shared quad from the blocky decal atlas and a shared material for its age;
## question 219). Falls back to plain splashes if the atlas is missing.
func _blood_mesh(e: Dictionary, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shared := _blood.build(e, mi, clock.hours if clock != null else float(e.get("h", 0.0)))
	if shared == null:
		_blood_splashes(e, mi, mat)
		return null
	_bloods[e["id"]] = mi
	return shared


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
	mk.material_override = marks_material()
	mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mk.name = "Marks"
	root.add_child(mk)


## Bark round the sides and end grain on the cut faces of a log or stump
## (log_textured.gdshader) on `mi`; null when the species has no bark art,
## so the flat colour stays. One material per species and colour, shared by
## every log and stump; the shader reads each one's radii from its own
## CylinderMesh (no instance uniforms: the global buffer holds only about
## 4,096 instances, fewer than a world's logs).
func _wood_material(species: String, flat: Color) -> Material:
	var bark := BlockTextures.entity_layer("bark." + species)
	if bark < 0:
		return null
	var key := "%s|%s" % [species, flat.to_html()]
	if _woods.has(key):
		return _woods[key]
	if _log_shader == null:
		_log_shader = load(LOG_SHADER)
	var w := ShaderMaterial.new()
	w.shader = _log_shader
	BlockTextures.bind_entity_pages(w, BlockTextures.entity_pages_of(_material))
	w.set_shader_parameter("bark_layer", float(bark))
	w.set_shader_parameter("end_layer", float(BlockTextures.entity_layer("endgrain." + species)))
	w.set_shader_parameter("flat_colour", flat)
	_woods[key] = w
	return w


## The shared material of cut marks, chips and stubs (WorldClues.marks_material);
## `on_bark` for the cuts drawn a hair outside a standing trunk, which
## don't take shadows (the trunk's own would streak them).
func marks_material(on_bark := false) -> StandardMaterial3D:
	if on_bark:
		if _cut_marks_mat == null:
			_cut_marks_mat = WorldClues.marks_material()
			_cut_marks_mat.disable_receive_shadows = true
		return _cut_marks_mat
	if _marks_mat == null:
		_marks_mat = WorldClues.marks_material()
	return _marks_mat


## A workpiece: the stock as it lies on the ground (its ground model, size
## and lie: Block, 2026-12-20, hides and scraped hides showed a placeholder
## while being worked), and for knapping and carving the stock shaped as it
## stands now, built of cubes in its own colours, with the struck-off flakes
## or shavings lying round it (WorkpieceModels).
func _workpiece_mesh(e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	var col := item_color(e["src"])
	mat.albedo_color = col
	if BuildSites.is_site(e):
		BuildSiteViews.draw(self, e, root)
		return
	var r := Crafting.recipe_of(e)
	GlueBead.add(root, e, Transform3D(HandMoveModels.place(e).basis if HandMoves.applies(e) else Basis.IDENTITY, Vector3.ZERO), _glue_mats)
	if HandWorkModels.handles(e):
		_hand_work_mesh(e, root, col)
		return
	if HandMoves.applies(e):
		_hand_move_mesh(e, root)
		return
	if r.is_empty() or r["kind"] != "pattern":
		_assembly_parts(e, root)
		if _stock_model(e["src"], root, int(e.get("id", 0))):
			return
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
	# Knapping and carving: the stock as one shaped piece of cubes, and what
	# was struck off lying round it (WorkpieceModels).
	var mi := MeshInstance3D.new()
	mi.mesh = WorkpieceModels.mesh(e)
	root.add_child(mi)


## A piece worked by hand moves (HandMoves; question 109101): drawn as it is
## now, each place worked so far changed.
func _hand_move_mesh(e: Dictionary, root: Node3D) -> void:
	var at := HandMoveModels.place(e).basis
	var mi := MeshInstance3D.new()
	mi.mesh = HandMoveModels.mesh(e)
	mi.basis = at
	root.add_child(mi)


## Assembly work (steps recipes: hafting, lashing, stitching; Block, question
## 1182) shows each part already taken lying beside the stock, as it lies on
## the ground: a head beside the haft. Parts alternate sides, nearest first,
## so a crowded piece stays readable; at most ASSEMBLY_PARTS_MAX are drawn.
const ASSEMBLY_PARTS_MAX := 6
const ASSEMBLY_GAP := 0.34   # m between the stock and the first part, and between parts


func _assembly_parts(e: Dictionary, root: Node3D) -> void:
	var taken: Dictionary = e.get("taken", {})
	if taken.is_empty():
		return
	var n := 0
	var id := int(e.get("id", 0))
	for k in taken:
		for st in taken[k]:
			if n >= ASSEMBLY_PARTS_MAX:
				return
			var side := 1.0 if n % 2 == 0 else -1.0
			var off := Vector3(side * ASSEMBLY_GAP * float(1 + floori(n / 2.0)), 0.0, 0.06 * sin(float(n) * 2.3))
			if _stock_model(st, root, id * 7 + n + 1, 1.0, off):
				n += 1


## Draws stack `st` under root as one of it lies on the ground: the same
## model, ground size (GroundLook) and lie as a ground item, turned by `id`,
## scaled by `scale` and moved by `offset`. False when it has no model (it
## is drawn as its shape then).
func _stock_model(st: Dictionary, root: Node3D, id: int, scale := 1.0, offset := Vector3.ZERO) -> bool:
	var ge := st.duplicate()
	ge["type"] = "item"
	ge["id"] = id
	ge["pos"] = Vector3.ZERO
	ge.erase("yaw")
	var pair := _model_pair(ge)
	if pair.is_empty():
		return false
	var mp := pair[0]
	var mesh: Mesh = null
	if mp.begins_with(VesselModels.PATH):
		mesh = VesselModels.mesh(mp.trim_prefix(VesselModels.PATH))
	elif mp.begins_with(VoxelItems.PATH):
		mesh = VoxelItems.mesh(mp.trim_prefix(VoxelItems.PATH))
	else:
		_model_mmi(mp)   # built and known, so its ground size can be read
		mesh = ModelMeshes.mesh(mp)
	if mesh == null:
		return false
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var xf := _scatter_model_xf(ge, pair)
	mi.transform = Transform3D(xf.basis.scaled(Vector3(scale, scale, scale)), xf.origin * scale + offset)
	root.add_child(mi)
	return true


## Weaving and coil pots worked where they lie (HandWorkModels; Block,
## questions 781 and 782): the mat as woven so far, or the pot as built so
## far with the clay still to use lying beside it (as it lies on the ground).
func _hand_work_mesh(e: Dictionary, root: Node3D, col: Color) -> void:
	var surf := _surf("detail." + ground_detail(e["src"]["item"]), col, WorkpieceModels.tint_of(e), 4.0)
	var mi := MeshInstance3D.new()
	mi.mesh = HandWorkModels.weave_mesh(e) if HandWorkModels.is_weave(e) else HandWorkModels.coil_mesh(e)
	mi.material_override = surf
	if HandWorkModels.on_loom(e):
		mi.transform = HandWorkModels.view_transform(e)   # stood on the loom's warp (question 1001)
	root.add_child(mi)
	if not HandWorkModels.is_coil(e):
		return
	var share := HandWorkModels.lump_share(e)
	if share <= 0.0:
		return
	var s := 0.45 + 0.55 * share
	if _stock_model(e["src"], root, int(e.get("id", 0)), s, Vector3(HandWorkModels.LUMP_X, 0.0, 0.0)):
		return
	var lump := MeshInstance3D.new()
	lump.mesh = _shape_mesh(shape_of(e["src"]["item"]))
	lump.material_override = _surf("detail." + ground_detail(e["src"]["item"]), col, col * 1.25, 4.0)
	lump.scale = Vector3(s, s, s)
	lump.position = Vector3(HandWorkModels.LUMP_X, 0.04 * s, 0.0)
	root.add_child(lump)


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
		if Woodpiles.stack_dry(st):
			dry += int(st["count"])
	var seasoned := snappedf(float(dry) / maxf(1.0, total), 0.25)   # few shared materials
	var flat := Color(0.66, 0.52, 0.34).lerp(Color(0.5, 0.42, 0.33), seasoned)
	var wm := _surf("surface.wood", flat, Color(0.85, 0.82, 0.78).lerp(Color(0.66, 0.64, 0.63), seasoned))
	if Woodpiles.is_peat_stack(e):   # a peat stack: dark turves, paler as they dry
		flat = Color(0.17, 0.12, 0.1).lerp(Color(0.3, 0.23, 0.17), seasoned)
		wm = _surf("surface.wood", flat, Color(0.36, 0.3, 0.27).lerp(Color(0.5, 0.44, 0.4), seasoned))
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


## A kept hive from Block's item pack (`item.<id>` in data/textures.json),
## with a few bees at its entrance while a colony lives in it. False when the
## hive has no pack model (then PieceMeshes.hive_mesh builds it).
func _pack_hive(e: Dictionary, root: Node3D, mi: MeshInstance3D) -> bool:
	if not _voxel_placed(str(e["stack"]["item"]), root, mi):
		var m := BlockTextures.model("item." + str(e["stack"]["item"]))
		if m.is_empty():
			return false
		var inst := ModelMeshes.instance(str((m["near"] as Array)[0]))
		if inst == null:
			return false
		mi.mesh = null
		root.add_child(inst)
	if bool(e.get("bees", false)):
		var bee_mat := _flat(Color(0.2, 0.15, 0.06))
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


## A placed hive or bag drawn as its blocky voxel model (Block: all models
## voxel, 2026-12-18), the same one it lies on the ground as; false when the
## item has no voxel box model.
func _voxel_placed(item_id: String, root: Node3D, mi: MeshInstance3D) -> bool:
	if VoxelItems.is_voxelized(item_id) or VoxelItems.boxes(item_id).is_empty():
		return false
	var node := VoxelItems.build(item_id)
	if node == null:
		return false
	mi.mesh = null
	root.add_child(node)
	return true


## A simple body and head per animal (M4.1 first draft, flat colour);
## a carcass lies on its side, darker, smaller as it is butchered.
func _animal_mesh(e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D, dead: bool) -> void:
	# Jointed, textured model (AnimalModels) when the species has one.
	var model := AnimalModels.build(e, Butchery.steps(e).size() if dead else 0)
	if model != null:
		if dead:
			CarcassMarks.dress(model, e)
		root.add_child(model)
		return
	var sp := Animals.spec(e["species"])
	var size := Animals.size_of(e)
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
	head.material_override = _flat(mat.albedo_color)
	head.position = Vector3(0, size.y * 0.75, size.x * 0.5)
	root.add_child(head)


## An animal far from the camera is drawn as one joined mesh and not its
## parts (AnimalFar, question 1613), and gets its parts back when it comes
## near (a margin between the two, so one on the edge doesn't flicker). The
## joined mesh is shared by every animal of its species and age, and built
## the first time one is wanted.
func _animal_far(n: Node3D, e: Dictionary, at: Vector3, cam: Vector3) -> void:
	if not is_finite(cam.x):
		return   # no camera known: every animal keeps its parts
	if str(e.get("species", "")) in LandModels.FLIERS:
		return   # watched in the air from afar: its wings have to show
	var far := n.has_meta("far_mi") and (n.get_meta("far_mi") as MeshInstance3D).visible
	var d2 := at.distance_squared_to(cam)
	var go_far := d2 > AnimalFar.FAR_M * AnimalFar.FAR_M
	if far and d2 > AnimalFar.BACK_M * AnimalFar.BACK_M:
		go_far = true
	if go_far == far:
		return
	var rig: AnimalRig = null
	for ch in n.get_children():
		if ch is AnimalRig:
			rig = ch
	if rig == null:
		return
	var fmi: MeshInstance3D = n.get_meta("far_mi") if n.has_meta("far_mi") else null
	if go_far and fmi == null:
		var mesh := AnimalFar.mesh_for(e)
		if mesh == null:
			return
		fmi = MeshInstance3D.new()
		fmi.name = "Far"
		fmi.mesh = mesh
		rig.add_child(fmi)
		n.set_meta("far_mi", fmi)
	if fmi == null:
		return
	fmi.visible = go_far
	(rig.get_node("Body") as Node3D).visible = not go_far
	rig.far = go_far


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
		prof = FellingViews.model_profile(TreeGirth.positions(mp), xf, FellingViews.CUT_Y, 64, float(e["radius"]) * 2.0)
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
	marks.material_override = marks_material(true)   # a hair outside the bark: no shadows on it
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
	var trunk_mesh: Mesh = null
	var mxf := Transform3D.IDENTITY
	if VoxelTrees.is_voxel(mp):
		# The standing tree's own mesh, twice: copying a crown of a few
		# hundred thousand triangles to cut it would hold the frame.
		mxf = _tree_model_xf(t, mp)
		var cut_y := FellingViews.CUT_Y / maxf(mxf.basis.get_scale().y, 0.01)
		for piece in [[true, trunk], [false, crown]]:
			var vm := VoxelTrees.fall_piece(mp, bool(piece[0]), cut_y, foot)
			vm.transform = to_local * mxf
			vm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(vm)
			(piece[1] as Array).append(vm)
	elif mp != "":
		mxf = _tree_model_xf(t, mp)
		var parts := _model_above_cut(mp, FellingViews.CUT_Y / maxf(mxf.basis.get_scale().y, 0.01))
		trunk_mesh = parts[0]
		mesh = parts[1]
	if not crown.is_empty():
		pass   # a voxel tree's pieces, made above
	elif mesh != null or trunk_mesh != null:
		for pair in [[trunk_mesh, trunk], [mesh, crown]]:
			if pair[0] == null:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = pair[0]
			mi.transform = to_local * mxf
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
			(pair[1] as Array).append(mi)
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
## stump's part and the roots), as [trunk, crown] meshes (either may be null),
## kept per model and cut height (a pack tree is one shape, scaled per tree).
## The trunk is the surfaces that reach down to the ground (the model's bark
## surface): it is shown only while the tree goes over and goes when the log
## shows. Left in the crown it sank through the log as a second one after the
## landing (Block, 2026-12-27).
func _model_above_cut(mp: String, y_min: float) -> Array:
	var key := "%s|%d" % [mp, roundi(y_min * 50.0)]
	if _clipped.has(key):
		return _clipped[key]
	var src := ModelMeshes.merged(TreeGirth.base_of(mp))
	if src == null:
		return [null, null]
	var pts := TreeGirth.positions(mp)   # the trunk at the tree's own step
	var trunk := ArrayMesh.new()
	var crown := ArrayMesh.new()
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		a[Mesh.ARRAY_VERTEX] = pts[s]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var kept := FellingViews.keep_above(a[Mesh.ARRAY_VERTEX], idx, y_min)
		if kept.is_empty():
			continue
		var low := INF
		for v in (pts[s] as PackedVector3Array):
			low = minf(low, v.y)
		a[Mesh.ARRAY_INDEX] = kept
		var out := trunk if low < TRUNK_SURFACE_Y else crown
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
	var both: Array = [trunk if trunk.get_surface_count() > 0 else null, crown if crown.get_surface_count() > 0 else null]
	_clipped[key] = both
	return both
