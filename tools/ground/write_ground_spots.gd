extends SceneTree
## Writes the "footprints" of data/ground_spots.json: the spots (GroundSpots)
## each item takes when set down, measured from its ground model as
## EntityViews draws it (each side longer than GroundSpots.LONG_M takes 2),
## and its "boxes": the model's bounds as it lies turned 0, for every item
## whose model reaches out of ItemPick.MIN (the box it is aimed at by).
## Run after adding or changing a ground model longer than that:
##   godot --headless --path . -s res://tools/ground/write_ground_spots.gd
## The smoke step smoke_ground_spots fails while the table is out of date.


func _init() -> void:
	var table := measure(get_root())
	var boxes := measure_boxes(get_root())
	var cfg := {}
	var f := FileAccess.get_file_as_string(GroundSpots.FILE)
	var parsed = JSON.parse_string(f) if f != "" else null
	if parsed is Dictionary:
		cfg = parsed
	cfg["footprints"] = table
	cfg["boxes"] = "@BOXES@"   # written one item a line below, so branches adding items merge
	for k in ["pile_stacks", "max_shown"]:
		if cfg.has(k):
			cfg[k] = int(cfg[k])   # JSON reads numbers back as floats
	var out := FileAccess.open(GroundSpots.FILE, FileAccess.WRITE)
	out.store_string(JSON.stringify(cfg, "\t", false).replace("\"@BOXES@\"", _boxes_text(boxes)) + "\n")
	out.close()
	print("wrote %d footprints and %d boxes to %s" % [table.size(), boxes.size(), GroundSpots.FILE])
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


## The boxes as a JSON object, one item a line, in id order.
static func _boxes_text(boxes: Dictionary) -> String:
	var ids := boxes.keys()
	ids.sort()
	var lines: Array[String] = []
	for id in ids:
		lines.append("\t\t%s: %s" % [JSON.stringify(str(id)), JSON.stringify(boxes[id])])
	return "{\n" + ",\n".join(lines) + "\n\t}"


## item id -> [x, y, z, size x, size y, size z] of its ground model as it
## lies turned 0 (in cm, rounded outwards), for every item whose model
## reaches out of the smallest aiming box (ItemPick.MIN round its spot).
static func measure_boxes(root: Node) -> Dictionary:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	root.add_child(ents)
	root.add_child(views)
	var ids: Array = GameData.items().keys()
	ids.sort()
	var table := {}
	var least := AABB(Vector3(-ItemPick.MIN.x * 0.5, 0.0, -ItemPick.MIN.z * 0.5), ItemPick.MIN).grow(0.005)
	for id in ids:
		var b := ground_box(views, str(id))
		if b.size == Vector3.ZERO or (least.has_point(b.position) and least.has_point(b.end)):
			continue
		var lo := (b.position * 100.0).floor() / 100.0
		var hi := (b.end * 100.0).ceil() / 100.0
		var sz := hi - lo
		table[id] = [snappedf(lo.x, 0.01), snappedf(lo.y, 0.01), snappedf(lo.z, 0.01),
			snappedf(sz.x, 0.01), snappedf(sz.y, 0.01), snappedf(sz.z, 0.01)]
	views.free()
	ents.free()
	return table


## The ground size (x, z metres) of an item's model as laid down, or zero.
static func ground_size(views: EntityViews, id: String) -> Vector2:
	var b := ground_box(views, id)
	return Vector2(b.size.x, b.size.z)


## The bounds of an item's model as laid down turned 0, or an empty box.
static func ground_box(views: EntityViews, id: String) -> AABB:
	var pair := views._model_pair({"type": "item", "item": id})
	if pair.is_empty():
		return AABB()
	views._model_mmi(pair[0])   # a pack model is measured once its mesh is built
	var m := views._model_mesh(pair[0])
	if m == null:
		return AABB()
	return views._scatter_model_xf({"type": "item", "item": id, "id": 0, "pos": Vector3.ZERO}, pair) * m.get_aabb()
