extends RefCounted
## Smoke checks for the great wheel and better cordage (Block, 2026-12-21:
## "spinning wheel, and more advanced cordage and string"; questions 1490 to
## 1493): cord twisted by hand a turn at a time (Twisting), plied twine and
## laid rope (Cords: what each holds, twine snares snap half as often, rope
## lashes longer logs and is kept), wild flax, milkweed and elm bast, and the
## great wheel (SpinningWheels: after copper tools, spins faster and better,
## plies twine). Kept in its own file; run from smoke_test.gd with `t` = the
## smoke test. Sets up what it needs itself, so it passes run alone (--only).


static func run(t, site: Vector3i) -> void:
	print("-- spinning wheel and cordage")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the cordage tests")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var saved_back = a.inventory(1)["back"][0]
	a.inventory(1)["back"][0] = null
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5) + Vector3(0, 0, -1.5))

	_data(t)
	_twisting(t, a, ents, site)
	_strength(t, a)
	_elm(t, a, ents, site)
	_wheel(t, a, ents, site)

	t._clear_inv()
	a.inventory(1)["back"][0] = saved_back
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _data(t) -> void:
	for id in ["flax_stalks", "milkweed_stalks", "elm_bast", "twine", "rope", "spinning_wheel"]:
		t.check(not GameData.item(id).is_empty(), "item %s exists" % id)
	for m in ["flax", "milkweed", "elm_bast"]:
		t.check(GameData.material(m).get("category", "") == "fibre", "%s is a fibre material" % m)
	for sp in ["wild_flax", "milkweed"]:
		t.check(not GameData.plant(sp).is_empty(), "%s grows wild" % sp)
	t.check(Spinning.can_spin("flax_stalks") and Spinning.can_spin("milkweed_stalks") and not Spinning.can_spin("elm_bast"),
		"flax and milkweed spin; elm inner bark is twisted, not spun")
	for rid in ["cordage", "flax_cord", "milkweed_cord", "elm_bast_cord", "grass_twine", "bast_cord", "sinew_cord", "twine", "rope", "elm_bast_rope"]:
		t.check(Twisting.is_twist(GameData.recipe(rid)) and Skills.kind_of(GameData.recipe(rid)) == "spin", "%s is twisted by hand (Spinning skill)" % rid)
	t.check(not Twisting.is_twist(GameData.recipe("cloth")), "cloth is still woven, not twisted")
	t.check((GameData.recipe("rope")["weave"] as Array).size() == 3 and (GameData.recipe("twine")["weave"] as Array).size() == 2,
		"rope is laid from three strands, twine from two")
	t.check(ReplicaAuthority.FORWARDED.has("request_wheel_spin"), "clients can spin at a wheel (forwarded)")
	# The wheel needs a copper edge to hew its hub (Block, question 1490).
	var hub: Dictionary = GameData.recipe("spinning_wheel")["stages"][0]
	t.check(not Crafting.tool_ok(hub, "hafted_stone_adze") and Crafting.tool_ok(hub, "copper_adze"),
		"the spinning wheel's hub needs a copper adze or axe, not stone")


