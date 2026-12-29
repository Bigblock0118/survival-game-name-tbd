extends RefCounted
## Smoke checks that nothing in the world hands out free items (asked for by
## Kyle, 2026-12-23: "we don't want people breaking the game for loot").
## Placing a thing and taking it back, breaking it, letting it fall, dropping
## and picking it up, or moving stacks between slots never leaves the player
## with more of any item than they started with. Block's co-op playtest
## (2026-12-22) found placed pieces giving back their whole stack (fixed in
## pull request 475); these checks keep that kind of bug from coming back.
## Own file; run from smoke_test.gd with `t` = the smoke test.
##
## A new placeable item is covered by the sweep on its own. A new way of
## giving things back (a new placed system's take-down, a new part that comes
## back out) gets a round here too (CLAUDE.md, "Workflow").

## Radius round the site counted as "on the ground near by".
const NEAR_M := 10.0
## Rounds of place and take back for each item: a stack bug grows each round.
const ROUNDS := 3
## Entity ids there before the step began: clearing the site never removes
## these (generated items near by stay for the save checks after it).
static var _kept := {}


static func run(t, site: Vector3i) -> void:
	print("-- No free items: placing, breaking, falling, dropping, moving (Kyle, 2026-12-23)")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the free item checks")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_kept = {}
	for id in a.entities.entities:
		_kept[id] = true
	_marker_retry(t, a, site)
	_loom_pickup(t, a, site)
	_sweep(t, a, site)
	_beams(t, a, site)
	_roofs(t, a, site)
	_workpiece(t, a, site)
	load("res://tests/smoke_hand_take_apart.gd").round_trip(t, a)
	_partial_recovery(t, a, site)
	_kiln(t, a, site)
	_greenware_slump(t, a, site)
	_drop_and_pick_up(t, a, site)
	_move_and_split(t, a)
	_clear_site(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _loom_pickup(t, a: GameAuthority, site: Vector3i) -> void:
	_clear_site(t, a, site)
	t._clear_inv()
	var at := Vector3(site) + Vector3(0.5, 1.0, 0.5)
	t._stand(at + Vector3(0, 0, -1.5))
	a.give(1, "warp_loom", 1)
	a.give(1, "thread", 10)
	var before := ledger(a, at)
	t._select("warp_loom")
	var lid := int(a.request_place(1, "", t._top_target(site)).get("id", -1))
	var target := {"kind": "entity", "id": lid}
	t._select("thread")
	var wid := int(a.request_place(1, "", target).get("id", -1))
	var wp := a.entities.get_entity(wid)
	t.check(not wp.is_empty() and wp.get("loom") == lid, "a thread is on the loom before pickup")
	if wp.is_empty():
		return
	t.tick(5000)
	var turn := a.request_craft_weave(1, wid, 0, Weaving.target(GameData.recipe("cloth"), wp, 0) == "X")
	t.check(turn.get("ok", false) and Weaving.progress(wp) > 0.0, "part of the web is woven")
	var spare := a.request_place(1, "", target)
	t.check(spare.get("ok", false) and Storage.used(a.entities.get_entity(lid)) > 0, "spare thread is in the rack")
	var taken := a.request_take_up(1, target)
	t.check(taken.get("ok", false) and a.entities.get_entity(lid).is_empty() and a.entities.get_entity(wid).is_empty(), "taking the loom removes its active web")
	t.check(not a.request_take_up(1, target).get("ok", false) and ledger(a, at) == before, "loom, warp and spare thread return exactly once")
	t._clear_inv()


## Every item counted in the inventory (every slot) and lying on the ground
## near `at`: {item: count}.
static func ledger(a: GameAuthority, at: Vector3) -> Dictionary:
	var out := {}
	var inv := a.inventory(1)
	for addr: String in Inventory.addresses(inv) + [Inventory.MAP_SLOT, Hands.OFFHAND]:
		var st = Inventory.get_slot(inv, addr)
		if st != null:
			out[st["item"]] = int(out.get(st["item"], 0)) + int(st["count"])
	for id in a.entities.items_near(at, NEAR_M):
		var e: Dictionary = a.entities.get_entity(id)
		if not e.is_empty():
			out[str(e.get("item", ""))] = int(out.get(str(e.get("item", "")), 0)) + int(e.get("count", 1))
	return out


## Items that `after` holds more of than `before`, as "item +n" lines.
static func gains(before: Dictionary, after: Dictionary) -> Array:
	var out: Array = []
	for k in after:
		var more := int(after[k]) - int(before.get(k, 0))
		if more > 0:
			out.append("%s +%d" % [k, more])
	out.sort()
	return out


static func _clear_site(t, a: GameAuthority, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var b := site + Vector3i(0, 1, 0)
	for dx in range(-3, 9):
		for dz in range(-3, 6):
			for y in range(b.y, b.y + 6):
				if w.get_block(b.x + dx, y, b.z + dz) != VoxelDefs.AIR:
					w.set_block(b.x + dx, y, b.z + dz, VoxelDefs.AIR)
			if w.get_block(b.x + dx, site.y, b.z + dz) == VoxelDefs.AIR:
				w.set_block(b.x + dx, site.y, b.z + dz, VoxelDefs.DIRT)
	for id in a.entities.items_near(Vector3(b) + Vector3(0.5, 0, 0.5), NEAR_M):
		if not _kept.has(id):
			a.entities.remove(id)


## Take back whatever was set down near the site, every way a player can: a
## swing at each placed piece, hold E and E on each new thing, then the
## loose items of `item` picked up.
static func _take_back(t, a: GameAuthority, b: Vector3i, before_ids: Dictionary, item: String) -> void:
	var w: VoxelWorld = t.world
	for k in 6:
		var hit := false
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				for y in range(b.y, b.y + 3):
					if VoxelDefs.is_shape(w.get_block(b.x + dx, y, b.z + dz)):
						t.tick(1000)
						a.request_swing(1, {"kind": "voxel", "micro": Vector3i(b.x + dx, y, b.z + dz) * 2, "normal": Vector3i(0, 0, 1)})
						hit = true
		for id in a.entities.entities.keys():
			if before_ids.has(id):
				continue
			var e: Dictionary = a.entities.get_entity(id)
			if e.is_empty() or e["type"] == "item":
				continue
			hit = true
			t.tick(1000)
			a.request_take_up(1, {"kind": "entity", "id": id})
			if not a.entities.get_entity(id).is_empty():
				t.tick(1000)
				a.request_interact(1, {"kind": "entity", "id": id})
		if not hit:
			break
	for id in a.entities.items_near(Vector3(b) + Vector3(0.5, 0, 0.5), NEAR_M):
		var e: Dictionary = a.entities.get_entity(id)
		if not e.is_empty() and str(e.get("item", "")) == item:
			t.tick(1000)
			a.request_take_up(1, {"kind": "entity", "id": id})
			if not a.entities.get_entity(id).is_empty():
				a.request_interact(1, {"kind": "entity", "id": id})


## Every item that can be set down on flat ground, placed from a stack of
## three and taken back, three times over: never more than three come back,
## and nothing else turns up from nowhere.
static func _sweep(t, a: GameAuthority, site: Vector3i) -> void:
	var b := site + Vector3i(0, 1, 0)
	var at := Vector3(b) + Vector3(0.5, 0, 0.5)
	var ids: Array = GameData.items().keys()
	ids.sort()
	var placed := 0
	var bad: Array = []
	for item in ids:
		_clear_site(t, a, site)
		t._clear_inv()
		t._stand(Vector3(b.x + 0.5, b.y, b.z + 2.5))
		a.give(1, item, ROUNDS)
		if a.count_item(1, item) != ROUNDS:
			continue
		var before := ledger(a, at)
		var before_ids := {}
		for id in a.entities.entities:
			before_ids[id] = true
		var any := false
		for round in ROUNDS:
			t.tick(5000)
			var addr: String = t._addr_of(item)
			if addr == "":
				break
			var r: Dictionary = a.request_place(1, addr, t._top_target(site))
			if not r.get("ok", false):
				break
			any = true
			t.tick(500)
			_take_back(t, a, b, before_ids, item)
		if not any:
			continue
		placed += 1
		var more := gains(before, ledger(a, at))
		if not more.is_empty():
			bad.append("%s: %s" % [item, ", ".join(more)])
		# What couldn't be taken back (a sown seed, a lit fire) is cleared away.
		for id in a.entities.entities.keys():
			if not before_ids.has(id) and not a.entities.get_entity(id).is_empty() and a.entities.get_entity(id)["type"] != "item":
				a.entities.remove(id)
	t.check(placed > 200, "the sweep sets down every placeable item (%d kinds)" % placed)
	t.check(bad.is_empty(), "placing any item %d times from a stack of %d and taking it back never gives more than was put down (%s)" % [
		ROUNDS, ROUNDS, "; ".join(bad)])
	_clear_site(t, a, site)
	t._clear_inv()


## Two earth piers 4 m apart on the cleared site; returns [pier a, pier b].
static func _piers(t, a: GameAuthority, site: Vector3i) -> Array:
	var w: VoxelWorld = t.world
	_clear_site(t, a, site)
	var f0 := site.y + 1
	for y in [f0, f0 + 1]:
		for x in [site.x, site.x + 5]:
			w.set_block(x, y, site.z, VoxelDefs.CUT_DIRT)
			for ci in VoxelDefs.MICRO_CELLS:
				a.disturb(Vector3i(x, y, site.z) * 2 + VoxelDefs.cell_coords(ci))
	a.settle_all()
	return [Vector3i(site.x, f0 + 1, site.z), Vector3i(site.x + 5, f0 + 1, site.z)]


static func _pick_up_all(t, a: GameAuthority, at: Vector3) -> void:
	for id in a.entities.items_near(at, NEAR_M):
		t.tick(1000)
		a.request_take_up(1, {"kind": "entity", "id": id})
		if not a.entities.get_entity(id).is_empty():
			a.request_interact(1, {"kind": "entity", "id": id})


## A beam run between two piers, taken down by a swing and let fall by
## taking a pier away, three times each: the timbers come back, no more.
static func _beams(t, a: GameAuthority, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var piers := _piers(t, a, site)
	var pa: Vector3i = piers[0]
	var pb: Vector3i = piers[1]
	var start := pa + Vector3i(1, 0, 0)
	var at := Vector3(site.x + 2.5, site.y + 1, site.z + 0.5)
	t._clear_inv()
	t._stand(Vector3(site.x + 2.5, site.y + 1, site.z + 2.5))
	a.give_stack(1, t._beam_stack("hewn_beam", 3, "oak", "seasoned"))
	a.give_stack(1, t._beam_stack("hewn_beam", 2, "oak", "green"))
	var before := ledger(a, at)
	var built := 0
	var fell := 0
	for round in ROUNDS:
		t.tick(5000)
		var r: Dictionary = t._run_to("hewn_beam", start, "high", "", t._side_target(pb, Vector3i(-1, 0, 0), 0.5))
		if r.get("ok", false):
			built += 1
		a.players[1]["last_swing"] = -100000
		Beams.take_down(a, 1, (start + Vector3i(1, 0, 0)) * 2)
		_pick_up_all(t, a, at)
	for round in ROUNDS:
		t.tick(5000)
		var r: Dictionary = t._run_to("hewn_beam", start, "high", "", t._side_target(pb, Vector3i(-1, 0, 0), 0.5))
		if not r.get("ok", false):
			continue
		# Pull the far pier's top out: the run falls whole as its timbers.
		w.set_block(pb.x, pb.y, pb.z, VoxelDefs.AIR)
		for ci in VoxelDefs.MICRO_CELLS:
			a.disturb(pb * 2 + VoxelDefs.cell_coords(ci))
		a.settle_all()
		if not a.beams.has(int(r.get("beam", -1))):
			fell += 1
		_pick_up_all(t, a, at)
		w.set_block(pb.x, pb.y, pb.z, VoxelDefs.CUT_DIRT)
		a.settle_all()
	var more := gains(before, ledger(a, at))
	t.check(built == ROUNDS and fell == ROUNDS and more.is_empty() and a.count_item(1, "hewn_beam") == 5,
		"a beam run built %d times and taken down, then %d times let fall, gives back its 5 timbers, no more (%d built, %d fell, %d back; %s)" % [
			ROUNDS, ROUNDS, built, fell, a.count_item(1, "hewn_beam"), ", ".join(more)])
	_partial_beam(t, a, site, start, pb, at)
	_clear_site(t, a, site)
	t._clear_inv()


## A rafter to an earth ridge, covered with bark, sod over it, thatch beside
## it and extra layers, taken off top first, then the whole run taken down
## with its coverings still on, three times: what was laid comes back.
static func _roofs(t, a: GameAuthority, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	_clear_site(t, a, site)
	var f0 := site.y + 1
	var foot := Vector3i(site.x, f0, site.z + 1)
	var ridge := Vector3i(foot.x + 2, f0 + 2, foot.z)
	for y in [f0, f0 + 1, f0 + 2]:
		w.set_block(ridge.x, y, ridge.z, VoxelDefs.CUT_DIRT)
		for ci in VoxelDefs.MICRO_CELLS:
			a.disturb(Vector3i(ridge.x, y, ridge.z) * 2 + VoxelDefs.cell_coords(ci))
	a.settle_all()
	t._clear_inv()
	t._stand(Vector3(foot.x + 0.5, f0, foot.z + 3.5))
	var at := Vector3(foot) + Vector3(0.5, 0, 0.5)
	a.give_stack(1, t._beam_stack("rafter", 2, "hazel", "green"))
	a.give(1, "bark_shingles", 8)
	a.give(1, "sod_block", 4)
	a.give(1, "thatch_bundle", 8)
	var before := ledger(a, at)
	var upper := foot + Vector3i(1, 1, 0)
	var on_foot := {"kind": "voxel", "micro": foot * 2, "normal": Vector3i(0, 1, 0)}
	var on_upper := {"kind": "voxel", "micro": upper * 2, "normal": Vector3i(0, 1, 0)}
	var laid := 0
	for round in ROUNDS:
		t.tick(5000)
		var r: Dictionary = t._run_to("rafter", foot, "low", "", t._side_target(ridge, Vector3i(-1, 0, 0)))
		if not r.get("ok", false):
			continue
		var n := 0
		for p in [["thatch_bundle", on_foot], ["thatch_bundle", on_foot], ["bark_shingles", on_upper], ["sod_block", on_upper],
				["thatch_bundle", t._side_target(foot, Vector3i(0, 0, 1))]]:
			t.tick(1000)
			if a.request_place(1, t._addr_of(str(p[0])), p[1]).get("ok", false):
				n += 1
		if n >= 4:
			laid += 1
		if round == 0:
			# Take the coverings off one by one, then the rafter.
			for k in 8:
				t.tick(1000)
				a.players[1]["last_swing"] = -100000
				Shapes.take_down(a, 1, upper * 2)
				t.tick(1000)
				a.players[1]["last_swing"] = -100000
				Shapes.take_down(a, 1, foot * 2)
		else:
			# The whole run comes down with its coverings on.
			a.players[1]["last_swing"] = -100000
			Beams.take_down(a, 1, foot * 2)
		var beside := foot + Vector3i(0, 0, 1)
		if Roofs.is_roof_state(w.get_block(beside.x, beside.y, beside.z)):
			a.players[1]["last_swing"] = -100000
			Shapes.take_down(a, 1, beside * 2)
		a.settle_all()
		_pick_up_all(t, a, at)
	var more := gains(before, ledger(a, at))
	t.check(laid == ROUNDS and more.is_empty(), "a rafter covered in thatch, bark and sod, taken off piece by piece or brought down whole, gives back no more than was laid (%d of %d roofs; %s)" % [
		laid, ROUNDS, ", ".join(more)])
	_clear_site(t, a, site)
	t._clear_inv()


## Leather laid for bellows, its boards cut from two planks put in, then taken
## apart, three times: the leather and the planks come back, all of them.
## (The axe used to be the example; it is joined in the hands now.)
static func _workpiece(t, a: GameAuthority, site: Vector3i) -> void:
	_clear_site(t, a, site)
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1.0, site.z + 1.5))
	var at := Vector3(site) + Vector3(0.5, 1, 0.5)
	a.give(1, "leather", 1)
	a.give(1, "plank", 2)
	a.give(1, "chert_flake", 1)
	var before := ledger(a, at)
	var parts_in := 0
	for round in ROUNDS:
		t._select("leather")
		var r: Dictionary = a.request_place(1, "", t._top_target(site))
		var id := int(r.get("id", -1))
		if id < 0:
			continue
		a.request_craft_choose(1, id, "leather_bellows")
		t._select("chert_flake")
		load("res://tests/build_helper.gd").set_parts(a, id)
		for i in 4:
			t.tick(5000)
			if int(a.entities.get_entity(id).get("stage", 0)) == 0:   # a practised hand needs fewer strokes
				load("res://tests/build_helper.gd").stroke(a, id)
		if a.count_item(1, "plank") == 0:
			parts_in += 1
		t.tick(1000)
		a.request_craft_take_back(1, id)
		_pick_up_all(t, a, at)
	var more := gains(before, ledger(a, at))
	t.check(parts_in == ROUNDS and more.is_empty() and a.count_item(1, "leather") == 1 and a.count_item(1, "plank") == 2,
		"a workpiece with parts put in, taken apart %d times, gives back one leather and two planks (%d with the planks in; %s)" % [
			ROUNDS, parts_in, ", ".join(more)])
	t._clear_inv()


## A kiln built brick by brick on a cold fire pit and taken down, three times:
## the bricks come back, no more (the sealing clay is lost).
static func _kiln(t, a: GameAuthority, site: Vector3i) -> void:
	_clear_site(t, a, site)
	t._clear_inv()
	t._stand(Vector3(site.x + 1.5, site.y + 1, site.z + 2.8))
	var base := Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)
	var fid: int = t.entities.add(Fires.make_fire(base))
	var need := int(Kiln.cfg()["bricks"])
	a.give(1, "fireclay_brick", need)
	var before := ledger(a, base)
	var built := 0
	for round in ROUNDS:
		var e := a.entities.get_entity(fid)
		e["stage"] = "out"
		for i in need:
			t._select("fireclay_brick")
			a.request_place(1, "", {"kind": "entity", "id": fid})
		if Kiln.walls_done(e):
			built += 1
		Kiln.take_down(a, 1, fid, e)
		_pick_up_all(t, a, base)
	var more := gains(before, ledger(a, base))
	t.check(built == ROUNDS and more.is_empty() and a.count_item(1, "fireclay_brick") == need,
		"a kiln of %d bricks built and taken down %d times gives back its bricks, no more (%d built, %d back; %s)" % [
			need, ROUNDS, built, a.count_item(1, "fireclay_brick"), ", ".join(more)])
	a.entities.remove(fid)
	t._clear_inv()


## Unfired clay slumping back into clay never gives more than its recipe took
## (Grok's review, 2026-12-24: one clay rolled 3 clay cores, and each core
## slumped back into a whole clay; whorls, loom weights and mud bricks the same).
## Every greenware item: a whole batch slumped one piece at a time, or as one
## stack, or carried into deep water, gives back at most the lumps it took.
static func _greenware_slump(t, a: GameAuthority, site: Vector3i) -> void:
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	var soak := float(Pottery.cfg()["slump_rain_h"]) + 0.1
	var bad: Array = []
	for item in GameData.items():
		if not Pottery.is_greenware(str(item)):
			continue
		var made := 1
		for rid in GameData.recipes():
			var r: Dictionary = GameData.recipe(rid)
			if str(r.get("output", "")) == str(item):
				made = maxi(made, int(r.get("count", 1)))
		var body := Pottery.body_of(str(item))
		var took := Pottery.clay_of(str(item))
		# One piece at a time on the ground.
		_clear_site(t, a, site)
		t._clear_inv()
		for _i in made:
			var id := a._spawn_item(Quality.make_stack(str(item)), at)
			var e := a.entities.get_entity(id)
			e["soak"] = soak
			Pottery.slumps(a, id, e)
		var one_by_one := int(ledger(a, at).get(body, 0))
		# The whole batch as one stack.
		_clear_site(t, a, site)
		var id2 := a._spawn_item(Quality.make_stack(str(item), made), at)
		var e2 := a.entities.get_entity(id2)
		e2["soak"] = soak
		Pottery.slumps(a, id2, e2)
		var as_stack := int(ledger(a, at).get(body, 0))
		# Carried into deep water.
		_clear_site(t, a, site)
		a.give(1, str(item), made)
		var saved := float(Pottery.cfg()["carried_soak_m"])
		Pottery.cfg()["carried_soak_m"] = -1.0   # any depth soaks it, for the check
		Pottery.slump_carried(a, 1)
		Pottery.cfg()["carried_soak_m"] = saved
		var carried := int(ledger(a, at).get(body, 0))
		t._clear_inv()
		if one_by_one > took or as_stack > took or carried > took:
			bad.append("%s x%d from %d %s: %d one by one, %d as a stack, %d carried" % [item, made, took, body, one_by_one, as_stack, carried])
	_clear_site(t, a, site)
	t.check(bad.is_empty(), "no unfired clay slumps back into more clay than its recipe took %s" % str(bad))
	t.check(Pottery.clay_of("unfired_clay_core") == 1 and is_equal_approx(Pottery.slump_share("unfired_clay_core") * 3.0, 1.0),
		"three clay cores share the one clay they were rolled from")

## Dropping one, part of a stack, a whole stack and everything carried, and
## picking it up again one at a time or as a pile: the count stays the same.
static func _drop_and_pick_up(t, a: GameAuthority, site: Vector3i) -> void:
	_clear_site(t, a, site)
	t._clear_inv()
	var stand := Vector3(site.x + 0.5, site.y + 1, site.z + 1.5)
	t._stand(stand)
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	a.give(1, "stick", 10)
	a.give(1, "chert_flake", 3)
	a.give(1, "dirt", 20)
	var before := ledger(a, at)
	for round in ROUNDS:
		t.tick(1000)
		a.request_drop(1, t._addr_of("stick"), 1, at)
		t.tick(1000)
		a.request_drop(1, t._addr_of("stick"), 4, at)
		t.tick(1000)
		a.request_drop(1, t._addr_of("chert_flake"), -1, at + Vector3(0.6, 0, 0))
		t.tick(1000)
		a.request_drop(1, t._addr_of("dirt"), GroundSpots.ALL_CARRIED, at + Vector3(-0.6, 0, 0))
		# Tap E takes one at a time from the sticks, hold E the rest.
		for id in a.entities.items_near(at, NEAR_M):
			t.tick(1000)
			a.request_interact(1, {"kind": "entity", "id": id})
		_pick_up_all(t, a, at)
	var after := ledger(a, at)
	var more := gains(before, after)
	t.check(more.is_empty() and a.count_item(1, "stick") == 10 and a.count_item(1, "chert_flake") == 3 and a.count_item(1, "dirt") == 20,
		"dropping one, some, a stack or all carried and picking them back up %d times keeps 10 sticks, 3 flakes and 20 dirt (%d, %d, %d; %s)" % [
			ROUNDS, a.count_item(1, "stick"), a.count_item(1, "chert_flake"), a.count_item(1, "dirt"), ", ".join(more)])
	t._clear_inv()


## Moving stacks between slots, splitting them, merging them back and
## shift-clicking them across: the totals stay the same.
static func _move_and_split(t, a: GameAuthority) -> void:
	t._clear_inv()
	var at := Vector3(a.players[1]["pos"])
	a.give(1, "stick", 30)
	a.give(1, "dirt", 40)
	var before := ledger(a, at)
	var inv := a.inventory(1)
	var hb := Inventory.hotbar_size(inv)
	for round in ROUNDS:
		var from: String = t._addr_of("stick")
		a.request_move(1, from, "hotbar:%d" % (hb - 1), 7)        # split some off
		a.request_move(1, "hotbar:%d" % (hb - 1), "hotbar:%d" % (hb - 2), 3)   # split again
		a.request_move(1, "hotbar:%d" % (hb - 2), from)           # merge back
		a.request_move(1, from, "hotbar:%d" % (hb - 1), 100)      # more than it holds
		a.request_quick_move(1, t._addr_of("dirt"))               # shift-click across
		a.request_quick_move(1, t._addr_of("dirt"))
		var any: String = t._addr_of("stick")
		a.request_move(1, any, any, 5)                            # onto itself
	var more := gains(before, ledger(a, at))
	t.check(more.is_empty() and a.count_item(1, "stick") == 30 and a.count_item(1, "dirt") == 40,
		"moving, splitting, merging and shift-clicking stacks %d times keeps 30 sticks and 40 dirt (%d, %d; %s)" % [
			ROUNDS, a.count_item(1, "stick"), a.count_item(1, "dirt"), ", ".join(more)])
	t._clear_inv()


## A beam run records multiple timbers in a single stack. Dismantling when
## just one fits must drop precisely the rest, not delete them.
static func _partial_beam(t, a: GameAuthority, site: Vector3i, start: Vector3i, pb: Vector3i, at: Vector3) -> void:
	t._clear_inv()
	var inv := a.inventory(1)
	var saved_back = inv["back"][0]
	var belt_idx := Inventory.WORN_SLOTS.find("belt")
	var saved_belt = inv["worn"][belt_idx]
	inv["back"][0] = null
	inv["worn"][belt_idx] = null
	var lim := Inventory.stack_limit("hewn_beam")
	a.give_stack(1, t._beam_stack("hewn_beam", lim, "oak", "seasoned"))
	t.tick(5000)
	var built: Dictionary = t._run_to("hewn_beam", start, "high", "", t._side_target(pb, Vector3i(-1, 0, 0), 0.5))
	var id := int(built.get("beam", -1))
	var rec: Dictionary = a.beams.get(id, {})
	t.check(built.get("ok", false) and not rec.is_empty() and int(rec["stacks"][0]["count"]) > 1, "partial recovery fixture builds a run from a multi-timber stack")
	if not rec.is_empty():
		var count := int(rec["stacks"][0]["count"])
		var bar: Array = inv["hotbar"]
		_fill_recovery_bar(bar)
		bar[0] = t._beam_stack("hewn_beam", lim - 1, "oak", "seasoned")
		var before := int(ledger(a, at).get("hewn_beam", 0))
		a.players[1]["last_swing"] = -100000
		var r := a.request_swing(1, {"kind": "voxel", "micro": (start + Vector3i(1, 0, 0)) * 2, "normal": Vector3i(0, 0, 1)})
		var drop := a.entities.get_entity(int(r.get("item_entity", -1)))
		t.check(r.get("ok", false) and not a.beams.has(id) and a.count_item(1, "hewn_beam") == lim, "dismantling a beam run fills the one available timber space")
		t.check(int(ledger(a, at).get("hewn_beam", 0)) == before + count and int(drop.get("count", 0)) == count - 1,
			"all remaining timbers fall at the dismantled run instead of vanishing")
	t._clear_inv()
	inv["back"][0] = saved_back
	inv["worn"][belt_idx] = saved_belt


## Isolated players exercise the host's real workpiece and storage requests.
static func _partial_recovery(t, a: GameAuthority, site: Vector3i) -> void:
	var pid := 7205
	var at := Vector3(site) + Vector3(0.5, 1.0, 0.5)
	a.add_player(pid, at + Vector3(0, 0, -1.0))
	var bar: Array = a.inventory(pid)["hotbar"]
	var lim := Inventory.stack_limit("stick")
	var hazel := Quality.make_stack("stick", 1, [{"material": "hazel", "condition": "seasoned"}])
	var birch := Quality.make_stack("stick", 1, [{"material": "birch", "condition": "seasoned"}])
	Bundles.apply(birch, {"birch/seasoned": 1, "oak/seasoned": 2})
	# The saved form of the first completed stage of a drying rack.
	var wp := Crafting.make_workpiece(hazel, at, "ground")
	wp["recipe"] = "drying_rack"
	wp["stage"] = 1
	wp["taken"] = {"stick": [birch]}
	var wid := a.entities.add(wp, true)
	_fill_recovery_bar(bar)
	bar[0] = Quality.make_stack("stick", lim - 2, [{"material": "hazel", "condition": "seasoned"}])
	var ids := a.entities.entities.keys()
	var r := a.request_craft_take_back(pid, wid)
	t.check(r.get("ok", false) and a.entities.get_entity(wid).is_empty()
		and Bundles.kinds(bar[0]) == {"hazel/seasoned": lim - 1, "birch/seasoned": 1},
		"abandoning a partly made rack returns the stock and first stick with their exact kinds")
	var dropped := {}
	for id in a.entities.items_near(at, 2.0):
		if not ids.has(id):
			dropped = a.entities.get_entity(id)
			a.entities.remove(id)
	t.check(not dropped.is_empty() and Bundles.kinds(dropped) == {"oak/seasoned": 2},
		"the two sticks that did not fit are dropped with their original wood")

	# A rack with two pieces of bark: a full inventory never loses the bark
	# or the rack, and partially taking it up keeps the other piece hanging.
	_fill_recovery_bar(bar)
	var rack := {"type": "rack", "pos": at, "rack": Quality.make_stack("drying_rack"),
		"stacks": [Quality.make_stack("birch_bark", 2)]}
	var rid := a.entities.add(rack, true)
	var target := {"kind": "entity", "id": rid}
	r = a.request_take_up(pid, target)
	t.check(not r.get("ok", true) and DryingRacks.piece_count(rack) == 2, "a full inventory cannot lose bark from the drying rack")
	var bark_limit := Inventory.stack_limit("birch_bark")
	bar[0] = Quality.make_stack("birch_bark", bark_limit - 1)
	r = a.request_take_up(pid, target)
	t.check(r.get("ok", false) and r.get("partial", false) and DryingRacks.piece_count(rack) == 1
		and a.count_item(pid, "birch_bark") == bark_limit, "hold E leaves the remaining bark hanging when only one fits")
	bar.fill(null)
	r = a.request_take_up(pid, target)
	t.check(r.get("ok", false) and a.entities.get_entity(rid).is_empty() and a.count_item(pid, "birch_bark") == 1
		and a.count_item(pid, "drying_rack") == 1, "retry recovers the remaining bark and the rack")
	a.entities.remove(rid)

	# Both boiling paths must refuse full pickup before other interactions;
	# a partial pickup preserves the contents and reports why they remain.
	for pot in [false, true]:
		_fill_recovery_bar(bar)
		var food := [{"item": "fish_boiled", "boiled": true, "done_h": 1.0},
			{"item": "fish_boiled", "boiled": true, "done_h": 1.0}]
		var vessel := {"type": "vessel", "pos": at, "stack": Quality.make_stack("bark_tub"), "food": food, "stones": []}
		if pot:
			vessel = Fires.make_fire(at)
			vessel["pot"] = {"stack": Quality.make_stack("clay_pot"), "food": food, "heat_h": 0.0}
		var vid := a.entities.add(vessel, true)
		target = {"kind": "entity", "id": vid}
		var before := vessel.duplicate(true)
		r = a.request_interact(pid, target)
		t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("No room") and vessel == before,
			"full inventory leaves the cooked food intact in the %s and explains why" % ("pot" if pot else "tub"))
		var fish_lim := Inventory.stack_limit("fish_boiled")
		bar[0] = Quality.make_stack("fish_boiled", fish_lim - 1)
		r = a.request_interact(pid, target)
		t.check(r.get("action") == "take_boiled" and int(r.get("count", 0)) == 1 and food.size() == 1
			and a.count_item(pid, "fish_boiled") == fish_lim, "partial collection transfers just one cooked portion")
		bar.fill(null)
		r = a.request_interact(pid, target)
		t.check(r.get("action") == "take_boiled" and food.is_empty() and a.count_item(pid, "fish_boiled") == 1, "retry recovers the final portion")
		r = a.request_interact(pid, target)
		t.check(r.get("ok", false) and a.count_item(pid, "clay_pot" if pot else "bark_tub") == 1, "empty cooking vessel can be recovered")
		a.entities.remove(vid)
	a.players.erase(pid)
	_broken_tool_recovery(t, a, site)


