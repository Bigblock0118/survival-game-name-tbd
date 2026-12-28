extends RefCounted
## Smoke checks for mending worn and carried clothes with an awl, thread and
## matching patch (Block, 2026-12-28, on a card: "Awl and patch, wears a bit").


static func run(t) -> void:
	print("-- Mending worn clothes (awl, thread, matching patch)")
	var a: GameAuthority = t.authority
	var saved_frozen: bool = a.survival_frozen
	var saved_hours: float = a.clock.hours
	var saved_swing: int = int(a.players[1].get("last_swing", -100000))
	var saved_inv: Dictionary = a.inventory(1).duplicate(true)
	a.survival_frozen = true
	t._clear_inv()
	var inv := a.inventory(1)
	var no_free: Script = load("res://tests/smoke_no_free_items.gd")

	# Old saves without optional "max_cond" default to 1.0 (no save version bump).
	var legacy := Quality.make_stack("leather_tunic")
	t.check(not legacy.has(Mending.MAX_COND_KEY) and is_equal_approx(Mending.max_cond(legacy), 1.0),
		"a garment stack without max_cond defaults to 1.0")
	t.check(not "\n".join(Clothing.describe(legacy, 0.0)).contains("Best condition"),
		"a new garment does not show a lowered best-condition line")

	# Worn leather tunic: worn thin -> refuse without awl, thread, or matching patch.
	var tunic := Quality.make_stack("leather_tunic")
	var full_dur := Durability.max_of(tunic)
	tunic["dur"] = int(full_dur / 4)
	var shirt_addr := Inventory.worn_addr("leather_tunic")
	Inventory._put(inv, shirt_addr, tunic)
	var worn_warmth := Clothing.warmth(tunic, 0.0)
	var new_tunic := Quality.make_stack("leather_tunic")
	var new_warmth := Clothing.warmth(new_tunic, 0.0)

	# 1. Missing awl (has thread + patch).
	a.give(1, "sinew", 1)
	a.give(1, "hide_scraps", 1)
	t.tick(5000)
	var r := a.request_mend(1, shirt_addr)
	t.check(not r.get("ok", true) and int(tunic["dur"]) == int(full_dur / 4)
		and a.count_item(1, "sinew") == 1 and a.count_item(1, "hide_scraps") == 1,
		"refuses to mend without an awl and consumes nothing")

	# 2. Missing thread (has awl + patch).
	t._clear_inv()
	Inventory._put(inv, shirt_addr, tunic)
	a.give(1, "bone_awl", 1)
	a.give(1, "hide_scraps", 1)
	t.tick(5000)
	r = a.request_mend(1, shirt_addr)
	t.check(not r.get("ok", true) and int(tunic["dur"]) == int(full_dur / 4)
		and a.count_item(1, "hide_scraps") == 1 and a.count_item(1, "bone_awl") == 1,
		"refuses to mend without thread and consumes nothing")

	# 3. Missing matching patch (has awl + thread + wrong patch 'cloth').
	t._clear_inv()
	Inventory._put(inv, shirt_addr, tunic)
	a.give(1, "bone_awl", 1)
	a.give(1, "sinew", 1)
	a.give(1, "cloth", 1)
	t.tick(5000)
	r = a.request_mend(1, shirt_addr)
	t.check(not r.get("ok", true) and int(tunic["dur"]) == int(full_dur / 4)
		and a.count_item(1, "sinew") == 1 and a.count_item(1, "cloth") == 1,
		"refuses to mend leather with cloth and consumes nothing")

	# 4. Successful mend of worn leather tunic (exact consumption, nothing free).
	a.give(1, "hide_scraps", 2)
	var before: Dictionary = no_free.snapshot(a)
	var awl_before := int(Inventory.get_slot(inv, t._addr_of("bone_awl"))["dur"])
	t.tick(5000)
	r = a.request_mend(1, shirt_addr)
	var expected_mc := 1.0 - Mending.MAX_COND_LOSS
	var expected_cap := Mending.cap_dur(tunic, expected_mc)
	var after: Dictionary = no_free.snapshot(a)
	var gained: Array = no_free.gains(before["counts"], after["counts"])
	var awl_after := int(Inventory.get_slot(inv, t._addr_of("bone_awl"))["dur"])
	t.check(r.get("ok", false) and r.get("action") == "mend"
		and int(tunic["dur"]) > int(full_dur / 4) and int(tunic["dur"]) <= expected_cap
		and is_equal_approx(Mending.max_cond(tunic), expected_mc)
		and a.count_item(1, "sinew") == 0 and a.count_item(1, "hide_scraps") == 1
		and awl_after == awl_before - int(Mending.AWL_WEAR)
		and gained.is_empty() and float(after["mass"]) < float(before["mass"]),
		"mending restores condition, lowers best condition to 95%, consumes 1 patch + 1 thread, wears awl, gives nothing free")
	t.check(Clothing.warmth(tunic, 0.0) > worn_warmth and Clothing.warmth(tunic, 0.0) < new_warmth,
		"mended warmth is higher than worn thin and lower than brand new")
	t.check("\n".join(Clothing.describe(tunic, 0.0)).contains("Best condition: 95%")
		and "\n".join(Quality.describe(tunic)).contains("best condition 95%"),
		"hover details show best condition once below new")

	# 5. Second mend lowers best condition again (90%).
	tunic["dur"] = int(full_dur / 5)
	a.give(1, "cordage", 1)
	t.tick(5000)
	r = a.request_mend(1, shirt_addr)
	t.check(r.get("ok", false) and is_equal_approx(Mending.max_cond(tunic), 1.0 - 2.0 * Mending.MAX_COND_LOSS)
		and a.count_item(1, "cordage") == 0 and a.count_item(1, "hide_scraps") == 0,
		"second mend lowers best condition to 90% and accepts cordage")

	# 6. Refuses when at/above lowered ceiling or at minimum best condition.
	tunic["dur"] = Mending.cap_dur(tunic)
	a.give(1, "sinew", 1)
	a.give(1, "hide_scraps", 1)
	t.tick(5000)
	r = a.request_mend(1, shirt_addr)
	t.check(not r.get("ok", true) and a.count_item(1, "sinew") == 1 and a.count_item(1, "hide_scraps") == 1,
		"refuses to mend a garment already at its best condition")

	tunic["dur"] = int(full_dur / 10)
	tunic[Mending.MAX_COND_KEY] = Mending.MIN_MAX_COND
	t.tick(5000)
	r = a.request_mend(1, shirt_addr)
	t.check(not r.get("ok", true) and a.count_item(1, "sinew") == 1 and a.count_item(1, "hide_scraps") == 1,
		"refuses to mend a garment at its minimum best condition floor")

	# 7. Refuses starting clothes and non-clothing items.
	t._clear_inv()
	var rough := Quality.make_stack("rough_fibre_tunic")
	Inventory._put(inv, shirt_addr, rough)
	a.give(1, "copper_awl", 1)
	a.give(1, "sinew", 1)
	a.give(1, "cloth", 1)
	t.tick(5000)
	t.check(not a.request_mend(1, shirt_addr).get("ok", true),
		"refuses starting rough fibre clothes that never wear out")
	a.give(1, "stone_knife", 1)
	t.tick(5000)
	t.check(not a.request_mend(1, t._addr_of("stone_knife")).get("ok", true),
		"refuses non-clothing tools")

	# 8. Carried cloth tunic via right-click with an awl into open air.
	t._clear_inv()
	var ct := Quality.make_stack("cloth_tunic")
	ct["dur"] = int(Durability.max_of(ct) / 3)
	a.give_stack(1, ct)
	var ct_addr: String = t._addr_of("cloth_tunic")
	a.give(1, "antler_awl", 1)
	a.give(1, "thread", 1)
	a.give(1, "cloth", 1)
	t._select("antler_awl")
	t.check(RightClick.sends(a, 1, "antler_awl", {"kind": "none"}) and Mending.wants(inv, "antler_awl", {"kind": "none"}),
		"right-click with an awl in open air routes to mending")
	t.tick(5000)
	r = a.request_place(1, "", {"kind": "none"})
	var ct_after := Inventory.get_slot(inv, ct_addr) as Dictionary
	t.check(r.get("ok", false) and r.get("action") == "mend" and int(ct_after["dur"]) > int(Durability.max_of(ct) / 3)
		and a.count_item(1, "thread") == 0 and a.count_item(1, "cloth") == 0,
		"carried cloth tunic is mended by right-clicking an awl with thread and woven cloth")

	# 9. Cord belt: 1 cordage cannot serve as both patch and thread; 2 cordage works.
	t._clear_inv()
	var cb := Quality.make_stack("cord_belt")
	cb["dur"] = int(Durability.max_of(cb) / 3)
	a.give_stack(1, cb)
	var cb_addr: String = t._addr_of("cord_belt")
	a.give(1, "bone_awl", 1)
	a.give(1, "cordage", 1)
	t.tick(5000)
	r = a.request_mend(1, cb_addr)
	t.check(not r.get("ok", true) and a.count_item(1, "cordage") == 1,
		"a single cordage cannot pay for both thread and patch on a cord belt")
	a.give(1, "cordage", 1)
	t.tick(5000)
	r = a.request_mend(1, cb_addr)
	t.check(r.get("ok", false) and a.count_item(1, "cordage") == 0,
		"two cordage mend a cord belt cleanly")

	# 10. Fur garment accepts matching tanned fur; awl on belt works and breaks cleanly at 0.
	t._clear_inv()
	var belt := Quality.make_stack("cord_belt")
	var awl := Quality.make_stack("bone_awl")
	awl["dur"] = int(Mending.AWL_WEAR)
	belt["hangs"] = [awl, null]
	Inventory._put(inv, Inventory.worn_addr("cord_belt"), belt)
	var cloak := Quality.make_stack("fur_cloak")
	cloak["dur"] = int(Durability.max_of(cloak) / 3)
	a.give_stack(1, cloak)
	a.give(1, "sinew", 1)
	a.give(1, "wolf_fur", 1)
	t.tick(5000)
	r = a.request_mend(1, t._addr_of("fur_cloak"))
	t.check(r.get("ok", false) and r.get("broke") == "bone_awl" and Belt.hangs(inv)[0] == null
		and a.count_item(1, "wolf_fur") == 0 and a.count_item(1, "sinew") == 0,
		"fur cloak mends with wolf fur using a belt-hung awl, which breaks cleanly at 0")

	# 11. Grass and bark rain capes mend with cut_grass / birch_bark.
	for pair in [["grass_rain_cape", "cut_grass"], ["bark_rain_cape", "birch_bark"]]:
		t._clear_inv()
		var cape := Quality.make_stack(str(pair[0]))
		cape["dur"] = int(Durability.max_of(cape) / 3)
		a.give_stack(1, cape)
		a.give(1, "copper_awl", 1)
		a.give(1, "sinew", 1)
		a.give(1, str(pair[1]), 1)
		t.tick(5000)
		r = a.request_mend(1, t._addr_of(str(pair[0])))
		t.check(r.get("ok", false) and r.get("patch") == str(pair[1]) and a.count_item(1, str(pair[1])) == 0,
			"%s mends with %s" % [pair[0], pair[1]])

	# Restore shared state.
	a.players[1]["inv"] = saved_inv
	a.players[1]["last_swing"] = saved_swing
	a.clock.hours = saved_hours
	a.survival_frozen = saved_frozen
	a.inventory_changed.emit(1)
