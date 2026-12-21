extends RefCounted
## Smoke checks for the quick autosave (the efficiency audit, decided by
## Block, question 1600): an autosave compares only the generated entities
## of land a player has been near, of chunk columns the manager saw change
## and of the changes a loaded save held, and a background region's entities
## still joining count as not in yet rather than removed. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func _ids(save: Dictionary) -> Dictionary:
	var out := {}
	for id in (save["removed"] as PackedInt64Array):
		out["rm%d" % id] = true
	for e in save["list"]:
		out["%d=%s" % [int(e["id"]), str(e)]] = true
	return out


static func _cell(e: Dictionary) -> Vector2i:
	var p: Vector3 = e["pos"]
	return Vector2i(floori(p.x / ActiveArea.CELL), floori(p.z / ActiveArea.CELL))


static func run(t) -> void:
	print("-- quick autosave: only land that can have changed is compared")
	var w: VoxelWorld = t.world
	var ents: EntityManager = t.entities
	var a: GameAuthority = t.authority
	GeneratedEntities.join_all(w, ents)
	var gen: Array = w.generated_entities
	t.check(not w.generated_cols.is_empty(), "the generator records where each chunk column's entities are")
	var col_ok := true
	for k in [0, gen.size() / 2, gen.size() - 1]:
		var id := int(gen[k]["id"])
		var r: Vector2i = w.generated_cols.get(GeneratedEntities.column_of(id), Vector2i(-1, 0))
		col_ok = col_ok and r.x <= k and k < r.x + r.y
	t.check(col_ok, "a generated entity's index lies in its column's range")

	# Cells a player is near, or was, and ones far from all of them.
	var near := {}
	for c in a.cell_cured:
		near[c] = true
	for c in ActiveArea.cells(a):
		near[c] = true
	var far: Array = []   # live generated entities on land no player has been near
	for e in gen:
		if not near.has(_cell(e)) and ents.entities.has(e["id"]) and ents.entities[e["id"]] == e:
			far.append(e)
			if far.size() >= 3:
				break
	var cured_k := -1   # one on land the curing pass has stepped (a cell marked here if none is)
	var marked := Vector2i(1 << 20, 1 << 20)
	for k in gen.size():
		var e: Dictionary = gen[k]
		if ents.entities.has(e["id"]) and ents.entities[e["id"]] == e:
			if a.cell_cured.has(_cell(e)):
				cured_k = k
				break
			if cured_k < 0 and not near.has(_cell(e)) and not far.has(e):
				cured_k = k
	if cured_k >= 0 and not a.cell_cured.has(_cell(gen[cured_k])):
		marked = _cell(gen[cured_k])
		a.cell_cured[marked] = a.cure_total
	t.check(far.size() == 3 and cured_k >= 0, "found generated entities on far and on stepped land")
	if far.size() < 3 or cured_k < 0:
		return
	var touched_was: Dictionary = ents.gen_touched.duplicate()
	ents.gen_touched.clear()

	# A far one changed through the manager, a far one removed, a stepped
	# one changed in place with no word to the manager.
	var f0: Dictionary = far[0]
	var f1: Dictionary = far[1]
	var f2: Dictionary = far[2]
	var c0: Dictionary = gen[cured_k]
	var live0: Dictionary = ents.entities[f0["id"]]
	live0["quick_save_mark"] = 1
	ents.changed(int(f0["id"]))
	ents.remove(int(f1["id"]))
	var livec: Dictionary = ents.entities[c0["id"]]
	livec["quick_save_mark"] = 2
	var quick := GeneratedEntities.to_save(w, ents, a)
	var full := GeneratedEntities.to_save(w, ents)
	t.check(_ids(quick) == _ids(full), "a quick save holds the same as comparing every generated entity")
	var q := _ids(quick)
	t.check(q.has("rm%d" % int(f1["id"])), "a far generated entity removed through the manager is saved removed")
	var has0 := false
	var hasc := false
	for e in quick["list"]:
		has0 = has0 or int(e["id"]) == int(f0["id"])
		hasc = hasc or int(e["id"]) == int(c0["id"])
	t.check(has0, "a far generated entity changed through the manager is saved")
	t.check(hasc, "a generated entity changed in place on stepped land is saved")

	# A loaded save's changes keep being compared after the load.
	ents.gen_touched.clear()
	GeneratedEntities.from_save(w, ents, quick)
	t.check(ents.gen_touched.has(GeneratedEntities.column_of(int(f0["id"])))
		and ents.gen_touched.has(GeneratedEntities.column_of(int(f1["id"]))),
		"loading a save marks the columns of its changes for later quick saves")
	var again := GeneratedEntities.to_save(w, ents, a)
	t.check(_ids(again) == _ids(quick), "a quick save after loading keeps the loaded changes")

	# Entities of a region still joining are left out, not saved removed.
	var copy: Dictionary = (ents.entities[f2["id"]] as Dictionary).duplicate(true)
	ents.remove(int(f2["id"]))
	w.set_meta(GeneratedEntities.QUEUE, [{"list": [copy], "i": 0}])
	var joining := GeneratedEntities.to_save(w, ents, a)
	var joining_full := GeneratedEntities.to_save(w, ents)
	t.check(not _ids(joining).has("rm%d" % int(f2["id"])) and not _ids(joining_full).has("rm%d" % int(f2["id"])),
		"an entity of a region still joining isn't saved removed")
	t.check(GeneratedEntities.joining(w) == 1 and not ents.entities.has(f2["id"]),
		"saving leaves a joining region's entities to join over frames")
	GeneratedEntities.join_all(w, ents)
	t.check(ents.entities.has(f2["id"]), "the joining entity joins afterwards")

	# Back as the seed made them.
	for e in [f0, c0]:
		ents.put((e as Dictionary).duplicate(true))
	ents.add_generated([(f1 as Dictionary).duplicate(true)])
	if marked.x != 1 << 20:
		a.cell_cured.erase(marked)
	ents.gen_touched = touched_was
	var after := GeneratedEntities.to_save(w, ents)
	var clean := true
	for e in after["list"]:
		clean = clean and not (e as Dictionary).has("quick_save_mark")
	for id in (after["removed"] as PackedInt64Array):
		clean = clean and id != int(f1["id"])
	t.check(clean, "the test leaves the generated entities as the seed made them")
