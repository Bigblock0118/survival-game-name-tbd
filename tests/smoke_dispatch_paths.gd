extends RefCounted
## Exercises high-loss hold-E paths through GameAuthority.request_take_up.


static func run(t, site: Vector3i) -> void:
	print("-- hold E dispatch: ovens, mills, machines, mortars and vessels")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen: bool = a.survival_frozen
	var saved_back = a.inventory(1)["back"][0]
	a.survival_frozen = true
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for dispatch recovery")
	if site == Vector3i(-1, -1, -1):
		a.survival_frozen = saved_frozen
		return
	t._clear_inv()
	_oven(t, a, site)
	_waterwheel(t, a)
	_mortar(t, a, site)
	_tub(t, a, site)
	_drive(t, a, site)   # last: the drive needs the site's whole flat run
	t._clear_inv()
	a.inventory(1)["back"][0] = saved_back
	t._stand(saved_pos)
	a.survival_frozen = saved_frozen


static func _oven(t, a: GameAuthority, site: Vector3i) -> void:
	var fire_id: int = a.entities.add(Fires.make_fire(Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)))
	t._stand(Vector3(site.x + 1.5, site.y + 1, site.z + 2.6))
	var oven_test: GDScript = load("res://tests/smoke_oven.gd")
	oven_test._build(t, a, fire_id)
	var e: Dictionary = a.entities.get_entity(fire_id)
	if e.is_empty():
		t.check(false, "the oven test fire remains in the world")
		return
	e["stage"] = "out"
	e["burn_h"] = 0.0
	e["heat_v"] = 0.0
	var oven: Dictionary = e["oven"]
	oven["dry"] = 0.0
	oven["fired_n"] = 0
	var cob: int = int(Oven.cfg()["cob"])
	var r: Dictionary = a.request_take_up(1, {"kind": "entity", "id": fire_id})
	t.check(r.get("ok", false) and r.get("action", "") == "take_down_oven" and not Oven.built(e)
		and a.count_item(1, "cob") == cob and not a.entities.get_entity(fire_id).is_empty(),
		"request_take_up returns the cold oven's cob once and leaves the fire pit")
	a.request_take_up(1, {"kind": "entity", "id": fire_id})
	t.check(a.count_item(1, "cob") == cob, "a second hold on the fire pit does not duplicate cob")
	a.entities.remove(fire_id)


static func _waterwheel(t, a: GameAuthority) -> void:
	t._clear_inv()
	a.give(1, Mills.WATER_ITEM, 1)
	t._select(Mills.WATER_ITEM)
	var id: int = -1
	var why := ""
	for z in range(180, 420, 7):
		for side in [1, -1]:
			var b := _bank(t.world, z, side)
			if b.y < 0:
				continue
			t._stand(Vector3(b.x + 0.5 + side * 2.0, b.y + 1, b.z + 0.5))
			var r: Dictionary = a.request_place(1, "", t._top_target(b))
			if r.get("ok", false):
				id = int(r["id"])
				break
			why = str(r.get("reason", ""))
		if id > 0:
			break
	t.check(id > 0, "a waterwheel can be placed for the take-up path (%s)" % why)
	if id <= 0:
		return
	var mill: Dictionary = a.entities.get_entity(id)
	(mill["done"] as Array).append(Quality.make_stack("grain_flour", 1))
	var r: Dictionary = a.request_take_up(1, {"kind": "entity", "id": id})
	t.check(r.get("ok", false) and a.entities.get_entity(id).is_empty()
		and a.count_item(1, "grain_flour") == 1 and a.count_item(1, Mills.WATER_ITEM) == 1,
		"request_take_up returns the mill's flour and waterwheel kit once")
	var again: Dictionary = a.request_take_up(1, {"kind": "entity", "id": id})
	t.check(not again.get("ok", false) and a.count_item(1, "grain_flour") == 1 and a.count_item(1, Mills.WATER_ITEM) == 1, "a second hold does not duplicate the mill load or kit")


static func _bank(w: VoxelWorld, z: int, side: int) -> Vector3i:
	var river: FastNoiseLite = w.gen._noises()["river"]
	var x: int = int(round(WorldGenerator.river_center(z, w.gen.seed, river, 0)))
	for k in 40:
		var cx: int = x + side * k
		if w.water_surface(cx, z) < 0:
			var y: int = w.surface_block_y(cx, z)
			if y >= 0:
				return Vector3i(cx, y, z)
	return Vector3i(-1, -1, -1)


