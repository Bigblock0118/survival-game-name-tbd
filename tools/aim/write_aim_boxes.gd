extends SceneTree
## Writes data/aim_boxes.json: the boxes AimShapes aims at plants and set-down
## things by, measured from the models EntityViews draws. Run it after adding
## or changing a plant, vessel, basket, light, trap or beehive model:
##   godot --headless --path . -s res://tools/aim/write_aim_boxes.gd
## The smoke step smoke_aim_shapes fails while the table is out of date.

const ABOUT := "Aim boxes measured from the drawn models by tools/aim/write_aim_boxes.gd (AimShapes; Kyle, 2026-12-28). Don't edit by hand: run the tool. plants: species_stage -> [half width, height]; placed: type.item -> [x, y, z, size x, size y, size z], in metres, before the thing is turned."

## No box is thinner than this any way.
const LEAST_M := 0.2


func _init() -> void:
	var out := FileAccess.open(AimShapes.FILE, FileAccess.WRITE)
	var views := make_views(get_root())
	var parts: Array[String] = ["\t\"_about\": " + JSON.stringify(ABOUT)]
	for section: Array in [["placed", measure_placed(views)], ["plants", measure_plants(views)]]:
		var t: Dictionary = section[1]
		var keys := t.keys()
		keys.sort()
		var lines: Array[String] = []
		for k in keys:   # one a line, so branches adding things merge
			lines.append("\t\t%s: %s" % [JSON.stringify(str(k)), JSON.stringify(t[k])])
		parts.append("\t\"%s\": {\n%s\n\t}" % [section[0], ",\n".join(lines)])
		print("%d %s" % [t.size(), section[0]])
	out.store_string("{\n" + ",\n".join(parts) + "\n}\n")
	out.close()
	quit()


static func make_views(root: Node) -> EntityViews:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	root.add_child(ents)
	root.add_child(views)
	return views


## species_stage -> [half width, height] of every plant drawn from a model.
static func measure_plants(views: EntityViews) -> Dictionary:
	var out := {}
	for key in BlockTextures.model_keys():
		var k := str(key)
		if not k.begins_with("plant."):
			continue
		var r := 0.0
		var h := 0.0
		var near: Array = BlockTextures.model(k)["near"]
		for p in near:
			views._model_mmi(str(p))
			var m := views._model_mesh(str(p))
			if m == null:
				continue
			var b := m.get_aabb()
			r += (b.size.x + b.size.z) * 0.25 / near.size()
			h = maxf(h, b.end.y)
		if h > 0.0:
			out[k.trim_prefix("plant.")] = [snappedf(r, 0.01), snappedf(h, 0.01)]
	return out


## type.item -> box of every thing set down that keeps one shape.
static func measure_placed(views: EntityViews) -> Dictionary:
	var out := {}
	for item in GameData.items():
		var id := str(item)
		var st := {"item": id, "count": 1, "q": 50.0}
		if WaterContainers.holds_water(id):
			_add(out, "vessel." + id, views, {"type": "vessel", "stack": st})
		if GameData.item(id).has("container") and Storage.rack_of({"item": st}) == "" and not Canoes.is_canoe({"type": "storage", "item": st}) \
				and not Carts.is_cart({"type": "storage", "item": st}):
			_add(out, "storage." + id, views, {"type": "storage", "item": st, "contents": []})
		if Lights.is_light(id):
			_add(out, "light." + id, views, {"type": "light", "stack": st})
		if id.ends_with("_hive"):
			_add(out, "beehive." + id, views, {"type": "beehive", "stack": st, "bees": false, "combs": 0})
	for kind in ["snare", "gorge_line", "fish_trap", "fishing_net", "pit_cover", "box_trap", "deadfall"]:
		_add(out, "trap." + str(kind), views, {"type": "trap", "kind": kind, "stack": {"item": kind, "count": 1}, "kept": [{"item": "rubble", "count": 1}]})
	return out


static func _add(out: Dictionary, key: String, views: EntityViews, e: Dictionary) -> void:
	e["id"] = 1
	e["pos"] = Vector3.ZERO
	var b := drawn_box(views, e)
	if b.size.length() < 0.02:
		return
	# Never so thin that it is hard to aim at (a torch's stick, a net's cords).
	for i in 3:
		var short := LEAST_M - b.size[i]
		if short > 0.0:
			b.position[i] -= short * 0.5
			b.size[i] += short
	out[key] = [snappedf(b.position.x, 0.01), snappedf(b.position.y, 0.01), snappedf(b.position.z, 0.01),
		snappedf(b.size.x, 0.01), snappedf(b.size.y, 0.01), snappedf(b.size.z, 0.01)]


## The bounds of what EntityViews draws for `e`, in its place in the world.
static func drawn_box(views: EntityViews, e: Dictionary) -> AABB:
	views._spawn_node(e, false)
	var n: Node3D = views._nodes.get(e["id"])
	if n == null:
		return AABB()
	var found := []
	_bounds(n, n.transform, found)
	views._nodes.erase(e["id"])
	views._animals.erase(e["id"])
	views._hauler_look.erase(e["id"])
	n.free()
	var out := AABB()
	for i in found.size():
		out = found[i] if i == 0 else out.merge(found[i])
	return out


static func _bounds(n: Node, xf: Transform3D, found: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var b := (n as MeshInstance3D).mesh.get_aabb()
		if b.size.length() > 0.0:
			found.append(xf * b)
	for c in n.get_children():
		if not c is Node3D:
			_bounds(c, xf, found)
		elif (c as Node3D).visible:
			_bounds(c, xf * (c as Node3D).transform, found)
