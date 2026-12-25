extends RefCounted
## Smoke checks for round stones (Block, 2026-12-25): the banks give round
## stones, not ready hammerstones; a hard one (granite, quartzite, basalt)
## laid on solid rock and struck against it becomes a hammerstone of its
## stone; limestone is refused as too soft; raw-stone recipes and hot stones
## take round stones. Found by tests/step_finder.gd.


static func run(t) -> void:
	print("-- round stones struck into hammerstones")
	_data(t)
	_hints(t)
	var site: Vector3i = t._find_flat_site(140, 160)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for round stones")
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
	var no := a.request_craft_choose(1, wid, "hammerstone_from_round_stone")
	t.check(not no.get("ok", false), "a round stone on bare ground can't be struck into a hammerstone (%s)" % no.get("reason", ""))
	_clear(t, a, site, wid)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # solid rock
	# Limestone is too soft.
	wid = _lay(t, a, site, "limestone")
	var shown := 0
	for rows in [CraftInWorld.rows(t.entities.get_entity(wid)), CraftInWorld.rows(t.entities.get_entity(wid), a, 1, true)]:
		for row in rows:
			if str(row.get("id", "")) == "hammerstone_from_round_stone" and str(row.get("why", "")).contains("soft"):
				shown += 1
	no = a.request_craft_choose(1, wid, "hammerstone_from_round_stone")
	t.check(not no.get("ok", false) and str(no.get("reason", "")).contains("soft") and shown == 2,
		"a limestone round stone is refused as too soft, and the pick list says why (%s)" % no.get("reason", ""))
	_clear(t, a, site, wid)
	# Granite, quartzite and basalt shape into a hammerstone of their own stone, with no tool.
	for stone in ["granite", "quartzite", "basalt"]:
		wid = _lay(t, a, site, stone)
		var ch := a.request_craft_choose(1, wid, "hammerstone_from_round_stone")
		var r: Dictionary = t._work_with(wid, {"": ToolDefs.HAND})
		var out: Dictionary = r.get("output", {})
		t.check(ch.get("ok", false) and r.get("completed", false) and str(out.get("item", "")) == "hammerstone" and ItemDefs.stone_of(out) == stone
			and a.count_item(1, "round_stone") == 0,
			"a %s round stone struck on rock by hand becomes a %s hammerstone (%s, %s)" % [stone, stone, ch.get("reason", ""), r.get("reason", "")])
		_clear(t, a, site, wid)
	a.world.set_block(site.x, site.y, site.z, was)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _lay(t, a: GameAuthority, site: Vector3i, stone: String) -> int:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("round_stone", 1, [{"material": stone, "condition": "sound"}]))
	t._select("round_stone")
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
	var r := GameData.recipe("hammerstone_from_round_stone")
	t.check(str(r.get("input", "")) == "round_stone" and str(r.get("output", "")) == "hammerstone" and str(r.get("tool", "x")) == ""
		and (r.get("surfaces", {}) as Dictionary).keys() == ["stone"] and (r.get("stones", []) as Array).size() == 3 and not (r["stones"] as Array).has("limestone"),
		"a hammerstone is struck from a hard round stone, by hand, only on rock")
	for rid in ["map_stone", "stone_maul", "rubbing_stone", "mortar_stone"]:
		t.check(str(GameData.recipe(rid).get("input", "")) == "round_stone", "%s starts from a round stone, not a hammerstone" % rid)
	var sinkers := true
	for rid in ["fishing_net", "fishing_net_twine"]:
		for sg in Crafting.stages(GameData.recipe(rid)):
			if (sg.get("uses", {}) as Dictionary).has("hammerstone"):
				sinkers = false
	t.check(sinkers, "a net's sinkers are round stones, not hammerstones")
	t.check((Fires.cfg()["stone_items"] as Array).has("round_stone"), "a round stone heats in a fire for hot-stone boiling")
	t.check(BlockTextures.icon("round_stone") != null and VoxelItems.has_model("round_stone"), "a round stone has its icon and ground model")
	t.check(GameData.item("hammerstone").size() > 0 and str(GameData.item("round_stone").get("stage", "")) == "raw", "the round stone is a raw material")
	# Generated cobbles lie as round stones, never as ready hammerstones.
	var rounds := 0
	var hammers := 0
	for e in t.world.generated_entities:
		if e.get("type", "") == "item":
			if e["item"] == "round_stone":
				rounds += 1
			elif e["item"] == "hammerstone":
				hammers += 1
	t.check(rounds > 20 and hammers * 20 < rounds, "the banks give round stones; a hammerstone lies only at an old knapping camp (%d round stones, %d hammerstones)" % [rounds, hammers])


static func _hints(t) -> void:
	var none := ProgressHints.text_for("hammerstone", {"have": {"digging_stick_improvised": 1}})
	var held := ProgressHints.text_for("hammerstone", {"have": {"round_stone": 1}})
	t.check(none.contains("round stone") and none.contains("stream") and held.contains("solid rock") and held.contains("strike"),
		"the hint sends you to a round stone by the streams, then to strike it on rock (%s | %s)" % [none, held])