static func _drive(t, a: GameAuthority, site: Vector3i) -> void:
	var power_test: GDScript = load("res://tests/smoke_power.gd")
	var ids: Dictionary = power_test._drive(t, a, site)
	if ids.is_empty():
		return
	var machine_id: int = int(ids["machine"])
	var input := ""
	for item in ["copper_ore", "bone", "granite_rubble"]:
		if Machines.accepts("stamp_mill", item):
			input = item
			break
	t.check(input != "", "the stamp mill has a take-up input")
	if input != "":
		a.give(1, input, 1)
		t._select(input)
		var placed: Dictionary = a.request_place(1, "", {"kind": "entity", "id": machine_id})
		t.check(placed.get("ok", false) and a.count_item(1, input) == 0, "a load enters the stamp mill before hold E")
		if placed.get("ok", false):
			var r: Dictionary = a.request_take_up(1, {"kind": "entity", "id": machine_id})
			t.check(r.get("ok", false) and a.entities.get_entity(machine_id).is_empty()
				and a.count_item(1, input) == 1 and a.count_item(1, "stamp_mill") == 1,
				"request_take_up returns the machine's load and kit exactly once")
			var again: Dictionary = a.request_take_up(1, {"kind": "entity", "id": machine_id})
			t.check(not again.get("ok", false) and a.count_item(1, input) == 1 and a.count_item(1, "stamp_mill") == 1,
				"a second hold on the removed machine gives nothing back")
	var shaft_id: int = int(ids["s0"])
	var shaft: Dictionary = a.request_take_up(1, {"kind": "entity", "id": shaft_id})
	t.check(shaft.get("ok", false) and a.entities.get_entity(shaft_id).is_empty() and a.count_item(1, "line_shaft") == 1,
		"request_take_up returns a connected shaft kit once")
	for key in ["s1", "s2", "s3", "gear", "mill"]:
		var id: int = int(ids.get(key, -1))
		if id > 0 and not a.entities.get_entity(id).is_empty():
			a.entities.remove(id)


static func _mortar(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var b := site + Vector3i(0, 0, 1)
	t._stand(Vector3(b) + Vector3(0.5, 1.0, 2.0))
	a.give(1, "mortar_stone", 1)
	t._select("mortar_stone")
	var placed: Dictionary = a.request_place(1, "", t._top_target(b))
	var id: int = int(placed.get("id", -1))
	t.check(placed.get("ok", false) and id > 0, "a mortar is set down for take-up")
	if id <= 0:
		return
	var target := {"kind": "entity", "id": id}
	a.give(1, "acorns", 2)
	t._select("acorns")
	for i in 2:
		a.request_place(1, "", target)
	var r: Dictionary = a.request_take_up(1, target)
	t.check(r.get("ok", false) and a.entities.get_entity(id).is_empty()
		and a.count_item(1, "acorns") == 2 and a.count_item(1, "mortar_stone") == 1,
		"request_take_up returns loaded mortar contents and the stone once")
	var again: Dictionary = a.request_take_up(1, target)
	t.check(not again.get("ok", false) and a.count_item(1, "acorns") == 2 and a.count_item(1, "mortar_stone") == 1,
		"a second hold on the removed mortar gives nothing back")


static func _tub(t, a: GameAuthority, site: Vector3i) -> void:
	var pid := 7207
	var at := Vector3(site) + Vector3(0.5, 1.0, 0.5)
	a.add_player(pid, at + Vector3(0, 0, -1.0))
	var food := [{"item": "fish_boiled", "boiled": true, "done_h": 1.0},
		{"item": "fish_boiled", "boiled": true, "done_h": 1.0}]
	var vessel := {"type": "vessel", "pos": at, "stack": Quality.make_stack("bark_tub"), "food": food, "stones": []}
	var id: int = a.entities.add(vessel, true)
	var target := {"kind": "entity", "id": id}
	var inv: Dictionary = a.inventory(pid)
	_fill_inventory(inv)
	var bar: Array = inv["hotbar"]
	var fish_limit: int = Inventory.stack_limit("fish_boiled")
	bar[0] = Quality.make_stack("fish_boiled", fish_limit - 1)
	var r: Dictionary = a.request_take_up(pid, target)
	t.check(r.get("ok", false) and r.get("partial", false) and not a.entities.get_entity(id).is_empty()
		and (vessel["food"] as Array).size() == 1 and a.count_item(pid, "fish_boiled") == fish_limit,
		"a full inventory takes one fish and leaves the other in the tub")
	_clear_inventory(inv)
	r = a.request_take_up(pid, target)
	t.check(r.get("ok", false) and a.entities.get_entity(id).is_empty()
		and a.count_item(pid, "fish_boiled") == 1 and a.count_item(pid, "bark_tub") == 1,
		"a second hold returns the last fish and the empty tub")
	if not a.entities.get_entity(id).is_empty():
		a.entities.remove(id)
	_clear_inventory(inv)
	a.players.erase(pid)


static func _fill_inventory(inv: Dictionary) -> void:
	for addr in Inventory.addresses(inv):
		if addr != "back:0" and addr != "offhand:0" and Inventory.get_slot(inv, addr) == null:
			Inventory._put(inv, addr, Quality.make_stack("chert_flake", Inventory.stack_limit("chert_flake")))


static func _clear_inventory(inv: Dictionary) -> void:
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = null
	var pack := Inventory.pack(inv)
	for i in pack.size():
		pack[i] = null
	if inv.has("offhand"):
		inv["offhand"][0] = null
	if inv.has("map"):
		inv["map"][0] = null