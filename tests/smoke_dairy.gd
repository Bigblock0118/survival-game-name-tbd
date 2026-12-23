extends RefCounted
## Smoke checks for milk souring into curds and cheese (Dairy; Block,
## question 420 (a): milk sours over a day or two into soured milk, then
## curds and cheese are the way to keep it; first draft of questions 2050
## and 2051): souring by temperature, the boil curdling soured milk,
## straining curds through a cloth or grass basket, pressing curds into
## young cheese and aging it on the rack.


static func run(t, site: Vector3i) -> void:
	print("-- Dairy: milk sours, curds and cheese (question 420)")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.0))
	_data(t)
	_souring(t, a, at)
	_heating(t)
	_strain(t, a, at)
	_cheese(t, a, site, at)
	t._clear_inv()


static func _data(t) -> void:
	var defs := Liquids.defs()
	for k in ["milk", "soured_milk", "curds_whey", "whey", "spoiled_milk"]:
		t.check(defs.has(k), "the liquid %s exists" % k)
	t.check(str(Dairy.def_of("milk").get("turns_into", "")) == "soured_milk" and str(Dairy.def_of("soured_milk").get("curdles_into", "")) == "curds_whey",
		"milk sours into soured milk, which curdles into curds and whey")
	t.check(not Liquids.drinkable({"water_l": 1.0, "liquid": "spoiled_milk"}) and Liquids.drinkable({"water_l": 1.0, "liquid": "soured_milk"}),
		"soured milk can be drunk, milk gone off can't")
	var sd: Dictionary = Dairy.def_of("curds_whey")["strains"]
	t.check(not GameData.item(str(sd["item"])).is_empty() and defs.has(str(sd["whey"])), "curds and whey strain into a known item and whey")
	for it in ["fresh_curds", "young_cheese", "hard_cheese", "smoked_cheese"]:
		t.check(Survival.is_food(it) and BlockTextures.icon(it) != null and VoxelItems.has_model(it), "%s is a food with an icon and ground model" % it)
	var keeps := func(it: String) -> float: return float(GameData.item(it)["spoil"]["keeps_h"])
	t.check(keeps.call("fresh_curds") < keeps.call("young_cheese") and keeps.call("young_cheese") * 5.0 < keeps.call("hard_cheese") and keeps.call("hard_cheese") < keeps.call("smoked_cheese"),
		"curds keep days, young cheese weeks, hard cheese months and smoked cheese longest")
	t.check(str(GameData.item("young_cheese").get("dries_into", "")) == "hard_cheese" and str(GameData.item("young_cheese").get("smokes_into", "")) == "smoked_cheese",
		"young cheese ages on the rack into hard cheese, or smokes")
	var rec := GameData.recipe("young_cheese")
	t.check(str(rec.get("input", "")) == "fresh_curds" and str(rec.get("output", "")) == "young_cheese", "a recipe presses curds into young cheese")


static func _milk(l: float, item := "bark_tub") -> Dictionary:
	var st := Quality.make_stack(item)
	st["sealed"] = true
	Liquids.add(st, "milk", l)
	return st


