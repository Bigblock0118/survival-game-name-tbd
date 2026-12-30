class_name VoxelTrees
extends RefCounted
## The standing trees made of 10 cm voxels (Kyle, 2026-12-28;
## docs/design/voxel-trees.md). Each species has one or more shapes, the
## "tree.<species>~<n>" models of data/textures/voxel_trees.json: a full model
## and one with 20 cm leaf cells for further off (assets/models/trees/voxel/,
## cut by tools/trees/voxel_trees.py), and a baked far view. They are pack
## trees to the rest of the game (TreeBark.pack, EntityViews): scaled to the
## tree's height, the trunk to its radius, handed over by distance.
##
## A mesh file has up to three surfaces, "trunk", "branch" and "leaf", and no
## colours: voxel_tree.gdshaderinc gives each cell its tone from
## data/voxel_trees.json. Main thread only.
##
## A species with card shapes (CardTrees: "tree.<species>~c<n>") is drawn from
## those instead, the same way in everything but its colour.

const DIR := "/trees/voxel/"
const LOOKS := "res://data/voxel_trees.json"
const META := "survival_voxel_trees"
const PICTURES := "survival_voxel_tree_pictures"
const PATTERNS := ["furrowed", "birch", "smooth"]
const SHADER := "res://scripts/entities/voxel_tree.gdshader"
const OPEN_SHADER := "res://scripts/entities/voxel_tree_open.gdshader"
## Cell sides: wood and the full model's leaves, and the lighter one's leaves.
const CELL_M := 0.1
const FAR_CELL_M := 0.2
## Trunk points up to here (model units) are what a cut needs.
const LOW_M := 2.0


## Is this the path of a voxel or card tree mesh (girth suffix or not)?
static func is_voxel(path: String) -> bool:
	return path.contains(DIR) or CardTrees.is_card(path)


## The model a tree of this species and id is drawn with: "tree.<species>~<n>",
## the shape picked by the id, or "" when the species has no voxel trees.
static func model_key(species: String, id: int) -> String:
	for base: String in ["tree.%s~c" % species, "tree.%s~" % species]:
		var n := 0
		while not BlockTextures.model(base + str(n)).is_empty():
			n += 1
		if n > 0:
			return base + str(posmod(id * 7 + 3, n))
	return ""


## Is the shape `key` one the world draws? A voxel shape isn't, once its
## species has card shapes.
static func drawn(key: String) -> bool:
	var species := key.trim_prefix("tree.").get_slice("~", 0)
	return CardTrees.is_card_key(key) or BlockTextures.model("tree.%s~c0" % species).is_empty()


## How bright the far view of the shape "<species>~<n>" is drawn, to match its
## model.
static func far_shade(shape: String) -> float:
	var species := shape.get_slice("~", 0)
	var from: Dictionary = CardTrees.look(species) if CardTrees.is_card_key(shape) else look(species)
	return float(from.get("far_shade", 1.0))


static func _db() -> Dictionary:
	if Engine.has_meta(META):
		return Engine.get_meta(META)
	var looks := {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LOOKS))
	if parsed is Dictionary:
		looks = (parsed as Dictionary).get("species", {})
	else:
		push_error("VoxelTrees: cannot read %s" % LOOKS)
	var by_path := {}
	for k in BlockTextures.model_keys():
		var key := String(k)
		if key.begins_with("tree.") and key.contains("~"):
			var m := BlockTextures.model(key)
			for lod in ["near", "far"]:
				for p in m[lod]:
					by_path[String(p)] = {"species": key.trim_prefix("tree.").get_slice("~", 0), "model": m, "far": lod == "far"}
	var db := {"looks": looks, "by_path": by_path}
	Engine.set_meta(META, db)
	return db


## What the mesh at `path` belongs to: {"species", "model" (its
## BlockTextures.model entry), "far" (the lighter copy)}, or {}.
static func info(path: String) -> Dictionary:
	return (_db()["by_path"] as Dictionary).get(TreeGirth.base_of(path), {})


## The colours of a species (data/voxel_trees.json), or {}.
static func look(species: String) -> Dictionary:
	return (_db()["looks"] as Dictionary).get(species, {})


## The mesh at `path` with its materials on, or null (ModelMeshes.merged
## keeps it). It is drawn as it is, never copied: a crown is up to 370,000
## triangles.
static func mesh(path: String) -> ArrayMesh:
	var m := load(path) as ArrayMesh if ResourceLoader.exists(path) else null
	if m != null:
		for s in m.get_surface_count():
			m.surface_set_material(s, material(path, m.surface_get_name(s)))
	return m


