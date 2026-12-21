extends RefCounted
## Smoke checks for three of Block's 2026-12-21 answers: bears keep off a lit
## fire (question 1331), liquid honey starts mead and stands in for a comb in
## the honeyed food recipes (1332), and a driven pit holds one or two herd
## members (1324). Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Bears and fire, honey as mead and food, a pit's herd members (Block, 2026-12-21)")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the bear, honey and pit tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var was_frozen: bool = a.survival_frozen
	a.survival_frozen = true
	var at := Vector3(site.x + 2.5, site.y + 1, site.z + 2.5)
	_bear_fire(t, a, at)
	_honey_brew(t, a, at)
	_honey_food(t, a, site)
	_pit(t, a, at)
	t._clear_inv()
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = was_frozen


static func _fire(_t, a: GameAuthority, pos: Vector3) -> int:
	return a.entities.add({"type": "fire", "pos": pos, "stage": "fuel", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [],
		"burn_h": 6.0, "heat_v": 0.0, "ash": 0.0, "drill": 0})


## A lit fire keeps bears off hives and nests, and off a player beside it.
static func _bear_fire(t, a: GameAuthority, at: Vector3) -> void:
	var bear: Dictionary = Animals.spec("bear")
	t.check(float(bear.get("fire_fear_m", 0.0)) > 0.0 and float(HiveRaiders.species_cfg("bear")["fire_mult"]) == 0.0
		and not HiveRaiders.species_cfg("badger").has("fire_mult"), "the bear fears fire; the badger's fire odds are unchanged (data)")
	var hive := {"type": "beehive", "id": 777001, "pos": at + Vector3(30, 0, 0), "stack": Quality.make_stack("log_hive"), "bees": true,
		"combs": 3, "combs_h": a.clock.hours, "arrived_h": a.clock.hours}
	t.check(not HiveRaiders.fire_keeps_off(a, "bear", hive["pos"]), "with no fire nothing keeps a bear off a hive")
	var fid := _fire(t, a, hive["pos"] + Vector3(3, 0, 0))
	t.check(HiveRaiders.fire_keeps_off(a, "bear", hive["pos"]) and not HiveRaiders.fire_keeps_off(a, "badger", hive["pos"]),
		"a lit fire within 8 m keeps a bear off the hive, a badger only raids less")
	var pick := HiveRaiders.pick(a, Animals.make("bear", hive["pos"] + Vector3(5, 0, 0)), 12.0, func(_n: int) -> float: return 0.0)
	t.check(pick.is_empty(), "a bear beside a hive with a lit fire doesn't head for it")
	var before := Bees.combs(a, hive)
	HiveRaiders.reached(a, Animals.make("bear", hive["pos"]), hive)
	t.check(not hive.has("tipped") and Bees.combs(a, hive) == before, "a bear that arrives to a fire lit meanwhile turns back")
	a.entities.get_entity(fid)["stage"] = "out"
	t.check(not HiveRaiders.fire_keeps_off(a, "bear", hive["pos"]), "a cold fire keeps no one off")
	a.entities.remove(fid)
	# Charging at a player: the camp fire stops it.
	var player_at := at + Vector3(0, 0, 40)
	t._stand(player_at)
	var b := Animals.make("bear", player_at + Vector3(4, 0, 0))
	var s: Dictionary = Animals.spec("bear")
	var charged := Animals._step_charge(a, b, s, 0.1)
	t.check(charged and b["state"] == "charge", "with no fire a bear within 6 m charges")
	var f2 := _fire(t, a, player_at + Vector3(1.5, 0, 0))
	b["state"] = "charge"
	var still := Animals._step_charge(a, b, s, 0.1)
	t.check(not still and b["state"] == "idle", "a charging bear breaks off at a lit camp fire")
	b["state"] = "idle"
	t.check(not Animals._step_charge(a, b, s, 0.1) and b["state"] == "idle", "and won't start a charge beside it")
	var boar := Animals.make("boar", player_at + Vector3(3, 0, 0))
	t.check(Animals._step_charge(a, boar, Animals.spec("boar"), 0.1), "a boar still charges at a fire (only the bear fears it)")
	a.entities.remove(f2)
	t._stand(at)


