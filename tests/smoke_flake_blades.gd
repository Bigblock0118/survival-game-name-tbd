extends RefCounted
## Smoke checks for blade flakes and the shaped hammerstone (Block,
## 2026-12-25): a sharp flake is drawn as a long, narrow blade; carrying a
## pressure flaker while striking flakes off a stone adds an optional retouch
## that raises their quality, as for points and scrapers; the hammerstone's
## model is clearly shaped from the cobble (flat striking ends, a loaf, not an
## egg); a flake takes a handle with glue alone or cordage alone, both
## together best (Block, on a card: "Glue or cordage, either"). Found by
## tests/step_finder.gd.


static func run(t) -> void:
	print("-- blade flakes, pressure flaking and the shaped hammerstone")
	_looks(t)
	var site: Vector3i = t._find_flat_site(170, 120)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the blade flakes")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.5))
	var knap := {"knap": "hammerstone", "flake": "pressure_flaker"}
	# Without a flaker: the flakes are done once struck.
	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("chert_nodule", "chert", "flawed"))   # below the stage ceiling
	_give_tool(a, "hammerstone")
	var r: Dictionary = t._work_with(t._lay_and_choose("chert_nodule", "sharp_flakes", site), knap)
	var plain: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and plain.get("item", "") == "chert_flake" and a.count_item(1, "chert_flake") == 3
		and not plain["state"]["mods"].has(1.08), "without a pressure flaker, 3 flakes are done once struck (%s)" % r.get("reason", ""))
	# With one carried: the edges are pressure-flaked, and the flakes are better.
	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("chert_nodule", "chert", "flawed"))   # below the stage ceiling
	_give_tool(a, "hammerstone")
	_give_tool(a, "pressure_flaker")
	r = t._work_with(t._lay_and_choose("chert_nodule", "sharp_flakes", site + Vector3i(2, 0, 0)), knap)
	var flaked: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and a.count_item(1, "chert_flake") == 3 and flaked["state"]["mods"].has(1.08)
		and float(flaked["q"]) > float(plain["q"]),
		"pressure-flaking the flakes' edges raises their quality (%d vs %d)" % [roundi(float(flaked.get("q", 0))), roundi(float(plain.get("q", 0)))])
	# The handle: glue alone, cordage alone, or both.
	var knives := {}
	for way in ["glue", "cord", "both"]:
		t._clear_inv()
		t._give_raw("stick", "birch", "seasoned", 1)
		_give_tool(a, "stone_hand_axe")
		var fl := Quality.make_stack("chert_flake")
		fl["q"] = 60.0
		Durability.init(fl)
		a.give_stack(1, fl)
		if way != "cord":
			a.give_stack(1, Quality.make_stack("birch_tar"))
		if way != "glue":
			a.give_stack(1, Quality.make_stack("cordage"))
		var wid: int = t._lay_and_choose("stick", "stone_knife", site + Vector3i(1, 0, 1))   # each knife takes its stick away
		t._hold_last("stone_hand_axe")
		var kr: Dictionary = t._work_until_done(wid, 40)
		knives[way] = kr.get("output", {})
		t.check(kr.get("completed", false) and (knives[way] as Dictionary).get("item", "") == "stone_knife"
			and a.count_item(1, "cordage") == 0 and a.count_item(1, "birch_tar") == 0,
			"a flake takes a handle with %s (%s)" % [{"glue": "glue alone", "cord": "cordage alone", "both": "glue and cordage"}[way], kr.get("reason", "")])
	if (knives["glue"] as Dictionary).has("q") and (knives["both"] as Dictionary).has("q"):
		t.check((knives["glue"]["state"]["mods"] as Array).count(Crafting.GLUE_ALONE[1]) == (knives["both"]["state"]["mods"] as Array).count(Crafting.GLUE_ALONE[1]) + 1
			and float(knives["both"]["q"]) > float(knives["glue"]["q"]),
			"glued and bound holds best; glued alone a little less (%d vs %d)" % [roundi(float(knives["both"]["q"])), roundi(float(knives["glue"]["q"]))])
	var needs := Crafting.all_uses(GameData.recipe("stone_knife"), true)
	t.check(not needs.has("cordage") and Crafting.all_uses(GameData.recipe("stone_knife")).has("cordage"),
		"with glue on hand, the knife no longer asks for cordage")
	for e in a.entities.near(Vector3(site.x + 1.5, site.y + 1, site.z + 1.5), 5.0, "item"):
		a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _give_tool(a: GameAuthority, id: String) -> void:
	var st := Quality.make_stack(id)
	Durability.init(st)
	a.give_stack(1, st)


static func _looks(t) -> void:
	var cells := JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/voxelized.json")) as Dictionary
	# The flake: a long, narrow blade, x across and y along it.
	var fl := _size(cells.get("chert_flake", {}))
	t.check(fl.y >= 2.5 * fl.x and fl.y >= 15, "a sharp flake is drawn as a long, narrow blade (%s cells)" % fl)
	t.check(str(GameData.recipe("sharp_flakes").get("name", "")).begins_with("Sharp flakes"), "the pick list still calls them Sharp flakes")
	var opt := false
	for sg in Crafting.stages(GameData.recipe("sharp_flakes")):
		if str(sg.get("tool", "")) == "flake" and bool(sg.get("optional", false)):
			opt = true
	t.check(opt, "striking flakes has an optional pressure-flaking step")
	# The hammerstone: a loaf with flat ends, longer than it is wide, not the cobble's egg.
	var hm: Dictionary = cells.get("hammerstone", {})
	var hs := _size(hm)
	var ends := 0
	for c in hm.get("c", []):
		if int((c as Array)[0]) == 0:
			ends += 1
	t.check(hs.x >= hs.y + 3 and ends >= 15, "the hammerstone is a shaped loaf with a flat striking end (%s cells, %d in its end face)" % [hs, ends])


static func _size(d: Dictionary) -> Vector3i:
	var hi := Vector3i(-1, -1, -1)
	for c in d.get("c", []):
		var cc: Array = c
		hi = Vector3i(maxi(hi.x, int(cc[0])), maxi(hi.y, int(cc[1])), maxi(hi.z, int(cc[2])))
	return hi + Vector3i.ONE
