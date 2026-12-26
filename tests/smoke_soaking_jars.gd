extends RefCounted
## Smoke checks for the lidded soaking jar (Block, 2026-12-23, question 3534
## (b)): oak bark steeped into tan liquor, hides tanned under the lid into
## leather and tanned fur with no brains or smoke, the lid barring the way in,
## hours kept by a hide lifted out early, and limewater in the jar.
## Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Soaking jars: oak-bark tanning and lime (Block, question 3534 (b))")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the soaking jar checks")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.0))
	_items(t)
	_tan(t, a, at)
	_full_hands(t, a, at)
	_steep_carry(t, a, at)
	_lime(t, a, at)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _items(t) -> void:
	t.check(GameData.item("soaking_jar").get("vessel", false) and GameData.item("unfired_soaking_jar")["greenware"]["fires_into"] == "soaking_jar"
		and GameData.recipe("unfired_soaking_jar").get("output", "") == "unfired_soaking_jar", "the soaking jar is coiled, fired and set down as a vessel")
	t.check(Pottery.closes("pot_lid", "soaking_jar"), "a clay pot lid closes the soaking jar")
	var deer := SoakingJars.tans_into("red_deer_hide_bare")
	var wolf := SoakingJars.tans_into("wolf_pelt_scraped")
	t.check(deer.get("item", "") == "leather" and int(deer.get("count", 0)) == 3 and wolf.get("item", "") == "wolf_fur"
		and SoakingJars.tans_into("red_deer_hide_scraped").is_empty(),
		"a dehaired hide tans into leather in its recipe's count, a scraped pelt into fur, a haired deer hide not at all")
	t.check(Gathering.strips({"species": "oak"}) and not Gathering.strips({"species": "pine"}), "oak bark peels, pine bark doesn't")
	# Oak bark peels easily in spring and early summer, slowly otherwise (Block, question 3903 (b)).
	var sd := Calendar.season_days() * 24.0
	var spring0 := (Calendar.year_days() - float(Calendar.cfg()["start_day"])) * 24.0   # game hours at a first day of spring
	t.check(SoakingJars.bark_in_season(spring0 + sd * 0.5) and SoakingJars.bark_in_season(spring0 + sd * 1.2)
		and not SoakingJars.bark_in_season(spring0 + sd * 1.8) and not SoakingJars.bark_in_season(spring0 + sd * 3.5),
		"oak bark peels freely in spring and early summer, not late summer or winter")
	t.check(SoakingJars.bark_swings(3, spring0 + sd * 0.5) == 3 and SoakingJars.bark_swings(3, spring0 + sd * 2.5) == 6,
		"out of season peeling a slab of oak bark takes twice the swings")