static func _souring(t, a: GameAuthority, at: Vector3) -> void:
	var lim := float(Dairy.def_of("milk")["turns_h"])
	# Warm milk sours sooner than cool milk; frozen milk barely ages.
	var warm := Spoilage.temp_mult(20.0)
	var st := _milk(2.0)
	t.check(Dairy.tag(st) == " (fresh)", "fresh milk says so on its line")
	t.check(not Dairy.advance(st, lim / warm * 0.9, warm), "milk on a warm day keeps most of %s" % Fires.game_time(lim / warm))
	t.check(Dairy.tag(st) == " (turning sour)", "nearly soured milk says it is turning")
	t.check(Dairy.advance(st, lim / warm * 0.2, warm) and Liquids.kind(st) == "soured_milk" and absf(Liquids.amount(st) - 2.0) < 0.001,
		"then it sours into the same litres of soured milk")
	t.check(float(st.get(Dairy.AGE_KEY, 0.0)) == 0.0, "soured milk starts its own age")
	var cold := _milk(1.0)
	t.check(not Dairy.advance(cold, lim * 3.0, Spoilage.temp_mult(-5.0)), "frozen milk hardly ages")
	t.check(lim / warm >= 24.0 and lim / warm <= 48.0, "milk sours in a day or two on a warm day (%s)" % Fires.game_time(lim / warm))
	# A lid doesn't keep milk: souring is in the milk, not the air.
	var lidded := _milk(1.0, "water_jar")
	lidded["lid"] = Quality.make_stack("pot_lid")
	t.check(Dairy.advance(lidded, lim + 1.0, 1.0), "milk in a lidded jar sours too")
	# A storage pit's ground keeps it cooler than the air.
	var air := Survival.air_c(a.clock.hours, 0.0)
	t.check(Storage.keep_air_c({"cool": 6.0, "cellar": 0.0, "lat": 0.0}, a.clock.hours) < air, "a pit holds things cooler than the air")
	# Pouring fresh milk into older milk shares the age out by litres.
	var old := _milk(1.0)
	old[Dairy.AGE_KEY] = 40.0
	var fresh := _milk(1.0)
	Liquids.transfer(fresh, old)
	t.check(absf(float(old.get(Dairy.AGE_KEY, 0.0)) - 20.0) < 0.01, "half fresh milk poured in halves the age")
	var milked := _milk(1.0)
	milked[Dairy.AGE_KEY] = 30.0
	var had := Liquids.amount(milked)
	Dairy.on_milked(milked, had, Liquids.add(milked, "milk", 2.0))
	t.check(absf(float(milked[Dairy.AGE_KEY]) - 10.0) < 0.01, "milking fresh milk onto old milk shares its age out")
	# The curing pass steps carried and set-down milk.
	t._clear_inv()
	a.give_stack(1, _milk(1.0))
	var vid := _vessel(a, at, "milk", 2.0)
	Dairy.step_all(a, lim * 4.0)
	var carried := ""
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "bark_tub":
			carried = Liquids.kind(pair[1])
	t.check(carried == "soured_milk", "milk carried for days sours (%s)" % carried)
	t.check(Liquids.kind(a.entities.get_entity(vid)["stack"]) == "soured_milk", "milk in a set-down vessel sours")
	Dairy.step_all(a, 24.0 * 40.0)
	t.check(Liquids.kind(a.entities.get_entity(vid)["stack"]) == "spoiled_milk", "soured milk left far too long goes off")
	a.entities.remove(vid)
	t._clear_inv()


static func _heating(t) -> void:
	var st := _milk(1.0)
	st[Dairy.AGE_KEY] = 30.0
	UnsafeWater.on_boil(st)
	t.check(Liquids.kind(st) == "milk" and not st.has(Dairy.AGE_KEY), "boiled milk starts its age again")
	# Soured milk in a pot on the embers curdles when it comes to the boil.
	var sour := Quality.make_stack("bark_tub")
	sour["sealed"] = true
	Liquids.add(sour, "soured_milk", 1.0)
	var fire := {"stage": "embers", "pot": {"stack": sour, "heat_h": 0.0, "food": []}}
	Boiling.step(fire, Boiling.heat_needed_h(fire) + 0.01)
	t.check(Liquids.kind(sour) == "curds_whey", "soured milk brought to the boil splits into curds and whey (%s)" % Liquids.kind(sour))


