extends RefCounted
## Smoke checks for Stone Age water carriers (asked for by Block,
## 2026-12-17): the birch-bark bucket, the deerskin waterskin and the
## hollowed log trough, and moving liquids between containers (Liquids):
## pouring into a set-down vessel, drawing from it, pouring out, liquids that
## don't mix, the trough too heavy to lift full. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Water carriers: bucket, waterskin, log trough, pouring and drawing")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the water carrier tests")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))

	# Data: capacities, art and recipes.
	t.check(WaterContainers.capacity("bark_bucket") > WaterContainers.capacity("bark_tub") and HotStones.is_vessel_item("bark_bucket"),
		"the bark bucket holds more than the tub and sets down like one")
	t.check(WaterContainers.capacity("waterskin") > WaterContainers.capacity("bark_bucket") and not HotStones.is_vessel_item("waterskin"),
		"the waterskin holds the most of the carriers and is carried, not set down")
	t.check(WaterContainers.capacity("log_trough") > WaterContainers.capacity("waterskin") and HotStones.is_vessel_item("log_trough")
		and not bool(GameData.item("log_trough").get("lift_full", true)), "the log trough is the big store, too heavy to lift full")
	for id in ["bark_bucket", "waterskin", "log_trough"]:
		t.check(not GameData.recipe(id).is_empty() and BlockTextures.icon(id) != null, "%s has a recipe and an icon" % id)
	t.check(Liquids.defs().has("water") and Liquids.defs().has("mead"), "survival.json lists the liquids")

	# The bucket is crafted from bark, root lashing and withies.
	var bucket := Crafting.output_stack({"src": Quality.make_stack("birch_bark"), "recipe": "bark_bucket", "taken": {}, "surface": "ground"}, {}, "chert_flake", 50.0)
	t.check(bucket.get("item", "") == "bark_bucket" and Sealing.leaks(bucket), "an unsealed bark bucket leaks like the tub")
	var trough := Crafting.output_stack({"src": Quality.make_stack("billet"), "recipe": "log_trough", "taken": {}, "surface": "ground"}, {}, "hafted_stone_adze", 50.0)
	t.check(trough.get("item", "") == "log_trough" and not Sealing.leaks(trough), "a hollowed trough doesn't leak")

	# Liquids helpers: kinds, adding, mixing.
	var s1 := Quality.make_stack("bark_bucket")
	var s2 := Quality.make_stack("waterskin")
	t.check(Liquids.kind(s1) == "" and Liquids.add(s1, "water", 20.0) == WaterContainers.capacity("bark_bucket"), "water added to a bucket stops at its capacity")
	t.check(Liquids.transfer(s1, s2, 3.0) == 3.0 and is_equal_approx(Liquids.amount(s1), 5.0) and Liquids.kind(s2) == "water", "3 l move from the bucket into the skin")
	s1["unsafe"] = true
	Liquids.transfer(s1, s2, 1.0)
	t.check(bool(s2.get("unsafe", false)) and Liquids.name_of(s2).contains("pond"), "pond water poured in makes the rest unsafe")
	var s3 := Quality.make_stack("bark_container")
	s3["liquid"] = "test_juice"
	s3["water_l"] = 0.5
	t.check(not Liquids.can_mix(s3, s2) and Liquids.transfer(s3, s2) == 0.0, "two different liquids don't mix")
	Liquids.empty(s2)
	t.check(Liquids.transfer(s3, s2) > 0.4 and Liquids.kind(s2) == "test_juice" and Liquids.kind(s3) == "" and not s3.has("liquid"),
		"into an empty skin the other liquid goes, and the emptied container forgets it")

	# Set the trough down and fill it from a bucket.
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("log_trough"))
	t._select("log_trough")
	var r := a.request_place(1, "", t._top_target(site))
	var tid: int = r.get("id", -1)
	var tr: Dictionary = a.entities.get_entity(tid)
	t.check(r.get("action", "") == "set_down" and tr.get("type", "") == "vessel", "the trough sets down as a vessel (%s)" % r.get("reason", ""))
	if tr.is_empty():
		a.players[1]["pos"] = saved_pos
		return
	var full := Quality.make_stack("bark_bucket")
	full["water_l"] = WaterContainers.capacity("bark_bucket")
	full["sealed"] = true
	a.give_stack(1, full)
	t._select("bark_bucket")
	r = a.request_place(1, "", {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "pour" and is_equal_approx(Liquids.amount(tr["stack"]), 8.0) and Liquids.amount(Inventory.held(a.inventory(1))) <= 0.0001,
		"right-click the trough with a full bucket pours it all in (%s)" % r.get("reason", ""))
	# With the bucket empty, right-click draws water back out.
	r = a.request_place(1, "", {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "draw" and is_equal_approx(Liquids.amount(Inventory.held(a.inventory(1))), 8.0) and Liquids.amount(tr["stack"]) <= 0.0001,
		"right-click it with the empty bucket draws water out (%s)" % r.get("reason", ""))
	r = a.request_place(1, "", {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "pour", "and back in again")
	# Shift+right-click always draws, even into a container that holds some.
	var skin := Quality.make_stack("waterskin")
	skin["water_l"] = 1.0
	a.give_stack(1, skin)
	t._select("waterskin")
	r = a.request_place(1, "", {"kind": "entity", "id": tid, "lay": true})
	t.check(r.get("action", "") == "draw" and is_equal_approx(Liquids.amount(Inventory.held(a.inventory(1))), 9.0), "Shift+right-click draws from the trough into the skin")
	r = a.request_place(1, "", {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "pour", "right-click pours the skin back")
	# Full, the trough can't be lifted; a bucket set down can.
	r = a.request_interact(1, {"kind": "entity", "id": tid})
	t.check(not r.get("ok", true) and not a.entities.get_entity(tid).is_empty(), "the trough is too heavy to lift with water in it (%s)" % r.get("reason", ""))
	# A different liquid won't go in.
	var juice := Quality.make_stack("bark_container")
	juice["liquid"] = "test_juice"
	juice["water_l"] = 1.0
	t._clear_inv()
	a.give_stack(1, juice)
	t._select("bark_container")
	r = a.request_place(1, "", {"kind": "entity", "id": tid})
	t.check(not r.get("ok", true) and Liquids.kind(Inventory.held(a.inventory(1))) == "test_juice", "another liquid isn't poured into water (%s)" % r.get("reason", ""))
	# Shift+right-click on the ground pours a container out.
	var tgt: Dictionary = t._top_target(site + Vector3i(2, 0, 0))
	tgt["lay"] = true
	r = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "pour_out" and Liquids.kind(Inventory.held(a.inventory(1))) == "", "Shift+right-click on the ground pours it out (%s)" % r.get("reason", ""))
	# The trough can't be filled in the hand at a stream.
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("log_trough"))
	t._select("log_trough")
	t.check(WaterContainers.fill(a, 1, Inventory.selected_addr(a.inventory(1)), {"kind": "water", "micro": Vector3i.ZERO}).get("ok", true) == false,
		"a trough can't be dipped full while carried")
	# Empty the set-down trough with the bucket, then lift it.
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("waterskin"))
	t._select("waterskin")
	for i in 4:
		a.request_place(1, "", {"kind": "entity", "id": tid, "lay": true})
		Liquids.empty(Inventory.held(a.inventory(1)))
	r = a.request_interact(1, {"kind": "entity", "id": tid})
	t.check(r.get("action", "") == "pick_up" and a.count_item(1, "log_trough") == 1, "emptied, the trough is picked up (%s)" % r.get("reason", ""))
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
