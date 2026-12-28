extends RefCounted
## Smoke checks for items not named in other tests (T-0216):
## class tunics/vest via PlayerLook + Classes.refit, live fish from traps into a pond,
## raw/cooked/boiled shellfish, cooked mushrooms, dried seaweeds, scraped hide drying,
## carcass source for bear_pelt, and constant checks for hand_piece / log_raft.
## Discovered automatically by tests/step_finder.gd (`static func run(t)`).

const TEMP_PID := 942

const CLASS_TUNICS := [
	["carpenter", "carpenter_tunic"],
	["firekeeper", "firekeeper_tunic"],
	["forager", "forager_tunic"],
	["herder", "herder_vest"],
	["miller", "miller_tunic"],
	["potter", "potter_tunic"],
	["smith", "smith_tunic"],
	["toolmaker", "toolmaker_tunic"],
]

const LIVE_FISH := [
	["bream", "live_bream"],
	["eel", "live_eel"],
	["perch", "live_perch"],
	["roach", "live_roach"],
	["rudd", "live_rudd"],
	["trout", "live_trout"],
]

const SHELLFISH := [
	["cockles_raw", "cockles_cooked", "cockles_boiled"],
	["crab_raw", "crab_cooked", "crab_boiled"],
	["lobster_raw", "lobster_cooked", "lobster_boiled"],
	["oysters_raw", "oysters_cooked", "oysters_boiled"],
	["razor_clams_raw", "razor_clams_cooked", "razor_clams_boiled"],
	["scallops_raw", "scallops_cooked", "scallops_boiled"],
	["soft_clams_raw", "soft_clams_cooked", "soft_clams_boiled"],
	["whelks_raw", "whelks_cooked", "whelks_boiled"],
	["winkles_raw", "winkles_cooked", "winkles_boiled"],
]

const MUSHROOMS := [
	["cep", "cep_cooked", false],
	["chanterelle", "chanterelle_cooked", false],
	["false_chanterelle", "false_chanterelle_cooked", true],
	["puffball", "puffball_cooked", false],
]

const SEAWEEDS := [
	["dulse", "dulse_dried"],
	["kelp", "kelp_dried"],
]

const HIDE_DRYING := [
	["badger_pelt_scraped", "badger_rawhide"],
	["bear_pelt_scraped", "bear_rawhide"],
	["seal_skin_scraped", "seal_rawhide"],
	["walrus_hide_scraped", "walrus_rawhide"],
]


static func run(t) -> void:
	print("-- Item gaps: tunics, live fish, shellfish, mushrooms, seaweed, hides (T-0216)")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen: bool = a.survival_frozen
	var saved_clock: float = a.clock.hours
	var saved_inv: Dictionary = a.inventory(1).duplicate(true)
	var saved_vitals: Dictionary = a.vitals(1).duplicate(true)
	var saved_fungi = a.players[1].get("fungi", null)
	if saved_fungi is Dictionary:
		saved_fungi = (saved_fungi as Dictionary).duplicate(true)
	a.survival_frozen = true

	_check_constants(t)
	_check_class_tunics(t, a)
	_check_shellfish_sources(t, a)
	_check_cooking_and_boiling(t, a)
	_check_mushrooms(t, a)
	_check_drying(t, a)
	_check_live_fish(t, a)

	a.players.erase(TEMP_PID)
	a.clock.hours = saved_clock
	a.players[1]["inv"] = saved_inv
	a.players[1]["vitals"] = saved_vitals
	if saved_fungi == null:
		a.players[1].erase("fungi")
	else:
		a.players[1]["fungi"] = saved_fungi
	a.inventory_changed.emit(1)
	a.update_player_position(1, saved_pos)
	a.survival_frozen = saved_frozen


static func _check_constants(t) -> void:
	# Already tested end-to-end via constants in smoke_hand_joins.gd and smoke_boats.gd.
	t.check(HandAssembly.PIECE == "hand_piece" and GameData.has_item("hand_piece"),
		"HandAssembly.PIECE names hand_piece")
	t.check(Rafts.ITEM == "log_raft" and GameData.has_item("log_raft"),
		"Rafts.ITEM names log_raft")


