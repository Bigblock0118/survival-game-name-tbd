extends RefCounted
## Smoke checks for quicker crafting choices (asked for by Block,
## 2026-12-19): the held tool narrows what a workpiece offers, what can be
## made now comes first and the rest says what it lacks, the last pick per
## stock is remembered and chosen again, long lists get headings and a
## typed filter, the crosshair names the likely craft, and two parts held one
## in each hand are joined by holding R (HandAssembly). Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Quicker crafting choices")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the crafting choice tests")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_last = a.players[1].get(CraftChoices.LAST_KEY, {}).duplicate()
	a.survival_frozen = true
	a.players[1].erase(CraftChoices.LAST_KEY)
	t._clear_inv()
	_clear_off(a)
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.5))
	var top: Dictionary = t._top_target(site)

	# Groups: every recipe lands under a listed heading; a stick's spread out.
	var groups: Array = CraftChoices.cfg().get("groups", [])
	var bad := []
	for rid in GameData.recipes():
		if not groups.has(CraftChoices.group_of(rid)):
			bad.append(rid)
	t.check(bad.is_empty(), "every recipe has a heading from the data's list (%s)" % str(bad))
	var stick_groups := {}
	for rid in GameData.recipes_for_input("stick"):
		stick_groups[CraftChoices.group_of(rid)] = true
	t.check(stick_groups.size() >= 4 and CraftChoices.group_of("fire_drill") == "Fire and light" and CraftChoices.group_of("club") == "Tools"
		and CraftChoices.group_of("deadfall") == "Hunting and traps", "a stick's 20 recipes fall under %d headings (tools, fire, traps...)" % stick_groups.size())

	# A stick on the ground, a sharp flake in hand and nothing else carried.
	t._give_raw("stick", "oak", "deadwood", 3)
	t._select("stick")
	var id: int = int(a.request_place(1, "", top).get("id", -1))
	var e: Dictionary = a.entities.get_entity(id)
	t.check(id >= 0 and str(e.get("recipe", "x")) == "", "with nothing remembered, a stick waits for a choice")
	t._hold_last("chert_flake")
	var all := CraftChoices.entries(a, 1, e)
	t.check(CraftChoices.entries(a, 1, e, true) == all.filter(func(row: Dictionary) -> bool: return row["ready"]),
		"the crosshair uses the same ready recipes in the same order as the full list")
	t.check(all.size() == GameData.recipes_for_input("stick").size(), "every stick recipe is listed (%d)" % all.size())
	var by := {}
	for x in all:
		by[str(x["rid"])] = x
	t.check(bool(by["haft"]["ready"]) and bool(by["haft"]["fits_held"]), "an axe haft can be carved now with the flake in hand")
	t.check(not bool(by["flail"]["ready"]) and str(by["flail"]["why"]).contains("cordage"),
		"a flail says what it lacks (\"%s\")" % str(by["flail"]["why"]))
	# Put together in the hands, not on the ground (Block, 2026-12-26).
	t.check(not bool(by["stone_knife"]["ready"]) and str(by["stone_knife"]["why"]).contains("in your hands"),
		"a stone knife says it is made in the hands (\"%s\")" % str(by["stone_knife"]["why"]))
	# What the held flake starts comes first and is marked, then the rest, and
	# nothing is hidden for it (Block, 2026-12-28); each run is earliest first.
	t.check(_in_order(all), "a stick's list is in the making order, what the flake starts at the top")
	t.check(bool(all[0]["by_tool"]) and bool(by["haft"]["by_tool"]) and not bool(by["stone_knife"]["by_tool"]),
		"what the flake starts is marked (%s first)" % str(all[0]["rid"]))
	# A hammerstone starts nothing carved: no row is marked for it, all stay.
	t._give_raw("stick", "oak", "deadwood", 4)
	t._hold_last("hammerstone")
	var all_h := CraftChoices.entries(a, 1, e)
	t.check(all_h.size() == all.size() and _in_order(all_h) and not all_h.any(func(x): return str(x["rid"]) == "haft" and bool(x["by_tool"])),
		"with a hammerstone in hand a stick's list keeps every recipe (%d)" % all_h.size())
	# The pick list by the crosshair takes the same rows (CraftInWorld).
	var pr := CraftInWorld.rows(e, a, 1)
	var pick: Dictionary = pr[CraftInWorld.first_row(pr)]
	t.check(bool(pick["ok"]) and str(pr[-1]["id"]) == CraftInWorld.TAKE and pr.size() == all_h.size() + 1,
		"the pick list by the crosshair has them all, opens on a recipe and ends with picking it back up")
	var flail := pr.filter(func(x): return str(x["id"]) == "flail")
	t.check(flail.size() == 1 and bool(flail[0]["ok"]) and bool(flail[0]["greyed"]) and not bool(flail[0]["ready"]) and str(flail[0]["why"]).contains("cordage"),
		"a flail is greyed, says it needs cordage, and can still be chosen")
	var knife := pr.filter(func(x): return str(x["id"]) == "stone_knife")
	t.check(knife.size() == 1 and not bool(knife[0]["ok"]) and bool(knife[0]["greyed"]),
		"a stone knife is greyed and can't be chosen on the ground")
	t._hold_last("chert_flake")
	var dig := CraftChoices.filtered(all, "dig st")
	t.check(dig.size() == 3 and dig.all(func(x): return str(x["name"]).begins_with("Digging stick")),
		"typing \"dig st\" finds the three digging sticks (%d)" % dig.size())
	t.check(CraftChoices.wants_filter(all) and not CraftChoices.wants_filter(all.slice(0, 3)), "a stick's long list offers a search box, a short one doesn't")
	t.check(not CraftChoices.wants_filter(all.slice(0, 10)) and CraftChoices.wants_filter(all.slice(0, 11)), "the search box comes with more than 10 recipes")
	t.check(CraftChoices.matches({"name": "Spear-thrower (carve a board with a hook)", "group": "Hunting and traps"}, "spear thr"),
		"the filter matches the start of each word, hyphens too")

	# Remembered: choose a club, then the next stick laid is set to a club.
	t.check(a.request_craft_choose(1, id, "club").get("ok", false) and CraftChoices.last_pick(a, 1, "stick") == "club", "choosing a club is remembered for sticks")
	t.check(str(CraftChoices.entries(a, 1, a.entities.get_entity(id))[0]["rid"]) == "club", "what is being made heads the list")
	t.check(CraftChoices.likely(a, 1, Crafting.make_workpiece(Quality.make_stack("stick"), Vector3.ZERO, "ground")) == "club",
		"the crosshair suggests the club again for the next stick")
	var said: Array[String] = []
	var listen := func(_p: int, text: String): said.append(text)
	a.feedback.connect(listen)
	t._select("stick")
	var w2 := a.request_place(1, "", t._top_target(site + Vector3i(1, 0, 0)))
	a.feedback.disconnect(listen)
	var id2: int = int(w2.get("id", -1))
	t.check(str(a.entities.get_entity(id2).get("recipe", "")) == "club" and said.size() > 0 and said[-1].contains("club again"),
		"the next stick laid is set to a club straight away (\"%s\")" % (said[-1] if said.size() > 0 else ""))
	t.check(a.request_craft_choose(1, id2, "haft").get("ok", false), "nothing is started, so it can still become something else")
	a.request_craft_take_back(1, id)
	a.request_craft_take_back(1, id2)
	var lay := Workpieces.again_text("stick", "on the ground", "stone_knife")
	t.check(lay.contains("Hold left mouse on it"), "set to a steps recipe again, the message says to hold left mouse (\"%s\")" % lay)
	var t0 := Time.get_ticks_usec()
	for i in 20:
		CraftChoices.likely(a, 1, Crafting.make_workpiece(Quality.make_stack("stick"), Vector3.ZERO, "ground"))
	var per_us := (Time.get_ticks_usec() - t0) / 20.0
	t.check(per_us < 3000.0, "naming the likely craft for a stick takes %.0f us (the crosshair box keeps it until the inventory changes)" % per_us)

	# Two hands: a plank in the hand, a stick in the off-hand, hold R: a
	# pulley block worked in one go. (Hafted tools are joined part by part
	# instead: smoke_hand_joins.gd.)
	t._clear_inv()
	_clear_off(a)
	var inv := a.inventory(1)
	inv["hotbar"][0] = _stack("plank", 70.0)
	inv["sel"] = 0
	inv["offhand"][0] = _stack("stick", 60.0)
	a.give_stack(1, _stack("plank", 70.0))
	a.give_stack(1, _stack("cordage", 55.0))
	CraftChoices.remember(a, 1, "plank", "pulley_block")   # planks and a stick make several things: the last pick wins
	t.check(HandAssembly.match_recipe(a, 1) == "pulley_block", "a plank in one hand and a stick in the other make a pulley block, no list (%s)" % HandAssembly.match_recipe(a, 1))
	var p := HandAssembly.plan(a, 1, "pulley_block")
	t.check(not bool(p["ok"]) and str(p["why"]).contains("cutting tool"), "carving the cheeks needs a cutting tool on you (\"%s\")" % str(p["why"]))
	t.check(HandAssembly.hint_text(a, 1).contains("Hold R"), "the hint box says to hold R (\"%s\")" % HandAssembly.hint_text(a, 1))
	inv["hotbar"][3] = _stack("chert_flake", 50.0)
	p = HandAssembly.plan(a, 1, "pulley_block")
	t.check(bool(p["ok"]) and int(p["total"]) == 6 + 8 + 4, "with a flake in the belt it plans 18 swings (%d, %s)" % [int(p.get("total", 0)), str(p["why"])])
	t.check(not HandAssembly.suits(GameData.recipe("spear_point")) and HandAssembly.hands_from(GameData.recipe("copper_axe")) == 2,
		"knapping needs a workpiece, and a copper axe's cold-hammering and grinding come before its hafting in the hands")
	t.check(ReplicaAuthority.FORWARDED.has("request_hand_work") and ReplicaAuthority.args_ok("request_hand_work", [-1]), "co-op clients forward request_hand_work")
	a.players[1]["skills"] = {}
	t.tick(5000)
	var r := a.request_hand_work(1)
	t.check(r.get("ok", false) and inv["offhand"][0] != null and inv["hotbar"][0] != null, "a swing carves and takes nothing yet")
	t.check(str(a.request_hand_work(1).get("reason", "")) == "rate", "a second swing straight after is too fast")
	var n := 1
	while not r.get("completed", false) and n < 40:
		t.tick(5000)
		r = a.request_hand_work(1)
		n += 1
	var made: Dictionary = r.get("output", {})
	t.check(r.get("completed", false) and n == 18 and str(made.get("item", "")) == "pulley_block", "18 swings make a pulley block (%d)" % n)
	t.check(a.count_item(1, "plank") == 0 and inv["offhand"][0] == null and a.count_item(1, "cordage") == 0 and a.count_item(1, "pulley_block") == 1,
		"the planks, stick and cordage are used and the pulley block is in the inventory")
	t.check(Durability.fraction(inv["hotbar"][3]) < 0.999, "the flake on the belt wore carving")
	t.check(not a.players[1].has(HandAssembly.JOB) and HandAssembly.progress(a, 1) == 0.0, "the job is cleared when it's done")
	# The same parts on a workpiece on the ground come out at the same quality.
	var wp := Crafting.make_workpiece(_stack("plank", 70.0), Vector3.ZERO, "ground")
	wp["recipe"] = "pulley_block"
	wp["taken"] = {"plank": [_stack("plank", 70.0)], "stick": [_stack("stick", 60.0)], "cordage": [_stack("cordage", 55.0)]}
	wp["stage_tq"] = [50.0, 50.0]
	wp["stage"] = 3
	var ref := Crafting.output_stack(wp, {}, ToolDefs.HAND, -1.0, a.craft_mods(1), 0.0)
	t.check(absf(float(made.get("q", 0.0)) - float(ref["q"])) < 1.5, "in the hands it comes out as on the ground (%.1f vs %.1f)" % [float(made.get("q", 0.0)), float(ref["q"])])
	# Changing what a hand holds starts over; missing parts say so.
	inv["hotbar"][0] = _stack("plank", 70.0)
	inv["offhand"][0] = _stack("stick", 60.0)
	a.give_stack(1, _stack("plank", 70.0))
	t.tick(5000)
	var no := a.request_hand_work(1)
	t.check(not no.get("ok", true) and a.count_item(1, "plank") == 2, "without cordage it won't start, and nothing is taken")
	a.give_stack(1, _stack("cordage", 55.0))
	t.tick(5000)
	a.request_hand_work(1)
	t.check(int(a.players[1][HandAssembly.JOB]["hits"]) == 1, "with cordage the first swing goes")
	inv["offhand"][0] = _stack("cordage", 50.0)
	t.check(HandAssembly.progress(a, 1) == 0.0, "swapping what a hand holds drops the job")

	_clear_off(a)
	t._clear_inv()
	a.players[1][CraftChoices.LAST_KEY] = saved_last
	t._stand(saved_pos)
	a.survival_frozen = false


## Runs of chosen, last, started by the held tool and the rest, each by step.
static func _in_order(all: Array) -> bool:
	for i in range(1, all.size()):
		var r0 := CraftChoices._rank(all[i - 1])
		var r1 := CraftChoices._rank(all[i])
		if r1 < r0 or (r1 == r0 and int(all[i]["step"]) < int(all[i - 1]["step"])):
			return false
	return true


static func _stack(item: String, q: float) -> Dictionary:
	var st := Quality.make_stack(item)
	st["q"] = q
	Durability.init(st)
	return st


static func _clear_off(a: GameAuthority) -> void:
	a.inventory(1)["offhand"][0] = null
