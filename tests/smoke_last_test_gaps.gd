extends RefCounted
## Smoke checks for the last named test gaps (T-0247): making the braced and
## planked timber-house framed walls through GameAuthority.request_hand_work
## (output, copper chisel rule on both chisel stages, inputs used up), and
## felled birch and elm stumps putting up birch_shoots and elm_shoots that can
## be cut for poles and green sticks of their own wood. Own file, found by the
## step finder: `t` is the smoke test.

const WALL_RECIPES := [
	{"rid": "framed_braced_wall", "wood": "oak", "parts": {"wattle_panel": 1, "daub": 2}},
	{"rid": "framed_plank_wall", "wood": "birch", "parts": {"plank": 4}},
]
const SHOOT_TREES := [
	{"tree": "birch", "shoots": "birch_shoots"},
	{"tree": "elm", "shoots": "elm_shoots"},
]


static func run(t) -> void:
	print("-- last test gaps (framed walls & birch/elm stump shoots)")
	var a: GameAuthority = t.authority
	var saved_hours: float = t.clock.hours
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_frozen: bool = a.survival_frozen
	var saved_last = (a.players[1].get(CraftChoices.LAST_KEY, {}) as Dictionary).duplicate(true)
	var site: Vector3i = t._find_flat_site(200, 340)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the framed wall and stump shoot checks")
	if site == Vector3i(-1, -1, -1):
		return
	var made: Array = []
	a.survival_frozen = true
	t._clear_inv()
	a.inventory(1)["offhand"][0] = null
	t._stand(Vector3(site.x + 0.5, site.y + 1.0, site.z + 0.5))

	for spec in WALL_RECIPES:
		_craft_wall(t, a, spec)

	for i in SHOOT_TREES.size():
		t.clock.hours = saved_hours
		var sp: Dictionary = SHOOT_TREES[i]
		var tree_pos := Vector3(site.x + 4.0 + float(i) * 8.0, site.y + 1.0, site.z + 0.5)
		_stump_shoots(t, a, sp["tree"], sp["shoots"], tree_pos, made)

	for id in made:
		var e: Dictionary = a.entities.get_entity(int(id))
		if e.has("shoots"):
			a.entities.remove(int(e["shoots"]))
		a.entities.remove(int(id))
	a.players[1].erase(HandAssembly.JOB)
	if saved_last.is_empty():
		a.players[1].erase(CraftChoices.LAST_KEY)
	else:
		a.players[1][CraftChoices.LAST_KEY] = saved_last
	t._clear_inv()
	a.inventory(1)["offhand"][0] = null
	t.clock.hours = saved_hours
	a.survival_frozen = saved_frozen
	t._put_player(saved_pos)


static func _beam(wood: String) -> Dictionary:
	var st := Quality.make_stack("hewn_beam", 1)
	if st.has("state") and (st["state"] as Dictionary).has("parts"):
		((st["state"] as Dictionary)["parts"][0] as Dictionary)["material"] = wood
	return st


static func _set_wall_hands(t, a: GameAuthority, rid: String, wood: String, parts: Dictionary, tool_id := "") -> void:
	t._clear_inv()
	var inv := a.inventory(1)
	inv["hotbar"][0] = _beam(wood)
	inv["sel"] = 0
	inv["offhand"][0] = _beam(wood)
	if tool_id != "":
		inv["hotbar"][1] = Quality.make_stack(tool_id, 1)
	for item_id in parts:
		a.give(1, str(item_id), int(parts[item_id]))
	CraftChoices.remember(a, 1, "hewn_beam", rid)


static func _count_all(a: GameAuthority, item_id: String) -> int:
	var inv := a.inventory(1)
	var total := a.count_item(1, item_id)
	var off = inv["offhand"][0]
	if off != null and str(off["item"]) == item_id:
		total += int(off["count"])
	return total