static func _vessel(a: GameAuthority, at: Vector3, kind: String, l: float) -> int:
	var st := Quality.make_stack("water_jar")
	st["sealed"] = true
	var id := a.entities.add({"type": "vessel", "pos": at + Vector3(0.8, 0.0, 0.0), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
	Liquids.add(a.entities.get_entity(id)["stack"], kind, l)
	return id


static func _rmb(t, a: GameAuthority, vid: int) -> String:
	var c := HintCtx.new()
	c.bind(a, t.entities, t.world, t.clock, 1)
	c.look({"kind": "entity", "id": vid}, a.players[1]["pos"], false)
	return JSON.stringify(RmbHints.action(c, {"kind": "entity", "id": vid}))


static func _strain(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	var vid := _vessel(a, at, "curds_whey", 2.0)
	var tgt := {"kind": "entity", "id": vid}
	a.give(1, "cloth", 1)
	t._select("cloth")
	t.check(RightClick.sends(a, 1, "cloth", tgt) and Dairy.wants("cloth", a.entities.get_entity(vid)), "a cloth right-clicked at curds and whey strains them")
	t.check(_rmb(t, a, vid).contains("Strain the curds"), "the right-click line offers to strain the curds (%s)" % _rmb(t, a, vid))
	var r: Dictionary = a.request_place(1, "", tgt)
	var per := float(Dairy.def_of("curds_whey")["strains"]["per_l"])
	var vs: Dictionary = a.entities.get_entity(vid)["stack"]
	t.check(r.get("action", "") == "strain_curds" and a.count_item(1, "fresh_curds") == roundi(2.0 * per), "straining 2 l through a cloth gives %d fresh curds (%s)" % [roundi(2.0 * per), r.get("reason", "")])
	t.check(Liquids.kind(vs) == "whey" and Liquids.amount(vs) < 2.0 and Liquids.amount(vs) > 1.0, "whey is left behind in the vessel")
	t.check(a.count_item(1, "cloth") == 1, "the cloth is kept")
	a.entities.remove(vid)
	# A grass basket lets more curd through; too little milk to strain is refused.
	t._clear_inv()
	vid = _vessel(a, at, "curds_whey", 2.0)
	# The basket is the held strainer, not a back container (the auto-equip
	# order can put it on an empty back slot after other smoke steps).
	a.inventory(1)["hotbar"][0] = Quality.make_stack("grass_basket")
	a.request_select(1, 0)
	r = a.request_place(1, "", {"kind": "entity", "id": vid})
	t.check(r.get("ok", false) and int(r.get("curds", 0)) < roundi(2.0 * per) and int(r.get("curds", 0)) >= 1, "a grass basket strains fewer curds (%d)" % int(r.get("curds", 0)))
	a.entities.remove(vid)
	vid = _vessel(a, at, "curds_whey", 0.2)
	r = a.request_place(1, "", {"kind": "entity", "id": vid})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("Too little"), "too little to strain is refused (%s)" % r.get("reason", ""))
	a.entities.remove(vid)
	t._clear_inv()


static func _cheese(t, a: GameAuthority, _site: Vector3i, at: Vector3) -> void:
	# Pressed in the hands (hold R): curds in one hand, more curds in the other, a hammerstone carried.
	t._clear_inv()
	var inv := a.inventory(1)
	inv["offhand"][0] = null
	inv["hotbar"][0] = Quality.make_stack("fresh_curds")
	inv["sel"] = 0
	a.give(1, "hammerstone", 1)
	var off := Quality.make_stack("fresh_curds")
	off["count"] = 3
	inv["offhand"][0] = off
	t.check(HandAssembly.match_recipe(a, 1) == "young_cheese", "curds in both hands make young cheese (%s)" % HandAssembly.match_recipe(a, 1))
	var p := HandAssembly.plan(a, 1, "young_cheese")
	t.check(bool(p["ok"]), "it plans with a hammerstone carried (%s)" % str(p.get("why", "")))
	var r := {}
	for i in 20:
		t.tick(5000)
		r = a.request_hand_work(1)
		if r.get("completed", false):
			break
	t.check(r.get("completed", false) and a.count_item(1, "young_cheese") == 3 and a.count_item(1, "fresh_curds") == 0,
		"four curds pressed under a stone give three young cheeses (%s)" % str(r))
	inv["offhand"][0] = null
	# Q2052: unsalted cheese cannot harden, though it can still be smoked.
	var dry_h := float(GameData.item("young_cheese")["dry_h"])
	var unsalted := Quality.make_stack("young_cheese")
	var e := {"type": "rack", "pos": at, "stacks": [unsalted]}
	t.check(DryingRacks.food_line(unsalted).contains("Needs salt"), "unsalted cheese explains what is missing")
	DryingRacks.dry_food(a, e, dry_h + 1.0, 13.0)
	t.check(str(unsalted["item"]) == "young_cheese" and float(unsalted.get("dry", 0.0)) == 0.0, "unsalted young cheese cannot harden on a dry rack")
	# Salt the actual crafted cheese through the player's existing action.
	var cheese: Dictionary = {}
	for pair in Inventory.stacks(inv):
		if pair[1]["item"] == "young_cheese":
			cheese = pair[1]
			break
	var need := Salting.portions_for(cheese)
	a.give(1, Salt.SALT_ITEM, need)
	t._select(Salt.SALT_ITEM)
	a.players[1]["last_swing"] = -100000
	r = a.request_place(1, "", {})
	t.check(r.get("action", "") == "salt" and int(r.get("used", 0)) == need and a.count_item(1, Salt.SALT_ITEM) == 0,
		"salting the crafted cheese uses the required salt")
	t.check(Salting.is_salted(cheese) and not Inventory.same_kind(cheese, unsalted) and Salting.stack_mult(cheese) == 1.0,
		"salted cheese stays separate without changing approved keeping times")
	var salted := cheese.duplicate(true)
	salted["count"] = 1
	e["stacks"] = [salted]
	DryingRacks.dry_food(a, e, dry_h + 1.0, 13.0)
	t.check(str(salted["item"]) == "hard_cheese" and Salting.is_salted(salted), "salted young cheese ages into hard cheese (%s)" % salted["item"])
	t.check(Salting.stack_mult(salted) == 1.0, "hard cheese keeps for the approved time without a second salt multiplier")
	var smoked := Quality.make_stack("young_cheese")
	Smoking.advance(smoked, Smoking.smoke_hours("young_cheese") + 1.0, 70.0)
	t.check(str(smoked["item"]) == "smoked_cheese", "the original smoking path still works")
	t._clear_inv()
