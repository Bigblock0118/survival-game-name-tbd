extends RefCounted
## Smoke checks for stone, bone, antler, shell and tusk worked by hand
## (PieceMoveModels, PieceForms, PieceWork; plan approved by Block,
## 2026-12-28): high spots, hollows, edges and shapes are worked where the
## player aims, bad work costs a little quality and never the piece, and a
## re-edged tool pays for places left out. How every place looks and is aimed
## at: tests/smoke_hand_moves.gd. A found step.

const H := preload("res://tests/smoke_hand_moves.gd")
const CRAFTS := ["axe_mould", "chisel_mould", "knife_mould", "hoe_mould", "pick_mould", "hammer_mould", "ingot_mould", "sickle_mould",
	"socket_axe_mould", "adze_mould", "tong_jaws_mould", "spear_mould", "dagger_mould", "halberd_mould", "sword_mould",
	"crushing_stone", "crushing_stone_granite", "crushing_stone_basalt", "whetstone", "roofing_slate", "saddle_quern", "saddle_quern_granite",
	"saddle_quern_basalt", "rubbing_stone", "mortar_stone", "stone_anvil_granite", "stone_anvil_basalt", "millstones", "map_stone", "fat_lamp",
	"stone_maul", "stone_block_limestone", "stone_block_sandstone", "stone_block_granite", "dark_stone_block", "dark_stone_block_slate", "cobble_paving", "cobble_paving_slate",
	"grind_axe_head", "grind_adze_head", "sharp_flakes", "scraper", "spear_point", "arrowhead", "burin", "core_flakes", "strike_hammerstone",
	"reedge_stone_knife", "retouch_sickle", "retouch_sickle_flaker", "reedge_flake", "reedge_hand_axe", "reedge_hafted_axe",
	"bone_awl", "bone_needle", "bone_point", "pressure_flaker", "antler_pick", "antler_hammer", "antler_flaker", "barbed_point", "antler_blanks",
	"bone_fishhooks", "antler_fishhooks", "shell_fishhook", "shell_beads", "bone_barbs", "antler_barbs", "antler_awl", "antler_needle",
	"tusk_scraper", "tusk_scraper_walrus", "bone_arrowhead", "bone_splinters"]


static func run(t) -> void:
	print("-- Stone, bone and antler by hand")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved_skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	_listed(t)
	_dent(t, a)
	_mould(t, a)
	_bone(t, a)
	_edge(t, a)
	_blocks(t, a)
	t._clear_inv()
	a.players[1]["skills"] = saved_skills
	a.survival_frozen = false


static func _fresh(t, a: GameAuthority, tool: String, items: Array = []) -> void:
	a.players[1]["skills"] = {}   # a beginner: one place a stroke
	t._clear_inv()
	a.inventory(1)["sel"] = 0
	a.inventory(1)["hotbar"][0] = H._stack(tool, 50.0) if tool != "" else null
	for it in items:
		a.give_stack(1, H._stack(it))


static func _colours(e: Dictionary) -> int:
	var m := HandMoveModels.mesh(e).surface_get_arrays(0)
	return hash(m[Mesh.ARRAY_COLOR]) + hash(m[Mesh.ARRAY_VERTEX])


## Works stage after stage in turn until the piece is done, or a swing fails.
static func _all(t, a: GameAuthority, id: int, most := 80) -> Dictionary:
	var r := {}
	for k in most:
		r = H._swing(t, a, id, -1)
		if r.get("completed", false) or not r.get("ok", false):
			break
	return r


static func _listed(t) -> void:
	var missing := PackedStringArray()
	var free := PackedStringArray()
	for rid: String in CRAFTS:
		if not HandMoves.craft(rid).has("piece"):
			missing.append(rid)
			continue
		var r := GameData.recipe(rid)
		if r["kind"] == "repair" or not (r.get("parts", []) as Array).is_empty():
			continue
		for i in Crafting.stages(r).size():   # no quality to lose, so nothing may say there is
			var lk := HandMoves.look_of(rid, i)
			if bool(lk.get("order", false)) or bool(lk.get("wears", false)):
				free.append("%s stage %d" % [rid, i])
	t.check(missing.is_empty() and CRAFTS.size() == 74, "all 74 crafts are worked by hand (missing: %s)" % ", ".join(missing))
	t.check(free.is_empty(), "a craft with no quality has nothing to get wrong (%s)" % ", ".join(free))
	var worst := Vector2.ZERO
	for rid: String in CRAFTS:
		var e := Crafting.make_workpiece(H._stack(str(GameData.recipe(rid)["input"])), Vector3.ZERO, "ground")
		e.merge({"type": "workpiece", "id": 0, "recipe": rid}, true)
		var s := PieceMoveModels.size(e)
		worst = worst.max(Vector2(s.x, s.z))
	t.check(worst.x < 0.5 and worst.y < 0.5, "no piece is laid out over a metre wide (%s)" % str(worst))


