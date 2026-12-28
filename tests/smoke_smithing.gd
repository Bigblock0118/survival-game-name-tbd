extends RefCounted
## Smoke checks for forging by hand (Block, 2026-12-28: "Real smithing
## moves"; docs/design/forge.md): the moves keep the metal and never leave a
## shape its goal can't be reached from; every hot-forged recipe is made by
## following its outline; metal is laid in the coals, heats there, is lifted
## with tongs and carried; one player with a hand-cranked fan can do it all;
## and nothing is made from nothing on the way. Found by itself.

const FORGE := preload("res://tests/smoke_forge.gd")
const HELP := preload("res://tests/smith_helper.gd")


static func run(t) -> void:
	print("-- Forging by hand (Block, 2026-12-28)")
	_moves(t)
	_hints_reach(t)
	var site: Vector3i = t._find_flat_site(520, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site to forge at")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 2.0, site.y + 1, site.z + 2.0))
	var ids: Array = FORGE.ready_forge(t, a, site)
	_every_recipe(t, a, ids[1])
	_carry(t, a, ids[0], ids[1])
	_alone(t, a, ids[0], ids[1], site)
	_look(t, a, ids[1])
	_box(t, a, ids[0], ids[1])
	_sweep(a, site)
	a.entities.remove(ids[0])
	a.entities.remove(ids[1])
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _sweep(a: GameAuthority, site: Vector3i) -> void:
	var here := Vector3(site.x + 2.0, site.y + 1, site.z + 1.0)
	for kind in ["item", "workpiece"]:
		for e in a.entities.near(here, 5.0, kind):
			a.entities.remove(int(e["id"]))


static func _metal(item: String, m: String) -> Dictionary:
	return Quality.make_stack(item, 1, [{"material": m, "condition": "annealed", "q": 60.0}])


static func _state(shape: Array) -> Dictionary:
	return {"shape": SmithShape.copy(shape), "bend": [0, 0], "post": 0}


## Each move on a bar, by what it does to the metal.
static func _moves(t) -> void:
	var bar := _state([[2, 2], [2, 2], [2, 2], [2, 2]])
	var r := SmithShape.strike(bar, SmithShape.cell(3, SmithShape.TIP), SmithShape.HAMMER, 0, 8)
	t.check(str(r.get("move", "")) == "draw" and (r["shape"] as Array).size() == 5 and SmithShape.t((r["shape"] as Array)[4]) == 1, "a blow on the tip draws it longer and thinner")
	r = SmithShape.strike(bar, SmithShape.cell(1, SmithShape.MIDDLE), SmithShape.HAMMER, 0, 8)
	t.check(str(r.get("move", "")) == "spread" and SmithShape.w((r["shape"] as Array)[1]) == 4, "a blow on the middle spreads it wider")
	r = SmithShape.strike(bar, SmithShape.cell(1, SmithShape.SIDE), SmithShape.HAMMER, 0, 8)
	t.check(str(r.get("move", "")) == "thicken" and SmithShape.t((r["shape"] as Array)[1]) == 4, "a blow on the side thickens it")
	r = SmithShape.strike(bar, SmithShape.cell(1, SmithShape.MIDDLE), SmithShape.CHISEL, 0, 8)
	t.check(str(r.get("move", "")) == "punch", "a chisel on the middle punches a hole")
	r = SmithShape.strike(bar, SmithShape.cell(1, SmithShape.SIDE), SmithShape.CHISEL, 0, 8)
	t.check(r.has("why"), "a chisel won't cut metal the goal needs")
	bar["post"] = SmithShape.END_A_UP
	r = SmithShape.strike(bar, SmithShape.cell(0, SmithShape.TIP), SmithShape.HAMMER, 0, 8)
	t.check(str(r.get("move", "")) == "upset" and (r["shape"] as Array).size() == 3 and SmithShape.t((r["shape"] as Array)[0]) == 4, "stood on end, a blow on its top makes it shorter and thicker")
	bar["post"] = SmithShape.EDGE_A
	r = SmithShape.strike(bar, SmithShape.cell(0, SmithShape.TIP), SmithShape.HAMMER, 0, 8)
	t.check(str(r.get("move", "")) == "bend" and int(r["bend"][0]) == 1, "over the anvil's edge, a blow bends the end")


static func _stock_of(rid: String) -> Array:
	var rc := Smithing.recipe_cfg(rid)
	return rc["stock"] if rc.has("stock") else Smithing.cfg()["stocks"][str(GameData.recipe(rid)["input"])]


## For every recipe: random blows never lose metal the goal needs, and the
## next plain move from the stock leads to the goal.
static func _hints_reach(t) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1089
	var short := PackedStringArray()
	var lost := PackedStringArray()
	for rid in Smithing.cfg()["recipes"]:
		var rc := Smithing.recipe_cfg(rid)
		var goal := SmithShape.copy(rc["shape"])
		var bends := int(rc.get("bend", 0))
		var st := _state(_stock_of(rid))
		for i in 30:
			var mv := SmithShape.next_move(st, goal, bends)
			if mv.is_empty():
				break
			st["post"] = int(mv["post"])
			var r := SmithShape.strike(st, int(mv["cell"]), str(mv["tool"]), SmithShape.metal(st["shape"]) - SmithShape.metal(goal), 8)
			if r.has("why"):
				break
			st["shape"] = r["shape"]
			st["bend"] = r["bend"]
		if not SmithShape.done(st, goal, bends):
			short.append(rid)
		st = _state(_stock_of(rid))
		for i in 200:
			var before := SmithShape.metal(st["shape"])
			st["post"] = rng.randi_range(0, SmithShape.POSTS - 1)
			var tool := SmithShape.CHISEL if rng.randf() < 0.3 else SmithShape.HAMMER
			var r := SmithShape.strike(st, rng.randi_range(0, (st["shape"] as Array).size() * 3 - 1), tool, before - SmithShape.metal(goal), 8)
			if r.has("why"):
				continue
			st["shape"] = r["shape"]
			st["bend"] = r["bend"]
			var after := SmithShape.metal(st["shape"])
			if after < SmithShape.metal(goal) or (after != before and str(r["move"]) != "trim") or (st["shape"] as Array).size() > 8:
				lost.append("%s %s" % [rid, r["move"]])
				break
	var hoe := SmithShape.copy(Smithing.recipe_cfg("forge_iron_hoe_blade")["shape"])
	var tang := {"shape": SmithShape.copy(hoe), "bend": [0, 1], "post": 0}
	var blade := {"shape": SmithShape.copy(hoe), "bend": [1, 0], "post": 0}
	t.check(SmithShape.done(tang, hoe, 1) and not SmithShape.done(blade, hoe, 1), "a hoe has its tang turned up, not its blade")
	t.check(int(SmithShape.next_move(blade, hoe, 1)["post"]) == SmithShape.EDGE_A, "with the wrong end bent, the next move puts it straight")
	var bow := {"shape": SmithShape.copy(Smithing.recipe_cfg("forge_iron_brackets")["shape"]), "bend": [1, 0], "post": 0}
	t.check(not SmithShape.done(bow, bow["shape"], 2) and int(SmithShape.next_move(bow, bow["shape"], 2)["post"]) == SmithShape.EDGE_B, "brackets have both ends bent")
	t.check(short.is_empty(), "the plain next move leads from the stock to every one of %d goals (%s)" % [(Smithing.cfg()["recipes"] as Dictionary).size(), ", ".join(short)])
	t.check(lost.is_empty(), "no run of random blows loses metal a goal needs (%s)" % ", ".join(lost))


## A stack laid on the anvil and set to a recipe: its workpiece's id.
static func _lay(t, a: GameAuthority, anvil: int, st: Dictionary, rid := "") -> int:
	a.give_stack(1, st)
	t._select(str(st["item"]))
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var r := a.request_place(1, "", {"kind": "entity", "id": anvil, "lay": true})
	var wid := int(r.get("id", -1))
	if wid >= 0 and rid != "":
		r = a.request_craft_choose(1, wid, rid)
		if not r.get("ok", false):
			t.check(false, "%s can be chosen (%s)" % [rid, r.get("reason", "")])
	return wid


## Every hot-forged recipe made through the requests a player sends.
static func _every_recipe(t, a: GameAuthority, anvil: int) -> void:
	var where: Vector3 = a.entities.get_entity(anvil)["pos"]
	for rid in Smithing.cfg()["recipes"]:
		t._clear_inv()
		var r := GameData.recipe(rid)
		var metals: Array = r.get("metals", ["copper"])
		var m := "wrought_iron" if str(r["input"]) == "iron_bloom" or metals.has("wrought_iron") and not metals.has("bronze") else str(metals[0])
		var uses := Crafting.all_uses(r)
		for k in uses:
			var one := _metal(k, m)
			one["count"] = int(uses[k])
			a.give_stack(1, one if k in ["copper_bar", "iron_bloom", "copper_rivets"] else Quality.make_stack(k, int(uses[k])))
		var wid := _lay(t, a, anvil, _metal(str(r["input"]), m), rid)
		if wid < 0:
			t.check(false, "%s: its stock goes on the anvil" % rid)
			continue
		var hammer := "copper_hammer:bronze" if Smithing.hammer_stage(rid).has("tool_metals") else "copper_hammer"   # a bloom takes a bronze hammer (question 107101)
		var res: Dictionary = HELP.shape(t, a, wid, hammer)
		var blows := int(res.get("blows", 0))
		var heats := int(res.get("heats", 0))
		if not res.get("completed", false):
			res = t._work_with(wid, {"forge": "copper_hammer", "hammer": "copper_hammer", "carve": "copper_knife", "": ToolDefs.HAND})
		var out: Dictionary = res.get("output", {})
		var left := 0
		for k in uses:
			left += a.count_item(1, k)
		t.check(res.get("completed", false) and str(out.get("item", "")) == str(r["output"]) and int(out.get("count", 0)) == int(r["count"]) and left == 0,
			"%s is shaped by hand in %d blows and %d heats (%s)" % [rid, blows, heats, res.get("reason", "")])
		if not a.entities.get_entity(wid).is_empty():
			a.entities.remove(wid)
		for it in a.entities.near(where, 4.0, "item"):
			a.entities.remove(int(it["id"]))


static func _hours(a: GameAuthority, h: float) -> void:
	var n := ceili(h / 0.004)   # half a second of play
	for i in n:
		a.clock.hours += h / n
		Smithing._last_ms = -100000
		Smithing.step(a)


## Into the coals, hot, out with tongs, onto the anvil and back, the same
## piece all the way; one bar in is one bar out.
static func _carry(t, a: GameAuthority, fid: int, anvil: int) -> void:
	t._clear_inv()
	var fe := a.entities.get_entity(fid)
	var on_fire := {"kind": "entity", "id": fid}
	FORGE._still(fe)
	a.give_stack(1, _metal("copper_bar", "wrought_iron"))
	t._select("copper_bar")
	var r := a.request_place(1, "", on_fire)
	t.check(not r.get("ok", false) and a.count_item(1, "copper_bar") == 1, "a bar isn't laid in a dead fire (%s)" % r.get("reason", ""))
	fe["stage"] = "fuel"
	fe["coal"] = 1.0
	fe["burn_h"] = 6.0
	r = a.request_place(1, "", on_fire)
	var wid := int(r.get("id", -1))
	var w := a.entities.get_entity(wid)
	t.check(r.get("action", "") == "lay_in_fire" and int(w.get("in_fire", -1)) == fid and a.count_item(1, "copper_bar") == 0, "a right click lays a bar in the forge's coals (%s)" % r.get("reason", ""))
	if w.is_empty():
		return
	var bed := (fe["pos"] as Vector3).y + ForgeModels.TOP - ForgeModels.BOWL_D + ForgeModels.CELL * 2.0   # the glowing coals' top
	var bar := SmithModels.aabb(w)
	t.check(bar.position.y < bed and bar.end.y > bed + 0.02, "it lies in the coals and shows above them (%.3f to %.3f, the coals to %.3f)" % [bar.position.y, bar.end.y, bed])
	# Aimed at as a player does: the bar in the coals, though the hearth's box
	# is round it, and the hearth itself beside the bar.
	var eye := (fe["pos"] as Vector3) + Vector3(0.6, 1.65, -1.4)
	var at := (w["pos"] as Vector3) + Vector3(0.0, 0.02, 0.0)
	var seen := int(a.entities.raycast(eye, (at - eye).normalized(), 5.0).get("id", -1))
	t.check(seen == wid, "looking at the bar in the coals aims at the bar, not the hearth (%d, the bar is %d, the hearth %d)" % [seen, wid, fid])
	at = (fe["pos"] as Vector3) + Vector3(0.0, 0.4, 0.0)
	seen = int(a.entities.raycast(eye, (at - eye).normalized(), 5.0).get("id", -1))
	t.check(seen == fid, "looking at the hearth's side aims at the hearth (%d)" % seen)
	# A long piece on an anvil right beside the hearth pokes into its box: its
	# end can still be aimed at.
	var by := Crafting.make_workpiece(_metal("copper_bar", "wrought_iron"), (fe["pos"] as Vector3) + Vector3(0.7, 0.45, 0.0), "stone_anvil")
	by["recipe"] = "forge_iron_knife_blade"
	by["shape"] = [[2, 1], [2, 1], [2, 1], [2, 1], [2, 2], [2, 2]]
	var bid := int(a.entities.add(by, true))
	at = SmithModels.cell_center(by, SmithShape.cell(0, SmithShape.TIP))
	seen = int(a.entities.raycast(eye, (at - eye).normalized(), 5.0).get("id", -1))
	t.check(seen == bid, "the end of a long piece beside the hearth is aimed at (%d, the piece is %d)" % [seen, bid])
	a.entities.remove(bid)
	_hours(a, 0.4)
	t.check(Smithing.now_c(a, w) < Smithing.work_c(w) and Smithing.blast_line(a, w).contains("blast"), "with no blast it stays under iron's working heat (%.0f, %s)" % [Smithing.now_c(a, w), Smithing.blast_line(a, w)])
	FORGE._blow(a, fe)
	_hours(a, 0.2)
	t.check(Smithing.now_c(a, w) > Smithing.work_c(w) + 100.0 and int(w.get("glow_s", 0)) >= 3, "blown, it comes to a bright heat in about %d s (%.0f)" % [roundi(0.2 * 120.0), Smithing.now_c(a, w)])
	t._hold_last("copper_hammer")
	r = a.request_craft_strike(1, wid, 0)
	t.check(not r.get("ok", false), "it can't be hammered in the coals")
	r = a.request_take_up(1, on_fire.merged({"id": wid}, true))
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("tongs"), "hot metal isn't lifted without tongs (%s)" % r.get("reason", ""))
	a.give(1, "tongs", 1)
	r = a.request_take_up(1, on_fire.merged({"id": wid}, true))
	var held = Inventory.held(a.inventory(1))
	t.check(r.get("ok", false) and held != null and Smithing.is_piece(str(held["item"])) and Smithing.grip(a, 1) == "tongs" and a.entities.get_entity(wid).is_empty(),
		"wooden tongs lift it, held in the hand (%s)" % r.get("reason", ""))
	if held == null:
		return
	t.check(ItemDefs.stack_name(held).to_lower().contains("iron bar"), "it is named for what it is (%s)" % ItemDefs.stack_name(held))
	r = a.request_place(1, "", {"kind": "entity", "id": anvil, "lay": true})
	wid = int(r.get("id", -1))
	w = a.entities.get_entity(wid)
	t.check(str(w.get("surface", "")) == "stone_anvil" and Smithing.now_c(a, w) > Smithing.work_c(w) and str(a.held_tool(1)[0]) == "copper_hammer",
		"laid on the anvil it is still hot, and the hammer is back in hand (%s)" % r.get("reason", ""))
	if w.is_empty():
		return
	a.request_craft_choose(1, wid, "forge_iron_axe_head")
	t.tick(5000)
	var hot := Smithing.now_c(a, w)
	r = a.request_craft_strike(1, wid, SmithShape.cell(0, SmithShape.MIDDLE))
	t.tick(5000)
	r = a.request_craft_strike(1, wid, SmithShape.cell(0, SmithShape.MIDDLE))
	t.check(str(r.get("move", "")) == "spread" and Smithing.now_c(a, w) < hot and int(w.get("cold_flaws", 0)) == 0, "two blows spread the part aimed at, and cool it (%s)" % r.get("reason", ""))
	var shape := str(w.get("shape", []))
	a.request_take_up(1, {"kind": "entity", "id": wid})
	r = a.request_place(1, "", on_fire)
	w = a.entities.get_entity(int(r.get("id", -1)))
	t.check(str(w.get("shape", "")) == shape and str(w.get("recipe", "")) == "forge_iron_axe_head" and int(w.get("in_fire", -1)) == fid, "back in the coals it keeps the shape it has so far")
	Smithing.set_heat(a, w, 620.0)
	a.request_take_up(1, {"kind": "entity", "id": int(w["id"])})
	r = a.request_place(1, "", {"kind": "entity", "id": anvil, "lay": true})
	wid = int(r.get("id", -1))
	w = a.entities.get_entity(wid)
	t.tick(5000)
	r = a.request_craft_strike(1, wid, SmithShape.cell(1, SmithShape.MIDDLE))
	t.check(r.get("ok", false) and int(w.get("cold_flaws", 0)) == 1, "struck too dull, iron takes a flaw (%s)" % r.get("reason", ""))
	Smithing.set_heat(a, w, 300.0)
	t.tick(5000)
	r = a.request_craft_strike(1, wid, SmithShape.cell(1, SmithShape.MIDDLE))
	t.check(not r.get("ok", false) and str(r.get("reason", "")).contains("cold"), "colder still it won't move (%s)" % r.get("reason", ""))
	a.entities.remove(wid)
	# Stock only warmed and let go cold is plain stock again.
	t._clear_inv()
	a.give(1, "tongs", 1)
	a.give_stack(1, _metal("copper_bar", "wrought_iron"))
	t._select("copper_bar")
	wid = int(a.request_place(1, "", on_fire).get("id", -1))
	_hours(a, 0.1)
	a.request_take_up(1, {"kind": "entity", "id": wid})
	wid = int(a.request_place(1, "", {"kind": "entity", "id": anvil, "lay": true}).get("id", -1))
	Smithing.set_heat(a, a.entities.get_entity(wid), 20.0)
	a.request_take_up(1, {"kind": "entity", "id": wid})
	t.check(a.count_item(1, "copper_bar") == 1 and a.count_item(1, Smithing.PIECE) == 0, "a bar only warmed and gone cold is one plain bar again")
	t._clear_inv()


