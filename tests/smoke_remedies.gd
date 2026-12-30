extends RefCounted
## Smoke checks for the early healing items (asked for by Block, "remedies
## only"): yarrow and plantain poultices, the moss dressing and resin salve
## give health back fast (leaves in a moment, dressings and salves over
## 30 s to a minute; Block); willow bark eases the Unwell and Sick
## penalties; charcoal powder settles an upset stomach (a FoodPoisoning course).
## Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- Early healing remedies")
	var a: GameAuthority = t.authority
	for item in ["yarrow_leaves", "plantain_leaves", "willow_bark", "moss_dressing", "resin_salve"]:
		t.check(GameData.items().has(item) and BlockTextures.icon(item) != null and Remedies.is_remedy(item), "%s is a remedy with an icon" % item)
		t.check(ItemCategories.of(item) == "Remedies", "%s is listed under Remedies" % item)
	t.check(Remedies.is_remedy("charcoal_powder"), "charcoal powder is a remedy for the stomach")
	for sp in ["yarrow", "plantain"]:
		for st in ["young", "mature", "flowering"]:
			t.check(BlockTextures.entity_layer("plant.%s_%s" % [sp, st]) >= 0, "%s has a %s look" % [sp, st])
	t.check(GameData.plant("yarrow")["where"] == "meadow" and GameData.plant("plantain")["where"] == "valley", "yarrow grows on meadow, plantain on damp ground near water")
	var willow_gives := false
	for g in GameData.plant("willow")["gives"]:
		willow_gives = willow_gives or str(g["item"]) == "willow_bark"
	t.check(willow_gives, "cutting willow gives willow bark")
	t.check(GameData.recipes().has("moss_dressing") and GameData.recipes().has("resin_salve"), "moss dressing and resin salve are recipes")
	var n := {"yarrow": 0, "plantain": 0}
	for p in t.entities.of_type("plant"):
		var sp := str(p.get("species", ""))
		if n.has(sp):
			n[sp] += 1
	t.check(int(n["yarrow"]) > 0 and int(n["plantain"]) > 0, "the world has yarrow (%d) and plantain (%d)" % [n["yarrow"], n["plantain"]])

	# Health over time, faster than resting.
	a.debug_refill(1)
	var v := a.vitals(1)
	v["health"] = 50.0
	t.check(Remedies.refusal(v, "yarrow_leaves") == "", "a hurt player can use yarrow")
	a.debug_give_stack(1, Quality.make_stack("yarrow_leaves", 3))
	t._select("yarrow_leaves")
	var r := a.request_eat(1, "")   # what holding right click sends (EatHold; Block, 2026-12-28)
	t.check(r.get("ok", false) and str(r.get("action", "")) == "remedy" and t._have("yarrow_leaves") == 2, "holding right click with yarrow uses one (%s)" % r)
	t.check(Remedies.mend_left(v) > 5.0 and HudStatus.badges(v, 15.0, {}).any(func(b): return b[0] == "Mending"), "the HUD shows Mending (%.1f to come)" % Remedies.mend_left(v))
	var before := Survival.health(v)
	var ctx := {"air_c": 15.0, "warmth_c": 5.0, "activity": 0.0}
	Survival.step(v, Survival.STEP_HOURS, ctx)
	var gain := Survival.health(v) - before
	t.check(gain > 6.0 and Remedies.mend_left(v) <= 0.0, "yarrow is quick: %.1f health within a game minute (2 real seconds)" % gain)
	# A slow salve: more health, over about a minute.
	v["health"] = 40.0
	Remedies.use(v, "resin_salve", 50.0)
	var total := Remedies.mend_left(v)
	for i in 10:
		Survival.step(v, Survival.STEP_HOURS, ctx)
	t.check(Remedies.mend_left(v) > 0.0 and Survival.health(v) > 45.0, "a resin salve is still working after 20 seconds (health %.1f)" % Survival.health(v))
	for i in 25:
		Survival.step(v, Survival.STEP_HOURS, ctx)
	t.check(Remedies.mend_left(v) <= 0.0 and not v.has("mend_rate") and Survival.health(v) >= 40.0 + total - 0.5 and total > gain,
		"the salve has given its %.0f health within about a minute" % total)
	# The pool is capped; a healthy player is refused.
	v["health"] = 30.0
	for i in 4:
		Remedies.use(v, "resin_salve", 100.0)
	t.check(Remedies.mend_left(v) <= float(Remedies.cfg()["max_mend"]) + 0.01, "only so much mending can wait at once (%.0f)" % Remedies.mend_left(v))
	t.check(Remedies.refusal(v, "resin_salve") != "", "a full mending pool refuses another salve")
	v.erase("mend"); v.erase("mend_rate")
	v["health"] = 100.0
	t.check(Remedies.refusal(v, "plantain_leaves") != "", "a healthy player isn't hurt: no poultice")
	t.check(Remedies.use({"health": 50.0}, "moss_dressing", 90.0) != "" , "a dressing can be used")
	var hi := {"health": 50.0}
	var lo := {"health": 50.0}
	Remedies.use(hi, "moss_dressing", 90.0)
	Remedies.use(lo, "moss_dressing", 20.0)
	t.check(Remedies.mend_left(hi) > Remedies.mend_left(lo), "a better-made dressing gives more (%.0f vs %.0f)" % [Remedies.mend_left(hi), Remedies.mend_left(lo)])

	# Willow bark eases the Sick penalties, never Gravely ill.
	a.debug_refill(1)
	v = a.vitals(1)
	v["health"] = 30.0
	var slow := Survival.speed_mult(v)
	var slow_craft := Survival.craft_mult(v)
	t.check(Remedies.refusal(v, "willow_bark") == "", "a sick player can chew willow bark")
	Remedies.use(v, "willow_bark")
	t.check(Survival.speed_mult(v) > slow and Survival.craft_mult(v) > slow_craft, "willow bark lifts the Sick slowdown (x%.2f -> x%.2f)" % [slow, Survival.speed_mult(v)])
	t.check(Survival.health(v) == 30.0, "willow bark doesn't heal")
	v["health"] = 10.0
	t.check(not Survival.can_sprint(v), "gravely ill stays gravely ill with willow bark")
	v["health"] = 30.0
	var evs := []
	for i in 9 * 60:
		evs.append_array(Survival.step(v, Survival.STEP_HOURS, {"air_c": 15.0, "warmth_c": 5.0}))
	t.check(not Remedies.eased(v) and evs.any(func(e): return e.get("kind", "") == "eased"), "the willow bark wears off and says so")
	v["health"] = 100.0
	t.check(Remedies.refusal(v, "willow_bark") != "", "a healthy player has nothing to ease")
	# Willow bark tea (Block, question 271): the bark boiled in a pot or tub.
	t.check(str(GameData.item("willow_bark").get("boils_into", "")) == "willow_tea" and BlockTextures.icon("willow_tea") != null,
		"willow bark boils into willow bark tea, which has an icon")
	v["health"] = 30.0
	v["water"] = 50.0
	Remedies.use(v, "willow_tea")
	t.check(float(v["eased_h"]) > float(GameData.item("willow_bark")["remedy"]["eases_h"]) and float(v["water"]) > 50.0,
		"the tea eases the aches for longer than chewed bark (%.0f h) and is a drink" % float(v["eased_h"]))
	v["health"] = 100.0
	v.erase("eased_h")
	t.check(Remedies.refusal(v, "willow_tea") == "", "a thirsty player can drink the tea even when well")
	v["water"] = 100.0
	t.check(Remedies.refusal(v, "willow_tea") != "", "a well, watered player has no use for the tea")

	# Charcoal settles an upset stomach, and is laid to craft otherwise
	# (with food in the stomach it is swallowed too: question 2021).
	v["stomach"] = 0.0
	v.erase("ill")
	t.check(not Remedies.wants(v, "charcoal_powder"), "with a settled, empty stomach, charcoal powder isn't swallowed")
	FoodPoisoning.start(v, "pond_water", 1.0)
	v["ill"][0]["t"] = float(FoodPoisoning.kind_cfg("pond_water")["onset_h"]) + 0.5   # the sickness has started
	t.check(Remedies.wants(v, "charcoal_powder") and RightClick.eats(a, 1, "charcoal_powder", {}), "with an upset stomach, right-clicking charcoal swallows it")
	Remedies.use(v, "charcoal_powder")
	var pend := float(FoodPoisoning.kind_cfg("pond_water")["onset_h"]) + float(FoodPoisoning.kind_cfg("pond_water")["phases"][0]["h"])
	t.check(pend - float(v["ill"][0]["t"]) <= 1.0, "charcoal settles the stomach within the hour (%.1f h left)" % (pend - float(v["ill"][0]["t"])))
	v.erase("ill")
	a.debug_refill(1)