static func _check_class_tunics(t, a: GameAuthority) -> void:
	var shirt_i := Inventory.WORN_SLOTS.find("shirt")
	var shirt_addr := "worn:%d" % shirt_i
	for pair in CLASS_TUNICS:
		var cls := str(pair[0])
		var tunic := str(pair[1])
		a.players.erase(TEMP_PID)
		a.add_player(TEMP_PID, Vector3(0, 40, 0))
		var r: Dictionary = PlayerLook.request(a, TEMP_PID, {"body": "male", "skin": 1, "class": cls})
		var worn: Array = a.players[TEMP_PID]["inv"]["worn"]
		var got := "" if worn[shirt_i] == null else str(worn[shirt_i]["item"])
		t.check(bool(r.get("ok", false)) and got == tunic,
			"%s class starts wearing %s (%s)" % [cls, tunic, got])
		# Refit swaps a rough fibre tunic back to the class tunic.
		worn[shirt_i] = Quality.make_stack("rough_fibre_tunic")
		Classes.refit(a, TEMP_PID)
		got = "" if worn[shirt_i] == null else str(worn[shirt_i]["item"])
		t.check(got == tunic, "%s refit replaces rough_fibre_tunic with %s" % [cls, tunic])
		# Can take off and re-wear the tunic through request_move.
		var take_r: Dictionary = a.request_move(TEMP_PID, shirt_addr, "hotbar:0")
		var wear_r: Dictionary = a.request_move(TEMP_PID, "hotbar:0", shirt_addr)
		got = "" if worn[shirt_i] == null else str(worn[shirt_i]["item"])
		t.check(bool(take_r.get("ok", false)) and bool(wear_r.get("ok", false)) and got == tunic,
			"%s can be removed and worn again" % tunic)
	a.players.erase(TEMP_PID)


static func _check_shellfish_sources(t, a: GameAuthority) -> void:
	t._clear_inv()
	var spot := Vector3(0.5, 30.0, 0.5)
	var sid: int = a.entities.add(Gathering.make_plant("scallops", spot))
	var sr: Dictionary = Gathering.gather_plant(a, 1, sid, a.entities.get_entity(sid))
	t.check(bool(sr.get("ok", false)) and a.count_item(1, "scallops_raw") == 3,
		"scallops gather into scallops_raw x3 (%s)" % str(sr))
	a.entities.remove(sid)
	var wid: int = a.entities.add(Gathering.make_plant("whelks", spot))
	var wr: Dictionary = Gathering.gather_plant(a, 1, wid, a.entities.get_entity(wid))
	t.check(bool(wr.get("ok", false)) and a.count_item(1, "whelks_raw") == 2,
		"whelks gather into whelks_raw x2 (%s)" % str(wr))
	a.entities.remove(wid)
	var cid: int = a.entities.add(Gathering.make_plant("soft_clams", spot))
	var ce: Dictionary = a.entities.get_entity(cid)
	var gives: Array = GameData.plant("soft_clams").get("gives", [])
	t.check(Gathering.plant_dug(ce) and Gathering.can_dig_plant("digging_stick_improvised", ce)
		and not gives.is_empty() and str((gives[0] as Dictionary).get("item", "")) == "soft_clams_raw",
		"soft_clams are dug with a digging stick and yield soft_clams_raw")
	a.entities.remove(cid)
	# Also confirm bear_pelt comes from the bear carcass skinning step in data.
	var bear_found := false
	var bear_steps: Array = Animals.cfg("carcass").get("bear", {}).get("steps", [])
	for step_row in bear_steps:
		if step_row is Dictionary:
			for g in step_row.get("gives", []):
				if g is Array and g.size() > 0 and str(g[0]) == "bear_pelt":
					bear_found = true
	t.check(bear_found, "bear carcass yields bear_pelt")


