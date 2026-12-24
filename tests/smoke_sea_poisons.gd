extends RefCounted
## Smoke checks for the sea food that poisons you (asked for by Kyle,
## 2026-12-24): shellfish gathered on a coast in a bloom carry its poison
## through cooking, stacking and the stew pot, and make you numb and weak
## when eaten; acid weed burns the stomach. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- sea food that poisons you: shellfish blooms, acid weed")
	var c := SeaBlooms.cfg()
	t.check(not c.is_empty() and SeaBlooms.validate(c).is_empty(), "the bloom settings are there and valid")
	for sp in ["sea_mussel_bed", "oyster_bed", "scallops", "soft_clams", "whelks"]:
		t.check(bool(GameData.plant(sp).get("blooms", false)), "%s takes up a bloom's poison" % sp)
	t.check(not bool(GameData.plant("periwinkles").get("blooms", false)) and not bool(GameData.plant("shore_crabs").get("blooms", false)),
		"periwinkles and shore crabs, which don't filter the water, don't")
	t.check(not FoodPoisoning.kind_cfg("shellfish_toxin").is_empty() and not FoodPoisoning.kind_cfg("acid").is_empty(), "both poisonings have their courses")
	t.check(not GameData.plant("acid_weed").is_empty() and GameData.item("acid_weed").has("poison"), "acid weed grows and poisons")
	var month_h := Calendar.month_days() * 24.0
	# A coast square in a bloom in summer, and one that isn't.
	var summer := month_h * 3.5
	var bloom_at := Vector3.INF
	var clear_at := Vector3.INF
	for i in 400:
		var p := Vector3(float(i) * float(c["square_m"]), 0.0, 37.0)
		if SeaBlooms.blooming(p, summer):
			if bloom_at == Vector3.INF:
				bloom_at = p
		elif clear_at == Vector3.INF:
			clear_at = p
	t.check(bloom_at != Vector3.INF and clear_at != Vector3.INF, "in summer some stretches of coast bloom and others don't")
	var winter := month_h * 10.5
	var any_winter := false
	for i in 400:
		if SeaBlooms.blooming(Vector3(float(i) * float(c["square_m"]), 0.0, 37.0), winter):
			any_winter = true
	t.check(not any_winter, "nothing blooms outside its months")
	var first := SeaBlooms.blooming(bloom_at, summer)
	t.check(first and SeaBlooms.blooming(bloom_at, summer + 0.5), "a bloom holds through its spell")
	_gather(t, bloom_at, clear_at, summer)
	_eat(t, bloom_at, summer)
	_acid(t)


static func _gather(t, bloom_at: Vector3, clear_at: Vector3, h: float) -> void:
	var st := Quality.make_stack("sea_mussels_raw")
	SeaBlooms.on_gather({"species": "sea_mussel_bed", "pos": bloom_at}, st, h)
	t.check(SeaBlooms.share_of(st) > 0.0, "mussels taken in a bloom carry its poison")
	var clean := Quality.make_stack("sea_mussels_raw")
	SeaBlooms.on_gather({"species": "sea_mussel_bed", "pos": clear_at}, clean, h)
	t.check(SeaBlooms.share_of(clean) == 0.0, "mussels from a clear stretch don't")
	var winkles := Quality.make_stack("winkles_raw")
	SeaBlooms.on_gather({"species": "periwinkles", "pos": bloom_at}, winkles, h)
	t.check(SeaBlooms.share_of(winkles) == 0.0, "periwinkles in a bloom don't")
	var shell := Quality.make_stack("mussel_shell")
	SeaBlooms.on_gather({"species": "sea_mussel_bed", "pos": bloom_at}, shell, h)
	t.check(SeaBlooms.share_of(shell) == 0.0, "an empty shell carries nothing")
	# Cooking and boiling keep it.
	var entry := Spoilage.cook_entry("sea_mussels_raw", st)
	entry["item"] = "mussels_cooked"
	Spoilage.on_cooked(entry, true)
	var cooked := Spoilage.entry_stack(entry)
	t.check(SeaBlooms.share_of(cooked) == SeaBlooms.share_of(st), "boiling doesn't take the poison out")
	t.check(not SeaBlooms.stew_poison(entry).is_empty(), "and in a stew pot it poisons the stew")
	# Mixed with clean ones, it averages and can't be told apart.
	var a_st := st.duplicate(true)
	a_st["count"] = 1
	var b_st := clean.duplicate(true)
	b_st["count"] = 3
	t.check(Inventory.same_kind(a_st, b_st), "poisoned and clean mussels stack together")
	Inventory.merge_stack(b_st, a_st, 1)
	t.check(absf(SeaBlooms.share_of(b_st) - 0.25) < 0.001, "one poisoned in four makes a quarter-strength stack (%.2f)" % SeaBlooms.share_of(b_st))
	var none := clean.duplicate(true)
	Inventory.merge_stack(none, clean, 1)
	t.check(not none.has(SeaBlooms.KEY), "clean ones stay clean")