## A light knife fits a bark pouch, but the surviving stick does not. A
## tool can wear there during assembly without either hand becoming free.
static func _broken_tool_recovery(t, a: GameAuthority, site: Vector3i) -> void:
	var pid := 7206
	var at := Vector3(site) + Vector3(0.5, 1.0, 0.5)
	a.add_player(pid, at)
	var inv := a.inventory(pid)
	var bar: Array = inv["hotbar"]
	for i in bar.size():
		bar[i] = Quality.make_stack("dirt", 1)
	bar[0] = Quality.make_stack("stone_axe_head")
	bar[1] = Quality.make_stack("cordage")
	inv["offhand"][0] = Quality.make_stack("haft")
	inv["worn"][Inventory.WORN_SLOTS.find("belt")] = Quality.make_stack("leather_belt")
	var knife := Quality.make_stack("stone_knife")
	knife["dur"] = 1
	var expected := {}
	# Pick a deterministic surviving-handle roll, without changing the world clock.
	for i in 20:
		knife["q"] = 30.0 + float(i)
		expected = Salvage.broken_tool(a, knife)
		if not expected.is_empty():
			break
	var pouch := Quality.make_stack("bark_pouch")
	pouch["contents"] = [knife, null]
	Belt.hangs(inv)[0] = pouch
	t.check(not expected.is_empty() and Inventory.refuse(inv, "pouch:0", knife) == ""
		and Inventory.refuse(inv, "pouch:0", expected) != "",
		"the worn knife fits the pouch, but its surviving handle cannot")
	var ids := a.entities.entities.keys()
	var r := a.request_hand_work(pid)
	t.check(r.get("ok", false) and r.get("broke", "") == "stone_knife" and Inventory.get_slot(inv, "pouch:0") == null
		and a.count_item(pid, "stone_axe_head") == 1 and a.count_item(pid, "cordage") == 1 and inv["offhand"][0] != null,
		"hand assembly wears the pouch knife without consuming unfinished axe parts")
	var found := {}
	for id in a.entities.items_near(at, 2.0):
		if not ids.has(id):
			found = GameAuthority.entity_stack(a.entities.get_entity(id))
			a.entities.remove(id)
	t.check(not found.is_empty() and found == expected, "the surviving handle falls nearby instead of vanishing")
	a.players.erase(pid)


