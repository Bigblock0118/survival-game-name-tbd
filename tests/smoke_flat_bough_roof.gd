extends RefCounted
## Smoke checks for roofing a sod hut with boughs (Block, 2026-12-29: bough
## roofs and walls didn't connect to the sod hut, and a flat bough roof over
## a sod hut should work): coverings lie on laid sod and dirt walls, C's "flat"
## lays a level piece of boughs, the next piece beside it reaches one block
## past a wall, a flat piece comes down whole, and the other coverings ignore
## "flat". Own file, found by the step finder: `t` is the smoke test.

const RING := [Vector3i(-1, 0, -1), Vector3i(0, 0, -1), Vector3i(1, 0, -1), Vector3i(-1, 0, 0),
	Vector3i(1, 0, 0), Vector3i(-1, 0, 1), Vector3i(0, 0, 1), Vector3i(1, 0, 1)]


static func run(t) -> void:
	print("-- flat bough roof")
	var site: Vector3i = t._find_flat_site(130, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the sod hut")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_flatten(w, site)
	a.settle_all()
	var f := site.y + 1
	var c := Vector3i(site.x + 3, f, site.z + 2)
	t._clear_inv()
	# A ring of laid sod two high with a doorway on the south side.
	for y in [f, f + 1]:
		for r in RING:
			if r != Vector3i(0, 0, 1):
				w.set_block(c.x + r.x, y, c.z + r.z, VoxelDefs.CUT_SOD)
	a.settle_all()
	# 1. A sloped bough roof now lies on a sod wall top.
	var top := Vector3i(c.x - 1, f + 1, c.z - 1)
	var r := _lay(t, a, "boughs", t._top_target(top), top, "1_1")
	t.check(bool(r.get("ok", false)) and str(r.get("action", "")) == "place", "boughs lay a roof piece on the top of a sod wall (%s)" % str(r))
	_clear_above(w, c, f)
	t.check(Roofs.is_wall_top(VoxelDefs.CUT_DIRT), "a dirt block wall top carries a covering too")
	# 2. Flat: seven wall tops, then the middle from the side of a flat piece.
	var flats := 0
	t._clear_inv()
	a.give(1, "boughs", 60)
	var held := _boughs(a)
	for rr in RING:
		if rr == Vector3i(0, 0, 1):
			continue
		var b := Vector3i(c.x + rr.x, f + 1, c.z + rr.z)
		var res := _lay(t, a, "boughs", t._top_target(b), b, "flat")
		if bool(res.get("ok", false)) and str(res.get("action", "")) == "place" \
				and BlockRegistry.type_name(w.get_block(b.x, b.y + 1, b.z)) == "bough_flat":
			flats += 1
	t.check(flats == 7, "a flat bough piece lies level on each of the seven sod wall tops (%d)" % flats)
	var mid := Vector3i(c.x, f + 2, c.z)
	var nb := Vector3i(c.x - 1, f + 2, c.z)
	var res2 := _lay(t, a, "boughs", t._side_target(nb, Vector3i(1, 0, 0)), mid, "flat")
	t.check(bool(res2.get("ok", false)) and BlockRegistry.type_name(w.get_block(mid.x, mid.y, mid.z)) == "bough_flat",
		"the middle piece, a block past the walls, lies level beside a flat one (%s)" % str(res2))
	t.check(held - _boughs(a) == 8 * 3, "eight flat pieces use three boughs each (%d used)" % (held - _boughs(a)))
	a.settle_all()
	var ev := Shelters.evaluate(w, Vector3(c.x + 0.5, f, c.z + 0.5))
	t.check(str(ev.get("class", "")) in ["shelter", "solid_shelter"], "a sod ring with a flat bough roof and a doorway is a shelter (%s)" % str(ev.get("class", "")))
	# A piece one block past the wall edge hangs from it; two blocks out is
	# refused and says how far a flat roof reaches.
	t._clear_inv()
	a.give(1, "boughs", 9)
	var e1 := Vector3i(c.x + 1, f + 2, c.z)
	var out1 := _lay(t, a, "boughs", t._side_target(e1, Vector3i(1, 0, 0)), e1, "flat")
	t.check(bool(out1.get("ok", false)), "a flat piece one block past the wall edge hangs from it (%s)" % str(out1))
	var e2 := Vector3i(c.x + 2, f + 2, c.z)
	a.update_player_position(1, Vector3(e2.x + 0.5, f + 1, e2.z + 3.5))
	t._select("boughs")
	var p := Roofs.plan_lay(a, 1, "boughs", _flat(t._side_target(e2, Vector3i(1, 0, 0))), t._addr_of("boughs"))
	t.check(not bool(p["ok"]) and str(p["why"]).contains("reaches only"), "a flat piece two blocks out is refused and says how far it reaches (%s)" % str(p["why"]))
	# 3. Taking a piece down gives its three boughs back, no more.
	t._clear_inv()
	a.update_player_position(1, Vector3(mid.x + 0.5, f, mid.z + 3.5))
	var td := Shapes.take_down(a, 1, mid * 2)
	t.check(bool(td.get("ok", false)) and _boughs(a) == 3, "taking a flat piece down gives its three boughs back (%d)" % _boughs(a))
	t.check(w.get_block(mid.x, mid.y, mid.z) == VoxelDefs.AIR, "the piece is gone after the swing")
	# 4. Another covering ignores flat and lays its sloped roof.
	_flatten(w, site)
	a.settle_all()
	for y in [f, f + 1]:
		for rr in RING:
			if rr != Vector3i(0, 0, 1):
				w.set_block(c.x + rr.x, y, c.z + rr.z, VoxelDefs.CUT_DIRT)
	a.settle_all()
	t._clear_inv()
	var top2 := Vector3i(c.x - 1, f + 1, c.z - 1)
	var r3 := _lay(t, a, "thatch_bundle", t._top_target(top2), top2, "flat")
	t.check(bool(r3.get("ok", false)) and BlockRegistry.type_name(w.get_block(top2.x, top2.y + 1, top2.z)) == "thatch_roof",
		"thatch lays its sloped roof on a dirt wall even with C on flat (%s)" % str(r3))
	# 5. Boughs aimed at plain ground are still a brush pile, not a roof.
	_flatten(w, site)
	a.settle_all()
	t._clear_inv()
	var g := Vector3i(c.x + 6, site.y, c.z)
	a.give(1, "boughs", 6)
	a.update_player_position(1, Vector3(g.x + 0.5, f, g.z + 3.5))
	t._select("boughs")
	var tg: Dictionary = t._top_target(g)
	tg["roof_pitch"] = "flat"
	t.check(not Roofs.wants(a, 1, "boughs", tg), "boughs aimed at plain ground are not a roof")
	_flatten(w, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _flat(tg: Dictionary) -> Dictionary:
	tg["roof_pitch"] = "flat"
	return tg


static func _boughs(a: GameAuthority) -> int:
	return Inventory.count_item(a.inventory(1), "boughs") + Inventory.count_item(a.inventory(1), "thatch_bundle")


static func _lay(t, a: GameAuthority, item: String, target: Dictionary, near: Vector3i, pitch: String) -> Dictionary:
	if Inventory.count_item(a.inventory(1), item) < 3:
		a.give(1, item, 3)
	a.update_player_position(1, Vector3(near.x + 0.5, near.y - 1, near.z + 3.5))
	t._select(item)
	var addr: String = t._addr_of(item)
	target["roof_pitch"] = pitch
	return a.request_place(1, addr, target)


static func _clear_above(w: VoxelWorld, c: Vector3i, f: int) -> void:
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			for y in range(f + 2, f + 7):
				w.set_block(c.x + dx, y, c.z + dz, VoxelDefs.AIR)


static func _flatten(w: VoxelWorld, site: Vector3i) -> void:
	for x in range(-3, 12):
		for z in range(-3, 9):
			for y in range(site.y + 1, site.y + 9):
				w.set_block(site.x + x, y, site.z + z, VoxelDefs.AIR)
			w.set_block(site.x + x, site.y, site.z + z, VoxelDefs.DIRT)
