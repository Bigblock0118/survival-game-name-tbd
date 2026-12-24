extends RefCounted
## Smoke checks for Block's 2026-12-18 woodwork and hauling answers: the adze
## dresses hewn posts, beams and planks better (question 187), a hollowed log
## pail (question 253), a dugout trough hollowed from a whole log where it
## lies with an adze or by charring and scraping (question 252), a log lashed
## onto a travois or sledge (question 151). The sledge on snow (question
## 150) is built with lying snow. Own file; run from smoke_test.gd with `t` =
## the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- woodwork and hauling answers (questions 151, 187, 252, 253)")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the woodwork tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var ground := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(ground + Vector3(0, 0, -1.2))

	_adze_bonus(t, a, site)
	_pail(t, a, site)
	_dugout(t, a, ents, site, ground)
	_hauler_log(t, a, ents, site, ground)

	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


## Question 187: a beam hewn with the adze comes out better than with an axe,
## and the plank's optional adze dressing adds a bonus.
static func _adze_bonus(t, a: GameAuthority, site: Vector3i) -> void:
	var q := {}
	for tool in ["hafted_stone_axe", "hafted_stone_adze"]:
		t._clear_inv()
		# Poor stock, so neither beam reaches the stage ceiling.
		var bst := Gathering.stack_of("billet", "oak", "seasoned", 1)
		bst["q"] = 20.0
		a.give_stack(1, bst)
		var wid: int = t._lay_and_choose("billet", "hewn_beam", site)
		var r: Dictionary = t._work_with(wid, {"hew": tool})
		q[tool] = float(r.get("output", {}).get("q", 0.0))
	# Skill from the rest of the run can push both to the stage ceiling, so
	# the bonus line is checked directly too.
	var beam: Dictionary = GameData.recipes()["hewn_beam"]
	var with_adze := {}
	var with_axe := {}
	var mixed := {}
	for sg in beam["stages"]:
		Workpieces._note_tool_form(beam, sg, "hafted_stone_adze", with_adze)
		Workpieces._note_tool_form(beam, sg, "hafted_stone_axe", with_axe)
		Workpieces._note_tool_form(beam, sg, "hafted_stone_adze" if mixed.is_empty() else "hafted_stone_axe", mixed)
	for e in [with_adze, with_axe, mixed]:
		Workpieces._apply_tool_bonus(beam, e)
	t.check(str((with_adze.get("bonuses", [[""]]) as Array)[0][0]) == "Adze-dressed" and not with_axe.has("bonuses") and not mixed.has("bonuses"),
		"a beam hewn all the way with the adze gets the Adze-dressed bonus; with an axe, or only partly, it doesn't")
	t.check(q["hafted_stone_adze"] >= q["hafted_stone_axe"],
		"a beam hewn with the adze is at least as good as with an axe (%.1f vs %.1f)" % [q["hafted_stone_adze"], q["hafted_stone_axe"]])
	var recipe: Dictionary = GameData.recipes()["plank"]
	var last: Dictionary = (recipe["stages"] as Array).back()
	t.check(bool(last.get("optional", false)) and str(last.get("form", "")) == "adze" and str(last.get("tool", "")) == "hew",
		"split planks have an optional last step dressing them with an adze")
	t.check(Crafting.tool_ok(last, "hafted_stone_adze") and not Crafting.tool_ok(last, "hafted_stone_axe"),
		"that step takes an adze, not just any hewing tool")
	t.check(GameData.recipes()["wooden_post"].has("tool_bonus") and GameData.recipes()["hewn_beam"].has("tool_bonus"),
		"posts and beams carry the adze bonus")


## Question 253: a pail hollowed from raw timber with the adze.
static func _pail(t, a: GameAuthority, site: Vector3i) -> void:
	var d := GameData.item("log_pail")
	var bark := GameData.item("bark_bucket")
	t.check(HotStones.is_vessel_item("log_pail") and float(d["weight"]) > float(bark["weight"])
		and float(d["leak_l_per_hour"]) < float(bark["leak_l_per_hour"]) and WaterContainers.capacity("log_pail") >= 8.0,
		"the log pail is a vessel, heavier than the bark bucket and seeping less")
	t.check(ResourceLoader.exists("res://assets/textures/items/log_pail.png") and ResourceLoader.exists("res://assets/textures/items/dugout_trough.png"),
		"the log pail and the dugout trough have icons")
	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("billet", "oak", "seasoned", 1))
	a.give(1, "withies", 2)
	var wid: int = t._lay_and_choose("billet", "log_pail", site)
	var r: Dictionary = t._work_with(wid, {"hew": "hafted_stone_axe", "carve": "chert_flake"}, 8)
	t.check(not r.get("ok", true) and t.entities.get_entity(wid).size() > 0, "an axe can't hollow the pail: it needs an adze")
	r = t._work_with(wid, {"hew": "hafted_stone_adze", "carve": "chert_flake"})
	t.check(r.get("completed", false) and str(r.get("output", {}).get("item", "")) == "log_pail",
		"with an adze the raw timber is hollowed into a pail (%s)" % str(r.get("reason", "")))