static func _fill_recovery_bar(bar: Array) -> void:
	for i in bar.size():
		bar[i] = Quality.make_stack("chert_flake", Inventory.stack_limit("chert_flake"))


## Include loose returns as well as inventory, so a duplicated ground
## stack is visible even when all expected items fit on the hotbar.
static func snapshot(a: GameAuthority) -> Dictionary:
	var at: Vector3 = a.players[1]["pos"]
	var mass := Inventory.weight(a.inventory(1))
	for id in a.entities.items_near(at, NEAR_M):
		mass += Inventory.stack_weight(a.entities.get_entity(id))
	return {"counts": ledger(a, at), "mass": mass}


static func returned(t, a: GameAuthority, before: Dictionary, parts: Dictionary, label: String) -> void:
	var expected: Dictionary = before["counts"].duplicate()
	var mass := float(before["mass"])
	for item in parts:
		expected[item] = int(expected.get(item, 0)) + int(parts[item])
		mass += Inventory.unit_weight(item) * int(parts[item])
	var after := snapshot(a)
	t.check(after["counts"] == expected and absf(float(after["mass"]) - mass) < 0.0001,
		"%s returns exactly the expected count and mass (extra %s, missing %s)" % [label, gains(expected, after["counts"]), gains(after["counts"], expected)])


