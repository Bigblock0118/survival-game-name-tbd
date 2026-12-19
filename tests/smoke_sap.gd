extends RefCounted
## Smoke checks for birch sap tapping and birch syrup (asked for by Block,
## 2026-12-17; SapTaps, SapViews): a carved spout driven into a birch, a
## container hung under it filling with sap over game time until the bore
## heals, E taking it down and pulling the spout, felling dropping both, and
## sap boiled down into syrup portions in a pot and a tub. Own file; run from
## smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Birch sap and syrup")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the sap tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()

	# Data and art.
	for item in ["sap_spout", "birch_syrup"]:
		t.check(GameData.items().has(item) and BlockTextures.icon(item) != null, "%s exists with an icon" % item)
	t.check(GameData.recipes().has("sap_spout") and str(GameData.recipes()["sap_spout"]["input"]) == "stick", "a sap spout is carved from a stick")
	t.check(Survival.is_food("birch_syrup"), "birch syrup is food")

	var base := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	var tid: int = t.entities.add(TreeLogic.make_tree("birch", base, 12.0, 0.25), true)
	var oak: int = t.entities.add(TreeLogic.make_tree("oak", base + Vector3(3, 0, 0), 12.0, 0.3), true)
	t._stand(base + Vector3(0, 0, 1.2))
	var at := {"kind": "entity", "id": tid}
	a.give(1, "sap_spout", 2)
	t._select("sap_spout")
	t.check(RightClick.sends(a, 1, "sap_spout", at), "a right-click with a spout at a birch is sent to the authority")
	t.check(not SapTaps.wants(a, "sap_spout", {"kind": "entity", "id": oak}), "only birches are tapped")

	# Boring needs a tool carried.
	a.players[1]["last_swing"] = -1000000
	var r := a.request_place(1, "", at)
	t.check(not r.get("ok", false) and not SapTaps.tapped(t.entities.get_entity(tid)), "no spout goes in without an awl, flake or knife carried")
	a.give(1, "chert_flake", 1)
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", at)
	var e: Dictionary = t.entities.get_entity(tid)
	t.check(r.get("action", "") == "tap" and SapTaps.tapped(e) and a.count_item(1, "sap_spout") == 1,
		"a flake carried bores the birch and the spout goes in (%s)" % r.get("reason", ""))
	a.players[1]["last_swing"] = -1000000
	r = a.request_place(1, "", at)
	t.check(not r.get("ok", false), "a birch takes one spout at a time")

	# Hang an empty container; sap runs into it over game time.
	a.give(1, "bark_container", 1)
	t._select("bark_container")
	t.check(SapTaps.wants(a, "bark_container", at) and RightClick.sends(a, 1, "bark_container", at), "a container right-clicked at a tapped birch is for hanging")
	r = a.request_place(1, "", at)
	t.check(r.get("action", "") == "hang" and SapTaps.vessel(e) != null and a.count_item(1, "bark_container") == 0,
		"the empty bark container hangs under the spout (%s)" % r.get("reason", ""))
	a.clock.hours += 4.0
	var lph := SapTaps.flow_l_per_hour(e)
	t.check(lph > 0.0 and absf(SapTaps.gain_l(e, a.clock.hours) - lph * 4.0) < 0.001, "sap runs at %.3f l an hour (%.3f in 4 hours)" % [lph, SapTaps.gain_l(e, a.clock.hours)])
	var info: Array = SapTaps.actions(a, 1, e, "")
	t.check(str(info[1]).contains("sap") and (info[0] as Array).size() == 1, "the crosshair shows the sap and E to take it down")
	a.clock.hours += 100.0
	t.check(SapTaps.gain_l(e, a.clock.hours) <= WaterContainers.capacity("bark_container") + 0.0001, "a container fills only to what it holds")
	r = a.request_interact(1, at)
	var got = null
	for st in Inventory.stacks(a.inventory(1)):
		if str(st[1]["item"]) == "bark_container":
			got = st[1]
	t.check(r.get("action", "") == "take_vessel" and got != null and SapTaps.holds_sap(got) and absf(WaterContainers.water_l(got) - 1.0) < 0.001,
		"E takes the container down full of birch sap (%s)" % [got])
	t.check(got != null and absf(float(got.get("sugar_l", 0.0)) - 1.0) < 0.001, "it counts a litre of sap's worth of sugar")
	r = a.request_interact(1, at)
	t.check(r.get("action", "") == "take_spout" and not SapTaps.tapped(e) and a.count_item(1, "sap_spout") == 2, "E again pulls the spout out for reuse")

	# A container holding water isn't hung; the bore heals over in time.
	a.players[1]["last_swing"] = -1000000
	t._select("sap_spout")
	a.request_place(1, "", at)
	a.clock.hours += float(SapTaps.cfg()["run_hours"]) + 1.0
	t.check(SapTaps.tapped(e) and not SapTaps.running(a, e), "the bore heals over after run_hours")
	t._clear_inv()
	var cup := Quality.make_stack("bark_container")
	cup["water_l"] = 0.5
	a.give_stack(1, cup)
	t._select("bark_container")
	r = a.request_place(1, "", at)
	t.check(not r.get("ok", false), "a container with water in it isn't hung (sap would mix)")
	(Inventory.held(a.inventory(1)) as Dictionary).erase("water_l")
	r = a.request_place(1, "", at)
	a.clock.hours += 10.0
	t.check(r.get("ok", false) and SapTaps.gain_l(e, a.clock.hours) == 0.0, "a healed bore gives no sap")

	# Felling a tapped birch drops the spout and the (spilled) container.
	var near_before: int = t.entities.near(SapTaps._spout_pos(e), 3.0, "item").size()
	SapTaps.on_felled(a, e)
	t.check(t.entities.near(SapTaps._spout_pos(e), 3.0, "item").size() == near_before + 2 and not SapTaps.tapped(e),
		"felling a tapped birch drops its spout and container")
	t.entities.remove(tid)
	t.entities.remove(oak)

	# Boiling down: a fired pot of sap on the fire turns into syrup portions.
	var portion := SapTaps.sap_per_portion()
	var pot := Quality.make_stack("clay_pot")
	SapTaps.add_sap(pot, 2.0)
	var fire := {"type": "fire", "pos": base, "stage": "embers", "pot": {"stack": pot, "heat_h": 0.0, "food": []}}
	SapTaps.add_sap(pot, 0.0)
	pot["sugar_l"] = portion * 2.0   # as if topped up with more sap as it boiled
	var texts := []
	for i in 400:
		texts.append_array(Boiling.step(fire, 0.05))
	var food: Array = fire["pot"]["food"]
	t.check(food.size() == 2 and str(food[0]["item"]) == "birch_syrup" and bool(food[0]["boiled"]), "a pot of sap boils down to 2 portions of birch syrup (%s)" % [food])
	t.check(WaterContainers.water_l(pot) <= 0.0001 and not SapTaps.holds_sap(pot) and Boiling.has_pot(fire), "the pot is left empty and whole")
	# A bark pot on embers isn't burned by sap that boiled down.
	var bark := Quality.make_stack("bark_container")
	SapTaps.add_sap(bark, 0.2)
	var bf := {"type": "fire", "pos": base, "stage": "embers", "pot": {"stack": bark, "heat_h": 10.0, "food": []}}
	for i in 100:
		Boiling.step(bf, 0.05)
	t.check(Boiling.has_pot(bf), "a bark pot of sap boiled down doesn't burn through")

	# Pour more sap into a pot on the fire to keep boiling it down.
	t._clear_inv()
	var jug := Quality.make_stack("bark_container")
	SapTaps.add_sap(jug, 1.0)
	a.give_stack(1, jug)
	t._select("bark_container")
	var fpot := Quality.make_stack("clay_pot")
	SapTaps.add_sap(fpot, 1.5)
	var fid: int = t.entities.add({"type": "fire", "pos": base, "stage": "embers", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [],
		"burn_h": 0.0, "heat_v": 0.0, "ash": 0.0, "drill": 0, "pot": {"stack": fpot, "heat_h": 0.0, "food": []}})
	r = a.request_place(1, "", {"kind": "entity", "id": fid})
	var held = Inventory.held(a.inventory(1))
	t.check(r.get("action", "") == "pour" and absf(WaterContainers.water_l(fpot) - 2.0) < 0.001 and absf(float(fpot["sugar_l"]) - 2.0) < 0.001,
		"sap poured into the pot on the fire tops it up to 2 l (%s)" % r.get("reason", ""))
	t.check(held != null and absf(WaterContainers.water_l(held) - 0.5) < 0.001, "the rest of the sap stays in the container")
	t.entities.remove(fid)

	# Sap carries its sugar when poured from one container to another, and
	# a sip of it is a faintly sweet drink.
	var src := Quality.make_stack("bark_tub")
	SapTaps.add_sap(src, 2.0)
	var dst := Quality.make_stack("bark_container")
	var mv := Liquids.transfer(src, dst)
	t.check(absf(mv - 1.0) < 0.001 and SapTaps.holds_sap(dst) and absf(float(dst["sugar_l"]) - 1.0) < 0.001 and absf(float(src["sugar_l"]) - 1.0) < 0.001,
		"pouring sap moves its sugar along with it")
	t._clear_inv()
	a.give_stack(1, dst)
	t._select("bark_container")
	var v := a.vitals(1)
	v["water"] = 50.0
	v["kcal"] = 1000.0   # a new game starts full (Block, 2026-12-19): leave room for the sip's energy
	var k0 := float(v["kcal"])
	r = WaterContainers.drink(a, 1, Inventory.selected_addr(a.inventory(1)))
	t.check(r.get("ok", false) and float(v["water"]) > 50.0 and float(v["kcal"]) > k0, "a sip of birch sap quenches thirst and gives a little energy (%+.1f kcal)" % (float(v["kcal"]) - k0))
	t._clear_inv()

	# A tub of sap boiled with hot stones boils down too.
	var tub := Quality.make_stack("bark_tub")
	SapTaps.add_sap(tub, portion)
	var out := []
	var tub_food := []
	var off := SapTaps.boil_down(tub, portion, tub_food, out)
	t.check(tub_food.size() == 1 and off < portion and not SapTaps.holds_sap(tub), "boiling a tub's sap down leaves 1 portion of syrup")

	# SapViews draws a tap with a hanging container.
	var t2: int = t.entities.add(TreeLogic.make_tree("birch", base, 12.0, 0.25), true)
	var e2: Dictionary = t.entities.get_entity(t2)
	e2["tap"] = {"h": a.clock.hours, "spout": Quality.make_stack("sap_spout"), "vessel": Quality.make_stack("bark_container"), "last_h": a.clock.hours - 2.0}
	var sv := SapViews.new()
	sv.authority = a
	sv.entities = t.entities
	sv.scan(base)
	var built := SapViews.build(e2, a.clock.hours)
	t.check(sv.tap_count() == 1 and built.find_children("*", "MeshInstance3D", true, false).size() >= 3, "SapViews draws the spout and the container on the birch")
	built.free()
	for c in sv.get_children():
		c.free()
	sv.free()
	t.entities.remove(t2)

	t._clear_inv()
	a.players[1]["pos"] = saved_pos