static func _craft_wall(t, a: GameAuthority, spec: Dictionary) -> void:
	var rid := str(spec["rid"])
	var wood := str(spec["wood"])
	var parts: Dictionary = spec["parts"]
	var rdef := GameData.recipe(rid)
	t.check(GameData.recipes().has(rid), "recipe %s exists" % rid)
	var metal_stages := 0
	for sg in Crafting.stages(rdef):
		if str(sg.get("form", "")) == "chisel" and str(sg.get("edge", "")) == "metal":
			metal_stages += 1
			t.check(Crafting.tool_ok(sg, "copper_chisel")
				and not Crafting.tool_ok(sg, "incisor_chisel")
				and not Crafting.tool_ok(sg, "copper_knife")
				and not Crafting.tool_ok(sg, "chert_flake"),
				"%s stage '%s' requires a copper/metal chisel" % [rid, str(sg.get("verb", ""))])
	t.check(metal_stages == 2, "%s has two metal-chisel stages (%d)" % [rid, metal_stages])

	# Refused through GameAuthority.request_hand_work with no chisel or with wrong tools.
	for bad_tool: String in ["", "incisor_chisel", "copper_knife", "chert_flake"]:
		_set_wall_hands(t, a, rid, wood, parts, bad_tool)
		t.check(HandAssembly.match_recipe(a, 1) == rid,
			"%s matches two hewn beams (%s)" % [rid, HandAssembly.match_recipe(a, 1)])
		t.tick(5000)
		var bad := a.request_hand_work(1)
		var tool_name: String = bad_tool if bad_tool != "" else "no tool"
		t.check(not bad.get("ok", true) and not bad.get("completed", false)
			and str(bad.get("reason", bad.get("why", ""))).to_lower().contains("chisel"),
			"%s refused with %s (%s)" % [rid, tool_name, str(bad.get("reason", bad.get("why", "")))])
		t.check(_count_all(a, "hewn_beam") == 2 and a.count_item(1, rid) == 0,
			"%s refusal with %s keeps inputs untouched" % [rid, tool_name])
		for item_id in parts:
			t.check(_count_all(a, str(item_id)) == int(parts[item_id]),
				"%s refusal with %s keeps %s untouched" % [rid, tool_name, str(item_id)])

	# Crafted through GameAuthority.request_hand_work with a copper chisel.
	_set_wall_hands(t, a, rid, wood, parts, "copper_chisel")
	var inv := a.inventory(1)
	var res := {}
	var part_names := parts.keys()
	for i in 60:
		t.tick(5000)
		res = a.request_hand_work(1)
		if res.get("completed", false):
			break
		for part in part_names:
			if inv["offhand"][0] == null and t._have(str(part)) > 0:
				var at: String = t._addr_of(str(part))
				inv["offhand"][0] = Inventory.remove(inv, at, t._have(str(part)))
				break
	t.check(res.get("completed", false) and a.count_item(1, rid) == 2,
		"%s crafted into 2 blocks with a copper chisel (%s)" % [rid, str(res.get("why", res.get("reason", "")))])
	var made_addr: String = t._addr_of(rid)
	var made_stack = Inventory.get_slot(inv, made_addr) if made_addr != "" else null
	t.check(made_stack != null and Shapes.wood_of(made_stack) == wood,
		"%s keeps its beam's wood (%s)" % [rid, Shapes.wood_of(made_stack)])
	t.check(_count_all(a, "hewn_beam") == 0, "%s used up both hewn beams" % rid)
	for item_id in parts:
		t.check(_count_all(a, str(item_id)) == 0, "%s used up all %s" % [rid, str(item_id)])
	inv["offhand"][0] = null
	t._clear_inv()