## Honey poured into a full container of water starts mead by measure.
static func _honey_brew(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	t._stand(at)
	var per := float(BeeNests.cfg()["honey_l"])
	t.check(absf(LiquidUses.litres_per_use("honey") - per) < 0.0001, "one honey unit is a comb's honey_l (data)")
	var jar := Quality.make_stack("water_jar")
	jar["sealed"] = true
	jar["water_l"] = WaterContainers.capacity("water_jar")
	var vid := a.entities.add({"type": "vessel", "pos": at + Vector3(0.8, 0.0, 0.0), "stack": jar}, true)
	var ve := a.entities.get_entity(vid)
	var mine := Quality.make_stack("bark_container")
	mine["liquid"] = "honey"
	mine["water_l"] = 0.2
	a.give_stack(1, mine)
	t._select("bark_container")
	t.check(Bees.honey_brewable(_held(a, "bark_container"), ve["stack"]), "honey can go into a full sealed container of water")
	var r := a.request_place(1, "", {"kind": "entity", "id": vid})
	t.check(r.get("action", "") == "brew_honey" and absf(float(r.get("moved_l", 0.0)) - 0.2) < 0.001, "right-clicked onto a full jar the honey is poured in (%s)" % str(r))
	var jv: Dictionary = ve["stack"]
	t.check(Liquids.kind(jv) == Liquids.MEAD and absf(float(jv["brew_combs"]) - 0.2 / per) < 0.001, "the jar is brewing honey water by measure (%.2f combs' worth)" % float(jv["brew_combs"]))
	var h := _held(a, "bark_container")
	t.check(h.is_empty() or Liquids.kind(h) == "", "all of it went in, so yours is empty")
	t.check(absf(float(jv["brew_kcal"]) - 0.2 * float(Liquids.defs()["honey"]["kcal_per_l"])) < 1.0, "its food energy is the honey's")
	# Only max_combs' worth dissolves; the rest stays in the container.
	var more := Quality.make_stack("bark_container")
	more["liquid"] = "honey"
	more["water_l"] = 0.5
	t._clear_inv()
	a.give_stack(1, more)
	t._select("bark_container")
	r = a.request_place(1, "", {"kind": "entity", "id": vid})
	var left := _held(a, "bark_container")
	var max_l := float(Bees.mead_cfg()["max_combs"]) * per
	t.check(r.get("action", "") == "brew_honey" and absf(float(jv["brew_combs"]) - float(Bees.mead_cfg()["max_combs"])) < 0.001 and absf(Liquids.amount(left) - (0.5 - (max_l - 0.2))) < 0.001,
		"the water takes only max_combs combs' worth (%.2f), the rest stays in the container (%.2f l)" % [float(jv["brew_combs"]), Liquids.amount(left)])
	r = a.request_place(1, "", {"kind": "entity", "id": vid})
	t.check(not r.get("ok", false), "a full brew takes no more honey")
	a.clock.hours += float(Bees.mead_cfg()["ferment_hours"]) + 0.1
	t.check(Bees.is_mead(a, jv), "it ferments into mead in a week")
	# An unfilled vessel doesn't take it; honey into plain water that isn't full is the old "empty one first".
	jv["water_l"] = 0.5
	t.check(not Bees.honey_brewable(left, jv), "a container that isn't full to the brim doesn't take honey this way")
	a.entities.remove(vid)
	t._clear_inv()


static func _held(a: GameAuthority, item: String) -> Dictionary:
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == item:
			return pair[1]
	return {}


## Liquid honey stands in for a comb in the honeyed food recipes.
static func _honey_food(t, a: GameAuthority, _site: Vector3i) -> void:
	t._clear_inv()
	for rid in ["honeyed_meat", "honeyed_fish", "honey_flatbread_acorn", "honey_flatbread_cattail"]:
		var alts: Array = (GameData.recipe(rid)["stages"] as Array)[0].get("alt", [])
		var ok := false
		for alt in alts:
			ok = ok or (alt["uses"] as Dictionary).has("honey")
		t.check(ok, "%s can use honey in place of a comb (data)" % rid)
	var sg: Dictionary = (GameData.recipe("honeyed_meat")["stages"] as Array)[0]
	t.check(Workpieces.missing(a, 1, {"honey": 1}) != "" and not (Workpieces.stage_variant(a, 1, sg)["uses"] as Dictionary).has("honey"), "with no honey the stage still asks for a comb")
	var jug := Quality.make_stack("bark_container")
	jug["liquid"] = "honey"
	jug["water_l"] = 0.2
	a.give_stack(1, jug)
	t.check(LiquidUses.count(a, 1, "honey") == 1 and Workpieces.missing(a, 1, {"honey": 1}) == "" and Workpieces.missing(a, 1, {"honey": 2}) != "",
		"0.2 l of honey is one comb's worth carried, not two")
	t.check((Workpieces.stage_variant(a, 1, sg)["uses"] as Dictionary).has("honey"), "carrying honey, the stage uses it")
	# A drained-but-not-yet comb honey doesn't count.
	var crushed := Quality.make_stack("water_jar")
	crushed["liquid"] = "comb_honey"
	crushed["water_l"] = 0.5
	a.give_stack(1, crushed)
	t.check(LiquidUses.count(a, 1, "honey") == 1, "crushed comb still draining isn't honey yet")
	# Work it in the hands (hold R): cooked meat in one, the honey jar in the other.
	t._clear_inv()
	var inv := a.inventory(1)
	inv["offhand"][0] = null
	var jar2 := Quality.make_stack("bark_container")
	jar2["liquid"] = "honey"
	jar2["water_l"] = 0.2
	a.give(1, "meat_cooked", 1)
	inv["hotbar"][0] = Quality.make_stack("meat_cooked")
	inv["sel"] = 0
	inv["offhand"][0] = jar2
	t.check(HandAssembly.match_recipe(a, 1) == "honeyed_meat", "cooked meat in one hand and a jar of honey in the other make honeyed meat (%s)" % HandAssembly.match_recipe(a, 1))
	var p := HandAssembly.plan(a, 1, "honeyed_meat")
	t.check(bool(p["ok"]), "it plans with no comb carried (%s)" % str(p["why"]))
	var r := {}
	for i in 12:
		t.tick(5000)
		r = a.request_hand_work(1)
		if r.get("completed", false):
			break
	t.check(r.get("completed", false) and a.count_item(1, "honeyed_meat") == 1 and a.count_item(1, "honeycomb") == 0, "packed in honey: honeyed meat made with no comb (%s)" % str(r))
	var rest = inv["offhand"][0]
	t.check(rest != null and absf(Liquids.amount(rest) - 0.05) < 0.001, "it used 0.15 l of the honey (0.05 l left)")
	inv["offhand"][0] = null
	t._clear_inv()


## A driven pit holds one or two goats or sheep.
static func _pit(t, a: GameAuthority, at: Vector3) -> void:
	var pc: Array = GameData.animals_cfg("drive_fences")["pit_take"]
	t.check(pc.size() == 2 and int(pc[0]) == 1 and int(pc[1]) == 2, "a pit takes one or two herd members (data)")
	var seen := {}
	for i in 40:
		var tp := {"type": "trap", "kind": "pit_cover", "pos": at + Vector3(8, 0, 0), "stack": Quality.make_stack("pit_cover"),
			"catch": "goat", "caught_h": a.clock.hours + float(i), "rolled_h": a.clock.hours}
		seen[Herding.pit_count(1000 + i, tp)] = true
	t.check(seen.has(1) and seen.has(2) and seen.size() == 2, "across many pits it is sometimes one, sometimes two, never more")
	var tid := 0
	var two := {}
	for i in 60:
		var cand := {"type": "trap", "kind": "pit_cover", "pos": at + Vector3(8, 0, 0), "stack": Quality.make_stack("pit_cover"),
			"catch": "sheep", "caught_h": a.clock.hours, "rolled_h": a.clock.hours}
		var id := a.entities.add(cand)
		if Herding.pit_count(id, cand) == 2:
			two = a.entities.get_entity(id)
			tid = id
			break
		a.entities.remove(id)
	t.check(tid != 0, "found a pit that holds two")
	if tid == 0:
		return
	t.check(Traps.describe(two).contains("caught 2"), "a pit of two says so (%s)" % Traps.describe(two))
	t._stand(at + Vector3(8, 0, 2))
	var r := a.request_interact(1, {"kind": "entity", "id": tid})
	var ids: Array = r.get("ids", [])
	t.check(r.get("action", "") == "haul_out" and ids.size() == 2 and int(r.get("count", 0)) == 2, "E on it hauls both out alive (%s)" % str(r.get("reason", r)))
	for i in ids:
		var g := a.entities.get_entity(int(i))
		t.check(not g.is_empty() and Husbandry.is_kept(g) and int(g["owner"]) == 1 and g["species"] == "sheep", "each hauled sheep is a kept animal of the player")
		a.entities.remove(int(i))
	t.check(str(a.entities.get_entity(tid).get("catch", "x")) == "", "the pit is empty and set again")
	a.entities.remove(tid)
