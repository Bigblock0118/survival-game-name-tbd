class_name ItemDefs
extends RefCounted
## Convenience lookups over the item table in data/items.json (GameData).
## Bulk material is counted in loads (one 0.5 m cell = one load). Loose items
## place as single cells of their loose/rubble variant; intact cut blocks
## place as whole cut blocks.


static func item_name(id: String) -> String:
	return GameData.item(id).get("name", id)


static func places_block(id: String) -> int:
	var d := GameData.item(id)
	return GameData.voxel_id(d["places_block"]) if d.has("places_block") else -1


static func places_cell(id: String) -> int:
	var d := GameData.item(id)
	return GameData.voxel_id(d["places_cell"]) if d.has("places_cell") else -1


## Block state of the shape this item places (a post, bedding), or -1.
static func places_shape(id: String) -> int:
	var d := GameData.item(id)
	return GameData.voxel_id(d["places_shape"]) if d.has("places_shape") else -1


static func placeable(id: String) -> bool:
	return places_block(id) >= 0 or places_cell(id) >= 0 or places_shape(id) >= 0


static func color(id: String) -> Color:
	var v := places_cell(id)
	if v < 0:
		v = places_block(id)
	if v >= 0:
		return VoxelDefs.color(v)
	var look: Dictionary = GameData.item(id).get("look", {})
	if look.has("color"):
		return Color(float(look["color"][0]), float(look["color"][1]), float(look["color"][2]))
	match GameData.item(id).get("category", ""):
		"tool":
			return Color(0.55, 0.42, 0.28)
		"container":
			return Color(0.72, 0.62, 0.45)
	return Color.MAGENTA


## "Loose dirt x3 (18 kg)"
static func describe_count(id: String, count: int) -> String:
	var d := GameData.item(id)
	var s: String = d.get("name", id)
	if count > 1:
		s += " x%d" % count
	return "%s (%s)" % [s, Units.mass(float(d.get("weight", 0.0)) * count, 0)]


## A stack that turns into another item over time (a scraped hide drying into
## rawhide, smoke setting a tan): the item changes, and each part takes the
## new item's role and condition while keeping its material and quality.
static func retype(st: Dictionary, new_id: String) -> void:
	st["item"] = new_id
	var dp: Array = GameData.item(new_id).get("parts", [])
	var parts: Array = st.get("state", {}).get("parts", [])
	for i in mini(dp.size(), parts.size()):
		parts[i]["role"] = dp[i]["role"]
		parts[i]["condition"] = dp[i]["default_condition"]
		if dp[i].has("label"):
			parts[i]["label"] = dp[i]["label"]