static func _twisting(t, a: GameAuthority, ents: EntityManager, site: Vector3i) -> void:
	t._clear_inv()
	t._give_raw("nettle_stalks", "nettle", "retted", 4)
	t._select("nettle_stalks")
	var r: Dictionary = a.request_place(1, "", t._top_target(site))
	var wid: int = r.get("id", -1)
	var e := ents.get_entity(wid)
	t.check(str(e.get("recipe", "")) == "cordage" and HandWorkModels.is_weave(e) and int(e.get("h", 0)) == 2,
		"retted nettle laid down is set to twist into cord: two strands")
	t.check(HandWorkModels.weave_mesh(e).get_surface_count() > 0, "loose strands are drawn before any twist")
	var box := CraftInWorld.weave_target(a, 1, e, 0)
	t.check(str(box[0]).contains("twisting") and str(box[1]).contains("twist"), "the crosshair box speaks of twisting (%s)" % box[0])
	# A wrong click is a mistake, told as a wrap or a twist.
	var want_over := Weaving.target(Crafting.recipe_of(e), e, 0) == "X"
	t.tick(2000)
	r = a.request_craft_weave(1, wid, 0, not want_over)
	t.check(r.get("ok", false) and r.get("mistake", false) and r.get("action", "") == "twist", "a wrong turn is a mistake")
	r = t._twist(wid)
	var bad_q := _raw_q(r.get("output", {}))
	t.check(r.get("completed", false) and a.count_item(1, "cordage") == 1 and a.count_item(1, "nettle_stalks") == 0,
		"twisting every turn makes cordage from four stalks (%s)" % r.get("reason", ""))
	t._clear_inv()
	t._give_raw("nettle_stalks", "nettle", "retted", 4)
	t._select("nettle_stalks")
	wid = int(a.request_place(1, "", t._top_target(site)).get("id", -1))
	r = t._twist(wid)
	var good_q := _raw_q(r.get("output", {}))
	t.check(good_q > bad_q, "a cord twisted without mistakes is better, before the stage limit (%.1f vs %.1f)" % [good_q, bad_q])
	# Too many mistakes: the fibre comes apart and is given back.
	t._clear_inv()
	t._give_raw("cut_grass", "grass", "retted", 4)
	t._select("cut_grass")
	wid = int(a.request_place(1, "", t._top_target(site)).get("id", -1))
	a.request_craft_choose(1, wid, "grass_twine")
	r = t._twist(wid, 99)
	t.check(r.get("ruined", false) and a.count_item(1, "cut_grass") >= 1 and ents.get_entity(wid).is_empty(),
		"too many wrong turns and the grass comes apart, given back")
	# Twine from two threads; rope from three cords.
	t._clear_inv()
	t._give_raw("thread", "flax", "retted", 2)
	t._select("thread")
	wid = int(a.request_place(1, "", t._top_target(site)).get("id", -1))
	t.check(str(ents.get_entity(wid).get("recipe", "")) == "twine", "thread laid on the ground twists into twine")
	r = t._twist(wid)
	var tw = Inventory.get_slot(a.inventory(1), t._addr_of("twine"))
	t.check(r.get("completed", false) and tw != null and Cords.fibre(tw) == "flax" and Cords.plies(tw) == 2,
		"two flax threads ply into a flax twine of two plies")
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("cordage", 3))
	t._select("cordage")
	wid = int(a.request_place(1, "", t._top_target(site)).get("id", -1))
	a.request_craft_choose(1, wid, "rope")
	t.check(int(ents.get_entity(wid).get("h", 0)) == 3, "rope is laid from three strands")
	r = t._twist(wid)
	t.check(r.get("completed", false) and a.count_item(1, "rope") == 1 and a.count_item(1, "cordage") == 0, "three cords lay into one rope")


static func _strength(t, a: GameAuthority) -> void:
	var grass := Quality.make_stack("cordage", 1, [{"material": "grass", "condition": "retted"}])
	var nettle := Quality.make_stack("cordage", 1, [{"material": "nettle", "condition": "retted"}])
	var milk := Quality.make_stack("cordage", 1, [{"material": "milkweed", "condition": "retted"}])
	var tw := Quality.make_stack("twine", 1, [{"material": "nettle", "condition": "retted"}])
	var rp := Quality.make_stack("rope", 1, [{"material": "nettle", "condition": "retted"}])
	t.check(Cords.holds_kg(grass) < Cords.holds_kg(nettle) and Cords.holds_kg(nettle) < Cords.holds_kg(milk),
		"grass cord holds less than nettle, milkweed most (%.0f, %.0f, %.0f kg)" % [Cords.holds_kg(grass), Cords.holds_kg(nettle), Cords.holds_kg(milk)])
	t.check(Cords.holds_kg(rp) > 3.0 * Cords.holds_kg(nettle) and Cords.holds_kg(tw) > Cords.holds_kg(nettle),
		"rope holds several times a cord; twine more than a cord")
	t.check(Cords.describe(rp).contains("3 strands") and Cords.describe(Quality.make_stack("stick")) == "", "a cord's details say what it holds and its plies")
	# A snare tied from twine snaps half as often as one from cordage.
	var s_cord := Crafting.output_stack({"src": nettle, "recipe": "snare", "taken": {}, "surface": "ground"}, {}, "", 50.0)
	var s_twine := Crafting.output_stack({"src": tw, "recipe": "snare_twine", "taken": {}, "surface": "ground"}, {}, "", 50.0)
	var bc := Traps.break_chance({"kind": "snare", "stack": s_cord})
	var bt := Traps.break_chance({"kind": "snare", "stack": s_twine})
	t.check(s_twine["item"] == "snare" and Cords.plies(s_twine) == 2 and bc > 0.0 and absf(bt - bc * 0.5) < 0.0001,
		"a twine snare snaps half as often (%.3f vs %.3f)" % [bt, bc])
	t.check(is_equal_approx(Cords.lash_log_mult("rope"), 1.5) and is_equal_approx(Cords.lash_log_mult("cordage"), 1.0),
		"rope lashes a log half as long again as cordage")


