extends RefCounted
## Smoke checks for the bank cobbles (Block, 2026-12-25): the banks give
## cobbles of granite, limestone, quartzite and basalt as knapping stones, the
## same item as the chert ("make the round stones the same item as the other
## stones"), not ready hammerstones; a hard one (granite, quartzite, basalt)
## laid on solid rock and struck against it becomes a hammerstone of its
## stone; limestone is refused as too soft and chert as too brittle. Granite
## knaps too, to a rougher edge (Block, 2026-12-26). Found by tests/step_finder.gd.


static func run(t) -> void:
	print("-- bank cobbles struck into hammerstones")
	_data(t)
	_hints(t)
	var site: Vector3i = t._find_flat_site(140, 160)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for bank cobbles")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var was := a.world.get_block(site.x, site.y, site.z)
	# On bare ground there is no rock to strike it against.
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.DIRT)
	var wid := _lay(t, a, site, "granite")
	var no := a.request_craft_choose(1, wid, "strike_hammerstone")
	t.check(not no.get("ok", false), "a cobble on bare ground can't be struck into a hammerstone (%s)" % no.get("reason", ""))
	_clear(t, a, site, wid)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # solid rock
	# Limestone is too soft.
	wid = _lay(t, a, site, "limestone")
	var shown := 0
	for rows in [CraftInWorld.rows(t.entities.get_entity(wid)), CraftInWorld.rows(t.entities.get_entity(wid), a, 1, true)]:
		for row in rows:
			if str(row.get("id", "")) == "strike_hammerstone" and str(row.get("why", "")).contains("soft"):
				shown += 1
	no = a.request_craft_choose(1, wid, "strike_hammerstone")
	t.check(not no.get("ok", false) and str(no.get("reason", "")).contains("soft") and shown == 2,
		"a limestone cobble is refused as too soft, and the pick list says why (%s)" % no.get("reason", ""))
	_clear(t, a, site, wid)
	# Chert shatters: knap it instead.
	wid = _lay(t, a, site, "chert")
	no = a.request_craft_choose(1, wid, "strike_hammerstone")
	t.check(not no.get("ok", false) and str(no.get("reason", "")).contains("shatter"), "a chert stone won't be struck into a hammerstone (%s)" % no.get("reason", ""))
	_clear(t, a, site, wid)
	# Limestone is too soft to take an edge; granite knaps, to a rougher one (Block, 2026-12-26).
	wid = _lay(t, a, site, "limestone")
	no = a.request_craft_choose(1, wid, "hand_axe")
	t.check(not no.get("ok", false) and str(no.get("reason", "")).contains("soft"), "a limestone cobble won't knap into a hand axe (%s)" % no.get("reason", ""))
	_clear(t, a, site, wid)
	wid = _lay(t, a, site, "granite")
	var yes := a.request_craft_choose(1, wid, "hand_axe")
	t.check(yes.get("ok", false), "a granite cobble can be knapped into a hand axe (%s)" % yes.get("reason", ""))
	_clear(t, a, site, wid)
	# Granite, quartzite and basalt shape into a hammerstone of their own stone, with no tool.
	for stone in ["granite", "quartzite", "basalt"]:
		wid = _lay(t, a, site, stone)
		var ch := a.request_craft_choose(1, wid, "strike_hammerstone")
		var r: Dictionary = t._work_with(wid, {"": ToolDefs.HAND})
		var out: Dictionary = r.get("output", {})
		t.check(ch.get("ok", false) and r.get("completed", false) and str(out.get("item", "")) == "hammerstone" and ItemDefs.stone_of(out) == stone
			and a.count_item(1, "chert_nodule") == 0,
			"a %s cobble struck on rock by hand becomes a %s hammerstone (%s, %s)" % [stone, stone, ch.get("reason", ""), r.get("reason", "")])
		_clear(t, a, site, wid)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _lay(t, a: GameAuthority, site: Vector3i, stone: String) -> int:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("chert_nodule", 1, [{"material": stone, "condition": "sound"}]))
	t._select("chert_nodule")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	return int(a.request_place(1, "", tgt).get("id", -1))


static func _clear(t, a: GameAuthority, site: Vector3i, wid: int) -> void:
	if wid >= 0 and not t.entities.get_entity(wid).is_empty():
		t.entities.remove(wid)
	for e in a.entities.near(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), 4.0, "item"):
		a.entities.remove(int(e["id"]))
	t._clear_inv()