static func _cook_once(a: GameAuthority, raw_id: String, pos: Vector3) -> String:
	var ck: Dictionary = Spoilage.cook_entry(raw_id, Quality.make_stack(raw_id))
	var fid: int = a.entities.add({
		"type": "fire", "pos": pos, "stage": "fuel", "stage_h": 0.0,
		"lay": [], "tinder": {}, "cook": [ck], "burn_h": 4.0, "heat_v": 0.0, "ash": 0.0, "drill": 0,
	})
	var e: Dictionary = a.entities.get_entity(fid)
	for _i in 60:
		Fires.step(e, 0.05)
		if bool(ck.get("cooked", false)):
			break
	var out_id := str(ck.get("item", ""))
	a.entities.remove(fid)
	return out_id


static func _boil_once(a: GameAuthority, raw_id: String, pos: Vector3) -> String:
	var pot := Quality.make_stack("clay_pot")
	pot["water_l"] = 1.5
	var f: Dictionary = Spoilage.cook_entry(raw_id, Quality.make_stack(raw_id))
	var fid: int = a.entities.add({
		"type": "fire", "pos": pos, "stage": "embers", "stage_h": 0.0,
		"lay": [], "tinder": {}, "cook": [], "burn_h": 4.0, "heat_v": 0.0, "ash": 0.0, "drill": 0,
		"pot": {"stack": pot, "heat_h": 10.0, "food": [f]},
	})
	var e: Dictionary = a.entities.get_entity(fid)
	for _i in 60:
		Boiling.step(e, 0.05)
		if bool(f.get("boiled", false)):
			break
	var out_id := str(f.get("item", ""))
	a.entities.remove(fid)
	return out_id


static func _eat_check(t, a: GameAuthority, item_id: String) -> void:
	t._clear_inv()
	var v := a.vitals(1)
	v["kcal"] = 500.0
	v["stomach"] = 0.0
	v["fullness"] = 0.0
	a.give(1, item_id, 1)
	t._select(item_id)
	var er: Dictionary = a.request_eat(1, "")
	t.check(bool(er.get("ok", false)) and a.count_item(1, item_id) == 0,
		"%s can be eaten (%s)" % [item_id, str(er.get("reason", ""))])


static func _check_cooking_and_boiling(t, a: GameAuthority) -> void:
	var pos: Vector3 = a.players[1]["pos"] + Vector3(1.2, 0.0, 0.0)
	for row in SHELLFISH:
		var raw_id := str(row[0])
		var want_cooked := str(row[1])
		var want_boiled := str(row[2])
		var got_c := _cook_once(a, raw_id, pos)
		t.check(got_c == want_cooked, "%s cooks into %s (%s)" % [raw_id, want_cooked, got_c])
		_eat_check(t, a, want_cooked)
		var got_b := _boil_once(a, raw_id, pos)
		t.check(got_b == want_boiled, "%s boils into %s (%s)" % [raw_id, want_boiled, got_b])
		_eat_check(t, a, want_boiled)


static func _check_mushrooms(t, a: GameAuthority) -> void:
	var pos: Vector3 = a.players[1]["pos"] + Vector3(1.2, 0.0, 0.0)
	for row in MUSHROOMS:
		var raw_id := str(row[0])
		var want_cooked := str(row[1])
		var is_poison := bool(row[2])
		var got_c := _cook_once(a, raw_id, pos)
		t.check(got_c == want_cooked, "%s cooks into %s (%s)" % [raw_id, want_cooked, got_c])
		var got_b := _boil_once(a, raw_id, pos)
		t.check(got_b == want_cooked, "%s boils into %s (%s)" % [raw_id, want_cooked, got_b])
		t.check(GameData.item(want_cooked).has("poison") == is_poison,
			"%s poison flag matches data (%s)" % [want_cooked, str(is_poison)])
		_eat_check(t, a, want_cooked)