static func _elm(t, a: GameAuthority, ents: EntityManager, site: Vector3i) -> void:
	t._clear_inv()
	var at := Vector3(site.x + 1.5, site.y + 1.2, site.z + 0.5)
	var lid := ents.add({"type": "log", "species": "elm", "pos": at, "dir": Vector3(1, 0, 0), "length": 2.0, "radius": 0.2, "condition": "green"}, true)
	t._hold_last("chert_flake")
	var got := false
	for i in 12:
		t.tick(5000)
		var r := a.request_swing(1, {"kind": "entity", "id": lid})
		if r.get("completed", false):
			got = true
			break
	t.check(got and a.count_item(1, "elm_bast") == 1, "peeling an elm log with a flake gives elm inner bark")
	var eb = Inventory.get_slot(a.inventory(1), t._addr_of("elm_bast"))
	t.check(eb != null and Cords.fibre(eb) == "elm_bast" and str(eb["state"]["parts"][0]["condition"]) == "fresh", "the inner bark comes fresh, to ret")
	ents.remove(lid)


static func _wheel(t, a: GameAuthority, ents: EntityManager, site: Vector3i) -> void:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("spinning_wheel"))
	t._select("spinning_wheel")
	# Flat ground can still hold a placed item with no collider.
	var spot := site + Vector3i(2, 0, 0)
	for dx in range(2, 6):
		var candidate := site + Vector3i(dx, 0, 0)
		if Storage.free_spot(a, Storage._top_pos(t._top_target(candidate)["micro"])):
			spot = candidate
			break
	t._stand(Vector3(spot) + Vector3(0.5, 1, -0.7))
	var r: Dictionary = a.request_place(1, "", t._top_target(spot))
	var wid: int = r.get("id", -1)
	var we := ents.get_entity(wid)
	t.check(SpinningWheels.is_wheel(we), "the spinning wheel is set up as placed storage (%s)" % r.get("reason", ""))
	if we.is_empty():
		return
	var model := RackModels.build(we)
	t.check(model != null and model.find_child("Pivot", true, false) != null, "the wheel builds its model with a turning wheel")
	model.free()
	# Fibre goes on the distaff; a stick does not.
	a.give_stack(1, Quality.make_stack("stick", 1))
	t._select("stick")
	r = a.request_place(1, "", {"kind": "entity", "id": wid})
	t.check(not r.get("ok", true) and a.count_item(1, "stick") == 1, "only fibre and thread go on the wheel's distaff")
	t._clear_inv()
	t._give_raw("flax_stalks", "flax", "retted", 4)
	t._select("flax_stalks")
	r = a.request_place(1, "", {"kind": "entity", "id": wid})
	t.check(r.get("ok", false) and a.count_item(1, "flax_stalks") == 0 and Storage.used(ents.get_entity(wid)) == 1, "retted flax goes on the distaff")
	# Spinning needs an empty hand.
	a.give_stack(1, Quality.make_stack("stick", 1))
	t._select("stick")
	t.tick(2000)
	r = a.request_wheel_spin(1, wid)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("hands"), "spinning at the wheel takes both hands (%s)" % r.get("reason", ""))
	t._clear_inv()
	t._hold_last(ToolDefs.HAND)
	var need := SpinningWheels.strokes_needed(ents.get_entity(wid), false)
	var spindle_need := Spinning.strokes_needed(Quality.make_stack("drop_spindle"))
	t.check(need < spindle_need, "the wheel spins a thread in fewer turns than a drop spindle (%d vs %d)" % [need, spindle_need])
	var turns0 := int(ents.get_entity(wid).get("turns", 0))
	var spun := {}
	for i in need + 2:
		t.tick(2000)
		spun = a.request_wheel_spin(1, wid)
		if i == 0:
			t.check(is_equal_approx(Spinning.held_progress(a, 1, {"kind": "entity", "id": wid}), 1.0 / need), "the aimed wheel shows one turn")
			t.check(Spinning.held_progress(a, 1, {}) < 0.0, "looking away hides the wheel bar")
		if spun.get("action", "") == "wheel_spun":
			break
	t.check(Spinning.held_progress(a, 1, {"kind": "entity", "id": wid}) < 0.0, "finishing clears the wheel bar")
	t.check(spun.get("action", "") == "wheel_spun" and spun.get("item", "") == "thread" and spun.get("material", "") == "flax"
		and a.count_item(1, "thread") == 1 and Storage.used(ents.get_entity(wid)) == 1,
		"%d turns spin two retted flax stalks off the distaff into a linen thread (%s)" % [need, spun.get("reason", "")])
	t.check(int(ents.get_entity(wid).get("turns", 0)) > turns0, "the wheel counts its turns, so it is seen going round")
	# The wheel's thread beats the drop spindle's from the same fibre.
	var wheel_st: Variant = null
	wheel_st = _first_of(a, "thread")
	var wheel_q := _raw_q(wheel_st if wheel_st != null else {})
	var spindle_q := _raw_q(Quality.make_stack("thread", 1, [{"material": "flax", "condition": "retted"}], [Skills.quality_mod(a.skill_level(1, "spin"))]))
	t.check(wheel_q > spindle_q, "wheel thread is better than spindle thread, before the stage limit (%.1f vs %.1f)" % [wheel_q, spindle_q])
	# With no fibre left, two threads ply into twine.
	var slots := Storage.contents(ents.get_entity(wid))
	for i in slots.size():
		slots[i] = null
	t._give_raw("thread", "flax", "retted", 1)
	t._hold_last(ToolDefs.HAND)
	spun = {}
	for i in 8:
		t.tick(2000)
		spun = a.request_wheel_spin(1, wid)
		if spun.get("action", "") == "wheel_spun":
			break
	t.check(spun.get("item", "") == "twine" and a.count_item(1, "twine") == 1 and a.count_item(1, "thread") == 0,
		"with no fibre the wheel plies two threads into twine (%s)" % spun.get("reason", ""))
	# Too far from it: refused.
	t._stand(Vector3(spot) + Vector3(0.5, 1, -5.5))
	t._give_raw("flax_stalks", "flax", "retted", 2)
	t._hold_last(ToolDefs.HAND)
	t.tick(2000)
	r = a.request_wheel_spin(1, wid)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("Stand"), "you have to stand at the wheel to spin")
	ents.remove(wid)


## Quality before the stage ceiling: parts' weighted mean times the mods, so
## two stacks both held at a stage's limit can still be compared.
static func _raw_q(st: Dictionary) -> float:
	var state: Dictionary = st.get("state", {})
	if not state.has("parts"):
		return -1.0
	var r := Quality.compute(state["parts"], state.get("mods", []), "advanced")
	return float(r["base"]) * float(r["mod"])


static func _first_of(a, item: String) -> Variant:
	var inv: Dictionary = a.inventory(1)
	for key in ["hotbar", "pack"]:
		for st in inv.get(key, []):
			if st != null and st.get("item", "") == item:
				return st
	return null
