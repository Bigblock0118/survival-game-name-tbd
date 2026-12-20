extends SceneTree
## Writes the "footprints" of data/ground_spots.json: the spots (GroundSpots)
## each item takes when set down, measured from its ground model as
## EntityViews draws it (each side longer than GroundSpots.LONG_M takes 2).
## Run after adding or changing a ground model longer than that:
##   godot --headless --path . -s res://tools/ground/write_ground_spots.gd
## The smoke step smoke_ground_spots fails while the table is out of date.


func _init() -> void:
	var table := measure(get_root())
	var cfg := {}
	var f := FileAccess.get_file_as_string(GroundSpots.FILE)
	var parsed = JSON.parse_string(f) if f != "" else null
	if parsed is Dictionary:
		cfg = parsed
	cfg["footprints"] = table
	for k in ["pile_stacks", "max_shown"]:
		if cfg.has(k):
			cfg[k] = int(cfg[k])   # JSON reads numbers back as floats
	var out := FileAccess.open(GroundSpots.FILE, FileAccess.WRITE)
	out.store_string(JSON.stringify(cfg, "\t", false) + "\n")
	out.close()
	print("wrote %d footprints to %s" % [table.size(), GroundSpots.FILE])
	quit()


## item id -> [across, along] for every item that takes more than one spot.
static func measure(root: Node) -> Dictionary:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	root.add_child(ents)
	root.add_child(views)
	var ids: Array = GameData.items().keys()
	ids.sort()
	var table := {}
	for id in ids:
		var s := ground_size(views, str(id))
		var fp := GroundSpots.rule(s.x, s.y)
		if fp != Vector2i(1, 1):
			table[id] = [fp.x, fp.y]
	views.free()
	ents.free()
	return table


## The ground size (x, z metres) of an item's model as laid down, or zero.
static func ground_size(views: EntityViews, id: String) -> Vector2:
	var pair := views._model_pair({"type": "item", "item": id})
	if pair.is_empty():
		return Vector2.ZERO
	views._model_mmi(pair[0])   # a pack model is measured once its mesh is built
	var m := views._model_mesh(pair[0])
	if m == null:
		return Vector2.ZERO
	var b: AABB = views._scatter_model_xf({"type": "item", "item": id, "id": 0, "pos": Vector3.ZERO}, pair) * m.get_aabb()
	return Vector2(b.size.x, b.size.z)