static func _eat(t, bloom_at: Vector3, h: float) -> void:
	var v := Survival.new_vitals()
	var st := Quality.make_stack("mussels_boiled")
	st[SeaBlooms.KEY] = 1.0
	SeaBlooms.after_eating(v, st, "mussels_boiled")
	t.check(FoodPoisoning.has(v, "shellfish_toxin"), "eating poisoned mussels starts shellfish poisoning")
	_live(v, 0.4)
	t.check(Survival.health(v) >= 99.9, "nothing shows at once")
	_live(v, 1.0)
	t.check(FoodPoisoning.is_ill(v) and Survival.health(v) < 100.0, "within the hour you go numb")
	t.check(not FoodPoisoning.settle(v, 1.0), "no remedy settles it")
	_live(v, 12.0)
	t.check(not FoodPoisoning.has(v, "shellfish_toxin") and Survival.health(v) > 50.0, "one portion passes in hours (health %d)" % roundi(Survival.health(v)))
	var big := Survival.new_vitals()
	for i in 12:
		SeaBlooms.after_eating(big, st, "mussels_boiled")
	_live(big, 14.0)
	t.check(Survival.health(big) <= 0.0, "a big meal of them can kill")
	# Through the authority: gathering in a bloom, then eating.
	var a: GameAuthority = t.authority
	var pv := a.vitals(1)
	pv["stomach"] = 0.0
	pv["kcal"] = 1000.0
	pv.erase("ill")
	t._clear_inv()
	var given := Quality.make_stack("mussels_cooked")
	given[SeaBlooms.KEY] = 1.0
	a.give_stack(1, given)
	var addr := ""
	for pair in Inventory.stacks(a.inventory(1)):
		if pair[1]["item"] == "mussels_cooked":
			addr = pair[0]
	var r := a.request_eat(1, addr)
	t.check(r.get("ok", false) and FoodPoisoning.has(pv, "shellfish_toxin"), "a player eating cooked mussels from a bloom is poisoned")
	pv.erase("ill")
	pv["health"] = 100.0
	t._clear_inv()


static func _acid(t) -> void:
	var v := Survival.new_vitals()
	SeaBlooms.after_eating(v, Quality.make_stack("acid_weed"), "acid_weed")
	t.check(FoodPoisoning.has(v, "acid"), "eating acid weed burns the stomach")
	_live(v, 4.0)
	t.check(not FoodPoisoning.has(v, "acid") and Survival.health(v) < 100.0, "then it passes, at a cost (health %d)" % roundi(Survival.health(v)))
	var k := Survival.new_vitals()
	SeaBlooms.after_eating(k, Quality.make_stack("kelp"), "kelp")
	t.check(not FoodPoisoning.has(k, "acid"), "kelp is safe")


static func _live(v: Dictionary, hours: float) -> void:
	var n := int(hours / Survival.STEP_HOURS)
	for k in n:
		v["water"] = 90.0
		v["kcal"] = 2000.0
		Survival.step(v, Survival.STEP_HOURS, {"air_c": 18.0, "activity": 0.0})
		if Survival.health(v) <= 0.0:
			break
