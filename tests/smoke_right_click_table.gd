extends RefCounted
## The right-click table (RmbTable, docs/design/right-click-table.md): every
## row a system makes is listed, the rows that take anything on a thing come
## after that thing's other rows, and the player sends what a row asks for.

## Rows that take whatever else is right-clicked onto their thing.
const CATCH_ALL := ["fire.add", "woodpile.add", "vessel.food", "rack.hang", "mortar.load", "storage.put"]


static func run(t) -> void:
	print("-- every right-click use is one row in one table")
	var rows := RmbTable.rows()
	var ids := {}
	var twice := PackedStringArray()
	for r in rows:
		if ids.has(r.id):
			twice.append(r.id)
		ids[r.id] = r
	t.check(rows.size() > 100 and twice.is_empty(), "%d rows, each with its own name (%s)" % [rows.size(), ", ".join(twice)])
	var made := _made()
	var missing := PackedStringArray()
	for id in made:
		if not ids.has(id):
			missing.append("%s (%s)" % [id, made[id]])
	t.check(made.size() == rows.size() and missing.is_empty(),
		"every row a script makes is in RmbTable (%d made; missing: %s)" % [made.size(), ", ".join(missing)])
	var early := PackedStringArray()
	for i in rows.size():
		if rows[i].id not in CATCH_ALL:
			continue
		for later in range(i + 1, rows.size()):
			if rows[later].on == rows[i].on:
				early.append("%s hides %s" % [rows[i].id, rows[later].id])
	t.check(early.is_empty(), "a row that takes anything comes after the thing's other rows (%s)" % ", ".join(early))
	t.check(rows[-1].id == "place.nothing" and CATCH_ALL.all(func(id: String) -> bool: return ids.has(id)),
		"the last row takes whatever no other row did")
	var a: GameAuthority = t.authority
	var face := {"kind": "voxel", "micro": Vector3i.ZERO, "normal": Vector3i(0, 1, 0)}
	var c := RmbClick.make(a, 1, "hotbar:0", Quality.make_stack("tinder_bundle"), "tinder_bundle", face)
	t.check(RmbTable.pick(c).id == "fire.lay" and RmbTable.sends(c), "tinder right-clicked at the ground lays a fire, and the player sends it")
	c = RmbClick.make(a, 1, "hotbar:0", Quality.make_stack("chert_flake"), "chert_flake", {})
	t.check(not RmbTable.sends(c), "no row asks for a flake right-clicked at nothing")


## Row id -> "Class.method" for every `static func rmb_...() -> RmbRow`.
static func _made() -> Dictionary:
	var out := {}
	for cls in ProjectSettings.get_global_class_list():
		if not str(cls["path"]).begins_with("res://scripts/"):
			continue
		var script: Script = load(cls["path"])
		for m in script.get_script_method_list():
			if not str(m["name"]).begins_with("rmb_") or not (m["args"] as Array).is_empty() \
					or str(m.get("return", {}).get("class_name", "")) != "RmbRow":
				continue
			var row: RmbRow = script.call(m["name"])
			out[row.id] = "%s.%s" % [cls["class"], m["name"]]
	return out
