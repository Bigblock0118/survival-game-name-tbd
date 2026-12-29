extends RefCounted
## Smoke checks for the crafting quick wins (Block, 2026-12-28, from the code
## review): an optional step waits for a yes or a no on the ground and in the
## hands and is never passed over by itself, arrow shafts are headed, fletched
## and bound one after another while R is held, the pick list keeps its goal
## tiles with the last pick first and finds recipes by typed letters, and the
## smaller faults in joining and striking found on the way. A found step.

const Join = preload("res://tests/hand_join_helper.gd")


static func run(t) -> void:
	print("-- Crafting quick wins: optional steps asked, arrows in a row, the last pick, search")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(180, 260)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the crafting checks")
	if site == Vector3i(-1, -1, -1):
		return
	var p: Dictionary = a.players[1]
	var saved_pos: Vector3 = p["pos"]
	var saved_last: Dictionary = p.get(CraftChoices.LAST_KEY, {}).duplicate()
	var was_frozen: bool = a.survival_frozen
	a.survival_frozen = true
	p.erase(CraftChoices.LAST_KEY)
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	_ground(t, a, site)
	_hands(t, a)
	_arrows(t, a)
	_list(t, a, site)
	_small(t, a)
	t._clear_inv()
	Join._clear_off(a.inventory(1))
	t._clear_inv()
	p[CraftChoices.LAST_KEY] = saved_last
	p["pos"] = saved_pos
	a.survival_frozen = was_frozen


static func _swing(t, a: GameAuthority, id: int) -> Dictionary:
	t.tick(5000)
	return a.request_swing(1, t._fire_at(id))


