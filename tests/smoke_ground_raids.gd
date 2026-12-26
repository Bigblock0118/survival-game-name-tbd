extends RefCounted
## Smoke checks for food left on the ground being raided first (Block,
## 2026-12-21, question 971; Raiders.step_ground, Raiders.ground_food_near,
## WalkIns "raid_ground"): an item of food lying out rolls each game hour like
## an open basket, guarded by a player, a dog or a lit fire like a store, and a
## raid on a store while food lies on the ground close by takes the ground food
## instead. Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Raiders take food left on the ground first")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the ground raid tests")
	if site == Vector3i(-1, -1, -1):
		return
	var cfg := GameData.animals_cfg("raiders")
	var saved := cfg.duplicate(true)
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours: float = a.clock.hours
	cfg["base_chance"] = 0.5   # so a long wait surely sees a raid
	var far := Vector3(site.x + 40.5, site.y + 1, site.z + 0.5)
	t._put_player(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	for o in ents.near(far, 20.0, "item"):
		ents.remove(int(o["id"]))

	# Food lying out, far from any player, is raided over a long wait.
	var fid := a._spawn_item(Quality.make_stack("acorns", 400), far)
	var food: Dictionary = ents.get_entity(fid)
	t.check(Raiders.ground_exposed(a, food) and Raiders.ground_chance(a, food) > 0.0, "food lying far from a player is open to raiders")
	var hours := 72.0
	a.clock.hours += hours
	var taken := Raiders.step_ground(a, fid, food, hours)
	var left := int(ents.get_entity(fid).get("count", 0))
	t.check(taken and left < 400, "food left out for three days was raided (%d of 400 portions left)" % left)

	# Not food: left alone. A player close by, a dog or a fire: guarded.
	var stick := a._spawn_item(Quality.make_stack("stick", 3), far + Vector3(2, 0, 0))
	t.check(not Raiders.ground_exposed(a, ents.get_entity(stick)) and not Raiders.step_ground(a, stick, ents.get_entity(stick), hours),
		"things that aren't food are never raided")
	var near_food := a._spawn_item(Quality.make_stack("acorns", 5), Vector3(site.x + 2.5, site.y + 1, site.z + 0.5))
	t.check(not Raiders.ground_exposed(a, ents.get_entity(near_food)) and not Raiders.step_ground(a, near_food, ents.get_entity(near_food), hours),
		"nothing raids food with a player standing close by")
	var base_open := Raiders.ground_chance(a, ents.get_entity(fid))
	var fire := Fires.make_fire(far + Vector3(1, 0, 0))
	fire["stage"] = "fuel"
	var fire_id := ents.add(fire)
	t.check(Raiders.ground_chance(a, ents.get_entity(fid)) < base_open, "a burning fire close by keeps raiders off food on the ground")
	ents.remove(fire_id)

	# Without a wait there's no roll (no state kept on the item either).
	var fresh := a._spawn_item(Quality.make_stack("acorns", 5), far + Vector3(0, 0, 3))
	t.check(not Raiders.step_ground(a, fresh, ents.get_entity(fresh), 0.0), "no hours passed, no raid")
	var keys := ents.get_entity(fresh).keys()
	t.check(not keys.has("raid_h"), "the raid keeps no state on the item (a pile's stack keys stay clean)")

	# A raid on a store goes to the food on the ground first (the basket and
	# the food are well away from everything above).
	var spot := far + Vector3(30, 0, 30)
	var basket := {"type": "storage", "pos": spot, "item": Quality.make_stack("grass_basket")}
	basket["item"]["contents"][0] = Quality.make_stack("acorns", 6)
	var bid := ents.add(basket)
	basket["raid_h"] = a.clock.hours - 48.0
	var ground := a._spawn_item(Quality.make_stack("acorns", 400), spot + Vector3(0, 0, 8))   # enough that 48 hours of raids never eat it all and reach the basket
	var before := int(ents.get_entity(ground)["count"])
	Raiders.step(a, bid, basket)
	var in_basket := int(Storage.contents(basket)[0]["count"])
	t.check(in_basket == 6 and int(ents.get_entity(ground)["count"]) < before,
		"with food on the ground within %s, the raiders take that and leave the basket (%d portions still in it)" % [Units.length(float(cfg["ground_first_m"]), 0), in_basket])
	ents.remove(ground)
	basket["raid_h"] = a.clock.hours - 48.0
	Raiders.step(a, bid, basket)
	var c0 = Storage.contents(basket)[0]
	t.check(c0 == null or int(c0["count"]) < 6, "with none on the ground the basket is raided as before")

	# An animal walking in goes for food on the ground (before any basket).
	var wc := GameData.animals_cfg("walk_ins")
	var saved_wc := wc.duplicate(true)
	wc["raid_chance"] = 1.0
	var fox := Animals.make("fox", far + Vector3(0, 0, 3))
	var xid := ents.add(fox)
	a.clock.hours = floorf(a.clock.hours / 24.0) * 24.0 + 22.0   # night: fox and wolf both about
	var bait := a._spawn_item(Quality.make_stack("acorns", 9), far + Vector3(4, 0, 3))
	var goal = WalkIns.pick(a, fox)
	var wi: Dictionary = fox.get("walk_in", {})
	t.check(goal != null and str(wi.get("kind", "")) == "raid_ground" and str(ents.get_entity(int(wi.get("id", -1))).get("type", "")) == "item",
		"a fox walking in heads for food on the ground (%s)" % str(wi))
	if goal != null:
		fox["state"] = "walk"
		var target: Dictionary = ents.get_entity(int(wi["id"]))
		fox["pos"] = target["pos"]
		var tc := int(target["count"])
		WalkIns.step(a, fox)
		var after: Dictionary = ents.get_entity(int(wi["id"]))
		t.check(after.is_empty() or int(after["count"]) < tc, "reaching it, the fox takes some of the food")
	for k in saved_wc:
		wc[k] = saved_wc[k]

	for id in [fid, stick, near_food, fresh, bait, xid, bid]:
		ents.remove(int(id))
	for k in saved:
		cfg[k] = saved[k]
	a.clock.hours = saved_hours
	t._put_player(saved_pos)
