extends RefCounted
## Smoke checks for the iron steps in ProgressHints, ProgressGoals and the
## field guide's progression page (T-0231; asked for by Block, 2026-12-28).
## Kept in its own file so parallel branches don't collide in smoke_hints.gd.


static func run(t) -> void:
	print("-- iron steps in hints, goals and progression guide")
	_ladder(t)
	_materials(t)
	_authority(t)
	_goals(t)
	_guide(t)


static func _f(have: Dictionary, extra := {}) -> Dictionary:
	var f := {"have": have, "held": "", "aim": "", "pos": Vector3(108, 40, 128), "fire": false, "sheltered": false}
	f.merge(extra, true)
	return f


static func _next(f: Dictionary) -> String:
	return ProgressHints.next_step(ProgressHints.done_steps(f))


static func _stack(item: String, mat: String, cond := "annealed", q := 60.0) -> Dictionary:
	return Quality.make_stack(item, 1, [{"material": mat, "condition": cond, "q": q}])


static func _ladder(t) -> void:
	var bt := ProgressHints.STEPS.find("bronze_tools")
	var io := ProgressHints.STEPS.find("iron_ore")
	var ib := ProgressHints.STEPS.find("iron_bloom")
	var it := ProgressHints.STEPS.find("iron_tools")
	t.check(bt >= 0 and io == bt + 1 and ib == io + 1 and it == ib + 1,
		"iron steps follow bronze_tools in order: iron_ore, iron_bloom, iron_tools")
	var charge_keys: Array = (Bloomery.cfg()["charge"] as Dictionary).keys()
	var missing := []
	for k in charge_keys:
		if not ProgressHints.IRON_ORES.has(str(k)):
			missing.append(str(k))
	t.check(missing.is_empty() and ProgressHints.IRON_ORES.size() == charge_keys.size(),
		"ProgressHints.IRON_ORES matches Bloomery charge ores (%s)" % str(missing))
	for ore in ProgressHints.IRON_ORES:
		t.check(_next(_f({ore: 1})) == "iron_bloom", "carrying %s ticks iron_ore and advances to iron_bloom" % ore)
	t.check(_next(_f({"iron_bloom": 1})) == "iron_tools", "carrying iron_bloom ticks iron_bloom and advances to iron_tools")
	t.check(_next(_f({}, {"iron": true})) == "", "worked wrought iron finishes the hint ladder")
	# Hint text checks: short, single line, no compass direction, no gate spoiler, names guide.
	var texts := [
		["iron_ore", _f({"bronze_sickle": 1})],
		["iron_bloom", _f({"hematite_ore": 1})],
		["iron_bloom", _f({"roasted_hematite": 1})],
		["iron_tools", _f({"iron_bloom": 1})],
	]
	for pair in texts:
		var sid := str(pair[0])
		var tx := ProgressHints.text_for(sid, pair[1])
		t.check(tx != "" and tx.length() <= 110 and not tx.contains("\n"),
			"the %s hint is one short line (%d chars: %s)" % [sid, tx.length(), tx])
		var low := tx.to_lower()
		t.check(not ["north", "south", "east", "west"].any(func(w: String) -> bool: return low.contains(w)),
			"the %s hint names no compass direction (%s)" % [sid, tx])
		t.check(not low.contains("bronze pick") and not low.contains("takes a bronze"),
			"the %s hint does not name how the bronze-to-iron gate works (%s)" % [sid, tx])
		t.check(low.contains("(guide:"), "the %s hint names a guide page in brackets (%s)" % [sid, tx])
	t.check(ProgressHints.text_for("iron_bloom", _f({"roasted_limonite": 1})) != ProgressHints.text_for("iron_bloom", _f({"limonite_ore": 1})),
		"roasted iron ore gives its own bloomery hint line")
	var h := ProgressHints.new(false)
	var d := h.hint(_f({"bronze_sickle": 1}))
	t.check(str(d.get("id", "")) == "iron_ore", "the tips box shows iron_ore after bronze_tools (%s)" % str(d))
	h.dismiss("iron_ore")
	t.check(h.hint(_f({"bronze_sickle": 1})).is_empty(), "H hides the iron_ore hint")
	d = h.hint(_f({"bog_iron_ore": 1}))
	t.check(str(d.get("id", "")) == "iron_bloom", "the tips box shows iron_bloom after carrying bog iron")
	h.dismiss("iron_bloom")
	t.check(h.hint(_f({"bog_iron_ore": 1})).is_empty(), "H hides the iron_bloom hint")
	d = h.hint(_f({"iron_bloom": 1}))
	t.check(str(d.get("id", "")) == "iron_tools", "the tips box shows iron_tools after carrying a bloom")
	h.dismiss("iron_tools")
	t.check(h.hint(_f({"iron_bloom": 1})).is_empty(), "H hides the iron_tools hint")