static func _check_drying(t, a: GameAuthority) -> void:
	var pos: Vector3 = a.players[1]["pos"] + Vector3(1.0, 0.0, 0.0)
	# A lit fire beside the rack speeds drying so hides finish before spoiling.
	var fid: int = a.entities.add({
		"type": "fire", "pos": pos + Vector3(1.0, 0.0, 0.0), "stage": "fuel", "stage_h": 0.0,
		"lay": [], "tinder": {}, "cook": [], "burn_h": 200.0, "heat_v": 20.0, "ash": 0.0, "drill": 0,
	})
	for pair in SEAWEEDS:
		var raw_id := str(pair[0])
		var want_id := str(pair[1])
		var st := Quality.make_stack(raw_id)
		var rid: int = a.entities.add({"type": "rack", "pos": pos, "rack": {"item": "drying_rack", "count": 1}, "stacks": [st]}, true)
		var re: Dictionary = a.entities.get_entity(rid)
		var now_h: float = a.clock.hours
		for i in 48:
			DryingRacks.dry_food(a, re, 1.0, now_h + float(i + 1))
			if str(st["item"]) == want_id:
				break
		a.entities.remove(rid)
		t.check(str(st["item"]) == want_id, "%s dries on a rack into %s (%s)" % [raw_id, want_id, str(st["item"])])
		_eat_check(t, a, want_id)
	for pair in HIDE_DRYING:
		var raw_id := str(pair[0])
		var want_id := str(pair[1])
		var st := Quality.make_stack(raw_id)
		var rid: int = a.entities.add({"type": "rack", "pos": pos, "rack": {"item": "drying_rack", "count": 1}, "stacks": [st]}, true)
		var re: Dictionary = a.entities.get_entity(rid)
		var now_h: float = a.clock.hours
		for i in 72:
			DryingRacks.dry_food(a, re, 1.0, now_h + float(i + 1))
			if str(st["item"]) == want_id:
				break
		a.entities.remove(rid)
		t.check(str(st["item"]) == want_id, "%s dries on a rack into %s (%s)" % [raw_id, want_id, str(st["item"])])
	a.entities.remove(fid)


static func _check_live_fish(t, a: GameAuthority) -> void:
	var w: VoxelWorld = a.world
	var keep_pos: Vector3 = a.players[1]["pos"]
	var site: Vector3i = t._find_flat_site_near(keep_pos, 60.0)
	if site.x < 0:
		site = t._find_flat_site(floori(keep_pos.x) - 40, floori(keep_pos.z) - 40)
	t.check(site.x >= 0, "found a flat site for live fish pond")
	if site.x < 0:
		return
	var y := site.y
	var saved_blocks := {}
	for dx in range(5):
		for dz in range(5):
			var b := Vector3i(site.x + dx, y, site.z + dz - 1)
			saved_blocks[b] = w.get_block(b.x, b.y, b.z)
			w.set_block(b.x, b.y, b.z, VoxelDefs.WATER)
	var mid := Vector3(site.x + 2.5, y + 0.5, site.z + 1.5)
	a.update_player_position(1, Vector3(site.x - 1.0, y + 1.0, site.z + 1.5))
	var mc := Vector3i(int(mid.x / VoxelDefs.MICRO_SIZE), int((y + 0.75) / VoxelDefs.MICRO_SIZE), int(mid.z / VoxelDefs.MICRO_SIZE))
	for pair in LIVE_FISH:
		var sp := str(pair[0])
		var li := str(pair[1])
		t._clear_inv()
		var pot := Quality.make_stack("bark_container", 1)
		pot["water_l"] = WaterContainers.capacity("bark_container")
		a.give_stack(1, pot)
		var tid: int = a.entities.add({"type": "trap", "kind": "fish_trap", "pos": mid, "rolled_h": a.clock.hours,
			"catch": sp, "caught_h": a.clock.hours}, true)
		var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": tid})
		t.check(str(r.get("action", "")) == "take_live" and a.count_item(1, li) == 1
			and str(a.entities.get_entity(tid).get("catch", "")) == "",
			"fish_trap yields %s when carrying water (%s)" % [li, str(r.get("reason", r.get("action", "")))])
		a.entities.remove(tid)
		t._select(li)
		var rel: Dictionary = a.request_place(1, "", {"kind": "water", "micro": mc, "normal": Vector3i(0, 1, 0), "position": mid})
		t.check(str(rel.get("action", "")) == "let_out" and a.count_item(1, li) == 0,
			"%s releases back into pond (%s)" % [li, str(rel.get("reason", ""))])
		var fid := int(rel.get("id", -1))
		if fid >= 0:
			a.entities.remove(fid)
	for b in saved_blocks:
		var bi: Vector3i = b
		w.set_block(bi.x, bi.y, bi.z, int(saved_blocks[bi]))
