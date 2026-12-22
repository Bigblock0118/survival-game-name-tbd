extends RefCounted
## Smoke checks for one-pot stews (question 330; Block's choices 2000-2002,
## first draft): two or more different foods boiled together in a fired clay
## pot become stew portions carrying the parts' food values (plus the bonus),
## meal thickens it with the pot's broth, bark pots still boil each food on its
## own, the pot isn't emptied part by part while a stew is cooking, stew
## portions come out one to each carried bowl (question 2004), eat from it and
## leave it empty, stew kept hot under a lid keeps longer (question 2003), and
## the pot's contents have a look. Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- One-pot stews (question 330)")
	var a: GameAuthority = t.authority
	var c := Stews.cfg()
	t.check(not c.is_empty() and GameData.item(Stews.item_id()).has("food"), "the stew settings and the stew item exist")
	t.check(Stews.goes_in("fish_raw") and Stews.goes_in("ramps") and Stews.goes_in("grain_flour") and not Stews.goes_in("acorns") and not Stews.goes_in("fish_skin"),
		"foods go into a stew; leaching acorns and hide-glue skins don't")
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var base: Vector3 = a.players[1]["pos"] + Vector3(1.2, 0, 0)

	# --- a thin stew in a clay pot, with a part still boiling for a while
	var pot := Quality.make_stack("clay_pot")
	pot["water_l"] = 1.5
	var food := [Spoilage.cook_entry("fish_raw", Quality.make_stack("fish_raw")), Spoilage.cook_entry("ramps", Quality.make_stack("ramps"))]
	food[1]["done_h"] = -0.5   # the leek goes in half an hour later
	var fid: int = t.entities.add({"type": "fire", "pos": base, "stage": "embers", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [],
		"burn_h": 4.0, "heat_v": 0.0, "ash": 0.0, "drill": 0, "pot": {"stack": pot, "heat_h": 10.0, "food": food}})
	var e: Dictionary = t.entities.get_entity(fid)
	t.check(Stews.making(e["pot"]), "fish and wild leek in a clay pot are making a stew")
	for i in 20:
		Boiling.step(e, 0.05)
		if bool(e["pot"]["food"][0].get("boiled", false)):
			break
	t.check(bool(e["pot"]["food"][0].get("boiled", false)) and not bool(e["pot"]["food"][1].get("boiled", false)), "the fish is done before the leek")
	t.check(Stews.take_refusal(e).contains("wild leek"), "the pot isn't emptied part by part while the stew is cooking (%s)" % Stews.take_refusal(e))
	var r0 := Boiling.take(a, 1, fid, e)
	t.check(not r0.get("ok", false) and a.count_item(1, "fish_boiled") == 0, "E doesn't take the boiled fish out of a stew still cooking")
	var events := []
	for i in 40:
		events.append_array(Boiling.step(e, 0.05))
		if Stews.is_stew(e["pot"]["food"][0]):
			break
	var sf: Array = e["pot"]["food"]
	t.check(sf.size() == 2 and Stews.is_stew(sf[0]) and Stews.is_stew(sf[1]), "once both are done the pot holds 2 portions of stew (%s)" % str(events))
	var want := (float(Survival.food_of("fish_boiled")["kcal"]) + float(Survival.food_of("ramps_boiled")["kcal"])) * (1.0 + Stews.bonus(2)) / 2.0
	var meal: Dictionary = sf[0]["meal"]
	t.check(absf(float(meal["kcal"]) - want) < 0.5, "each portion carries half the parts' energy plus the bonus (%.1f kcal, want %.1f)" % [float(meal["kcal"]), want])
	t.check(is_equal_approx(Stews.bonus(1), 0.0) and is_equal_approx(Stews.bonus(2), 0.1) and is_equal_approx(Stews.bonus(3), 0.2)
		and is_equal_approx(Stews.bonus(4), 0.3) and is_equal_approx(Stews.bonus(6), 0.3), "the bonus is +10% a kind past the first, up to +30% (question 2001)")
	t.check(float(meal["protein"]) > 0.0 and float(meal["greens"]) > 0.0, "a stew of fish and leek gives both protein and greens")
	t.check(not bool(sf[0]["thick"]) and Stews.stack_name(sf[0]) == "Stew of fish and wild leek", "it is a thin stew named for its parts (%s)" % Stews.stack_name(sf[0]))
	t.check(Boiling.describe(e).to_lower().contains("stew of fish"), "the fire's line says the pot holds stew")
	t.check(PotContents.look(e["pot"], true).begins_with("stew.thin") and PotContents.build(PotContents.look(e["pot"], true)) != null,
		"the stew shows in the pot's neck")
	var e2 := {"type": "fire", "pos": base, "stage": "embers", "pot": {"stack": pot.duplicate(true), "heat_h": 10.0, "food": (e["pot"]["food"] as Array).duplicate(true)}}
	(e2["pot"]["food"] as Array).append(Spoilage.cook_entry("cattail_root", Quality.make_stack("cattail_root")))
	for i in 40:
		Boiling.step(e2, 0.05)
		if Stews.is_stew(e2["pot"]["food"][2]):
			break
	var want3 := (float(Survival.food_of("fish_boiled")["kcal"]) + float(Survival.food_of("ramps_boiled")["kcal"]) + float(Survival.food_of("cattail_root_boiled")["kcal"])) * 1.2 / 3.0
	var m3: Dictionary = e2["pot"]["food"][0]["meal"]
	t.check((e2["pot"]["food"] as Array).size() == 3 and absf(float(m3["kcal"]) - want3) < 0.5,
		"a root added to the stew joins it, and three kinds earn +20%% on the whole pot (%.1f kcal, want %.1f)" % [float(m3["kcal"]), want3])
	# --- each portion carried needs a bowl (Block, question 2004)
	var r := Boiling.take(a, 1, fid, e)
	t.check(not r.get("ok", false) and a.count_item(1, "stew") == 0 and (e["pot"]["food"] as Array).size() == 2,
		"with no bowl the stew stays in the pot (question 2004)")
	a.give(1, "wooden_bowl", 1)
	r = Boiling.take(a, 1, fid, e)
	t.check(r.get("action", "") == "take_stew" and int(r.get("count", 0)) == 1 and a.count_item(1, "stew") == 1
		and a.count_item(1, "wooden_bowl") == 0 and (e["pot"]["food"] as Array).size() == 1,
		"one bowl ladles out one portion, the other stays in the pot (%s)" % str(r))
	t.check(Stews.bowl_refusal(a, 1, e["pot"]["food"]) != "", "the fire says a bowl is needed for the next portion")
	a.give(1, "clay_bowl", 1)
	r = Boiling.take(a, 1, fid, e)
	t.check(r.get("action", "") == "take_stew" and a.count_item(1, "stew") == 2 and (e["pot"]["food"] as Array).is_empty(),
		"a second bowl ladles out the second portion (%s)" % str(r))
	var held = null
	var bowled := 0
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "stew":
			held = pair[1]
			if Stews.in_bowl(pair[1]) and int(pair[1]["count"]) == 1:
				bowled += 1
	t.check(held != null and bowled == 2 and held.has("meal"), "each portion sits in its own bowl, one to a slot, with its values")
	t.check(ItemDefs.stack_name(held) == "Stew of fish and wild leek" and Inventory.label(held).contains("bowl)"),
		"the stack is named for its parts and says its bowl (%s)" % Inventory.label(held))
	t.check(absf(Inventory.stack_weight(held) - Inventory.unit_weight("stew") - Inventory.unit_weight(str(held["bowl"]["item"]))) < 0.001,
		"a portion weighs its stew and its bowl")
	var other: Dictionary = held.duplicate(true)
	t.check(not Inventory.same_kind(held, other), "portions in bowls never stack")
	var loose: Dictionary = held.duplicate(true)
	loose.erase("bowl")
	var other2: Dictionary = loose.duplicate(true)
	other2["meal"]["kcal"] = 1.0
	t.check(not Inventory.same_kind(loose, other2) and Inventory.same_kind(loose, loose.duplicate(true)), "stews of different pots stay apart")

	# --- eating it: from its bowl, for its own values; the bowl comes back
	var v := a.vitals(1)
	v["kcal"] = 1000.0
	v["stomach"] = 0.0
	t._select("stew")
	var sel_addr := Inventory.selected_addr(a.inventory(1))
	var bowl_item := str((Inventory.get_slot(a.inventory(1), sel_addr) as Dictionary)["bowl"]["item"])
	var k0 := float(v["kcal"])
	var g0 := float(v["groups"]["greens"])
	var ate := a.request_eat(1, "")
	t.check(ate.get("ok", false) and absf(float(v["kcal"]) - k0 - float(meal["kcal"])) < 0.5 and float(v["groups"]["greens"]) > g0,
		"eating a portion gives its own energy and greens (%+.1f kcal)" % (float(v["kcal"]) - k0))
	t.check(absf(float(v["stomach"]) - float(meal["bulk"])) < 0.01, "it fills the stomach by its own bulk")
	var back = Inventory.get_slot(a.inventory(1), sel_addr)
	t.check(back != null and str(back["item"]) == bowl_item and not back.has("meal"), "the empty bowl is left in the same slot (%s)" % str(back))
	t._clear_inv()
	a.give_stack(1, loose)
	v["stomach"] = 0.0
	t._select("stew")
	var no := a.request_eat(1, "")
	t.check(not no.get("ok", false), "a portion not in a bowl (an older save's) still needs a bowl carried to eat")
	# a portion that rots in its bowl is tipped out, and the bowl kept
	var rotting: Dictionary = held.duplicate(true)
	Spoilage.advance(rotting, 24.0 * 10.0, 1.0)
	t.check(str(rotting["item"]) == str(held["bowl"]["item"]) and not rotting.has("meal") and not rotting.has("bowl"), "stew that rots in its bowl is tipped out, leaving the bowl (%s)" % str(rotting))

	# --- stew under a lid on a warm fire keeps longer (Block, question 2003)
	var hot_food := []
	for i in 2:
		hot_food.append({"item": "stew", "done_h": 0.0, "boiled": true, "meal": meal.duplicate(), "parts": ["fish_boiled", "ramps_boiled"], "thick": false})
	var hp := Quality.make_stack("clay_pot")
	hp["water_l"] = 0.5
	var hot := {"type": "fire", "pos": base, "stage": "embers", "heat_v": 0.0, "pot": {"stack": hp, "heat_h": 10.0, "food": hot_food, "lid": Quality.make_stack("pot_lid")}}
	var open_fire: Dictionary = hot.duplicate(true)
	open_fire["pot"].erase("lid")
	var cold: Dictionary = hot.duplicate(true)
	cold["stage"] = "out"
	t.check(Stews.kept_hot(hot) and not Stews.kept_hot(open_fire) and not Stews.kept_hot(cold), "a lidded clay pot on a warm fire keeps its stew hot; open or on a cold fire it doesn't")
	t.check(Boiling.describe(hot).contains("keeps the stew hot"), "the fire's line says so")
	for f in [hot, open_fire, cold]:
		Spoilage.step_entries(a, f["pot"]["food"], base, 48.0, a.clock.hours, f)
	var hs := float(hot["pot"]["food"][0].get("spoil", 0.0))
	t.check(Stews.is_stew(hot["pot"]["food"][0]) and hs < 1.0, "after two days stew kept hot under the lid is still fresh (%.2f)" % hs)
	var of: Dictionary = open_fire["pot"]["food"][0]
	t.check(not Stews.is_stew(of) or float(of.get("spoil", 0.0)) >= 1.5, "left open on the fire it is spoiled or rotten by then (%s)" % str(of.get("spoil", "rotten")))
	t.check(not Stews.is_stew(cold["pot"]["food"][0]) or float(cold["pot"]["food"][0].get("spoil", 0.0)) > hs, "on a fire gone out the lid doesn't keep it any longer")
	var hot4: Dictionary = hot.duplicate(true)
	for f in hot4["pot"]["food"]:
		f.erase("spoil")
	Spoilage.step_entries(a, hot4["pot"]["food"], base, 24.0 * 10.0, a.clock.hours, hot4)
	t.check(not Stews.is_stew(hot4["pot"]["food"][0]), "but not for ever: ten days kept hot rots it too")
	t._clear_inv()
	t.entities.remove(fid)

	# --- meal thickens it with the broth
	var pot2 := Quality.make_stack("clay_pot")
	pot2["water_l"] = 1.0
	var fire2 := {"type": "fire", "pos": base, "stage": "embers", "pot": {"stack": pot2, "heat_h": 10.0,
		"food": [Spoilage.cook_entry("meat_raw", Quality.make_stack("meat_raw")), Spoilage.cook_entry("grain_flour", Quality.make_stack("grain_flour"))]}}
	for i in 40:
		Boiling.step(fire2, 0.05)
		if Stews.is_stew(fire2["pot"]["food"][0]):
			break
	var tf: Array = fire2["pot"]["food"]
	t.check(tf.size() == 2 and Stews.is_stew(tf[0]) and bool(tf[0]["thick"]), "meat and flour make a thick stew")
	var parts_kcal := (float(Survival.food_of("meat_boiled")["kcal"]) + float(Survival.food_of("grain_gruel")["kcal"])) * (1.0 + Stews.bonus(2)) / 2.0
	t.check(float(tf[0]["meal"]["kcal"]) > parts_kcal + 1.0, "the thick stew took in the broth's energy (%.1f kcal a portion, parts %.1f)" % [float(tf[0]["meal"]["kcal"]), parts_kcal])
	t.check(Liquids.amount(pot2) < 1.0 - float(c["thicken_l_per_portion"]) * 2.0 + 0.01, "and some of the pot's liquid (%s left)" % Units.volume(Liquids.amount(pot2)))
	t.check(PotContents.look(fire2["pot"], true).begins_with("stew.thick"), "a thick stew has its own look in the pot")

	# --- bark pots boil each food on its own; one kind isn't a stew
	var bark := Quality.make_stack("bark_container")
	bark["water_l"] = 1.0
	bark["sealed"] = true
	var fire3 := {"type": "fire", "pos": base, "stage": "embers", "pot": {"stack": bark, "heat_h": 10.0,
		"food": [Spoilage.cook_entry("fish_raw", Quality.make_stack("fish_raw")), Spoilage.cook_entry("ramps", Quality.make_stack("ramps"))]}}
	t.check(not Stews.making(fire3["pot"]), "a bark pot doesn't make stew (question 2000)")
	for i in 40:
		Boiling.step(fire3, 0.05)
		if Boiling.boiled_count(fire3) == 2:
			break
	var bf: Array = fire3.get("pot", {}).get("food", [])
	t.check(bf.size() == 2 and str(bf[0]["item"]) == "fish_boiled" and str(bf[1]["item"]) == "ramps_boiled", "the bark pot boils the fish and leek separately")
	var fats := {"stack": pot.duplicate(true), "heat_h": 0.0, "food": [Spoilage.cook_entry("animal_fat", Quality.make_stack("animal_fat")), Spoilage.cook_entry("bone_marrow", Quality.make_stack("bone_marrow"))]}
	t.check(not Stews.making(fats), "fat and marrow both render to tallow: one kind, no stew")

	# --- a death cap in the pot poisons the stew (FoodPoisoning)
	var pot4 := Quality.make_stack("clay_pot")
	pot4["water_l"] = 1.0
	var fire4 := {"type": "fire", "pos": base, "stage": "embers", "pot": {"stack": pot4, "heat_h": 10.0,
		"food": [Spoilage.cook_entry("fish_raw", Quality.make_stack("fish_raw")), Spoilage.cook_entry("death_cap", Quality.make_stack("death_cap"))]}}
	for i in 40:
		Boiling.step(fire4, 0.05)
		if Stews.is_stew(fire4["pot"]["food"][0]):
			break
	var pf: Array = fire4["pot"]["food"]
	t.check(Stews.is_stew(pf[0]) and absf(float((pf[0].get("poison", {}) as Dictionary).get("amatoxin", 0.0)) - 0.5) < 0.01,
		"a death cap boiled with fish leaves half a dose in each portion of stew (%s)" % str(pf[0].get("poison", {})))
	var sick := Spoilage.entry_stack(pf[0])
	var v2 := {"ill": []}
	Stews.after_eating(v2, sick)
	t.check(not (v2["ill"] as Array).is_empty(), "eating a portion of it starts the poisoning")

	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
