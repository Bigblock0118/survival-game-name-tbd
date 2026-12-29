extends RefCounted
## Smoke checks for wood and tools worked by hand, the second half of the last
## small crafts (data/hand_moves/wood.json, drawn by PieceMoveModels; plan
## approved by Block, 2026-12-29): each of them can be made place by place, one
## skipped place costs a little quality where the thing has any and is never
## asked for in order where it hasn't.
## How every place looks and is aimed at: tests/smoke_hand_moves.gd. A found step.

const H := preload("res://tests/smoke_hand_moves.gd")
const COUNT := 53
const TOOLS := {"carve": "chert_flake", "hew": "hafted_stone_axe", "saw": "bronze_saw", "hammer": "hammerstone", "drive": "wooden_mallet"}
const FORMS := {"chisel": "copper_chisel", "adze": "hafted_stone_adze", "knife": "copper_knife"}


static func run(t) -> void:
	print("-- Wood and tools by hand")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	var saved_skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	var all := _listed(t)
	_made(t, a, all)
	_skipped(t, a)
	_in_hand(t, all)
	t._clear_inv()
	a.players[1]["skills"] = saved_skills
	a.survival_frozen = false


static func _listed(t) -> PackedStringArray:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hand_moves/wood.json"))
	var all := PackedStringArray()
	for g in data["groups"]:
		for rid in g["recipes"]:
			all.append(str(rid))
	var missing := PackedStringArray()
	for rid in all:
		if HandMoves.craft(rid).is_empty():
			missing.append(rid)
	t.check(missing.is_empty() and all.size() == COUNT, "all %d wood and tool crafts are worked by hand (%d, missing: %s)" % [COUNT, all.size(), ", ".join(missing)])
	return all


static func _tool(sg: Dictionary) -> String:
	var form: Variant = sg.get("form", "")
	if form is Array:
		form = form[0]
	if str(form) == "" and str(sg.get("edge", "")) == "metal":
		form = "chisel"
	return str(FORMS.get(str(form), TOOLS.get(str(sg.get("tool", "")), "chert_flake")))


## A stack of `item`, worn where it is there to be mended.
static func _stock(r: Dictionary, item: String) -> Dictionary:
	var st: Dictionary = H._stack(item)
	if item == str(r["input"]):
		(st.get_or_add("state", {}) as Dictionary).merge(r.get("state", {}), true)
		if item == str(r.get("output", "")):
			Durability.init(st)
			st["dur"] = float(st.get("dur", 10.0)) * 0.3
	return st


## Lays `rid` out with all it uses at hand and works it to its end; `skip`
## leaves the second place of each stage till last. Returns [the last swing's
## answer, the piece].
static func _work_through(t, a: GameAuthority, rid: String, skip := false) -> Array:
	var r := GameData.recipe(rid)
	var ss := Crafting.stages(r)
	t._clear_inv()
	a.players[1]["skills"] = {}   # a beginner: one place a stroke
	var inv := a.inventory(1)
	inv["sel"] = 7
	var id := H._lay(a, str(r["input"]), rid, _stock(r, str(r["input"])))
	var e := a.entities.get_entity(id)
	var fire := a.entities.add({"type": "fire", "pos": e["pos"] + Vector3(0.7, 0.0, 0.0), "stage": "embers"}) if ss.any(func(sg): return bool(sg.get("fire", false))) else 0
	var res := _stages(t, a, rid, id, skip)
	if fire != 0:
		a.entities.remove(fire)
	return [res, e]


static func _stages(t, a: GameAuthority, rid: String, id: int, skip: bool) -> Dictionary:
	var r := GameData.recipe(rid)
	var ss := Crafting.stages(r)
	var inv := a.inventory(1)
	var res := {}
	for i in ss.size():
		t._clear_inv()
		inv["hotbar"][7] = H._stack(_tool(ss[i]), 60.0)   # keeps the tool's slot free of what is used up
		for item in ss[i].get("uses", {}):
			var st := _stock(r, str(item))
			st["count"] = int(ss[i]["uses"][item])
			a.give_stack(1, st)
		if bool(ss[i].get("optional", false)):
			a.request_craft_orient(1, id, Workpieces.APPLY)
		var order := range(int(ss[i]["hits"]))
		if skip and order.size() > 2:
			order.append(order.pop_at(1))
		for k in order:
			res = H._swing(t, a, id, k)
			if not res.get("ok", false):
				res["at"] = "stage %d place %d" % [i, k]
				a.entities.remove(id)
				return res
	return res


static func _made(t, a: GameAuthority, all: PackedStringArray) -> void:
	var bad := PackedStringArray()
	var told := PackedStringArray()
	for rid in all:
		var got := _work_through(t, a, rid)
		var res: Dictionary = got[0]
		var out: Dictionary = res.get("output", {})
		if not res.get("completed", false) or str(out.get("item", "")) != str(GameData.recipe(rid)["output"]):
			bad.append("%s (%s, %s)" % [rid, res.get("at", "not finished"), res.get("reason", "")])
			continue
		if int((got[1] as Dictionary).get("rough", 0)) > 0:
			bad.append("%s has a bad place though worked in turn" % rid)
		if float(out.get("q", Quality.NONE)) == Quality.NONE:
			for i in Crafting.stages(GameData.recipe(rid)).size():
				if bool(HandMoves.look_of(rid, i).get("order", false)):
					told.append("%s stage %d" % [rid, i])
	t.check(bad.is_empty(), "each is made by working its places (%s)" % "; ".join(bad.slice(0, 12)))
	t.check(told.is_empty(), "nothing without a quality warns about a skipped place (%s)" % ", ".join(told))


static func _skipped(t, a: GameAuthority) -> void:
	for rid in ["hewn_beam", "plank_door", "wooden_shield", "repoint_basic_stick"]:
		var good := _work_through(t, a, rid)
		var slack := _work_through(t, a, rid, true)
		var q := float(good[0].get("output", {}).get("q", 0.0))
		var p := float(slack[0].get("output", {}).get("q", 0.0))
		t.check(int((slack[1] as Dictionary).get("rough", 0)) > 0 and p < q and p > q * 0.8, "%s with places skipped is a little poorer, never lost (%.1f, %.1f)" % [rid, q, p])


## Held up with R: the hand reaches every place of those small enough to hold.
static func _in_hand(t, all: PackedStringArray) -> void:
	var v := HandJoinView.new()
	var bad := PackedStringArray()
	var held := 0
	for rid in all:
		var r := GameData.recipe(rid)
		if not HandAssembly.suits(r):
			continue
		held += 1
		var ss := Crafting.stages(r)
		for i in ss.size():
			for k in int(ss[i]["hits"]):
				var e := Crafting.make_workpiece(H._stack(str(r["input"])), Vector3.ZERO, "ground")
				e.merge({"type": "workpiece", "id": 0, "recipe": rid, "stage": i, "hits": k}, true)
				v.piece = e
				var xf := v.place()
				v._point = v._over(k)
				if int(HandMoveModels.aim(e, xf, Vector3.ZERO, v.hand_at().normalized()).get("spot", -1)) != k:
					bad.append("%s stage %d place %d" % [rid, i, k])
	v.free()
	t.check(bad.is_empty() and held > 30, "held in the hands, every place can be reached (%d crafts; %s)" % [held, "; ".join(bad.slice(0, 6))])