static func _data(t) -> void:
	var r := GameData.recipe("strike_hammerstone")
	t.check(str(r.get("input", "")) == "chert_nodule" and str(r.get("output", "")) == "hammerstone" and str(r.get("tool", "x")) == ""
		and (r.get("surfaces", {}) as Dictionary).keys() == ["stone"] and (r.get("stones", []) as Array).size() == 3 and not (r["stones"] as Array).has("limestone"),
		"a hammerstone is struck from a hard knapping stone, by hand, only on rock")
	t.check(GameData.item("round_stone").is_empty(), "there is no round stone item of its own: the cobbles are knapping stones")
	var bm: Dictionary = GameData.item("chert_nodule").get("by_material", {})
	t.check(bm.has("granite") and bm.has("limestone") and str(bm["granite"].get("name", "")) == "Granite cobble",
		"the knapping stone also comes as granite and limestone cobbles")
	for look in ["granite_cobble", "limestone_cobble"]:
		t.check(BlockTextures.icon(look) != null and VoxelItems.has_model(look), "a %s has its icon and ground model" % look.replace("_", " "))
	# Ridged lumps and egg shapes both lie on the ground, the same item (Block, 2026-12-26).
	for rock in ["granite", "limestone", "quartzite", "basalt"]:
		var lump := "%s_cobble" % rock
		var all_there := VoxelItems.has_model(lump)
		for st in GroundLook.STYLES:
			all_there = all_there and VoxelItems.has_model(lump + st)
		t.check(all_there, "a %s cobble has a ridged, an egg, a flat and an angular model" % rock)
		var seen := {}
		for id in range(1, 17):
			seen[GroundLook.variant(lump, id)] = true
		t.check(seen.size() == 4 and GroundLook.variant(lump, 7) == GroundLook.variant(lump, 7), "%s cobbles lie in any of four looks, by id, the same each time (Block, 2026-12-27)" % rock)
	t.check(GroundLook.variant("chert_nodule", 3) == "chert_nodule", "a stone with no egg model keeps its one look")
	for rid in ["map_stone", "stone_maul", "rubbing_stone", "mortar_stone"]:
		var rr := GameData.recipe(rid)
		t.check(str(rr.get("input", "")) == "chert_nodule" and (rr.get("stones", []) as Array).has("granite") and not (rr.get("stones", []) as Array).has("chert"),
			"%s starts from a bank cobble, not a hammerstone or a chert stone" % rid)
	for rid in ["sharp_flakes", "hand_axe", "axe_head", "adze_head", "scraper"]:
		var kr := GameData.recipe(rid)
		t.check((kr.get("stones", []) as Array).has("chert") and (kr.get("stones", []) as Array).has("granite") and not (kr.get("stones", []) as Array).has("limestone"),
			"%s knaps the stones that flake, and granite roughly, but not limestone" % rid)
	var sinkers := true
	for rid in ["fishing_net", "fishing_net_twine"]:
		for sg in Crafting.stages(GameData.recipe(rid)):
			if (sg.get("uses", {}) as Dictionary).has("hammerstone"):
				sinkers = false
	t.check(sinkers, "a net's sinkers are cobbles, not hammerstones")
	t.check((Fires.cfg()["stone_items"] as Array).has("chert_nodule"), "a cobble heats in a fire for hot-stone boiling")
	# Generated cobbles lie as knapping stones, never as ready hammerstones.
	var cobbles := 0
	var hammers := 0
	for e in t.world.generated_entities:
		if e.get("type", "") == "item":
			if e["item"] == "chert_nodule" and ItemDefs.stone_of(e) in ["granite", "limestone"]:
				cobbles += 1
			elif e["item"] == "hammerstone":
				hammers += 1
	t.check(cobbles > 20 and hammers * 20 < cobbles, "the banks give granite and limestone cobbles; a hammerstone lies only at an old knapping camp (%d cobbles, %d hammerstones)" % [cobbles, hammers])


static func _hints(t) -> void:
	var none := ProgressHints.text_for("hammerstone", {"have": {"digging_stick_improvised": 1}})
	var held := ProgressHints.text_for("hammerstone", {"have": {"chert_nodule": 1}})
	t.check(none.contains("cobble") and none.contains("stream") and held.contains("solid rock") and held.contains("strike"),
		"the hint sends you to a hard cobble by the streams, then to strike it on rock (%s | %s)" % [none, held])