static func _log(ents: EntityManager, at: Vector3, length: float, radius: float) -> int:
	return ents.add({"type": "log", "species": "oak", "condition": "green", "pos": at + Vector3(0, radius, 0),
		"dir": Vector3(1, 0, 0), "length": length, "radius": radius}, true)


## Question 252: a dugout trough from a whole log, with an adze or by
## charring and scraping.
static func _dugout(t, a: GameAuthority, ents: EntityManager, site: Vector3i, ground: Vector3) -> void:
	t._clear_inv()
	var thin := _log(ents, ground + Vector3(-1, 0, 1), 2.0, 0.12)
	var long := _log(ents, ground + Vector3(-2, 0, 2), 6.0, 0.3)   # past a canoe's length too (Canoes, question 3531)
	a.give_stack(1, Quality.make_stack("hafted_stone_adze"))
	t._select("hafted_stone_adze")
	var r := a.request_place(1, "", {"kind": "entity", "id": thin})
	t.check(RightClick.sends(a, 1, "hafted_stone_adze", {"kind": "entity", "id": thin}) and not r.get("ok", true),
		"a thin log can't be hollowed into a trough")
	r = a.request_place(1, "", {"kind": "entity", "id": long})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("Cut"), "a log longer than a trough or a canoe must be cut down first")
	ents.remove(thin)
	ents.remove(long)

	var lid := _log(ents, ground + Vector3(-1, 0, 1), 2.0, 0.3)
	var need := Hollowing.strokes_needed(ents.get_entity(lid))
	var strokes := 0
	while strokes < need + 5:
		t.tick(5000)
		r = a.request_place(1, "", {"kind": "entity", "id": lid})
		strokes += 1
		if r.get("completed", false) or not r.get("ok", false):
			break
	var v := ents.get_entity(int(r.get("id", -1)))
	t.check(r.get("completed", false) and ents.get_entity(lid).is_empty() and str(v.get("type", "")) == "vessel"
		and str(v.get("stack", {}).get("item", "")) == Hollowing.ITEM,
		"%d adze strokes hollow the log where it lies into a dugout trough (%s)" % [strokes, str(r.get("reason", ""))])
	t.check(WaterContainers.capacity(Hollowing.ITEM) > WaterContainers.capacity("log_trough") * 3.0 and float(v.get("length", 0.0)) == 2.0,
		"it holds far more than the hewn trough and keeps the log's length")
	if not v.is_empty():
		ents.remove(int(v["id"]))

	# Char and scrape, with no adze.
	t._clear_inv()
	lid = _log(ents, ground + Vector3(-1, 0, 1), 1.5, 0.25)
	a.give(1, "chert_flake", 1)
	t._select("chert_flake")
	t.check(not RightClick.sends(a, 1, "chert_flake", {"kind": "entity", "id": lid}) or not Hollowing.wants(a, "chert_flake", {"kind": "entity", "id": lid}),
		"a flake doesn't scrape a log that hasn't been charred")
	a.give(1, "smouldering_amadou", 1)
	t._select("smouldering_amadou")
	r = a.request_place(1, "", {"kind": "entity", "id": lid})
	var le := ents.get_entity(lid)
	t.check(r.get("action", "") == "char" and le.has("char_h") and t._have("smouldering_amadou") == 0, "a smouldering ember laid on the log sets it charring")
	t._select("chert_flake")
	t.tick(5000)
	r = a.request_place(1, "", {"kind": "entity", "id": lid})
	t.check(not r.get("ok", true), "the charred wood can't be scraped until it has burned in")
	t.clock.hours += float(Hollowing.cfg().get("char_hours", 2.0)) + 0.1
	var before := float(le.get("hollow", 0.0))
	var scraped := 0
	for i in int(Hollowing.cfg().get("char_strokes", 6)):
		t.tick(5000)
		r = a.request_place(1, "", {"kind": "entity", "id": lid})
		if r.get("action", "") != "hollow":
			break
		scraped += 1
	t.check(scraped == int(Hollowing.cfg().get("char_strokes", 6)) and float(le.get("hollow", 0.0)) > before and not le.has("char_h")
		and not Hollowing.wants(a, "chert_flake", {"kind": "entity", "id": lid}),
		"a flake scrapes the charred wood out, %d strokes a charring, then it must be charred again" % scraped)
	ents.remove(lid)


