extends RefCounted
## Smoke checks for berry paint, jam and berry mead (asked for by Block,
## 2026-12-21: questions 1463 and 1497 (c)): pulp smeared on a block face as
## a fading paint, mash boiled down with honey into jam, and honey stirred
## into berry juice that ferments into berry mead. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Berry paint, jam and berry mead")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the berry tests")
	if site.x < 0:
		return
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.0))
	_paint(t, a, site)
	_jam(t, a)
	_mead(t, a, at)
	t._clear_inv()


static func _paint(t, a: GameAuthority, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	t.check(Paint.is_paint("berry_pulp") and Paint.is_paint("elderberry_pulp"), "berry and elderberry pulp are paints")
	t.check(str(Paint.paint_cfg("berry_pulp")["name"]) == "crimson" and str(Paint.paint_cfg("elderberry_pulp")["name"]) == "purple", "crimson and purple")
	var fade_days := float(Paint.water_of("berry_pulp")["fade_days"])
	t.check(Paint.water_of("berry_pulp").has("rain_wash_h") and fade_days < float(Paint.water_of("red_water_paint")["fade_days"]), "berry paint is a water paint that fades faster than ochre")
	a.give(1, "berry_pulp", 2)
	t._select("berry_pulp")
	var top: Dictionary = t._top_target(site)
	t.check(RightClick.sends(a, 1, "berry_pulp", top) and not RightClick.eats(a, 1, "berry_pulp", top), "pulp right-clicked at a block face is sent to paint, not eaten")
	var r: Dictionary = a.request_place(1, "", top)
	var marks := Paint.marks_at(a, site)
	t.check(r.get("action", "") == "paint" and marks.has(2) and str((marks[2] as Array)[1]) == "crimson" and a.count_item(1, "berry_pulp") == 1,
		"a daub of crimson is painted and one pulp used (%s)" % str(r.get("reason", "")))
	var m: Array = marks[2]
	var now := a.clock.hours
	t.check(Paint.strength(w, site, 2, m, now) > 0.99 and Paint.strength(w, site, 2, m, now + fade_days * 24.0 + 1.0) == 0.0, "the mark fades out over %s" % Fires.game_time(fade_days * 24.0))
	w.set_block_data(site, "paint", {}, a.clock.hours)
	t._clear_inv()


static func _jam(t, a: GameAuthority) -> void:
	for pair in [["berry_jam", "berry_mash"], ["elderberry_jam", "elderberry_mash"]]:
		var rec := GameData.recipe(pair[0])
		var sg: Dictionary = (rec["stages"] as Array)[0]
		var alts := ""
		for alt in sg.get("alt", []):
			alts += str((alt["uses"] as Dictionary).keys())
		t.check(not rec.is_empty() and str(rec["input"]) == pair[1] and str(rec["output"]) == pair[0] and bool(sg.get("fire", false)) and alts.contains("honey") and alts.contains("birch_syrup"),
			"%s: %s boiled down beside a fire with honey, a comb or syrup (data)" % [pair[0], pair[1]])
		t.check(Survival.is_food(pair[0]) and float(GameData.item(pair[0])["spoil"]["keeps_h"]) >= 2000.0 and BlockTextures.icon(pair[0]) != null and VoxelItems.has_model(pair[0]),
			"%s is a food that keeps for months and has an icon and ground model" % pair[0])
	t.check(not GameData.recipes_for_input("berry_mash").is_empty(), "berry mash can be worked into something on a surface")


static func _vessel(a: GameAuthority, at: Vector3, kind: String, l: float) -> int:
	var st := Quality.make_stack("water_jar")
	st["sealed"] = true
	var id := a.entities.add({"type": "vessel", "pos": at + Vector3(0.8, 0.0, 0.0), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
	var vs: Dictionary = a.entities.get_entity(id)["stack"]
	Liquids.add(vs, kind, l)
	vs[Juicing.AGE_KEY] = a.clock.hours
	return id


static func _mead(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	var vid := _vessel(a, at, "berry_juice", 0.3)
	var ve := a.entities.get_entity(vid)
	var tgt := {"kind": "entity", "id": vid}
	var skin := Quality.make_stack("bark_container")
	skin["liquid"] = "honey"
	skin["water_l"] = 0.02
	a.give_stack(1, skin)
	t._select("bark_container")
	t.check(BerryMead.wants(skin, ve["stack"]) and absf(BerryMead.honey_needed(ve["stack"]) - 0.03) < 0.0001, "honey onto berry juice is a sweetening (0.03 l of honey for 0.3 l of juice)")
	var r: Dictionary = a.request_place(1, "", tgt)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("honey"), "too little honey is refused (%s)" % str(r.get("reason", "")))
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "bark_container":
			pair[1]["water_l"] = 0.2
	r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "sweeten_juice" and Liquids.kind(ve["stack"]) == "berry_must" and absf(Liquids.amount(ve["stack"]) - 0.3) < 0.001,
		"stirred in, the juice is honeyed juice (%s)" % Liquids.kind(ve["stack"]))
	var left := 0.0
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "bark_container":
			left = Liquids.amount(pair[1])
	t.check(absf(left - 0.17) < 0.001, "it used 0.03 l of the honey (%.2f l left)" % left)
	var now := a.clock.hours
	t.check(not Juicing.ferment(ve["stack"], now + 60.0), "honeyed juice hasn't fermented after 60 hours")
	t.check(Juicing.ferment(ve["stack"], now + float(Liquids.defs()["berry_must"]["ferment_h"]) + 1.0) and Liquids.kind(ve["stack"]) == "berry_mead",
		"after its days it has fermented into berry mead")
	t.check(str(Liquids.defs()["berry_mead"].get("sours_into", "")) == "vinegar" and Liquids.drinkable(ve["stack"]), "berry mead is drinkable and sours into vinegar left open")
	# Elderberry juice stays raw-flagged but takes honey too.
	var eid := _vessel(a, at + Vector3(0, 0, 1.5), "elderberry_juice", 0.2)
	var ee := a.entities.get_entity(eid)
	ee["stack"]["unsafe"] = true
	t.check(BerryMead.wants(skin, ee["stack"]), "elderberry juice takes honey as well")
	var plain := _vessel(a, at + Vector3(0, 0, 3.0), "water", 0.2)
	t.check(not BerryMead.wants(skin, a.entities.get_entity(plain)["stack"]), "plain water is the old mead brew, not this one")
	for id in [vid, eid, plain]:
		a.entities.remove(id)
