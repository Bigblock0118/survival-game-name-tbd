extends RefCounted
## Smoke checks for judging the stores before winter (StoreCheck; the first
## winter plan, step 3; Block, 2026-12-28) and the first spring's journal line.
## Own file; run from the smoke test with `t` = the smoke test.


static func _box(pos: Vector3, stacks: Array) -> Dictionary:
	var e := {"type": "storage", "pos": pos, "item": Quality.make_stack("bark_box")}
	var slots := stacks.duplicate()
	slots.resize(int(Storage.cdef("bark_box").get("slots", 1)))
	e["item"]["contents"] = slots
	return e


static func run(t: Variant) -> void:
	print("-- judging the stores (first winter, step 3)")
	var site: Vector3i = t._find_flat_site(150, 150)
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_h: float = a.clock.hours
	var pos := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(pos + Vector3(1.2, 0.0, 0.0))
	var meat := Quality.make_stack("meat_raw")
	var nuts := Quality.make_stack("acorns")
	var box_id := a.entities.add(_box(pos, [meat, nuts]), true)
	var box := a.entities.get_entity(box_id)
	var target := {"kind": "entity", "id": box_id}

	var h_meat := StoreCheck.hours_left(a, box, meat)
	var h_nuts := StoreCheck.hours_left(a, box, nuts)
	t.check(h_meat > 0.0 and h_nuts > h_meat, "raw meat goes before acorns (%.0f h against %.0f h)" % [h_meat, h_nuts])
	var line := StoreCheck.line(a, box, meat)
	t.check(line.begins_with("Here: starts to spoil in "), "a line for food in the store (%s)" % line)
	var salted := meat.duplicate(true)
	salted["salted"] = true
	t.check(StoreCheck.hours_left(a, box, salted) > h_meat * 2.0, "salted meat is judged to keep far longer")
	var half := meat.duplicate(true)
	half["spoil"] = 0.5
	t.check(is_equal_approx(StoreCheck.hours_left(a, box, half), h_meat * 0.5), "half gone leaves half the time")
	var turning := meat.duplicate(true)
	turning["spoil"] = 1.5
	t.check(StoreCheck.line(a, box, turning).begins_with("Here: completely spoiled in "), "spoiling food says when it is gone")
	t.check(StoreCheck.line(a, box, Quality.make_stack("stick")) == "", "nothing for what doesn't spoil")
	t.check(StoreCheck.span(30.0) == "30 hours" and StoreCheck.span(960.0) == "40 days"
		and StoreCheck.span(1.0e6) == "more than a year", "spans read in hours, days or more than a year")

	var said := StoreCheck.thought(a, target)
	var meat_name := ItemDefs.item_name("meat_raw").to_lower()
	t.check(said.contains(meat_name) and said.contains(ItemDefs.item_name("acorns").to_lower()),
		"I on the store names what goes first and what lasts (%s)" % said)
	t.check(StoreCheck.has_food(box), "the store is known to hold food")
	var bare_id := a.entities.add(_box(pos + Vector3(2.0, 0.0, 0.0), [Quality.make_stack("stick")]), true)
	t.check(StoreCheck.thought(a, {"kind": "entity", "id": bare_id}) == "" and not StoreCheck.has_food(a.entities.get_entity(bare_id)),
		"a store with no food says nothing")
	t.check(StoreCheck.thought(a, {}) == "", "nothing at the open sky")

	# The estimate matches what the store then does, within a day's swing.
	var test := meat.duplicate(true)
	box["item"]["contents"][0] = test
	var step_h := h_meat * 0.5
	Storage.step(a, box, step_h, a.clock.hours + step_h)
	t.check(absf(Spoilage.frac(test) - 0.5) < 0.1, "after half that time the meat is about half way (%.2f)" % Spoilage.frac(test))
	a.entities.remove(box_id)
	a.entities.remove(bare_id)

	_first_spring(t, a)
	a.clock.hours = saved_h
	a.players[1]["pos"] = saved_pos


static func _first_spring(t: Variant, a: GameAuthority) -> void:
	var p: Dictionary = a.players[1]
	var saved: Array = p.get("journal", []).duplicate(true)
	var saved_life: Variant = p.get("life_start_h")
	var year_h := Calendar.year_days() * 24.0
	var spring := year_h + 24.0   # early in the second spring
	var winter := spring - Calendar.season_days() * 12.0   # half way through the winter before
	p["journal"] = [{"k": "fire", "h": 10.0}]
	p.erase("life_start_h")
	a.clock.hours = winter
	Journal.step(a, 1)
	t.check(not Journal.has(a, 1, "first_winter"), "no note while it is still winter")
	a.clock.hours = spring
	p["life_start_h"] = winter
	Journal.step(a, 1)
	t.check(not Journal.has(a, 1, "first_winter"), "none for one who died during that winter")
	p.erase("life_start_h")
	p["journal"] = [{"k": "fire", "h": spring - 1.0}]
	Journal.step(a, 1)
	t.check(not Journal.has(a, 1, "first_winter"), "none for one who arrived after it")
	p["journal"] = [{"k": "fire", "h": 10.0}]
	Journal.step(a, 1)
	t.check(Journal.has(a, 1, "first_winter"), "the first spring after a winter lived through is noted")
	var last: Dictionary = (p["journal"] as Array).back()
	t.check(Journal.line(last).begins_with("I lived through my first winter"), "in the journal's words (%s)" % Journal.line(last))
	p["journal"] = saved
	if saved_life == null:
		p.erase("life_start_h")
	else:
		p["life_start_h"] = saved_life