## Block: "the blower should be able to heat iron by hand as well". One
## player, a wooden fan and a charcoal fire: crank till it is hot, let go,
## lift, lay, hammer, and back, timed in seconds of play.
static func _alone(t, a: GameAuthority, fid: int, anvil: int, site: Vector3i) -> void:
	t._clear_inv()
	var fe := a.entities.get_entity(fid)
	FORGE._still(fe)
	fe["stage"] = "fuel"
	fe["coal"] = 1.0
	fe["burn_h"] = 6.0
	a.give(1, "fan_blower", 1)
	var fr := FORGE._click(t, a, "fan_blower", t._top_target(site))
	var fan := int(fr.get("id", -1))
	t.check(fan >= 0, "a wooden fan stands at the forge (%s)" % fr.get("reason", ""))
	a.give(1, "tongs", 1)
	a.give_stack(1, _metal("copper_bar", "wrought_iron"))
	t._select("copper_bar")
	var wid := int(a.request_place(1, "", {"kind": "entity", "id": fid}).get("id", -1))
	if wid < 0 or fan < 0:
		t.check(false, "the bar lies in the coals")
		return
	var sec := 1.0 / 120.0   # game hours in a second of play
	var spent := 0.0
	var heats := 0
	var most_crank := 0.0
	var done := false
	while not done and heats < 12:
		heats += 1
		var cranked := 0.0
		while Smithing.now_c(a, a.entities.get_entity(wid)) < 1100.0 and cranked < 60.0:
			t.tick(1000)
			a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
			a.request_hold_e(1, {"kind": "entity", "id": fan})
			_hours(a, sec)
			cranked += 1.0
		most_crank = maxf(most_crank, cranked)
		_hours(a, sec * 1.5)   # over to the coals
		var lifted := a.request_take_up(1, {"kind": "entity", "id": wid})
		_hours(a, sec * 2.0)   # to the anvil
		wid = int(a.request_place(1, "", {"kind": "entity", "id": anvil, "lay": true}).get("id", -1))
		spent += cranked + 3.5
		if wid < 0:
			t.check(false, "lifted and laid on the anvil (%s)" % lifted.get("reason", ""))
			return
		var w := a.entities.get_entity(wid)
		if str(w.get("recipe", "")) == "":
			a.request_craft_choose(1, wid, "forge_iron_axe_head")
		while Smithing.now_c(a, w) > Smithing.work_c(w) + 30.0:
			var mv := Smithing.next_move(w)
			if int(w.get("post", 0)) != int(mv["post"]):
				a.request_craft_orient(1, wid, "turn_fit")
				continue
			t._hold_last("copper_hammer" if str(mv["tool"]) == SmithShape.HAMMER else "copper_chisel")
			t.tick(5000)
			_hours(a, sec)
			spent += 1.0
			var r := a.request_craft_strike(1, wid, int(mv["cell"]))
			if r.get("completed", false):
				done = true
				t.check(int(w.get("cold_flaws", 0)) == 0 and int(w.get("burnt", 0)) == 0, "with no flaw or burn")
				break
			if not r.get("ok", false):
				t.check(false, "every blow counts (%s)" % r.get("reason", ""))
				return
		if not done:
			a.request_take_up(1, {"kind": "entity", "id": wid})
			wid = int(a.request_place(1, "", {"kind": "entity", "id": fid}).get("id", -1))
			spent += 3.5
	t.check(done and most_crank <= 30.0, "one player cranking by hand forges an iron axe head: %d heats, about %d s in all, at most %d s of cranking at a time" % [heats, roundi(spent), roundi(most_crank)])
	a.entities.remove(fan)