## Moccasins on the ground: stitching and stuffing are both optional.
static func _ground(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	a.give(1, "leather", 1)
	a.give(1, "cordage", 2)
	a.give(1, "chert_flake", 1)
	var id: int = t._lay_and_choose("leather", "moccasins", site)
	var e: Dictionary = a.entities.get_entity(id)
	t.check(str(e.get("recipe", "")) == "moccasins", "leather laid down to make moccasins")
	if e.is_empty():
		return
	t._hold_last("chert_flake")
	var r := {}
	for i in 8:
		r = _swing(t, a, id)
	t.check(int(e["stage"]) == 2 and bool(r.get("stop", false)) and bool(r.get("release", false)),
		"the held click stops where an optional step comes next (stage %d, %s)" % [int(e["stage"]), str(r)])
	t.check(Workpieces.asks(a, 1, e) and Workpieces.optional_refusal(a, 1, e).begins_with("Hold a"),
		"stitching waits for an answer and says what to hold (\"%s\")" % Workpieces.optional_refusal(a, 1, e))
	t.tick(5000)
	t.check(not a.request_craft_orient(1, id, Workpieces.APPLY).get("ok", false) and int(e["stage"]) == 2, "right click can't do it without the needle, and doesn't pass it over")
	r = _swing(t, a, id)
	t.check(str(r.get("action", "")) == "leave_out" and int(e["stage"]) == 2, "one stroke of left click doesn't leave it out yet")
	r = _swing(t, a, id)
	t.check(int(e["stage"]) == 3 and bool(r.get("stop", false)) and Workpieces.asks(a, 1, e), "held on it is left out, and the next optional step asks again")
	t.check(Workpieces.optional_refusal(a, 1, e).contains("You need") and Workpieces.optional_words(a, 1, e).contains("for more warmth"),
		"stuffing says what it is for and what is missing (\"%s\")" % Workpieces.optional_words(a, 1, e))
	a.give(1, "cut_grass", 3)
	t.check(Workpieces.asks(a, 1, e), "carrying the stuffing isn't a yes")
	t._hold_last("chert_flake")
	t.check(not a.request_craft_orient(1, id, "mirror").get("ok", false), "turning an outline is no answer")
	t.check(a.request_craft_orient(1, id, Workpieces.APPLY).get("ok", false) and not Workpieces.asks(a, 1, e), "right click says yes")
	r = _swing(t, a, id)
	r = _swing(t, a, id)
	t.check(bool(r.get("completed", false)) and bool((r.get("output", {}) as Dictionary).get("stuffed", false)) and a.count_item(1, "cut_grass") == 0,
		"then the moccasins are stuffed and finished (%s)" % str(r.get("reason", "")))


## The same in the hands: leather in one, cordage in the other, hold R.
static func _hands(t, a: GameAuthority) -> void:
	for yes: bool in [false, true]:
		t._clear_inv()
		var inv := a.inventory(1)
		inv["sel"] = 0
		inv["hotbar"][0] = Quality.make_stack("leather")
		inv["offhand"][0] = Quality.make_stack("cordage", 2)
		inv["hotbar"][2] = Quality.make_stack("chert_flake")
		if yes:
			inv["hotbar"][3] = Quality.make_stack("cut_grass", 3)
			inv["hotbar"][4] = Quality.make_stack("bone_needle")
		var r := {}
		var worked := 0
		for i in 40:
			t.tick(5000)
			r = a.request_hand_work(1)
			worked += int(r.get("ok", false))
			if bool(r.get("stop", false)) or not r.get("ok", false):
				break
		var sg := HandAssembly.asks(a, 1)
		t.check(worked == (12 if yes else 8) and bool(r.get("release", false)) and not sg.is_empty(),
			"in the hands the work stops at the %s step (%d strokes, %s)" % ["stuffing" if yes else "stitching", worked, str(r)])
		t.check(HandAssembly.hint_text(a, 1).contains("optional"), "and the hint asks (\"%s\")" % HandAssembly.hint_text(a, 1))
		if yes:
			t.check(a.request_hand_work(1, HandAssembly.APPLY).get("ok", false) and HandAssembly.asks(a, 1).is_empty(), "right click says yes in the hands")
		else:
			t.check(not a.request_hand_work(1, HandAssembly.APPLY).get("ok", false), "with no needle carried right click can't say yes")
		for i in 40:
			t.tick(5000)
			r = a.request_hand_work(1)
			if bool(r.get("completed", false)):
				break
		t.check(bool(r.get("completed", false)) and bool((r.get("output", {}) as Dictionary).get("stuffed", false)) == yes and a.count_item(1, "moccasins") == 1,
			"%s, the moccasins are made (%s)" % ["stuffed" if yes else "both left out by holding R", str(r.get("reason", ""))])


## Three rods and three heads: holding R makes three, stage by stage.
static func _arrows(t, a: GameAuthority) -> void:
	for rid: String in ["arrow", "dart"]:
		t._clear_inv()
		var inv := a.inventory(1)
		inv["sel"] = 0
		var main := "arrowhead" if rid == "arrow" else "withies"
		var off := "withies" if rid == "arrow" else "arrowhead"
		inv["hotbar"][0] = Quality.make_stack(main, 3)
		inv["offhand"][0] = Quality.make_stack(off, 3)
		inv["hotbar"][7] = Quality.make_stack("chert_flake")
		for i in 3:
			var r: Dictionary = Join._hold(t, a, 1)
			var held = Inventory.held(inv)
			t.check(r.has("piece") and (held == null or i == 2 or (str(held["item"]) == main and int(held["count"]) == 2 - i)),
				"%s %d headed, what is left stays in the hands" % [rid, i + 1])
		t.check(HandAssembly.is_piece(Inventory.held(inv)), "with the last pair used the piece is in the hand")
		for part: String in ["feathers", "sinew"]:
			inv["offhand"][0] = Quality.make_stack(part, 3)
			for i in 3:
				var r: Dictionary = Join._hold(t, a, 1)
				t.check(r.get("completed", false) or r.has("piece"), "%s goes on %s %d (%s)" % [part, rid, i + 1, str(r.get("reason", ""))])
			t.check(inv["offhand"][0] == null, "all three took their %s" % part)
		t.check(a.count_item(1, rid) == 3 and not Inventory.stacks(inv).any(func(x): return HandAssembly.is_piece(x[1])), "three %ss, no half-made one left" % rid)


static func _list(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t._give_raw("stick", "oak", "deadwood", 3)
	CraftChoices.remember(a, 1, "stick", "club")
	t._select("stick")
	var id: int = int(a.request_place(1, "", t._top_target(site)).get("id", -1))
	var e: Dictionary = a.entities.get_entity(id)
	t.check(str(e.get("recipe", "")) == "club", "the next stick is set to a club")
	t._hold_last("chert_flake")
	var tiles := CraftInWorld.goals(e, a, 1)
	t.check(tiles.size() >= 6 and str(tiles[0]["goal"]) == CraftInWorld.LAST and str(tiles[0]["label"]).begins_with("Last: Club"),
		"the goal tiles stay after a first craft, with the last pick first (%s)" % (str(tiles[0]["label"]) if not tiles.is_empty() else "none"))
	var picker := CraftPicker.new()
	t.root.add_child(picker)
	picker.setup(a)
	var got := []
	picker.chosen.connect(func(wid, rid): got.append([wid, rid]))
	picker.open_on(id)
	t.check(picker._on_tiles and picker._tsel == 0 and picker.selected_id() == "club", "E opens on it")
	t.check(picker._search.visible, "a long list has a search box")
	picker.find("dig st")
	t.check(not picker._on_tiles and picker._rows.size() == 3, "typed letters find the three digging sticks in every goal (%d)" % picker._rows.size())
	picker.find("zzz")
	picker.take()
	t.check(picker.is_open() and got.is_empty(), "nothing found takes nothing")
	picker.back()
	t.check(picker.is_open() and picker._on_tiles, "Esc clears the search and shows the tiles again")
	picker._tsel = 0
	picker.take()
	t.check(not picker.is_open() and got == [[id, "club"]], "the last pick is one press (%s)" % str(got))
	picker.queue_free()
	a.request_craft_take_back(1, id)


static func _small(t, a: GameAuthority) -> void:
	# A cobble being struck shows how far it is.
	t._clear_inv()
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = Quality.make_stack("chert_nodule")
	inv["hotbar"][0]["state"] = {"parts": [{"material": "granite", "source_item": "chert_nodule", "count": 1, "role": "material", "quality": 50.0, "condition": ""}]}
	if StoneStriking.kind(inv["hotbar"][0]) == "hard":
		a.players[1][StoneStriking.STATE] = {"key": StoneStriking._key(inv["hotbar"][0]), "hits": 2}
		t.check(is_equal_approx(StoneStriking.progress(a, 1), 2.0 / StoneStriking.blows_needed()), "the work bar follows the blows on a cobble")
		a.players[1].erase(StoneStriking.STATE)
	else:
		t.check(false, "a granite cobble counts as hard")
	# Three stones good for both needs are enough for the start tips; two aren't.
	inv["hotbar"][0]["count"] = 3
	t.check(StartTips.has_stones(inv), "three granite stones are a hammer and two to knap")
	inv["hotbar"][0]["count"] = 2
	t.check(not StartTips.has_stones(inv), "two are not")
	# Honey in a jar counts for what takes honey.
	t._clear_inv()
	t.check(RecipeRequirements.parts(a, 1, "berry_jam").any(func(n): return str(n["item"]) == "honeycomb" and int(n["have"]) == 0), "berry jam asks for a comb")
	var jug := Quality.make_stack("bark_container")
	jug["liquid"] = "honey"
	jug["water_l"] = 0.2
	inv["hotbar"][2] = jug
	var need := RecipeRequirements.parts(a, 1, "berry_jam").filter(func(n): return bool(n["liquid"]))
	t.check(need.size() == 1 and int(need[0]["have"]) >= 1 and RecipeRequirements.part_name(need[0]).contains("poured"), "or takes honey poured from a carried container (%s)" % str(need))
	# What the player has shows as known in the tech tree, joined things too.
	a.players[1]["known"] = {}
	inv["hotbar"][1] = Quality.make_stack("bone_needle")
	t.check(TechTree.known(a, 1).has("bone_needle"), "what is carried counts as known in the tech tree")
	t._clear_inv()
	inv["sel"] = 0
	inv["hotbar"][0] = Quality.make_stack("stone_axe_head")
	inv["hotbar"][1] = Quality.make_stack("haft")
	inv["hotbar"][2] = Quality.make_stack("cordage")
	inv["hotbar"][3] = Quality.make_stack("chert_flake")
	var r: Dictionary = Join.make(t, a, "hafted_stone_axe")
	t.check(r.get("completed", false) and (a.players[1]["known"] as Dictionary).has("hafted_stone_axe"), "an axe put together in the hands is learnt (%s)" % str(r.get("reason", "")))