static func _marker_retry(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var at := Vector3(site) + Vector3(0.5, 1, 0.5)
	t._stand(at + Vector3(0, 0, -1.2))
	a.give(1, "stick", 1)
	a.give(1, "cloth", 1)
	t._select("stick")
	var ground: Dictionary = load("res://tests/smoke_trail_markers.gd")._ground(site, at, true)
	var id := int(a.request_place(1, "", ground).get("id", -1))
	var target := {"kind": "entity", "id": id, "position": at + Vector3.UP}
	t._select("cloth")
	var tied := a.request_place(1, "", target)
	t.check(tied.get("action", "") == "marker_tie", "made a tied marker for the full inventory retry")
	if not tied.get("ok", false):
		return
	var bar: Array = a.inventory(1)["hotbar"]
	_fill_recovery_bar(bar)
	_fill_recovery_bar(Inventory.pack(a.inventory(1)))
	bar[0] = null
	var before := snapshot(a)
	for attempt in 2:
		var r := a.request_interact(1, target)
		t.check(not r.get("ok", false) and snapshot(a) == before and a.entities.get_entity(id).has("tie"),
			"one free slot cannot duplicate the marker stick on attempt %d" % (attempt + 1))
	bar[1] = null
	before = snapshot(a)
	a.request_interact(1, target)
	returned(t, a, before, {"stick": 1, "cloth": 1}, "tied marker")
	t._clear_inv()
