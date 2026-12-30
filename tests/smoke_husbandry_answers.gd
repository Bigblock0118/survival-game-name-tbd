extends RefCounted
## Smoke checks for Block's 2026-12-18 farming and husbandry answers: the
## compost heap (Q128), manure and pen ground (Q138), live animals carried
## with full needs that struggle free (Q139), and wild goats and sheep in the
## hills with milk and wool (Q333). Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Husbandry answers: compost, manure, carried animals, goats and sheep")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the husbandry answers tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	var inside := Vector3(site.x + 2.5, w.surface_block_y(site.x + 2, site.z + 2) + 1.0, site.z + 2.5)
	t._stand(inside)
	_compost(t, a, w, Vector3i(site.x + 8, site.y, site.z))
	t._stand(inside)
	var old := _pen(w, site)
	t.check(bool(Husbandry.pen_of(a, inside)["closed"]), "a ring of pen hurdles makes a closed pen")
	_manure(t, a, w, site, inside)
	_carried(t, a, inside)
	_goats_sheep(t, a, inside)
	for b in old:
		var bb: Vector3i = b
		w.set_block(bb.x, bb.y, bb.z, int(old[b]))
	for e in a.entities.typed("animal"):
		if Husbandry.is_kept(e) or e["species"] in ["goat", "sheep"]:
			a.entities.remove(int(e["id"]))
	for e in a.entities.typed("carcass"):
		a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## A ring of pen hurdles round a 6 x 6 patch at site; returns the old blocks.
static func _pen(w: VoxelWorld, site: Vector3i) -> Dictionary:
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
	return old


static func _data(t) -> void:
	var icons_ok := true
	for it in ["kid", "lamb", "compost_bin", "manure", "compost", "goat_hide", "goat_hide_scraped", "goat_hide_bare", "goat_rawhide",
			"sheepskin", "sheepskin_scraped", "sheepskin_brained", "sheepskin_fur", "sheep_rawhide", "raw_wool", "aurochs_horn"]:
		if BlockTextures.icon(it) == null:
			icons_ok = false
			print("   no icon: ", it)
	t.check(icons_ok, "every new husbandry item has an icon")
	var horns := 0
	for st in Butchery.steps({"kind": "aurochs"}):
		for g in st.get("gives", []):
			if str(g[0]) == "aurochs_horn":
				horns = int(g[1])
	t.check(horns == 2, "joining an aurochs gives its two horns (Block, question 3443: horns as an item)")
	var recipes_ok := true
	for r in ["compost_bin", "scrape_goat", "dehair_goat", "brain_tan_bare_goat", "thong_goat", "scrape_sheep", "brain_tan_sheep", "thong_sheep",
			"fur_cloak_sheep", "foot_wraps_sheep", "fur_mitts_sheep", "fur_hat_sheep"]:
		if GameData.recipe(r).is_empty():
			recipes_ok = false
	t.check(recipes_ok, "the compost bin, goat hide and sheepskin recipes exist")
	t.check(Animals.spec("goat").get("habitat", "") == "hills" and Animals.spec("sheep").get("habitat", "") == "hills"
		and Husbandry.live_item("goat", true) == "kid" and Husbandry.live_item("sheep", true) == "lamb",
		"wild goats and sheep live in the hills, and their young are caught as kids and lambs")
	var models_ok := true
	for sp in ["goat", "sheep"]:
		var m := AnimalModels.build(Animals.make(sp, Vector3.ZERO))
		var c := AnimalModels.build(Butchery.make(Animals.make(sp, Vector3.ZERO)), 3)
		if m == null or c == null:
			models_ok = false
		if m != null:
			m.free()
		if c != null:
			c.free()
	t.check(models_ok, "goats and sheep have live and carcass models")
	var ss := Butchery.steps(Butchery.make(Animals.make("sheep", Vector3.ZERO)))
	var gives: Array = ss[0]["gives"] if not ss.is_empty() else [[""]]
	t.check(str(gives[0][0]) == "sheepskin", "skinning a sheep gives a sheepskin")
	# Wool stuffing keeps warmth when wet better than grass.
	var plain := {"item": "fur_mitts", "q": 60.0, "stuffed": true}
	var wooly := {"item": "fur_mitts", "q": 60.0, "wool": true}
	t.check(Clothing.warmth(wooly, 0.0) > Clothing.warmth(plain, 0.0) and Clothing.warmth(wooly, 100.0) > Clothing.warmth(plain, 100.0),
		"mitts stuffed with wool are warmer than grass-stuffed ones, wet or dry")


