class_name CardTrees
extends RefCounted
## The card trees (Block, 2026-12-28: "build all trees in the card style";
## docs/design/card-trees.md): standing trees made of painted leaf pictures on
## flat cards round real limbs in bark. Their shapes are the
## "tree.<species>~c<n>" models of data/textures/card_trees.json
## (assets/models/trees/card/, written by tools/trees/save_card_trees.gd); to
## the rest of the game they are voxel trees (VoxelTrees) with their own
## colour. Main thread only.

const DIR := "/trees/card/"
const LOOKS := "res://data/card_trees.json"
const PICTURES := "res://assets/models/trees/card/%s_leaves.png"
const BARK := "res://assets/textures/entities/bark_%s.png"
const META := "survival_card_trees"
const SHADER := "res://scripts/entities/card_tree.gdshader"
const OPEN_SHADER := "res://scripts/entities/card_tree_open.gdshader"
const LEAF_SHADER := "res://scripts/entities/card_tree_leaf.gdshader"


static func is_card(path: String) -> bool:
	return path.contains(DIR)


## Is `key` (or "<species>~<n>") a card shape's?
static func is_card_key(key: String) -> bool:
	return key.get_slice("~", 1).begins_with("c")


## A species' colours (data/card_trees.json), or {}.
static func look(species: String) -> Dictionary:
	var db := _db()
	return (db["looks"] as Dictionary).get(species, {})


static func _db() -> Dictionary:
	if Engine.has_meta(META):
		return Engine.get_meta(META)
	var looks := {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LOOKS))
	if parsed is Dictionary:
		looks = (parsed as Dictionary).get("species", {})
	else:
		push_error("CardTrees: cannot read %s" % LOOKS)
	var db := {"looks": looks, "pictures": {}}
	Engine.set_meta(META, db)
	return db


## The picture file at `path` as a texture with mipmaps, and its mean colour:
## {"tex", "mean"}. Kept, so every material of a species shares one.
static func _picture(path: String) -> Dictionary:
	var kept: Dictionary = _db()["pictures"]
	if kept.has(path):
		return kept[path]
	var img: Image = (load(path) as Image).duplicate()
	img.convert(Image.FORMAT_RGBA8)
	var sum := Vector3.ZERO
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				sum += Vector3(c.r, c.g, c.b)
				n += 1
	img.generate_mipmaps()
	var out := {"tex": ImageTexture.create_from_image(img), "mean": sum / float(maxi(n, 1))}
	kept[path] = out
	return out


## What pulls the bark picture `name_of` to the colour `to` (0 to 255, sRGB),
## as the shader's linear multiplier.
static func _bark(mat: ShaderMaterial, slot: String, name_of: String, to: Array) -> void:
	var pic := _picture(BARK % name_of)
	var mean: Vector3 = pic["mean"]
	var k := Vector3(float(to[0]) / 255.0 / mean.x, float(to[1]) / 255.0 / mean.y, float(to[2]) / 255.0 / mean.z)
	mat.set_shader_parameter(slot + "_tex", pic["tex"])
	mat.set_shader_parameter(slot + "_tint", Vector3(pow(k.x, 2.2), pow(k.y, 2.2), pow(k.z, 2.2)))


## The shader and pictures of a species' wood or leaves.
static func dress(mat: ShaderMaterial, species: String, leaf: bool) -> void:
	var c := look(species)
	if leaf:
		mat.shader = load(LEAF_SHADER)
		mat.set_shader_parameter("leaf_tex", _picture(PICTURES % species)["tex"])
		var fade: Array = c.get("edge_fade", [])
		if fade.size() == 2:
			mat.set_shader_parameter("edge_fade", Vector2(float(fade[0]), float(fade[1])))
		return
	mat.shader = load(SHADER)
	var to: Array = c.get("bark", [84, 74, 61])
	var second: Dictionary = c.get("second", {})
	_bark(mat, "bark", species, to)
	_bark(mat, "bark2", String(second.get("picture", species)), second.get("bark", to))
