class_name PotContents
extends RefCounted
## What a fired clay pot on a fire holds, drawn in its open neck (one-pot
## stews, question 330): plain water, broth, or a stew with pieces of what
## went into it showing (a thick stew stands lumpier). Voxel cells in Block's
## style (VoxelShapes), one shared mesh per look. Look only.
##
## The pot model (PotModels.BOXES "pot") has an open neck 14 cm across from
## 19 cm up, so the contents fill 8 cells of 1.75 cm there.

const CELL := 0.0175
const HALF := 0.07
const LEVEL := 0.19

const WATER := [Color8(70, 104, 116), Color8(62, 96, 110), Color8(80, 114, 124)]
const BOIL := Color8(214, 222, 224)
const BROTH := [Color8(150, 106, 52), Color8(138, 96, 46), Color8(160, 116, 60)]
const STEW := [Color8(120, 82, 46), Color8(108, 72, 40), Color8(132, 92, 52)]


## The look key for pot dict `pot` ("" = nothing to draw).
static func look(pot: Dictionary, boiling: bool) -> String:
	var food: Array = pot.get("food", [])
	if not food.is_empty() and Stews.is_stew(food[0]):
		var f: Dictionary = food[0]
		return "stew.%s.%s" % ["thick" if bool(f.get("thick", false)) else "thin", ",".join(PackedStringArray(f.get("parts", [])))]
	if Liquids.amount(pot["stack"]) <= 0.0001:
		return ""
	if BerryMead.flavoured(pot["stack"]):
		return "meadwort." + ("boil" if boiling else "still")
	var kind := "broth" if Liquids.kind(pot["stack"]) == FoodLiquids.BROTH else "water"
	return "%s.%s" % [kind, "boil" if boiling else "still"]


## A node for the pot's contents, its base at the pot's base, or null.
static func node(pot: Dictionary, boiling: bool) -> MeshInstance3D:
	var key := look(pot, boiling)
	if key == "":
		return null
	return VoxelShapes.cached_node("pot.contents." + key, build.bind(key))


static func build(key: String) -> Mesh:
	var g := VoxelShapes.new(CELL, true)
	var a := Vector3(-HALF, LEVEL, -HALF)
	var b := Vector3(HALF, LEVEL + CELL, HALF)
	var bits := key.split(".")
	if bits[0] == "stew":
		var chunks := _chunk_colours(bits[2] if bits.size() > 2 else "")
		var thick := bits[1] == "thick"
		g.box(a, b, _speckled.bind(STEW if thick else BROTH, chunks, 0.45 if thick else 0.3))
		if thick and not chunks.is_empty():   # lumps standing out of a thick stew
			for k in [Vector3i(-3, 0, -2), Vector3i(1, 0, -3), Vector3i(-1, 0, 1), Vector3i(2, 0, 2), Vector3i(-3, 0, 2)]:
				var c := g.at(Vector3(0, LEVEL + CELL * 1.5, 0))
				g.put(Vector3i(k.x, c.y, k.z), chunks[absi(k.x * 3 + k.z * 7) % chunks.size()])
	else:
		var base: Array = BROTH if bits[0] == "broth" else WATER
		if bits[0] == "meadwort":
			base = [Color8(197, 121, 43), Color8(229, 163, 59), Color8(255, 236, 180)]
		g.box(a, b, _speckled.bind(base, [BOIL] if bits.size() > 1 and bits[1] == "boil" else [], 0.18))
	return g.mesh()


## Cell colour: mostly the base, with a share of cells taken by chunks.
static func _speckled(k: Vector3i, base: Array, chunks: Array, share: float) -> Color:
	var h := absi(hash(k))   # a well-mixed hash: a sum of cell products drew a checkerboard
	if not chunks.is_empty() and float(h % 100) < share * 100.0:
		return chunks[(h / 100) % chunks.size()]
	return base[(h / 7) % base.size()]


## The look colours of a stew's parts (items.json look.color), lightly
## varied, for its pieces.
static func _chunk_colours(parts: String) -> Array:
	var out := []
	for p in parts.split(",", false):
		var col: Array = (GameData.item(p).get("look", {}) as Dictionary).get("color", [])
		if col.size() >= 3:
			var c := Color(float(col[0]), float(col[1]), float(col[2]))
			out.append(c)
			out.append(c.darkened(0.15))
	return out