static func _compost(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	var b := Vector3i(site.x + 5, w.surface_block_y(site.x + 5, site.z + 5), site.z + 5)
	t._stand(Vector3(b.x + 1.5, b.y + 1.0, b.z + 0.5))
	a.give(1, "compost_bin", 1)
	t._select("compost_bin")
	t.check(RightClick.sends(a, 1, "compost_bin", t._top_target(b)), "a compost bin right-clicked onto the ground is sent to the authority")
	var res := a.request_place(1, "", t._top_target(b))
	var id := int(res.get("id", -1))
	var e := a.entities.get_entity(id)
	t.check(res.get("ok", false) and e.get("type", "") == Compost.TYPE, "the compost bin is set down on the ground (%s)" % res.get("reason", ""))
	if e.is_empty():
		return
	var at := {"kind": "entity", "id": id}
	a.give(1, "stick", 1)
	t._select("stick")
	res = a.request_place(1, "", at)
	t.check(not res.get("ok", false) and a.count_item(1, "stick") == 1, "a stick won't go on the compost")
	a.give(1, "cut_grass", 8)
	t._select("cut_grass")
	t.check(RightClick.sends(a, 1, "cut_grass", at) and not RightClick.eats(a, 1, "cut_grass", at), "green waste aimed at the bin goes in")
	res = a.request_place(1, "", at)
	t.check(res.get("ok", false) and a.count_item(1, "cut_grass") == 0 and Compost.held_units(e) == 8, "8 cut grass go into the bin (%s)" % res.get("reason", ""))
	var full := {"loads": [[int(Compost.cfg()["capacity"]), 0.0]]}
	t.check(Compost.rot_pace(full, 0.0) > Compost.rot_pace(e, 0.0)
		and Compost.rot_pace(full, 5.0) == Compost.rot_pace(e, 5.0),
		"a full heap rots faster in freezing air, with no advantage at 5 C")
	Compost.step(a, e, 24.0)
	t.check(Compost.ready_count(e) == 0, "a day later it hasn't rotted yet")
	res = a.request_interact(1, at)
	t.check(res.get("action", "") == "inspect" and a.entities.get_entity(id).size() > 0, "E on an unready heap reads it and leaves the bin")
	Compost.step(a, e, 24.0 * 40.0)
	t.check(Compost.ready_count(e) == 2, "after its rot days 8 units of grass are 2 compost (%d)" % Compost.ready_count(e))
	res = a.request_interact(1, at)
	t.check(res.get("action", "") == "take_compost" and a.count_item(1, "compost") == 2, "E digs out the compost")
	res = a.request_interact(1, at)
	t.check(res.get("action", "") == "pick_up_compost_bin" and a.count_item(1, "compost_bin") == 1 and a.entities.get_entity(id).is_empty(),
		"E on the empty bin picks it back up")
	var ash := Farming.fertilizer("wood_ash")
	var comp := Farming.fertilizer("compost")
	var dung := Farming.fertilizer("manure")
	t.check(Farming.is_fertilizer("compost") and Farming.is_fertilizer("manure") and float(dung["add"]) > float(ash["add"])
		and float(dung["half_h"]) > float(ash["half_h"]) and float(comp["half_h"]) > float(ash["half_h"]),
		"compost and manure are fertilizers; manure feeds more than ash and both fade more slowly")


static func _manure(t, a: GameAuthority, w: VoxelWorld, site: Vector3i, inside: Vector3) -> void:
	# A kept boar standing on grass or dirt for two days.
	var boar := Animals.make("boar", inside)
	boar["kept"] = true
	boar["owner"] = 1
	boar["fed"] = 0.9
	boar["health"] = 90.0
	boar["born_h"] = a.clock.hours - 500.0
	boar["need_h"] = a.clock.hours - 48.0
	boar["manure_h"] = a.clock.hours - 48.0
	var bid := a.entities.add(boar)
	boar = a.entities.get_entity(bid)
	var gb := Husbandry.ground_under(inside)
	var tillable := Farming.tillable(w.ground_block(gb.x, gb.y, gb.z))
	var lying := 0
	for it in a.entities.near(inside, 3.0, "item"):
		if str(it.get("item", "")) == "manure":
			lying += 1
	Husbandry.step(a, bid, boar)
	var after := 0
	for it in a.entities.near(inside, 3.0, "item"):
		if str(it.get("item", "")) == "manure":
			after += 1
	t.check(after > lying, "a kept boar drops manure in its pen over game days (%d -> %d)" % [lying, after])
	t.check(not tillable or Husbandry.dung_at(a, gb) > 0.05, "the ground under a kept animal gains dung (%.3f)" % Husbandry.dung_at(a, gb))
	a.entities.remove(bid)
	for it in a.entities.near(inside, 3.0, "item"):
		if str(it.get("item", "")) == "manure":
			a.entities.remove(int(it["id"]))
	if not tillable:
		return
	# Tilling that ground gives a richer plot than the soil alone.
	var soil_nut := float(SoilNutrients.soil_levels(w, gb)["n"])
	var dung := Husbandry.dung_at(a, gb)
	var spread := PlantSpread.cfg()
	var daily := PlantSpread.creep_chance(a, gb, 24.0, spread)
	t.check(dung > 0.0 and daily > float(spread["creep_per_day"]),
		"grass beside dunged pen ground has a higher daily chance to return")
	var old := w.get_block_raw(gb.x, gb.y, gb.z)
	var above := w.get_block_raw(gb.x, gb.y + 1, gb.z)
	if above != VoxelDefs.AIR:
		w.set_block(gb.x, gb.y + 1, gb.z, VoxelDefs.AIR)
	for i in 40:
		var r := Farming.till(a, 1, "wooden_hoe", gb)
		if bool(r.get("completed", false)) or not r.get("ok", false):
			if not r.get("ok", false):
				print("   till refused: ", r.get("reason", ""))
			break
	var tilled := Farming.is_tilled(w.get_block(gb.x, gb.y, gb.z))
	t.check(tilled and float(Farming.plot(a, gb).get("n", 0.0)) > soil_nut + dung * 0.5,
		"tilling ground a pen stood on gives a richer plot (nitrogen %.2f, soil %.2f)" % [float(Farming.plot(a, gb).get("n", 0.0)), soil_nut])
	if tilled:
		a.give(1, "manure", 1)
		var addr: String = t._addr_of("manure")
		var f0 := Farming.fertility(a, gb)
		var res := Farming.fertilize(a, 1, addr, gb)
		t.check(res.get("ok", false) and Farming.fertility(a, gb) > f0 and float(Farming.plot(a, gb)["fert_half"]) > float(Farming.cfg()["fert_half_h"]),
			"manure worked into the plot raises fertility and fades more slowly than ash")
	w.set_block(gb.x, gb.y, gb.z, old)
	if above != VoxelDefs.AIR:
		w.set_block(gb.x, gb.y + 1, gb.z, above)


static func _carried(t, a: GameAuthority, inside: Vector3) -> void:
	t._clear_inv()
	var st := Quality.make_stack("piglet", 1)
	st["born_h"] = a.clock.hours - 24.0
	st["fed"] = 0.6
	st["health"] = 80.0
	a.give_stack(1, st)
	Husbandry.step_carried(a)
	var held = Inventory.get_slot(a.inventory(1), t._addr_of("piglet"))
	t.check(held != null and held.has("need_h"), "a carried piglet starts keeping its needs")
	held["need_h"] = a.clock.hours - 2.0
	held["born_h"] = a.clock.hours - 24.0
	Husbandry.step_carried(a)
	held = Inventory.get_slot(a.inventory(1), t._addr_of("piglet"))
	t.check(held != null and float(held["fed"]) < 0.6 and float(held["health"]) < 80.0,
		"carried for 2 game hours it gets hungrier and, with no water, weaker")
	var wild_before := _wild(a, "boar")
	held["need_h"] = a.clock.hours - 7.0
	Husbandry.step_carried(a)
	t.check(a.count_item(1, "piglet") == 0 and _wild(a, "boar") == wild_before + 1, "carried for hours more, it struggles free and runs off")
	# Carried too long while starving, it dies.
	var weak := Quality.make_stack("live_hare", 1)
	weak["fed"] = 0.0
	weak["health"] = 2.0
	weak["need_h"] = a.clock.hours - 1.0
	weak["held_h"] = 0.0
	weak["born_h"] = a.clock.hours - 500.0
	a.give_stack(1, weak)
	var carcasses := a.entities.typed("carcass").size()
	Husbandry.step_carried(a)
	t.check(a.count_item(1, "live_hare") == 0 and a.entities.typed("carcass").size() == carcasses + 1, "a starving carried hare dies and drops as a carcass")
	# A live animal dropped on the ground wriggles free at once.
	var drop := Quality.make_stack("duckling", 1)
	var did := a._spawn_item(drop, inside + Vector3(1, 0, 0))
	var ducks := _wild(a, "duck")
	t.check(Husbandry.step_dropped(a, did, a.entities.get_entity(did)) and a.entities.get_entity(did).is_empty() and _wild(a, "duck") == ducks + 1,
		"a duckling dropped on the ground wriggles free")


static func _goats_sheep(t, a: GameAuthority, inside: Vector3) -> void:
	t._clear_inv()
	# A kept goat that has kidded is in milk.
	var goat := Animals.make("goat", inside + Vector3(1, 0, 0))
	for k in ["kept", "owner", "fed", "health", "born_h", "need_h", "birth_h"]:
		goat[k] = {"kept": true, "owner": 1, "fed": 1.0, "health": 90.0, "born_h": a.clock.hours - 900.0, "need_h": a.clock.hours - 12.0, "birth_h": a.clock.hours - 48.0}[k]
	var gid := a.entities.add(goat)
	goat = a.entities.get_entity(gid)
	Husbandry.step(a, gid, goat)
	t.check(float(goat.get("milk_l", 0.0)) > 0.5, "a fed kept goat in milk makes milk over half a day (%.2f l)" % float(goat.get("milk_l", 0.0)))
	a.give(1, "bark_container", 1)
	t._select("bark_container")
	var at := {"kind": "entity", "id": gid}
	t.check(Husbandry.wants_milk(a, "bark_container", at) and RightClick.sends(a, 1, "bark_container", at), "an empty container aimed at a kept goat means milking it")
	var res := milk_dry(a, at)
	var cont = Inventory.get_slot(a.inventory(1), t._addr_of("bark_container"))
	t.check(res.get("action", "") == "milk" and cont != null and Liquids.kind(cont) == "milk" and Liquids.amount(cont) > 0.5,
		"squeezed with it in hand, the goat is milked into the container (%s)" % res.get("reason", ""))
	t.check(Liquids.drinkable(cont), "milk can be drunk")
	goat.erase("birth_h")
	goat["milk_l"] = 0.0
	res = a.request_farm_work(1, "squeeze", at)
	t.check(not res.get("ok", false), "a goat that hasn't had young gives no milk")
	# A kept sheep moults: E plucks wool in spring and summer.
	var sheep := Animals.make("sheep", inside + Vector3(-1, 0, 0))
	for k in ["kept", "owner", "fed", "health", "born_h", "need_h", "wool_h"]:
		sheep[k] = {"kept": true, "owner": 1, "fed": 0.9, "health": 90.0, "born_h": a.clock.hours - 3000.0, "need_h": a.clock.hours, "wool_h": a.clock.hours - 24.0 * 80.0}[k]
	var sid := a.entities.add(sheep)
	sheep = a.entities.get_entity(sid)
	var moulting := ["spring", "summer"].has(Calendar.season(a.clock.hours))
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	res = a.request_interact(1, {"kind": "entity", "id": sid})
	if moulting:
		for i in WoolTufts.count():
			a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
			a.request_interact(1, {"kind": "entity", "id": sid})
		t.check(res.get("action", "") == "pluck" and a.count_item(1, "raw_wool") == 4, "E on a moulting kept sheep plucks raw wool, tuft by tuft")
		res = a.request_interact(1, {"kind": "entity", "id": sid})
		t.check(res.get("action", "") != "pluck", "plucked once, it has no loose wool left this year")
	else:
		t.check(res.get("action", "") != "pluck", "outside the moult a sheep can't be plucked")
	t.check(Husbandry.eats("sheep").has("cut_grass") and Husbandry.eats("goat").has("leaf_litter"), "sheep graze cut grass; goats browse leaf litter too")
	a.entities.remove(gid)
	a.entities.remove(sid)


## Squeezed at the mark (HandMilking) until it is dry or the vessel is full.
static func milk_dry(a: GameAuthority, at: Dictionary) -> Dictionary:
	var r := {}
	for i in 30:
		r = a.request_farm_work(1, "squeeze", at)
		if not r.get("ok", false):
			return r
		a.players[1][HandMilking.KEY]["at"] = int(a.now_ms.call()) - roundi(float(HandMilking.cfg()["mark_s"]) * 1000.0)
		r = a.request_farm_work(1, "let_go", at)
		if r.get("done", false):
			break
	return r


static func _wild(a: GameAuthority, species: String) -> int:
	var n := 0
	for e in a.entities.typed("animal"):
		if not Husbandry.is_kept(e) and e["species"] == species:
			n += 1
	return n