## A high spot struck down is left alone: the second stroke too many dents it.
static func _dent(t, a: GameAuthority) -> void:
	_fresh(t, a, "hammerstone")
	var id := H._lay(a, "sandstone_slab", "crushing_stone")
	var e := a.entities.get_entity(id)
	var before := _colours(e)
	var r := H._swing(t, a, id, 0)
	t.check(r.get("ok", false) and str(r.get("move", "")) == "strike" and _colours(e) != before, "a high spot is struck flat (%s)" % str(r.get("reason", "")))
	var said := []
	var hear := func(_pid: int, text: String) -> void: said.append(text)
	a.feedback.connect(hear)
	H._swing(t, a, id, 0, true)
	t.check(int(e.get("rough", 0)) == 0 and said.any(func(s): return str(s).contains("flat already")), "striking on there only warns (%s)" % str(said))
	before = _colours(e)
	H._swing(t, a, id, 0, true)
	a.feedback.disconnect(hear)
	t.check(int(e.get("rough", 0)) == 1 and e.get("thin", []) == [0] and _colours(e) != before, "then it leaves a dent that shows")
	r = _all(t, a, id)
	t.check(r.get("completed", false) and str(r.get("output", {}).get("item", "")) == "crushing_stone", "and it is still a crushing stone (%s)" % str(r.get("reason", "")))


## Chipping out of turn leaves the hollow shallow there, and costs quality.
static func _mould(t, a: GameAuthority) -> void:
	var made := []
	for skip in [false, true]:
		_fresh(t, a, "hammerstone")
		var id := H._lay(a, "sandstone_slab", "axe_mould")
		var e := a.entities.get_entity(id)
		if skip:
			H._swing(t, a, id, 2)
			var r := H._swing(t, a, id, 0)
			t.check(r.get("ok", false) and int(e.get("rough", 0)) == 1, "a place skipped on the outline is one rough place")
		made.append(_all(t, a, id).get("output", {}))
	t.check(str(made[0].get("item", "")) == "axe_mould" and str(made[1].get("item", "")) == "axe_mould", "both slabs become axe moulds")
	t.check(float(made[1].get("q", 0.0)) < float(made[0].get("q", 0.0)) and float(made[1].get("q", 0.0)) > float(made[0].get("q", 0.0)) * 0.9,
		"the badly chipped one is a little worse (%.1f, %.1f)" % [float(made[0].get("q", 0.0)), float(made[1].get("q", 0.0))])


## Bone is cut in any order, then its point is rubbed in turn.
static func _bone(t, a: GameAuthority) -> void:
	_fresh(t, a, "chert_flake")
	var id := H._lay(a, "bone_splinter", "bone_awl")
	var e := a.entities.get_entity(id)
	for k in [2, 0, 1]:
		H._swing(t, a, id, k)
	t.check(int(e["stage"]) == 1 and int(e.get("rough", 0)) == 0, "whittling has no order to get wrong (stage %d)" % int(e["stage"]))
	H._swing(t, a, id, 1)
	H._swing(t, a, id, 0)
	t.check(int(e.get("rough", 0)) == 1, "rubbing the point out of turn leaves a rough place")
	var back = bytes_to_var(var_to_bytes(e))
	t.check(HandMoves.applies(back) and HandMoveModels.spots(back).size() == 4, "a half-worked awl is saved as it is")
	var r := _all(t, a, id)
	t.check(str(r.get("output", {}).get("item", "")) == "bone_awl", "and it is an awl (%s)" % str(r.get("reason", "")))


## A blunt edge flaked in turn, or with a place left out.
static func _edge(t, a: GameAuthority) -> void:
	var after := []
	for skip in [false, true]:
		_fresh(t, a, "hammerstone")
		var worn := H._stack("stone_hand_axe", 60.0)
		Durability.init(worn)
		worn["dur"] = float(worn.get("dur", 10.0)) * 0.3
		var id := H._lay(a, "stone_hand_axe", "reedge_hand_axe", worn)
		var e := a.entities.get_entity(id)
		if skip:
			H._swing(t, a, id, 3)
		var q := float(Crafting.preview(e, "hammerstone", 50.0)["final"])
		var r := _all(t, a, id)
		t.check(r.get("completed", false) and is_equal_approx(float(r["output"]["q"]), q) or skip, "a re-edged axe is what the preview said (%.1f)" % q)
		after.append(float(r.get("output", {}).get("q", 0.0)))
	t.check(after[1] < after[0] and after[1] > after[0] * 0.9, "an edge flaked out of turn costs a little more quality (%.1f, %.1f)" % [after[0], after[1]])


## Eight rough stones squared, then laid up a course at a time.
static func _blocks(t, a: GameAuthority) -> void:
	_fresh(t, a, "hammerstone")
	for k in 7:
		a.give_stack(1, H._stack("granite_rubble"))
	var id := H._lay(a, "granite_rubble", "stone_block_granite")
	var e := a.entities.get_entity(id)
	for k in [7, 0, 3, 1, 2, 4, 5, 6]:
		H._swing(t, a, id, k)
	t.check(int(e["stage"]) == 1, "the stones can be squared in any order (stage %d)" % int(e["stage"]))
	var low := HandMoveModels.mesh(e).get_aabb().size.y
	H._swing(t, a, id, 0)
	H._swing(t, a, id, 1)
	t.check(HandMoveModels.mesh(e).get_aabb().size.y > low, "each course laid makes the block higher")
	var r := _all(t, a, id)
	t.check(str(r.get("output", {}).get("item", "")) == "stone_block" and int(e.get("rough", 0)) == 0, "and it is a stone block (%s)" % str(r.get("reason", "")))