## It is drawn in its own shape, the aim finds its parts, and the outline
## shows the goal.
static func _look(t, a: GameAuthority, anvil: int) -> void:
	t._clear_inv()
	var wid := _lay(t, a, anvil, _metal("copper_bar", "wrought_iron"), "forge_iron_axe_head")
	var e := a.entities.get_entity(wid)
	var p: Vector3 = e["pos"]
	var hit := {}
	for i in 41:
		var at := p + Vector3(0.0, 1.0, 0.0) + Basis(Vector3.UP, float(e["yaw"])) * Vector3((float(i) - 20.0) * 0.008, 0.0, 0.0)
		var c := SmithModels.cell_at(e, at, Vector3.DOWN)
		if c >= 0:
			hit[SmithShape.zone_of(c)] = true
			hit["p%d" % SmithShape.part_of(c)] = true
	t.check(hit.has(SmithShape.MIDDLE) and hit.has(SmithShape.TIP) and hit.has("p0") and hit.has("p3"), "aiming along the bar finds its parts and tips (%s)" % str(hit.keys()))
	# From where a player stands, the place looked at is the place struck: both
	# side edges, the middle and the tips, whichever side of the anvil.
	var wrong := []
	var hw := SmithModels.half_w((Smithing.state_of(e)["shape"] as Array)[1])
	var xf := SmithModels.place(e)
	var top := SmithModels.thick((Smithing.state_of(e)["shape"] as Array)[1])
	for turn in 4:
		var eye := p + Basis(Vector3.UP, float(turn) * PI * 0.5) * Vector3(0.1, 1.1, 0.95)
		for zz: Array in [[0.85, SmithShape.SIDE], [0.3, SmithShape.MIDDLE], [0.0, SmithShape.MIDDLE], [-0.3, SmithShape.MIDDLE], [-0.85, SmithShape.SIDE]]:
			var spot: Vector3 = xf * Vector3(-0.05, top, hw * float(zz[0]))
			var look := (spot - eye).normalized()
			var c := SmithModels.cell_at(e, eye, look)
			if c < 0 or SmithShape.part_of(c) != 1 or SmithShape.zone_of(c) != int(zz[1]) or int(a.entities.raycast(eye, look, 5.0).get("id", -1)) != wid:
				wrong.append([turn, zz[0], c])
	t.check(wrong.is_empty(), "looking at a side edge or the middle from any side strikes that place (%s)" % str(wrong))
	# Stood on end, its top is struck from close by, looking steeply down.
	wrong = []
	for post: int in [SmithShape.END_A_UP, SmithShape.END_B_UP]:
		e["post"] = post
		var c0 := SmithShape.cell(0 if post == SmithShape.END_A_UP else 3, SmithShape.TIP)
		for turn in 4:
			var eye := p + Basis(Vector3.UP, float(turn) * PI * 0.5) * Vector3(-0.05, 1.1, 0.8)
			for lean in [Vector3.ZERO, Vector3(0.0, -0.05, 0.0)]:
				var c := SmithModels.cell_at(e, eye, (SmithModels.cell_center(e, c0) + lean - eye).normalized())
				if c != c0:
					wrong.append([post, turn, c])
	e["post"] = SmithShape.FLAT
	t.check(wrong.is_empty(), "a piece stood on end is struck on its top from close by, from any side (%s)" % str(wrong))
	var ln := SmithModels.goal_lines(e)
	t.check(not (ln["want"] as PackedVector3Array).is_empty(), "the goal's outline is drawn round it")
	_glow(t, a, e)
	for post in SmithShape.POSTS:
		e["post"] = post
		var up: AABB = SmithModels.aabb(e)
		t.check(up.size.y > 0.0 and up.position.y > p.y - 0.4, "it has a place in posture %d (%.2f m high)" % [post, up.size.y])
	a.entities.remove(wid)