## A new material for surface `part` of the mesh at `path`.
static func material(path: String, part: String) -> ShaderMaterial:
	var of := info(path)
	var species := String(of.get("species", ""))
	var card := CardTrees.is_card(path)
	var mat := ShaderMaterial.new()
	if card:
		CardTrees.dress(mat, species, part == "leaf")
	else:
		var c := look(species)
		var tones := PackedColorArray()
		for row in ["bark", "upper", "leaf"]:
			for t in c.get(row, []):
				tones.append(Color8(int(t[0]), int(t[1]), int(t[2])))
		mat.set_shader_parameter("tones", tones)
		mat.set_shader_parameter("pattern", maxi(0, PATTERNS.find(String(c.get("pattern", "")))))
		mat.shader = load(SHADER)
	mat.set_shader_parameter("light_copy", bool(of.get("far", false)))
	if part != "leaf":
		var g := TreeGirth.shader_params(path, (of.get("model", {}) as Dictionary).get("girth", []))
		for k in g:
			mat.set_shader_parameter(k, g[k])
		return mat
	mat.set_shader_parameter("leaf", true)
	mat.set_shader_parameter("cell_m", FAR_CELL_M if bool(of.get("far", false)) else CELL_M)
	var leaves := SeasonLook.leaf_params(species)
	mat.set_shader_parameter("shoots", leaves.is_empty())
	if not leaves.is_empty():
		if not card:
			mat.shader = load(OPEN_SHADER)   # part-fallen leaves are seen through
		mat.set_shader_parameter("deciduous", true)
		mat.set_shader_parameter("autumn_col", leaves["autumn_col"])
		mat.set_shader_parameter("leaf_turn", leaves["turn"])
		mat.set_shader_parameter("spring_lift", SeasonLook.model_lift())
	return mat


## Load the far pictures of every voxel tree and keep them, behind the loading
## screen: each kind's took 7 to 16 ms in the frame its first tree came into view
## (EntityViews.prewarm_models).
static func prewarm() -> void:
	if Engine.has_meta(PICTURES):
		return
	var kept: Array[Texture2D] = []
	for k in BlockTextures.model_keys():
		if not (String(k).begins_with("tree.") and String(k).contains("~") and drawn(String(k))):
			continue
		var imp: Dictionary = BlockTextures.model(String(k)).get("impostor", {})
		for part in ["albedo", "normal", "bare"]:
			if imp.has(part):
				kept.append(load(String(imp[part])) as Texture2D)
		LoadProgress.at(0.95)
	Engine.set_meta(PICTURES, kept)


## The low trunk's points as drawn with this girth path (a cut's outline).
static func trunk_points(path: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var m := ModelMeshes.merged(TreeGirth.base_of(path))
	if m == null:
		return out
	var tr := TreeGirth.trunk_of(path)
	var g := TreeGirth.parts_of(path)
	for s in m.get_surface_count():
		if (m as ArrayMesh).surface_get_name(s) != "trunk":
			continue
		for v: Vector3 in m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if v.y < LOW_M:
				out.append(v if g.is_empty() else TreeGirth.push(v, tr["c"], tr["r"], g[0], g[1], g[2]))
	return out


## One piece of a tree going over, drawn from the standing tree's own mesh:
## the trunk above `cut_y` (model units), or everything but the trunk.
## `stood` is where the tree stood, so its fallen leaves stay the same ones.
static func fall_piece(path: String, trunk: bool, cut_y: float, stood: Vector3) -> MeshInstance3D:
	var m := ModelMeshes.merged(TreeGirth.base_of(path)) as ArrayMesh
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	for s in m.get_surface_count():
		var part := m.surface_get_name(s)
		var mat := material(path, part)
		mat.set_shader_parameter("hidden", (part == "trunk") != trunk)
		mat.set_shader_parameter("cut_y", cut_y)
		mat.set_shader_parameter("still_at", Vector3(stood.x, stood.z, 1.0))
		if part == "trunk":
			mat.shader = load(CardTrees.OPEN_SHADER if CardTrees.is_card(path) else OPEN_SHADER)   # the cut end is open
		mi.set_surface_override_material(s, mat)
	var g := TreeGirth.parts_of(path)
	if not g.is_empty():
		mi.set_instance_shader_parameter("girth_k", g[0])
	return mi