## Question 151: a log lashed onto a hauler, weighed by its length and species.
static func _hauler_log(t, a: GameAuthority, ents: EntityManager, site: Vector3i, ground: Vector3) -> void:
	t._clear_inv()
	a.inventory(1)["back"][0] = null
	t._stand(ground + Vector3(0, 0, -1.2))
	a.inventory(1)["hotbar"][0] = Quality.make_stack("travois")
	a.request_select(1, 0)
	var r := a.request_place(1, "", t._top_target(site))
	var hid: int = r.get("id", -1)
	var he := ents.get_entity(hid)
	t.check(Haulers.is_hauler(he), "a pole drag sled is set down for the log test (%s)" % str(r.get("reason", "")))
	if he.is_empty():
		return
	var lid := _log(ents, ground + Vector3(-1, 0, 1), 2.5, 0.2)
	a.give(1, "cordage", 3)
	t._select("cordage")
	t.check(not Haulers.wants_lash(a, 1, "cordage", {"kind": "entity", "id": lid}), "a log can't be lashed on without a hitched hauler")
	a.request_interact(1, {"kind": "entity", "id": hid})
	a.request_hitch(1)
	Storage.close(a, 1)
	var empty_kg := Haulers.load_kg(he)
	var empty_speed := Haulers.speed_mult(a, 1)
	var lg := ents.get_entity(lid).duplicate(true)
	t._select("cordage")
	r = a.request_place(1, "", {"kind": "entity", "id": lid})
	t.check(r.get("action", "") == "lash" and ents.get_entity(lid).is_empty() and he.has("log") and t._have("cordage") == 2,
		"cordage right-clicked on a log lashes it onto the hitched pole drag sled (%s)" % str(r))
	var kg := Haulers.log_kg(lg)
	t.check(absf(Haulers.load_kg(he) - empty_kg - kg) < 0.01 and kg > 100.0, "the log adds its weight by length and species (%s)" % Units.mass(kg))
	var dry := lg.duplicate(true)
	dry["condition"] = "seasoned"
	var pine := lg.duplicate(true)
	pine["species"] = "pine"
	t.check(Haulers.log_kg(dry) < kg and Haulers.log_kg(pine) < kg, "seasoned or lighter wood weighs less than green oak")
	t.check(Haulers.speed_mult(a, 1) < empty_speed, "a log on it slows the puller")
	var long := _log(ents, ground + Vector3(-1, 0, 2), 4.0, 0.2)
	r = a.request_place(1, "", {"kind": "entity", "id": long})
	t.check(not r.get("ok", true), "only one log at a time, and a pole drag sled takes at most %s" % Units.length(float(Haulers.haul_cfg("travois")["log_max_m"]), 0))
	ents.remove(long)
	r = a.request_place(1, "", {"kind": "entity", "id": hid})
	var back := ents.get_entity(int(r.get("id", -1)))
	t.check(r.get("action", "") == "unlash" and not he.has("log") and str(back.get("type", "")) == "log"
		and float(back.get("length", 0.0)) == 2.5 and str(back.get("species", "")) == "oak",
		"cordage on the pole drag sled again cuts the log loose beside it")
	# The "Cut loose" button (Kyle, question 402): the same, from the open panel.
	if not back.is_empty():
		t._select("cordage")
		r = a.request_place(1, "", {"kind": "entity", "id": int(back["id"])})
		t.check(r.get("action", "") == "lash" and he.has("log"), "the log lashes on again for the button test (%s)" % str(r))
		Storage.close(a, 1)
		r = a.request_cut_loose(1)
		t.check(not r.get("ok", true) and he.has("log"), "Cut loose needs the hauler's panel open")
		a.request_interact(1, {"kind": "entity", "id": hid})
		var have_cord: int = t._have("cordage")
		r = a.request_cut_loose(1)
		back = ents.get_entity(int(r.get("id", -1)))
		t.check(r.get("action", "") == "unlash" and not he.has("log") and str(back.get("type", "")) == "log"
			and float(back.get("length", 0.0)) == 2.5 and t._have("cordage") == have_cord,
			"the open hauler's Cut loose button rolls the log off beside it, no cordage needed (%s)" % str(r))
		r = a.request_cut_loose(1)
		t.check(not r.get("ok", true), "Cut loose with no log on it does nothing")
		t.check(ReplicaAuthority.FORWARDED.has("request_cut_loose"),
			"co-op clients forward request_cut_loose")
		Storage.close(a, 1)
	if not back.is_empty():
		ents.remove(int(back["id"]))
	t.check(float(Haulers.haul_cfg("plank_sledge")["log_max_m"]) > float(Haulers.haul_cfg("travois")["log_max_m"]),
		"the sledge takes longer logs than the pole drag sled")
	Haulers.unhitch(a, 1)
	ents.remove(hid)