## It glows by its own heat and throws light once it is hot, and goes dark as
## it cools; the gauge gives the heat and where it can be hammered (Block,
## 2026-12-28: "a better heat visual probably with a temperature shown in the tip").
static func _glow(t, a: GameAuthority, e: Dictionary) -> void:
	var was := 0.0
	var brighter := true
	for c in range(500, 1360, 25):
		var v := HeatLook.light(float(c))
		brighter = brighter and v.x >= v.y and v.y >= v.z and v.length() >= was
		was = v.length()
	t.check(brighter and HeatLook.light(400.0) == Vector3.ZERO, "hotter metal is always brighter, red before yellow, and dark when cold")
	var n := SmithModels.node(e, 1150.0)
	t.check(is_equal_approx(float(n.get_instance_shader_parameter("heat_c")), 1150.0) and n.mesh.surface_get_material(0) == SmithModels.material(), "the piece is drawn at its heat, with the one shared material")
	t.check(n._light != null and n._light.visible and not n._light.shadow_enabled, "yellow hot, it lights what is round it")
	n.heat_to(300.0)
	t.check(not n._light.visible, "and stops as it cools")
	n.piece = {"src": e["src"], "heat": 1200.0, "heat_at": a.clock.hours - 0.05}
	n.clock = a.clock
	n._process(1.0)
	var seen := float(n.get_instance_shader_parameter("heat_c"))
	t.check(seen < 1200.0 and absf(seen - IronHeat.at_hours(n.piece, a.clock.hours)) < 1.0, "lying there it goes on cooling, with no blow (%.0f)" % seen)
	n.free()
	var id := int(e["id"])
	Smithing.set_heat(a, e, 1100.0)
	var g := Smithing.gauge_for(a, 1, id)
	t.check(absf(float(g.get("t", 0.0)) - 1100.0) < 2.0 and float(g["work"]) == Smithing.work_c(e) and float(g["burn"]) < float(g["top"]) and str(g["what"]) == "", "the gauge gives the heat of the piece aimed at and where it can be hammered (%s)" % str(g))
	var bar := HeatGauge.new()
	bar.show_heat(g)
	t.check(bar.visible and bar.text() == Units.temp(FireHeat.rounded(float(g["t"])), 0), "it reads %s" % bar.text())
	bar.show_heat({})
	t.check(not bar.visible, "with no hot metal there is no gauge")
	bar.free()
	t._clear_inv()
	t.check(Smithing.gauge_for(a, 1, -1).is_empty(), "looking elsewhere with empty hands shows none")
	var st := Quality.make_stack(Smithing.PIECE, 1)
	st["smith"] = {"wp": e.duplicate(true), "back": -1}
	a.inventory(1)["hotbar"][0] = st
	a.inventory(1)["sel"] = 0
	var held := Smithing.gauge_for(a, 1, -1)
	t.check(absf(float(held.get("t", 0.0)) - float(g["t"])) < 5.0 and str(held["what"]).contains("in your tongs"), "carried hot in the tongs it shows that piece's heat (%s)" % str(held))
	t._clear_inv()


