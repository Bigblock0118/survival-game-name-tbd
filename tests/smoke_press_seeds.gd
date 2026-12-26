extends RefCounted
## Smoke checks for oil seeds in the screw press (asked for by Block,
## 2026-12-21, question 1501 (c): the press also squeezes fruit and oil
## seeds, flax into linseed oil): flax seed pressed in threes into linseed oil
## and a seed cake, never strained through a cloth, and the oil burning in a
## lamp. Own file so parallel branches don't collide in smoke_test.gd; run
## from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Press: oil seeds, linseed oil, lamps")
	var a: GameAuthority = t.authority
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the press tests")
	if site.x < 0:
		return
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.2))
	var h := Juicing.how("flax_seed")
	t.check(Juicing.pressable("flax_seed") and not Juicing.is_mash("flax_seed") and Juicing.is_mash("berry_mash") and Juicing.takes("flax_seed") == 3 and Juicing.takes("berry_mash") == 1,
		"flax seed is pressable in threes but can't be strained through a cloth; mash still can")
	t.check(Liquids.defs().has(str(h["liquid"])) and not bool(Liquids.defs()["linseed_oil"].get("drink", true)) and FoodLiquids.fuel_l_of("linseed_oil") > 0.0,
		"linseed oil is a liquid you can't drink and a lamp can burn")
	t.check(BlockTextures.icon("linseed_cake") != null and VoxelItems.has_model("linseed_cake"), "the seed cake has an icon and a ground model")
	var pid := a.entities.add({"type": JuicePress.TYPE, "pos": at + Vector3(0.6, 0.0, 0.0), "yaw": 0.0, "stack": Quality.make_stack("juice_press"), "load": {}, "work": 0.0, "pulp": {}, "trough": {"item": JuicePress.ITEM}}, true)
	var e := a.entities.get_entity(pid)
	var tgt := {"kind": "entity", "id": pid}
	# Seeds are strained nowhere but the press.
	var jar := Quality.make_stack("water_jar")
	jar["sealed"] = true
	var vid := a.entities.add({"type": "vessel", "pos": at + Vector3(-1.2, 0.0, 0.0), "stack": jar, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
	a.give(1, "flax_seed", 7)
	a.give(1, "cloth", 1)
	t._select("flax_seed")
	t.check(not Juicing.wants("flax_seed", a.entities.get_entity(vid)), "seeds right-clicked at a jar aren't strained")
	a.entities.remove(vid)
	var r: Dictionary = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "fill_press" and JuicePress.loaded(e) == 3 and Inventory.count_item(a.inventory(1), "flax_seed") == 4, "a pressing's worth of seed (3) goes in at once")
	r = a.request_swing(1, tgt)
	t.check(not r.get("ok", false) or not r.get("completed", false), "turning waits until the basket holds a pressing")
	# Fill the basket to its limit: max_load pressings of seed.
	var cap := JuicePress.capacity("flax_seed")
	t.check(cap == int(JuicePress.cfg()["max_load"]) * 3, "the basket holds %d seeds" % cap)
	# One pressing: crank turns.
	var n := ceili(JuicePress.turns_needed())
	for i in n:
		t.tick(int(JuicePress.turn_seconds() * 1000.0) + 50)
		r = a.request_swing(1, tgt)
		if r.get("completed", false):
			break   # the last turn can come a turn early (run alone, the clock's start differs)
	var one := float(h["litres"]) * float(JuicePress.cfg()["share"])
	var tr: Dictionary = e["trough"]
	t.check(r.get("completed", false) and absf(Liquids.amount(tr) - one) < 0.001 and Liquids.kind(tr) == "linseed_oil", "%d turns press 3 seeds into %s of linseed oil" % [n, Units.volume(one)])
	t.check(JuicePress.loaded(e) == 0 and int(e["pulp"].get("linseed_cake", 0)) == 1, "the seeds are used up and a seed cake is left")
	t.check(JuicePress.describe(e).contains("linseed oil"), "the target box names the oil")
	# Mash won't go in on top of the oil.
	a.give(1, "berry_mash", 1)
	t._select("berry_mash")
	r = a.request_place(1, "", tgt)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("trough"), "berry mash waits while the trough holds oil (%s)" % str(r.get("reason", "")))
	# Take the cake, draw the oil into a bark container.
	t._clear_inv()
	r = a.request_interact(1, tgt)
	t.check(r.get("action", "") == "take_pulp" and Inventory.count_item(a.inventory(1), "linseed_cake") == 1, "E takes the seed cake")
	var bc := Quality.make_stack("bark_container")
	a.give_stack(1, bc)
	t._select("bark_container")
	r = a.request_place(1, "", tgt)
	var held = Inventory.held(a.inventory(1))
	t.check(r.get("action", "") == "draw_press" and held != null and Liquids.kind(held) == "linseed_oil", "the oil is drawn off into a container")
	# Burn it in a lamp.
	var lamp := a.entities.add({"type": Lights.PLACED, "pos": at + Vector3(0, 0.0, 1.5), "stack": Quality.make_stack("fat_lamp")}, true)
	var le := a.entities.get_entity(lamp)
	le["stack"]["burn_h"] = 0.0
	t.check(FoodLiquids.wants_lamp(a, held, {"kind": "entity", "id": lamp}), "a container of linseed oil can be poured into a lamp")
	r = a.request_place(1, "", {"kind": "entity", "id": lamp})
	t.check(r.get("action", "") == "fill_lamp" and float(le["stack"]["burn_h"]) > 0.0, "the oil fuels the lamp (%s of light)" % Fires.game_time(float(le["stack"].get("burn_h", 0.0))))
	# The same press and lamp can take beech nut oil once the trough is empty.
	t._clear_inv()
	a.give(1, "beech_nuts", 3)
	t._select("beech_nuts")
	t.check(RightClick.eats(a, 1, "beech_nuts", {"kind": "none"})
		and not RightClick.eats(a, 1, "beech_nuts", tgt) and RightClick.sends(a, 1, "beech_nuts", tgt)
		and not Juicing.is_mash("beech_nuts"), "eat raw nuts away from the press, press them without cloth")
	r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "fill_press" and JuicePress.loaded(e) == 3
		and a.count_item(1, "beech_nuts") == 0, "one pressing uses three beech nuts")
	for i in n:
		t.tick(int(JuicePress.turn_seconds() * 1000.0) + 50)
		r = a.request_swing(1, tgt)
		if r.get("completed", false):
			break
	tr = e["trough"]
	t.check(r.get("completed", false) and Liquids.kind(tr) == "beech_nut_oil"
		and absf(Liquids.amount(tr) - JuicePress.litres_of("beech_nuts")) < 0.001
		and JuicePress.loaded(e) == 0 and e["pulp"].is_empty(), "the nuts yield beech nut oil without flax cake")
	a.give_stack(1, Quality.make_stack("bark_container"))
	t._select("bark_container")
	r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "draw_press" and Liquids.kind(Inventory.held(a.inventory(1))) == "beech_nut_oil",
		"draw beech nut oil into a container")
	le["stack"]["burn_h"] = 0.0
	r = a.request_place(1, "", {"kind": "entity", "id": lamp})
	t.check(r.get("action", "") == "fill_lamp" and float(le["stack"]["burn_h"]) > 0.0, "beech nut oil fuels a lamp")
	a.entities.remove(lamp)
	a.entities.remove(pid)
	t._clear_inv()