static func _stump_shoots(t, a: GameAuthority, tree_sp: String, shoot_sp: String, p: Vector3, made: Array) -> void:
	t.check(StumpShoots.species_for(tree_sp) == shoot_sp,
		"%s stump maps to %s (%s)" % [tree_sp, shoot_sp, StumpShoots.species_for(tree_sp)])
	var tree := TreeLogic.make_tree(tree_sp, p, 8.0, 0.25)
	var tid := a.entities.add(tree)
	var sides: Array = []
	for i in TreeLogic.notch_needed(tree):
		sides.append(0)
	for i in 100:
		sides.append(4)
	var r: Dictionary = t._chop_until_felled(tree, sides)
	var sid := int(r.get("stump", -1))
	var stump := a.entities.get_entity(sid)
	made.append(sid)
	made.append(int(r.get("log", -1)))
	t.check(not stump.is_empty() and absf(float(stump.get("felled_h", -1.0)) - t.clock.hours) < 0.01
		and not a.entities.entities.has(tid),
		"felled %s stump keeps the hour it was felled (%s)" % [tree_sp, str(stump.get("felled_h", "none"))])
	if stump.is_empty():
		return

	# Before the wait passes, no shoots come up.
	t.check(not StumpShoots.step(a, sid, stump) and not stump.has("shoots") and Gathering.may_step(a, stump),
		"%s stump sends up no shoots before its wait" % tree_sp)

	# Once due, the curing pass sends up the shoot stand on the stump's top.
	t.clock.hours = StumpShoots.due_h(stump) + 1.0
	Gathering.cure_entity(a, sid, stump, 1.0)
	var stand := StumpShoots.stand_of(a, stump)
	if not stand.is_empty():
		made.append(int(stand["id"]))
	t.check(not stand.is_empty() and stand["species"] == shoot_sp and int(stand.get("stump", -1)) == sid
		and absf(float((stand["pos"] as Vector3).y) - (float((stump["pos"] as Vector3).y) + float(stump["height"]))) < 0.01,
		"curing pass sends up %s on the felled %s stump's top" % [shoot_sp, tree_sp])
	if stand.is_empty():
		return
	t.check(not Gathering.may_step(a, stump) and StumpShoots.hint(a, stump) == "",
		"%s stump with %s is left out of the curing pass" % [tree_sp, shoot_sp])
	t.check(PlantGrowth.stage(stand, t.clock.hours) == "sprouts" and not PlantGrowth.ready(stand, t.clock.hours),
		"%s starts as sprouts and is not ready to cut (%s)" % [shoot_sp, PlantGrowth.stage(stand, t.clock.hours)])
	t.check(BlockTextures.entity_variants("plant.%s_sprouts" % shoot_sp) == 2
		and BlockTextures.model("plant.%s_mature" % shoot_sp).has("near"),
		"%s has far sprites and near voxel models" % shoot_sp)

	# Too young: refused. Grown: cut into 2 poles and 3 green sticks of that tree's wood.
	t._clear_inv()
	t._stand((stand["pos"] as Vector3) + Vector3(1.0, -0.4, 0.0))
	r = t._swing("stone_hand_axe", {"kind": "entity", "id": int(stand["id"])})
	t.check(not r.get("ok", true) and not Gathering.plant_picked(stand), "young %s can't be cut yet" % shoot_sp)
	t.clock.hours += float(GameData.plant(shoot_sp)["regrow_days"]) * 24.0
	t.check(PlantGrowth.ready(stand, t.clock.hours), "%s is grown after a season" % shoot_sp)
	var swings := 0
	while not Gathering.plant_picked(stand) and swings < 30:
		r = t._swing("stone_hand_axe", {"kind": "entity", "id": int(stand["id"])})
		swings += 1
	var pole = Inventory.get_slot(a.inventory(1), t._addr_of("pole"))
	var stick = Inventory.get_slot(a.inventory(1), t._addr_of("stick"))
	t.check(a.count_item(1, "pole") == 2 and a.count_item(1, "stick") == 3 and pole != null and stick != null
		and pole["state"]["parts"][0]["material"] == tree_sp and stick["state"]["parts"][0]["condition"] == "green"
		and stick["state"]["parts"][0]["material"] == tree_sp,
		"axe cuts grown %s (%d swings) into 2 %s poles and 3 green %s sticks" % [shoot_sp, swings, tree_sp, tree_sp])
	t.check(Gathering.plant_picked(stand) and a.entities.entities.has(int(stand["id"]))
		and PlantGrowth.stage(stand, t.clock.hours) == "sprouts",
		"cut %s stays on the stump and regrows as coppice" % shoot_sp)
	t._clear_inv()