## The target box says what it is, how hot, and what a blow would do.
static func _box(t, a: GameAuthority, fid: int, anvil: int) -> void:
	t._clear_inv()
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	var wid := _lay(t, a, anvil, _metal("copper_bar", "wrought_iron"), "forge_iron_axe_head")
	var e := a.entities.get_entity(wid)
	var tgt := {"kind": "entity", "id": wid, "cell": SmithShape.cell(0, SmithShape.MIDDLE)}
	var see := func(tool: String) -> String:
		t._hold_last(tool)
		c.look(tgt, a.players[1]["pos"], false)
		c.tool = tool
		var b := HintBox.new()
		WorkpieceHints.fill(c, e, b)
		return "%s | %s | %s" % [b.title, b.info, str(b.acts)]
	var cold: String = see.call("copper_hammer")
	t.check(cold.contains("cold") and cold.contains("coals"), "cold, the box sends it to the coals (%s)" % cold)
	Smithing.set_heat(a, e, 1150.0)
	var hot: String = see.call("copper_hammer")
	Smithing.set_heat(a, e, 730.0)
	var dull: String = see.call("copper_hammer")
	t.check(dull.contains("will crack") and not hot.contains("will crack"), "too cool for iron, it warns that a blow cracks it (%s)" % dull)
	Smithing.set_heat(a, e, 1150.0)
	t.check(hot.contains("Spread it") and hot.contains("tongs"), "hot, it says what the blow does and that lifting takes tongs (%s)" % hot)
	var was: bool = bool(GameSettings.get_value("gameplay", "step_help"))
	GameSettings.set_value("gameplay", "step_help", false, false)
	t.check(not str(see.call("copper_hammer")).contains("Next"), "with Tip help off the box leaves the next blow to the smith")
	GameSettings.set_value("gameplay", "step_help", true, false)
	var helped: String = see.call("copper_hammer")
	t.check(helped.contains("Next, at the blue box") and Smithing.next_cell(e) == int(Smithing.next_move(e)["cell"]), "with Tip help on it names the next blow and boxes its place (%s)" % helped)
	var turned := int(e.get("post", 0))
	e["post"] = SmithShape.END_A_UP
	t.check(Smithing.next_cell(e) == -1 and Smithing.next_words(e).contains("lay it flat"), "standing on end, it says to lay the piece flat first (%s)" % Smithing.next_words(e))
	e["post"] = turned
	var t0 := Time.get_ticks_usec()
	for i in 20:
		Smithing.next_move(e)
	var us := (Time.get_ticks_usec() - t0) / 20
	t.check(us < 2000, "finding the next blow is quick (%d us)" % us)
	GameSettings.set_value("gameplay", "step_help", was, false)
	var hand: String = see.call(ToolDefs.HAND)
	t.check(hand.contains("needs"), "bare hands are told what tool it takes (%s)" % hand)
	a.entities.remove(wid)
	t._clear_inv()
	a.give_stack(1, _metal("copper_bar", "wrought_iron"))
	t._select("copper_bar")
	var on_fire := {"kind": "entity", "id": fid}
	c.look(on_fire, a.players[1]["pos"], false)
	var act := RmbHints.action(c, on_fire)
	t.check(act.size() == 3 and str(act[1]).contains("coals") and bool(act[2]), "a bar aimed at the fire says it goes in the coals (%s)" % str(act))
	t._clear_inv()
