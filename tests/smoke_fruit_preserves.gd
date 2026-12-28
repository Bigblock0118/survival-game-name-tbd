extends RefCounted
## Smoke checks for crab apple and cherry mead and jam (question 4101) and
## apple pomace as goat and sheep feed (question 4102).
## Discovered automatically by tests/step_finder.gd (`static func run(t)`).


static func run(t) -> void:
	print("-- Fruit preserves: crab apple & cherry mead and jam, apple pomace feed")
	for iid in ["crab_apple_jam", "cherry_jam"]:
		t.check(not GameData.item(iid).is_empty(), "%s item exists" % iid)
		t.check(not GameData.recipe(iid).is_empty(), "%s recipe exists" % iid)
		t.check(BlockTextures.icon(iid) != null, "%s has an icon" % iid)
		t.check(VoxelItems.has_model(iid) and VoxelItems.mesh(iid) != null, "%s has a ground voxel model" % iid)
	_test_mead(t)
	_test_jam(t)
	_test_pomace(t)


static func _test_mead(t) -> void:
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(260, 260)
	t.check(site != Vector3i(-1, -1, -1), "found flat site for fruit mead")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen := a.survival_frozen
	a.survival_frozen = true
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	for pair in [["crab_apple_juice", "crab_apple_must", "crab_apple_mead"], ["cherry_juice", "cherry_must", "cherry_mead"]]:
		var juice := str(pair[0])
		var must := str(pair[1])
		var mead := str(pair[2])
		t._clear_inv()
		var jar := Quality.make_stack("water_jar", 1, [])
		jar["sealed"] = true
		Liquids.add(jar, juice, 1.0)
		jar[Juicing.AGE_KEY] = a.clock.hours
		var jid := a.entities.add({"type": "vessel", "pos": Vector3(site.x + 0.5, site.y + 1, site.z + 0.5),
			"stack": jar, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, true)
		t.check(jid > 0, "%s jar placed" % juice)
		if jid <= 0:
			continue
		var honey := Quality.make_stack("waterskin", 1, [])
		honey["sealed"] = true
		Liquids.add(honey, BeeNests.HONEY, 0.5)
		a.give_stack(1, honey)
		t._select("waterskin")
		var sr := a.request_place(1, "", {"kind": "entity", "id": jid})
		var jent: Dictionary = a.entities.get_entity(jid)
		t.check(sr.get("ok", false) and Liquids.kind(jent["stack"]) == must,
			"%s sweetened into %s (%s)" % [juice, must, Liquids.kind(jent["stack"])])
		var fh := float(Liquids.defs()[must]["ferment_h"])
		Juicing.ferment(jent["stack"], a.clock.hours + fh + 1.0)
		t.check(Liquids.kind(jent["stack"]) == mead,
			"%s fermented into %s (%s)" % [must, mead, Liquids.kind(jent["stack"])])
		a.entities.remove(jid)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = saved_frozen


static func _test_jam(t) -> void:
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(260, 260)
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen := a.survival_frozen
	a.survival_frozen = true
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was: int = a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)
	# Place a burning fire beside the stone.
	var fire_pos := Vector3(site.x + 1.5, site.y + 1, site.z + 0.5)
	var fid := a.entities.add({"type": "fire", "pos": fire_pos, "stage": "fuel", "stage_h": 0.0,
		"lay": [], "tinder": {}, "cook": [], "burn_h": 6.0, "heat_v": 0.0, "ash": 0.0, "drill": 0})
	for pair in [["berry_mash", "berry_jam"], ["crab_apple_mash", "crab_apple_jam"], ["cherry_mash", "cherry_jam"]]:
		var mash := str(pair[0])
		var jam := str(pair[1])
		t._clear_inv()
		a.give(1, mash, 1)
		a.give(1, "honeycomb", 1)
		t._select(mash)
		var tgt: Dictionary = t._top_target(site)
		tgt["lay"] = true
		var pr := a.request_place(1, "", tgt)
		var wid := int(pr.get("id", -1))
		var cr := a.request_craft_choose(1, wid, jam)
		t.check(cr.get("ok", false), "%s chosen beside fire (%s %s)" % [jam, pr.get("reason", ""), cr.get("reason", "")])
		var r: Dictionary = t._work_with(wid, {"": ToolDefs.HAND})
		if not t.entities.get_entity(wid).is_empty():
			t.entities.remove(wid)
		var out: Dictionary = r.get("output", {})
		t.check(r.get("completed", false) and str(out.get("item", "")) == jam and int(out.get("count", 0)) == 2,
			"%s makes 2 jars (%s x%s)" % [jam, str(out.get("item", "-")), str(out.get("count", "-"))])
		t.check(a.count_item(1, mash) == 0 and a.count_item(1, "honeycomb") == 0,
			"%s consumed mash and honeycomb" % jam)
		for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
			a.entities.remove(int(e["id"]))
	a.entities.remove(fid)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = saved_frozen


static func _test_pomace(t) -> void:
	var cfg: Dictionary = GameData.animals_cfg("husbandry")
	var eats: Dictionary = cfg.get("eats", {})
	t.check((eats.get("goat", []) as Array).has("apple_pomace"), "goats eat apple_pomace")
	t.check((eats.get("sheep", []) as Array).has("apple_pomace"), "sheep eat apple_pomace")
	t.check(is_equal_approx(float(cfg.get("portions", {}).get("apple_pomace", 0.0)), 0.5),
		"apple_pomace portion matches linseed_cake (0.5)")
	var a: GameAuthority = t.authority
	var gid := a.entities.add({"type": "animal", "species": "goat", "kept": true, "fed": 0.2, "pos": Vector3.ZERO})
	var sid := a.entities.add({"type": "animal", "species": "sheep", "kept": true, "fed": 0.2, "pos": Vector3.ZERO})
	t.check(Husbandry.wants_feed(a, "apple_pomace", {"kind": "entity", "id": gid}),
		"Husbandry.wants_feed accepts apple_pomace for a kept goat")
	t.check(Husbandry.wants_feed(a, "apple_pomace", {"kind": "entity", "id": sid}),
		"Husbandry.wants_feed accepts apple_pomace for a kept sheep")
	a.entities.remove(gid)
	a.entities.remove(sid)