static func _materials(t) -> void:
	# Copper and bronze stacks sharing item ids with iron MUST NOT tick iron_carried.
	var inv := Inventory.create()
	t.check(not ProgressHints.iron_carried(inv), "an empty pack carries no worked iron")
	Inventory.add(inv, _stack("copper_bar", "copper"))
	Inventory.add(inv, _stack("copper_axe", "copper", "work_hardened"))
	Inventory.add(inv, _stack("copper_pick", "copper", "work_hardened"))
	Inventory.add(inv, _stack("copper_bar", "bronze"))
	Inventory.add(inv, _stack("copper_axe", "bronze", "work_hardened"))
	Inventory.add(inv, _stack("smith_tongs", "bronze"))
	t.check(not ProgressHints.iron_carried(inv), "copper and bronze items with shared ids do not count as iron")
	# A raw bloom is wrought_iron, but must NOT tick iron_tools (only iron_bloom).
	Inventory.add(inv, _stack("iron_bloom", "wrought_iron", "cast"))
	t.check(not ProgressHints.iron_carried(inv), "a raw iron bloom does not count as worked iron")
	# Each wrought_iron worked item counts as worked iron.
	for item_id in ["copper_bar", "copper_sheet", "copper_axe", "copper_pick", "copper_knife", "copper_hammer", "smith_tongs", "cast_axe_head"]:
		var inv2 := Inventory.create()
		Inventory.add(inv2, _stack(item_id, "wrought_iron"))
		t.check(ProgressHints.iron_carried(inv2), "a wrought_iron %s counts as worked iron" % item_id)
	# Single-part items built from wrought iron also count.
	for item_id in ["iron_anvil", "iron_fan"]:
		var inv3 := Inventory.create()
		Inventory.add(inv3, Quality.make_stack(item_id))
		t.check(ProgressHints.iron_carried(inv3), "a %s counts as worked iron" % item_id)


static func _authority(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	a.debug_give_stack(1, _stack("copper_axe", "copper", "work_hardened"))
	var f_cu := ProgressHints.facts(a, 1, {}, {})
	t.check(not bool(f_cu["iron"]) and not bool(f_cu["bronze"]) and _next(f_cu) == "tin",
		"a copper axe in the pack leaves iron=false and next_step=tin")
	t._clear_inv()
	a.debug_give_stack(1, _stack("copper_axe", "bronze", "work_hardened"))
	var f_br := ProgressHints.facts(a, 1, {}, {})
	t.check(not bool(f_br["iron"]) and bool(f_br["bronze"]) and _next(f_br) == "bronze_tools",
		"a bronze axe in the pack leaves iron=false, bronze=true, next_step=bronze_tools")
	t._clear_inv()
	a.debug_give_stack(1, _stack("iron_bloom", "wrought_iron", "cast"))
	var f_bl := ProgressHints.facts(a, 1, {}, {})
	t.check(not bool(f_bl["iron"]) and _next(f_bl) == "iron_tools",
		"an iron bloom in the pack leaves iron=false and next_step=iron_tools")
	t._clear_inv()
	a.debug_give_stack(1, _stack("copper_axe", "wrought_iron"))
	var f_fe := ProgressHints.facts(a, 1, {}, {})
	t.check(bool(f_fe["iron"]) and _next(f_fe) == "",
		"an iron axe (copper_axe of wrought_iron) sets iron=true and finishes the ladder")
	t._clear_inv()


static func _goals(t) -> void:
	var br_idx := -1
	var ib_idx := -1
	var it_idx := -1
	for i in ProgressGoals.GOALS.size():
		var gid := str(ProgressGoals.GOALS[i][0])
		if gid == "bronze":
			br_idx = i
		elif gid == "iron_bloom":
			ib_idx = i
		elif gid == "iron_tools":
			it_idx = i
	t.check(br_idx >= 0 and ib_idx > br_idx and it_idx > ib_idx,
		"iron goals follow the bronze goal in ProgressGoals.GOALS")
	t.check(ProgressGoals.STEP_GOALS.has("iron_bloom") and ProgressGoals.STEP_GOALS.has("iron_tools"),
		"iron goals are listed in ProgressGoals.STEP_GOALS")
	var g := ProgressGoals.new()
	g.observe(_f({"copper_axe": 1, "bronze_sickle": 1}, {"bronze": true, "iron": false}))
	t.check(not g.done.has("iron_bloom") and not g.done.has("iron_tools"),
		"copper and bronze tools do not tick either iron goal")
	g.observe(_f({"iron_bloom": 1}, {"iron": false}))
	t.check(g.done.has("iron_bloom") and not g.done.has("iron_tools"),
		"an iron bloom ticks Pull an iron bloom, not Forge an iron bar or tool")
	g.observe(_f({"copper_bar": 1}, {"iron": true}))
	t.check(g.done.has("iron_tools"), "worked wrought iron ticks Forge an iron bar or tool")


static func _guide(t) -> void:
	var prog := GuideBook.plain("entry:progression")
	t.check(prog.contains("Iron.") and prog.contains("bog iron") and prog.contains("slate and iron ore")
		and prog.contains("bloomery") and prog.contains("forge"),
		"the progression guide page includes the Iron paragraph and links")
	for eid in ["bog_iron", "slate_and_iron_ore", "bloomery", "forge"]:
		t.check(GuideBook.exists("entry:" + eid), "guide entry:%s exists" % eid)
