extends RefCounted
## Smoke checks for working each pen out once per curing pass (the efficiency
## audit, Block, question 1600): every kept animal of a pen shares one flood
## fill while a curing cell is stepped, a block edit starts it again, and the
## answer is the same as a fill of its own. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Pens worked out once per curing pass")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the pen pass tests")
	if site == Vector3i(-1, -1, -1):
		return
	var hs := BlockRegistry.state_of("pen_hurdle", {"facing": "north"})
	var old := {}
	for z in range(-1, 7):
		for x in range(-1, 7):
			if x >= 0 and x <= 5 and z >= 0 and z <= 5:
				continue
			var bx := site.x + x
			var bz := site.z + z
			var by := w.surface_block_y(bx, bz) + 1
			if w.is_half_block(bx, by - 1, bz):
				old[Vector3i(bx, by - 1, bz)] = w.get_block_raw(bx, by - 1, bz)
				w.set_block(bx, by - 1, bz, w.ground_block(bx, by - 1, bz))
			old[Vector3i(bx, by, bz)] = w.get_block_raw(bx, by, bz)
			w.set_block(bx, by, bz, hs)
	var p1 := Vector3(site.x + 1.5, w.surface_block_y(site.x + 1, site.z + 1) + 1.0, site.z + 1.5)
	var p2 := Vector3(site.x + 4.5, w.surface_block_y(site.x + 4, site.z + 4) + 1.0, site.z + 4.5)
	var alone := Husbandry.pen_of(a, p1)
	t.check(bool(alone["closed"]) and (alone["cells"] as Array).size() == 36 and (alone["inside"] as Dictionary).size() == 36,
		"a 6 x 6 ring of pen hurdles is a closed pen of 36 cells, its cells also kept as a set")
	t.check(not is_same(Husbandry.pen_of(a, p1), alone), "outside a curing pass every call fills the pen again")
	Husbandry.pen_pass_begin(a)
	var first := Husbandry.pen_of(a, p1)
	var second := Husbandry.pen_of(a, p2)
	t.check(is_same(first, second), "in a curing pass two animals of the same pen share one fill")
	t.check(first["closed"] == alone["closed"] and first["cells"] == alone["cells"] and first["water"] == alone["water"]
		and first["cover"] == alone["cover"], "the shared pen is the same as a fill of its own")
	# Open the ring during the pass: the memo starts again.
	var gap := Vector3i(site.x + 6, w.surface_block_y(site.x + 6, site.z + 2) + 1, site.z + 2)
	var gap_old := w.get_block_raw(gap.x, gap.y, gap.z)
	w.set_block(gap.x, gap.y, gap.z, VoxelDefs.AIR)
	var opened := Husbandry.pen_of(a, p2)
	t.check(not is_same(opened, first) and not bool(opened["closed"]), "a block edit in the pass is seen: the opened pen is open")
	var open2 := Husbandry.pen_of(a, p1)
	t.check(is_same(open2, opened), "and is shared again until the next edit")
	Husbandry.pen_pass_end(a)
	t.check(not a.has_meta(Husbandry.PEN_PASS_META), "the memo is gone after the pass")
	w.set_block(gap.x, gap.y, gap.z, gap_old)
	# Kept goats in the pen go through the real curing pass.
	var first_new := a.entities.next_id
	var ids := []
	for i in 4:
		var g := Animals.make("goat", p1 + Vector3(i % 2, 0, int(i / 2)))
		g["kept"] = true
		g["owner"] = 1
		g["fed"] = 0.9
		g["health"] = 80.0
		g["need_h"] = a.clock.hours - 2.0
		g["manure_h"] = a.clock.hours
		ids.append(a.entities.add(g))
	var cell := Vector2i(floori(p1.x / ActiveArea.CELL), floori(p1.z / ActiveArea.CELL))
	a.cell_cured[cell] = a.cure_total - 2.0
	Gathering.cure_cell(a, cell)
	var stepped := 0
	var penned := true
	for id in ids:
		var g := a.entities.get_entity(int(id))
		if not g.is_empty() and float(g["need_h"]) >= a.clock.hours - 0.01:
			stepped += 1
		if g.is_empty() or not Husbandry.is_kept(g):
			penned = false
	t.check(stepped == 4 and penned, "four kept goats in the pen step their needs in one curing pass and stay penned (%d stepped)" % stepped)
	t.check(not a.has_meta(Husbandry.PEN_PASS_META), "the curing pass leaves no pen memo behind")
	for id in ids:
		a.entities.remove(int(id))
	# And whatever the pass left in the pen (manure), so the site is clear for later steps.
	for id in a.entities.entities.keys():
		var e: Dictionary = a.entities.entities[id]
		var p: Vector3 = e["pos"]
		if int(id) >= first_new and int(id) < GeneratedEntities.GEN_BASE and p.x >= site.x - 2 and p.x <= site.x + 8 and p.z >= site.z - 2 and p.z <= site.z + 8:
			a.entities.remove(int(id))
	for b in old:
		var bb: Vector3i = b
		w.set_block(bb.x, bb.y, bb.z, int(old[b]))
