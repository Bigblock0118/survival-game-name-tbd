extends RefCounted
## Smoke checks for fish ponds (asked for by Kyle, 2026-12-24: "maybe fish
## farms as well"): a fish taken alive from a basket trap while you carry
## water, let go into a closed pond, kept there, spawning in its months, and
## caught again by a trap set in the pond. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- fish ponds: live fish kept and bred in a closed pond")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	var c := FishPonds.cfg()
	for sp in ["trout", "perch", "eel", "tench", "roach", "rudd", "bream"]:
		var li: String = "live_" + str(sp)
		t.check(GameData.items().has(li) and BlockTextures.icon(li) != null and VoxelItems.has_model(li) and FishPonds.keepable(sp),
			"a %s can be kept alive (%s, with its icon and ground model)" % [sp, li])
	t.check(not FishPonds.keepable("pike") and not FishPonds.keepable("cod"), "pike and sea fish aren't pond fish")
	t.check(FishPonds.breeds("tench") and FishPonds.breeds("roach") and not FishPonds.breeds("trout") and not FishPonds.breeds("eel"),
		"carp-family fish and perch spawn in a pond; trout and eels don't")
	# Out of water a live fish lives only a few hours.
	var st := Quality.make_stack("live_tench", 1)
	st["need_h"] = 0.0
	t.check(Husbandry.step_live_stack(1.0, st) == "changed", "a live fish out of water is alive after an hour")
	t.check(Husbandry.step_live_stack(float(c["dies_h"]) + 0.5, st) == "dead", "and dead after %.0f hours" % float(c["dies_h"]))
	# Dig a closed pond beside the player: 5 by 5 blocks, one deep.
	var keep_pos: Vector3 = a.players[1]["pos"]
	var site: Vector3i = t._find_flat_site_near(keep_pos, 60.0)
	if site.x < 0:
		site = t._find_flat_site(floori(keep_pos.x) - 40, floori(keep_pos.z) - 40)
	t.check(site.x >= 0, "a flat site for the pond")
	if site.x < 0:
		return
	var y := site.y
	var cells: Array[Vector3i] = []
	for dx in range(5):
		for dz in range(5):
			var b := Vector3i(site.x + dx, y, site.z + dz - 1)
			cells.append(b)
			w.set_block(b.x, b.y, b.z, VoxelDefs.WATER)
	var mid := Vector3(site.x + 2.5, y + 0.5, site.z + 1.5)
	var pond := FishPonds.pond_of(a, mid)
	t.check(bool(pond["closed"]) and (pond["cells"] as Array).size() == 25, "a dug pond of still water is a closed pond (%d blocks)" % (pond["cells"] as Array).size())
	a.players[1]["pos"] = Vector3(site.x - 1.0, y + 1.0, site.z + 1.5)
	# A basket trap in the pond with a tench in it: E without water gives a carcass, with water a live fish.
	t._clear_inv()
	var tid := a.entities.add({"type": "trap", "kind": "fish_trap", "pos": mid, "rolled_h": a.clock.hours,
		"catch": "tench", "caught_h": a.clock.hours}, true)
	t.check(FishPonds.take_alive(a, 1, tid, a.entities.get_entity(tid)).is_empty(), "without water carried, a trapped fish isn't taken alive")
	var pot := Quality.make_stack("bark_container", 1)
	pot["water_l"] = WaterContainers.capacity("bark_container")
	a.give_stack(1, pot)
	t.check(FishPonds.carries_water(a, 1), "a bark container of water counts as carrying water")
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "take_live" and a.count_item(1, "live_tench") == 1 and str(a.entities.get_entity(tid)["catch"]) == "",
		"carrying water, E takes the tench out alive (%s)" % r.get("reason", r.get("action", "")))
	# Let it go into the pond: kept.
	t._select("live_tench")
	var mc := Vector3i(int(mid.x / VoxelDefs.MICRO_SIZE), int((y + 0.75) / VoxelDefs.MICRO_SIZE), int(mid.z / VoxelDefs.MICRO_SIZE))
	r = a.request_place(1, "", {"kind": "water", "micro": mc, "normal": Vector3i(0, 1, 0), "position": mid})
	t.check(r.get("action", "") == "let_out" and bool(r.get("kept", false)) and a.count_item(1, "live_tench") == 0,
		"right-clicking the live tench onto the pond lets it go there, kept (%s)" % r.get("reason", ""))
	var fid := int(r.get("id", -1))
	var fish := a.entities.get_entity(fid)
	t.check(Husbandry.is_kept(fish) and FishPonds.kept_in(a, pond).size() == 1, "the pond keeps one tench")
	# A mate, then spawning only in its months.
	var mate := Animals.make("tench", mid + Vector3(1.0, 0.0, 0.0))
	mate["kept"] = true
	mate["owner"] = 1
	mate["fed"] = 1.0
	mate["born_h"] = a.clock.hours - 900.0
	mate["need_h"] = a.clock.hours
	mate["bred_h"] = a.clock.hours - 9999.0
	var mid_id := a.entities.add(mate)
	fish["bred_h"] = a.clock.hours - 9999.0
	var keep_h: float = a.clock.hours
	var span: Array = c["spawn_months"]["tench"]
	var off_h := _hours_in_month(a, (int(span[1]) + 3) % 12)
	var on_h := _hours_in_month(a, int(span[0]))
	a.clock.hours = off_h
	fish["need_h"] = off_h - 2.0
	Husbandry.step(a, fid, fish)
	t.check(FishPonds.kept_in(a, pond).size() == 2, "kept tench don't spawn outside their months")
	a.clock.hours = on_h
	fish["need_h"] = on_h - 2.0
	fish["bred_h"] = on_h - 9999.0
	Husbandry.step(a, fid, fish)
	var kept := FishPonds.kept_in(a, pond)
	var fry := 0
	for o in kept:
		if Husbandry.is_young(o):
			fry += 1
	t.check(fry == 1 and bool(fish.get("kept", false)), "in their spawning months kept tench spawn fry in the pond")
	# A trap in the pond catches its fish.
	var got := ""
	for h in range(400):
		got = FishPonds.trap_roll(a, tid, a.entities.get_entity(tid), 1000 + h)
		if got != "":
			break
	t.check(got == "tench" and FishPonds.kept_in(a, pond).size() == 2, "a basket trap in the pond catches a grown fish kept there")
	# Open the pond to running water: no longer closed.
	t.check(not bool(FishPonds.pond_of(a, mid + Vector3(500.0, 0.0, 0.0)).get("closed", false)), "dry land is no pond")
	# Clean up.
	a.clock.hours = keep_h
	for o in FishPonds.kept_in(a, pond):
		a.entities.remove(int(o["id"]))
	if not a.entities.get_entity(mid_id).is_empty():
		a.entities.remove(mid_id)
	a.entities.remove(tid)
	for b in cells:
		w.set_block(b.x, b.y, b.z, VoxelDefs.GRASS)
	a.players[1]["pos"] = keep_pos
	t._clear_inv()


static func _hours_in_month(a: GameAuthority, m: int) -> float:
	var h: float = floorf(a.clock.hours / 24.0) * 24.0 + 12.0
	for i in range(800):
		if Calendar.month(h) == m:
			return h + 24.0 * 3.0
		h += 24.0
	return h