static func _jar(a: GameAuthority, at: Vector3, litres: float) -> int:
	var st := Quality.make_stack("soaking_jar")
	st["water_l"] = litres
	return a.entities.add({"type": "vessel", "pos": at + Vector3(0.8, 0.0, 0.0), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)


static func _stack_of(t, item: String) -> Dictionary:
	for pair in Inventory.stacks(t.authority.inventory(1)):
		if str(pair[1]["item"]) == item:
			return pair[1]
	return {}


static func _tan(t, a: GameAuthority, at: Vector3) -> void:
	var c := SoakingJars.cfg()
	t._clear_inv()
	var vid := _jar(a, at, 40.0)
	var v := a.entities.get_entity(vid)
	var target := {"kind": "entity", "id": vid}
	t.check(SoakingJars.is_jar(v) and SoakingJars.bark_needed(v) == 10, "a full jar of water takes 10 oak bark (%d)" % SoakingJars.bark_needed(v))
	a.give(1, "oak_bark", 9)
	t._select("oak_bark")
	var r := a.request_place(1, t._addr_of("oak_bark"), target)
	t.check(not r.get("ok", false) and not SoakingJars.holds_liquor(v) and t._have("oak_bark") == 9, "too little bark makes no tan liquor and uses none")
	a.give(1, "oak_bark", 1)
	r = a.request_place(1, t._addr_of("oak_bark"), target)
	t.check(r.get("action", "") == "make_tan_liquor" and SoakingJars.holds_liquor(v) and not SoakingJars.steeped(v) and t._have("oak_bark") == 0,
		"oak bark broken into the water starts tan liquor steeping (%s)" % str(r.get("reason", "")))
	t.check(SoakingJars.room(v) == 8, "40 litres of liquor has room for 8 hides")
	var deer := Quality.make_stack("red_deer_hide_bare")
	deer["q"] = 50.0
	a.give_stack(1, deer)
	a.give_stack(1, Quality.make_stack("wolf_pelt_scraped"))
	t._select("red_deer_hide_bare")
	r = a.request_place(1, t._addr_of("red_deer_hide_bare"), target)
	t._select("wolf_pelt_scraped")
	var r2 := a.request_place(1, t._addr_of("wolf_pelt_scraped"), target)
	t.check(r.get("action", "") == "soak_tan" and r2.get("action", "") == "soak_tan" and SoakingJars.tanning(v).size() == 2,
		"a dehaired hide and a scraped pelt go into the liquor")
	HotStones.step_all(a, 10.0)
	t.check(float(SoakingJars.tanning(v)[0]["h"]) == 0.0, "open, they don't tan")
	a.give(1, "pot_lid", 1)
	t._select("pot_lid")
	r = a.request_place(1, t._addr_of("pot_lid"), target)
	t.check(r.get("action", "") == "lid" and SoakingJars.lidded(v) and t._have("pot_lid") == 0, "the pot lid goes on the jar (%s)" % str(r.get("reason", "")))
	a.give(1, "oak_bark", 1)
	t._select("oak_bark")
	r = a.request_place(1, t._addr_of("oak_bark"), target)
	t.check(not r.get("ok", false) and t._have("oak_bark") == 1, "with the lid on nothing goes in")
	HotStones.step_all(a, float(c["steep_h"]) - float(v["stack"].get(SoakingJars.KEY_STEEP, 0.0)))   # what is left of the steeping
	t.check(SoakingJars.steeped(v) and float(SoakingJars.tanning(v)[0]["h"]) == 0.0, "the bark steeps first; the hides wait for it")
	HotStones.step_all(a, float(c["tan_h"]) * 0.5)
	t.check(float(SoakingJars.tanning(v)[0]["h"]) > 0.0, "under the lid, in steeped liquor, the hides tan")
	r = a.request_interact(1, target)
	t.check(r.get("action", "") == "lift_lid" and not SoakingJars.lidded(v) and t._have("pot_lid") == 1, "E lifts the lid off first")
	r = a.request_interact(1, target)
	var early := _stack_of(t, "wolf_pelt_scraped")
	t.check(r.get("action", "") == "take_tanned" and not bool(r.get("done", true)) and float(early.get(SoakingJars.KEY_H, 0.0)) > 0.0,
		"lifted out early, the pelt isn't tanned and keeps its hours")
	t._select("wolf_pelt_scraped")
	r = a.request_place(1, t._addr_of("wolf_pelt_scraped"), target)
	t.check(r.get("action", "") == "soak_tan" and float(SoakingJars.tanning(v)[1]["h"]) > 0.0, "back in, it goes on from its hours")
	t._select("pot_lid")
	a.request_place(1, t._addr_of("pot_lid"), target)
	HotStones.step_all(a, float(c["tan_h"]) * 0.6)
	t.check(SoakingJars.describe(v).contains("2 tanned"), "the jar says both are tanned (%s)" % SoakingJars.describe(v))
	a.request_interact(1, target)   # the lid
	var before := Liquids.amount(v["stack"])
	r = a.request_interact(1, target)
	var fur := _stack_of(t, "wolf_fur")
	t.check(r.get("action", "") == "take_tanned" and bool(r.get("done", false)) and SoakingJars.oak_tanned(fur)
		and ItemDefs.stack_name(fur) == "Oak-tanned wolf fur", "the pelt comes out as oak-tanned fur (%s)" % ItemDefs.stack_name(fur))
	r = a.request_interact(1, target)
	var leather := _stack_of(t, "leather")
	t.check(r.get("action", "") == "take_tanned" and int(leather.get("count", 0)) == 3 and float(leather.get("q", 0.0)) > 50.0
		and ItemDefs.stack_name(leather) == "Leather (oak-tanned)",
		"the red deer hide comes out as 3 oak-tanned leather, its grain better (q %.1f, %s)" % [float(leather.get("q", 0.0)), ItemDefs.stack_name(leather)])
	t.check(absf(before - Liquids.amount(v["stack"]) - 2.0 * float(c["l_taken"])) < 0.01 and not v.has("tanning"), "each hide takes some liquor with it")
	var brain := Quality.make_stack("leather")
	brain["q"] = leather["q"]
	t.check(not Inventory.same_kind(leather, brain), "oak-tanned leather doesn't stack with brain-tanned")
	a.entities.remove(vid)
	t._clear_inv()


## A jar of steeped tan liquor holding one red deer hide tanned through, open.
static func _tanned_jar(a: GameAuthority, at: Vector3) -> int:
	var vid := _jar(a, at, 40.0)
	var v := a.entities.get_entity(vid)
	v["stack"]["liquid"] = SoakingJars.LIQUOR
	var hide := Quality.make_stack("red_deer_hide_bare")
	hide["q"] = 50.0
	v["tanning"] = [{"stack": hide, "h": float(SoakingJars.cfg()["tan_h"])}]
	return vid


## Codex's review of PR 672: a hide's whole yield (3 leather) must fit before any
## of it is given, or the hide and its liquor stay as they were.
static func _full_hands(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	var vid := _tanned_jar(a, at)
	var v := a.entities.get_entity(vid)
	var target := {"kind": "entity", "id": vid}
	var r := a.request_interact(1, target)
	var leather := _stack_of(t, "leather")
	t.check(int(leather.get("count", 0)) == 3, "a tanned red deer hide lifts out as 3 leather")
	v["tanning"] = [{"stack": Quality.make_stack("red_deer_hide_bare"), "h": float(SoakingJars.cfg()["tan_h"])}]
	v["tanning"][0]["stack"]["q"] = 50.0
	leather["count"] = Inventory.stack_limit("leather") - 1   # room for one more only
	a.give_stack(1, Quality.make_stack("clay", 100000))   # every other slot full
	var inv_before: Dictionary = a.inventory(1).duplicate(true)
	var l_before := Liquids.amount(v["stack"])
	r = a.request_interact(1, target)
	t.check(not r.get("ok", false) and a.inventory(1) == inv_before and SoakingJars.tanning(v).size() == 1
		and absf(Liquids.amount(v["stack"]) - l_before) < 0.0001,
		"with room for only 1 of 3 leather, nothing is given and the hide and liquor stay (%s)" % str(r.get("reason", "")))
	var had := a.count_item(1, "leather")
	Inventory.take_item(a.inventory(1), "clay", Inventory.stack_limit("clay"))   # free a slot
	r = a.request_interact(1, target)
	t.check(bool(r.get("done", false)) and a.count_item(1, "leather") == had + 3 and SoakingJars.tanning(v).is_empty(),
		"with room made, the whole yield of 3 comes back once (%d -> %d)" % [had, a.count_item(1, "leather")])
	a.entities.remove(vid)
	t._clear_inv()


## Codex's review of PR 672: a step that finishes the steeping goes on tanning a
## lidded hide with the rest of its time, so one long step equals two short ones.
static func _steep_carry(t, a: GameAuthority, at: Vector3) -> void:
	var steep_h := float(SoakingJars.cfg()["steep_h"])
	var hs: Array[float] = []
	for steps in [[steep_h + 10.0], [steep_h - 5.0, 15.0]]:
		var vid := _jar(a, at, 40.0)
		var v := a.entities.get_entity(vid)
		v["stack"]["liquid"] = SoakingJars.LIQUOR
		v["stack"][SoakingJars.KEY_STEEP] = 0.0
		v["stack"]["lid"] = Quality.make_stack("pot_lid")
		v["tanning"] = [{"stack": Quality.make_stack("red_deer_hide_bare"), "h": 0.0}]
		for dt in steps:
			SoakingJars.step(v, float(dt))
		hs.append(float(SoakingJars.tanning(v)[0]["h"]))
		a.entities.remove(vid)
	t.check(absf(hs[0] - 10.0) < 0.001 and absf(hs[1] - 10.0) < 0.001,
		"a step that ends the steeping tans with the time left: one long step and two short ones agree (%.2f, %.2f)" % [hs[0], hs[1]])


static func _lime(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	var vid := _jar(a, at, 10.0)
	var v := a.entities.get_entity(vid)
	var target := {"kind": "entity", "id": vid}
	var need := Liming.putty_needed(v)
	a.give(1, "lime_putty", need)
	t._select("lime_putty")
	var r := a.request_place(1, t._addr_of("lime_putty"), target)
	t.check(r.get("action", "") == "make_limewater" and Liming.is_limewater(v) and not SoakingJars.holds_liquor(v),
		"lime putty stirred into the jar's water makes limewater, as in a tub")
	a.entities.remove(vid)
	t._clear_inv()
