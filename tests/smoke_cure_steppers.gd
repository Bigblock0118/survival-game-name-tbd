extends RefCounted
## Smoke checks for the curing pass stepping only what can change (the
## efficiency audit, item 4, Block, 2026-12-21): each active-area cell keeps
## its list of things to step (Gathering.steppers) until something in it is
## added, removed or changed (EntityManager.square_version); trees, unpicked
## wild plants, sticks and stones and wild animals aren't on it, kept animals
## are stepped where they stand, and everything left off comes through a day
## of the step unchanged. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Curing pass steps only what can change")
	_versions(t)
	var a: GameAuthority = t.authority
	var p: Vector3 = a.players[1]["pos"]
	var cell := Vector2i(floori(p.x / ActiveArea.CELL), floori(p.z / ActiveArea.CELL))
	var corner := Vector2(cell) * ActiveArea.CELL
	var spot := Vector3(corner.x + 20.5, p.y, corner.y + 20.5)
	var list := Gathering.steppers(a, cell)
	t.check(is_same(Gathering.steppers(a, cell), list), "a cell's list is kept while nothing in it changes")
	# A stick that only lies there isn't stepped; a green one is.
	var dead_id := a.entities.add(_item(Quality.make_stack("stick", 1, [{"material": "birch", "condition": "deadwood"}]), spot))
	var green_id := a.entities.add(_item(Quality.make_stack("stick", 1, [{"material": "birch", "condition": "green"}]), spot))
	list = Gathering.steppers(a, cell)
	t.check(list.has(green_id) and not list.has(dead_id), "a green stick dropped in the cell is stepped, a deadwood one isn't")
	# A wild plant is stepped only once picked (it regrows).
	var plant_id := a.entities.add(Gathering.make_plant("wild_barley", spot + Vector3(2, 0, 0)))
	t.check(not Gathering.steppers(a, cell).has(plant_id), "an unpicked wild plant isn't stepped")
	var pe := a.entities.get_entity(plant_id)
	pe["picked_h"] = a.clock.hours - 24.0 * 400.0
	a.entities.changed(plant_id)
	t.check(Gathering.steppers(a, cell).has(plant_id), "once picked it is (its cell's list is made again)")
	a.cell_cured[cell] = a.cure_total - 1.0
	Gathering.cure_cell(a, cell)
	t.check(not Gathering.plant_picked(a.entities.get_entity(plant_id)), "and the curing pass regrows it when it is due")
	t.check(not Gathering.steppers(a, cell).has(plant_id), "grown back, it leaves the list")
	# A kept animal walking into another cell is stepped there.
	var other := cell + Vector2i(1, 0)
	var other_corner := Vector2(other) * ActiveArea.CELL
	var goat := Animals.make("goat", spot)
	goat["kept"] = true
	goat["owner"] = 1
	goat["fed"] = 0.9
	goat["health"] = 80.0
	goat["need_h"] = a.clock.hours - 3.0
	goat["manure_h"] = a.clock.hours
	var goat_id := a.entities.add(goat)
	Gathering.steppers(a, other)
	var v_from := a.entities.square_version(corner, ActiveArea.CELL)
	var v_to := a.entities.square_version(other_corner, ActiveArea.CELL)
	goat["pos"] = Vector3(other_corner.x + 10.5, p.y, other_corner.y + 10.5)
	a.entities.moved(goat_id)
	t.check(a.entities.square_version(corner, ActiveArea.CELL) == v_from and a.entities.square_version(other_corner, ActiveArea.CELL) == v_to,
		"an animal walking doesn't make cells' lists again")
	a.cell_cured[other] = a.cure_total - 3.0
	Gathering.cure_cell(a, other)
	var g := a.entities.get_entity(goat_id)
	t.check(not g.is_empty() and float(g.get("need_h", 0.0)) >= a.clock.hours - 0.01, "a kept animal that walked into a cell is stepped there")
	# Whatever was left off every active cell's list comes through a day of the
	# step unchanged.
	var left_off := 0
	var same := true
	for c in ActiveArea.cells(a):
		var on := {}
		for id in Gathering.steppers(a, c):
			on[id] = true
		for id in a.entities.ids_in_square(Vector2(c) * ActiveArea.CELL, ActiveArea.CELL):
			var e: Dictionary = a.entities.get_entity(id)
			if on.has(id) or (e["type"] == "animal" and Husbandry.is_kept(e)):
				continue
			left_off += 1
			var copy: Dictionary = e.duplicate(true)
			Gathering.cure_entity(a, -1, copy, 24.0)
			if copy != e:
				same = false
				print("   would have changed: ", e["type"], " ", e.get("item", e.get("species", "")))
	t.check(left_off > 0 and same, "everything left off the lists (%d near the player) comes through a day of the step unchanged" % left_off)
	for id in [dead_id, green_id, plant_id, goat_id]:
		a.entities.remove(int(id))


## EntityManager.square_version on its own manager.
static func _versions(t) -> void:
	var em := EntityManager.new()
	var sq := Vector2(0, 0)
	var v0 := em.square_version(sq, 64.0)
	var id := em.add({"type": "item", "item": "stick", "pos": Vector3(10, 0, 10)})
	var v1 := em.square_version(sq, 64.0)
	em.changed(id)
	var v2 := em.square_version(sq, 64.0)
	em.get_entity(id)["pos"] = Vector3(30, 0, 30)
	em.moved(id)
	var v3 := em.square_version(sq, 64.0)
	var far := em.add({"type": "item", "item": "stick", "pos": Vector3(500, 0, 500)})
	var v4 := em.square_version(sq, 64.0)
	em.replace_all([], 1)
	var v5 := em.square_version(sq, 64.0)
	t.check(v1 > v0 and v2 > v1 and v3 == v2 and v4 == v3 and v5 > v4 and far > id,
		"a square's version goes up on an add, change or a load that empties it, not on a move or on things elsewhere")
	em.free()


static func _item(st: Dictionary, p: Vector3) -> Dictionary:
	var e := st.duplicate(true)
	e["type"] = "item"
	e["pos"] = p
	return e
