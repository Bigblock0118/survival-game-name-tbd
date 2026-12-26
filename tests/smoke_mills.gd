extends RefCounted
## Smoke checks for the simple waterwheel mill and post windmill (Mills,
## asked for by Block, 2026-12-21): the numbers, setting a windmill on open
## ground and a waterwheel on a river bank, grinding grain into flour by the
## power at the wheel or sails, catching up over hours, taking flour, grain
## and the mill back, the target box, and the drawn parts (MillViews). Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test. Sets up everything it needs, so it passes alone
## (`--only=smoke_mills`).


static func run(t, site: Vector3i) -> void:
	print("-- simple waterwheels and windmills (Mills)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_numbers(t)
	_crafting(t, a, site)
	_windmill(t, a, site)
	_mortar_spoilage(t, a, site)
	_waterwheel(t, a, w)
	_views(t)
	t._clear_inv()
	t._stand(saved_pos)


## Crafting all three in the world, start to finish: millstones pecked from two
## sandstone slabs, then each mill, whose first step (the axle or post) needs
## a copper adze or axe (Block, question 1470).
static func _crafting(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t._stand(Vector3(site) + Vector3(0.5, 1.0, -1.5))
	var spot: Vector3i = site + Vector3i(0, 0, 1)
	a.give_stack(1, Quality.make_stack("sandstone_slab", 1))
	a.give_stack(1, Quality.make_stack("sandstone_slab", 1))
	var r := _make(t, a, spot, "sandstone_slab", "millstones", "")
	t.check(r.get("completed", false) and a.count_item(1, "millstones") == 1 and a.count_item(1, "sandstone_slab") == 0,
		"two sandstone slabs are chipped into a pair of millstones (%s)" % r.get("reason", ""))
	for kv in [["plank", 10], ["hewn_beam", 1], ["stake", 4], ["cordage", 6]]:
		a.give_stack(1, Quality.make_stack(str(kv[0]), int(kv[1])))
	r = _make(t, a, spot, "plank", "waterwheel_mill", "hafted_stone_adze")
	t.check(not r.get("ok", true) and a.count_item(1, "waterwheel_mill") == 0,
		"a stone adze can't hew the waterwheel's axle (%s)" % r.get("reason", ""))
	r = _finish(t, a, "copper_adze", int(r.get("wid", -1)))
	t.check(r.get("completed", false) and a.count_item(1, "waterwheel_mill") == 1 and a.count_item(1, "millstones") == 0
		and a.count_item(1, "plank") == 0 and a.count_item(1, "hewn_beam") == 0,
		"with a copper adze, 10 planks, a beam, 4 stakes, 6 cordage and the millstones make a waterwheel mill (%s)" % r.get("reason", ""))
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("sandstone_slab", 1))
	a.give_stack(1, Quality.make_stack("sandstone_slab", 1))
	_make(t, a, spot, "sandstone_slab", "millstones", "")
	for kv in [["hewn_beam", 2], ["plank", 8], ["plank", 2], ["pole", 4], ["cordage", 8], ["cloth", 4]]:
		a.give_stack(1, Quality.make_stack(str(kv[0]), int(kv[1])))
	r = _make(t, a, spot, "hewn_beam", "post_windmill", "copper_axe")
	t.check(r.get("completed", false) and a.count_item(1, "post_windmill") == 1 and a.count_item(1, "millstones") == 0
		and a.count_item(1, "cloth") == 0 and a.count_item(1, "pole") == 0,
		"with a copper axe, 2 beams, 10 planks, 4 poles, 8 cordage, 4 cloth and the millstones make a post windmill (%s)" % r.get("reason", ""))
	t._clear_inv()


## Lay `item` down as a workpiece at `spot`, choose `rid` and work it with
## the right tool for each stage (`hew` = the hewing tool to hold).
static func _make(t, a: GameAuthority, spot: Vector3i, item: String, rid: String, hew: String) -> Dictionary:
	t._select(item)
	var tg: Dictionary = t._top_target(spot)
	tg["lay"] = true
	var w := a.request_place(1, "", tg)
	var wid: int = w.get("id", -1)
	var c := a.request_craft_choose(1, wid, rid)
	if not c.get("ok", false):
		return c
	var r := _finish(t, a, hew, wid)
	r["wid"] = wid
	return r


static func _finish(t, a: GameAuthority, hew: String, wid: int) -> Dictionary:
	var tools := {"knap": "hammerstone", "carve": "chert_flake", "hew": hew, "": "chert_flake"}
	var r := {}
	for i in 80:
		var e: Dictionary = a.entities.get_entity(wid)
		if e.is_empty():
			return r
		t._hold_last(str(tools.get(str(Crafting.current_stage(e).get("tool", "")), "chert_flake")))
		t.tick(5000)
		r = a.request_swing(1, t._fire_at(wid))
		if r.get("completed", false) or not r.get("ok", true):
			return r
	return r


static func _numbers(t) -> void:
	t.check(not GameData.recipe("millstones").is_empty() and not GameData.recipe("waterwheel_mill").is_empty() and not GameData.recipe("post_windmill").is_empty(),
		"millstones, the waterwheel mill and the post windmill have recipes")
	# Both mills wait for copper tools: their axle and post are hewn with a
	# copper adze or axe (Block, Q1470).
	for rid in ["waterwheel_mill", "post_windmill"]:
		var first: Dictionary = Crafting.stages(GameData.recipe(rid))[0]
		t.check(Crafting.tool_ok(first, "copper_adze") and Crafting.tool_ok(first, "copper_axe")
			and not Crafting.tool_ok(first, "hafted_stone_adze") and not Crafting.tool_ok(first, "hafted_ground_axe")
			and not Crafting.tool_ok(first, "stone_hand_axe"),
			"%s: its first step needs a copper adze or axe, not a stone one" % rid)
		t.check(Crafting.tool_word(first) == "a copper adze or axe", "%s: the hint asks for a copper adze or axe" % rid)
	t.check(Mills.is_mill_item("waterwheel_mill") and Mills.is_mill_item("post_windmill") and not Mills.is_mill_item("millstones"),
		"both mills are set down as mills; the millstones are a part")
	t.check(Mills.grinds("einkorn_grain") and Mills.grinds("barley_grain") and Mills.grinds("acorns") and not Mills.grinds("red_ochre"),
		"the millstones grind grain and acorns but not ochre")
	var ph := Mills.per_hour("einkorn_grain", 50.0)
	t.check(ph > 60.0, "a 50 W wheel in a stream clearly beats pounding in a mortar, about 25 an hour (%.0f portions; Block, question 1472)" % ph)
	t.check(Mills.usable_w(5.0) == 0.0 and Mills.usable_w(1.0e6) == float(Mills.cfg()["max_w"]),
		"below min_w the stones don't turn; a pair of millstones takes at most max_w")
	Units.set_imperial(false, false)
	var m1 := Units.power(45.0)
	var m2 := Units.power(1200.0)
	Units.set_imperial(true, false)
	var u1 := Units.power(745.7)
	Units.set_imperial(false, false)
	t.check(m1 == "45 W" and m2 == "1.2 kW" and u1 == "1 hp", "power reads in watts or horsepower (%s, %s, %s)" % [m1, m2, u1])


static func _windmill(t, a: GameAuthority, site: Vector3i) -> void:
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the windmill")
	if site == Vector3i(-1, -1, -1):
		return
	t._clear_inv()
	a.give(1, Mills.WIND_ITEM, 1)
	t._select(Mills.WIND_ITEM)
	var b := Vector3i(site.x + 2, site.y, site.z + 1)
	t._stand(Vector3(b.x + 0.5, b.y + 1, b.z + 3.5))
	var r := a.request_place(1, "", t._top_target(b))
	t.check(bool(r.get("ok", false)) and str(r.get("kind", "")) == "wind", "a post windmill is raised on open ground (%s)" % str(r.get("reason", r)))
	if not bool(r.get("ok", false)):
		return
	var id := int(r["id"])
	var e := a.entities.get_entity(id)
	t.check(a.count_item(1, Mills.WIND_ITEM) == 0 and Mills.is_mill(e), "the windmill leaves the inventory and stands as a mill")
	t.check(Mills.usable_w(float(e["w"])) == 0.0, "in the tests' still air the sails don't turn")
	# Grain into the hopper.
	a.give(1, "einkorn_grain", 40)
	t._select("einkorn_grain")
	r = a.request_place(1, "", {"kind": "entity", "id": id})
	t.check(bool(r.get("ok", false)) and Mills.loaded(e) == 40 and a.count_item(1, "einkorn_grain") == 0, "the whole handful pours into the hopper")
	Mills.step(a, id, e, 1.0)
	t.check(Mills.loaded(e) == 40 and (e["done"] as Array).is_empty(), "no wind, no flour")
	# A steady 200 W at the stones for 0.1 h: 72 kJ, 30 portions of 2.4 kJ.
	e["w"] = 200.0
	e["w_h"] = a.clock.hours
	Mills.step(a, id, e, 0.1)
	var flour := 0
	for d in e["done"]:
		flour += int(d["count"])
	t.check(flour == 30 and Mills.loaded(e) == 10, "turning at 200 W the stones grind 30 portions in six game minutes (%d, %d left)" % [flour, Mills.loaded(e)])
	t.check(str((e["done"] as Array)[0]["item"]) == "grain_flour", "einkorn wheat grinds into grain flour")
	# The wind itself: in a moving climate some hour turns the sails, and
	# the body swings round to face the wind.
	Climate.set_fixed(false)
	var tw := Time.get_ticks_usec()
	for k in 20:
		Mills.power_at(a, e, 50.0 + k)
	print("  mills: a windmill's power read takes %.0f us" % (float(Time.get_ticks_usec() - tw) / 20.0))
	var best := 0.0
	var best_h := 0.0
	for k in 120:
		var h := 10.0 + k * 3.7
		var p := Mills.power_at(a, e, h)
		if p > best:
			best = p
			best_h = h
	var d: Vector2 = Wind.at(best_h, Weather.place(a.world, e["pos"]))["dir"]
	var yaw0 := float(e["yaw"])
	e["yaw"] = atan2(d.x, d.y)   # facing downwind: it must turn round
	Mills._face_wind(a, e, best_h)
	var faced := absf(angle_difference(float(e["yaw"]), atan2(-d.x, -d.y))) < 0.01
	e["yaw"] = yaw0
	Climate.set_fixed(true)
	t.check(best > float(Mills.cfg()["min_w"]), "some hours the wind turns the sails (best %.0f W)" % best)
	t.check(faced, "a post mill swings round so its sails face where the wind comes from")
	# E: flour, then grain, then the mill.
	t._clear_inv()
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(str(r.get("action", "")) == "take_ground" and a.count_item(1, "grain_flour") == 30, "E takes the flour")
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(str(r.get("action", "")) == "take_back" and a.count_item(1, "einkorn_grain") == 10, "E takes the grain left in the hopper back")
	var hint: Variant = MillHints.rmb(_ctx(t), {"kind": "entity", "id": id}, {}, "einkorn_grain", "einkorn wheat grain")
	t.check(hint is Array and bool((hint as Array)[2]), "the right-click line offers to pour grain in")
	var lines := Mills.describe(e)
	t.check(lines[0] == "Post windmill" and lines.size() >= 3, "the target box names the windmill and its hopper")
	_mill_spoilage(t, a, id, e)
	var recovery = load("res://tests/smoke_no_free_items.gd")
	var prior: Dictionary = recovery.snapshot(a)
	r = a.request_interact(1, {"kind": "entity", "id": id})
	recovery.returned(t, a, prior, {Mills.WIND_ITEM: 1}, "mills")
	t.check(str(r.get("action", "")) == "take_mill" and a.count_item(1, Mills.WIND_ITEM) == 1 and a.entities.get_entity(id).is_empty(),
		"an empty windmill is taken back whole")


## A loaded food can rot in a mill between curing steps. It is still stock
## to collect, not a recipe; this exercises both the powered and stale
## player interactions.
static func _mill_spoilage(t, a: GameAuthority, id: int, e: Dictionary) -> void:
	var tgt := {"kind": "entity", "id": id}
	t._clear_inv()
	var acorns := Quality.make_stack("acorns", 3)
	acorns["spoil"] = 1.99999999
	a.give_stack(1, acorns)
	t._select("acorns")
	var r := a.request_place(1, "", tgt)
	t.check(r.get("ok", false) and Mills.loaded(e) == 3, "three nearly spoiled acorns are loaded into the mill")
	var notified: Array[int] = []
	var on_change := func(changed_id: int) -> void: notified.append(changed_id)
	a.entities.entity_changed.connect(on_change)
	e["w"] = 200.0
	e["w_h"] = a.clock.hours
	Mills.step(a, id, e, 0.1)
	a.entities.entity_changed.disconnect(on_change)
	t.check(e["load"].get("item", "") == "rotten_food" and Mills.loaded(e) == 3 and (e["done"] as Array).is_empty(),
		"the curing step stops the mill on rotten stock without deleting a portion or producing flour")
	t.check(notified.has(id), "the mill's spoiled stock is announced to the view and co-op peers")
	var work := float(e["work"])
	Mills.step(a, id, e, 0.1)
	t.check(Mills.loaded(e) == 3 and is_equal_approx(float(e["work"]), work) and (e["done"] as Array).is_empty(),
		"repeated powered steps cannot grind rotten stock or spend its work")
	a.give(1, "einkorn_grain", 1)
	t._select("einkorn_grain")
	var hint: Variant = MillHints.rmb(_ctx(t), tgt, {}, "einkorn_grain", "einkorn wheat grain")
	r = a.request_place(1, "", tgt)
	t.check(not r.get("ok", false) and a.count_item(1, "einkorn_grain") == 1 and Mills.loaded(e) == 3
		and hint is Array and not bool(hint[2]) and hint[1] == r.get("reason", ""),
		"fresh grain waits until rotten stock is removed and the hint agrees")
	r = a.request_interact(1, tgt)
	t.check(r.get("action", "") == "take_back" and a.count_item(1, "rotten_food") == 3 and Mills.loaded(e) == 0 and is_zero_approx(float(e["work"])),
		"all three rotten portions can be recovered for compost and the hopper's work resets")
	t._select("einkorn_grain")
	r = a.request_place(1, "", tgt)
	e["w"] = 200.0
	e["w_h"] = a.clock.hours
	Mills.step(a, id, e, 0.1)
	t.check(r.get("ok", false) and Mills.loaded(e) == 0 and (e["done"] as Array).size() == 1 and e["done"][0]["item"] == "grain_flour",
		"once emptied, the same mill can grind fresh grain normally")
	r = a.request_interact(1, tgt)
	t.check(r.get("action", "") == "take_ground" and a.count_item(1, "grain_flour") == 1, "the recovered mill returns its new flour exactly once")


## The mortar shares the same ageing helper; a spoiled recipe is refused
## before the swing consumes a portion or wears the hammerstone.
static func _mortar_spoilage(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var b := site + Vector3i(2, 0, 1)
	t._stand(Vector3(b) + Vector3(0.5, 1.0, 2.0))
	a.give(1, "mortar_stone", 1)
	t._select("mortar_stone")
	var r := a.request_place(1, "", t._top_target(b))
	t.check(r.get("action", "") == "set_down_mortar", "a mortar stands at the recovered mill site for the spoilage test")
	if not r.get("ok", false):
		return
	var id := int(r["id"])
	var e := a.entities.get_entity(id)
	var tgt := {"kind": "entity", "id": id}
	var acorns := Quality.make_stack("acorns", 2)
	acorns["spoil"] = 1.99999999
	a.give_stack(1, acorns)
	t._select("acorns")
	a.request_place(1, "", tgt)
	a.request_place(1, "", tgt)
	var notified: Array[int] = []
	var on_change := func(changed_id: int) -> void: notified.append(changed_id)
	a.entities.entity_changed.connect(on_change)
	Gathering.cure_entity(a, id, e, 0.1)
	a.entities.entity_changed.disconnect(on_change)
	t.check(e["load"].get("item", "") == "rotten_food" and Mortars.loaded(e) == 2 and notified.has(id),
		"the curing pass reports the two rotten acorns without consuming them")
	t._hold("hammerstone")
	var held: Dictionary = Inventory.held(a.inventory(1))
	var before := held.duplicate(true)
	var old := e.duplicate(true)
	t.tick(5000)
	r = a.request_swing(1, tgt)
	var h := HintBox.new()
	MortarHints.fill(_ctx(t), e, h)
	t.check(not r.get("ok", false) and e == old and held == before and not bool(h.acts[0][2]) and h.acts[0][1] == r.get("reason", ""),
		"the mortar refuses rotten stock without work, tool wear, output or a misleading hint")
	r = a.request_interact(1, tgt)
	t.check(r.get("action", "") == "take_back" and a.count_item(1, "rotten_food") == 2 and Mortars.loaded(e) == 0,
		"both rotten portions come back intact")
	r = a.request_interact(1, tgt)
	t.check(r.get("action", "") == "pick_up_mortar" and a.count_item(1, "mortar_stone") == 1, "the empty mortar is recovered")
	t._clear_inv()


static func _ctx(t) -> HintCtx:
	var c := HintCtx.new()
	c.bind(t.authority, t.entities, t.world, t.clock, 1)
	c.look({}, t.authority.players[1]["pos"], false)
	return c


## A bank block beside the river at z, on the given side (+1 east, -1 west):
## the first dry column out from the middle. (-1, -1, -1) when none.
static func _bank(w: VoxelWorld, z: int, side: int) -> Vector3i:
	var river: FastNoiseLite = w.gen._noises()["river"]
	var x := int(round(WorldGenerator.river_center(z, w.gen.seed, river, 0)))
	for k in 40:
		var cx := x + side * k
		if w.water_surface(cx, z) < 0:
			var y := w.surface_block_y(cx, z)
			return Vector3i(cx, y, z) if y >= 0 else Vector3i(-1, -1, -1)
	return Vector3i(-1, -1, -1)


static func _waterwheel(t, a: GameAuthority, w: VoxelWorld) -> void:
	t._clear_inv()
	a.give(1, Mills.WATER_ITEM, 1)
	t._select(Mills.WATER_ITEM)
	var r := {}
	var why := ""
	for z in range(180, 420, 7):
		for side in [1, -1]:
			var b := _bank(w, z, side)
			if b.y < 0:
				continue
			t._stand(Vector3(b.x + 0.5 + side * 2.0, b.y + 1, b.z + 0.5))
			r = a.request_place(1, "", t._top_target(b))
			if bool(r.get("ok", false)):
				break
			why = str(r.get("reason", ""))
		if bool(r.get("ok", false)):
			break
	t.check(bool(r.get("ok", false)), "a waterwheel mill is set on a river bank, its wheel in the current (last refusal: %s)" % why)
	if not bool(r.get("ok", false)):
		return
	var id := int(r["id"])
	var e := a.entities.get_entity(id)
	var col: Array = e["col"]
	var s := WaterPower.sample(w, int(col[0]), int(col[1]))
	t.check(str(e["kind"]) == "water" and str(e["wheel"]) == "undershot" and s["kind"] == "running", "the wheel hangs in running water, undershot")
	var hub: Vector3 = e["hub"]
	t.check(hub.y > float(int(s["surface_y"]) + 1) and absf(hub.x - (float(col[0]) + 0.5)) < 0.01, "the wheel's hub stands over the water column, above the surface")
	t.check(float(e["w"]) > float(Mills.cfg()["min_w"]), "the current turns the wheel (%s)" % Units.power(float(e["w"])))
	# Frame cost (Block, 2026-12-21): reading the power is the only real
	# work a mill does, at most once per sample_h for each mill in reach.
	var t0 := Time.get_ticks_usec()
	for k in 20:
		Mills.power_at(a, e, a.clock.hours)
	var us := float(Time.get_ticks_usec() - t0) / 20.0
	t.check(us < 2000.0, "reading a waterwheel's power costs little (%.0f us)" % us)
	print("  mills: a waterwheel's power read takes %.0f us" % us)
	# A second mill right beside it is refused.
	a.give(1, Mills.WATER_ITEM, 1)
	t._select(Mills.WATER_ITEM)
	var p: Vector3 = e["pos"]
	var r2 := a.request_place(1, "", t._top_target(Vector3i(floori(p.x), floori(p.y) - 1, floori(p.z) + 1)))
	t.check(not bool(r2.get("ok", true)), "a second mill can't stand right beside the first")
	# Catch-up: grain left while nobody watched grinds over the hours missed.
	t._clear_inv()
	a.give(1, "barley_grain", 64)
	t._select("barley_grain")
	a.request_place(1, "", {"kind": "entity", "id": id})
	t.check(Mills.loaded(e) == 64, "barley pours into the waterwheel mill's hopper")
	var expect := Mills.per_hour("barley_grain", float(e["w"])) * 1.0
	Mills.step(a, id, e, 1.0)
	var flour := 0
	for d in e["done"]:
		flour += int(d["count"])
	t.check(flour > 0 and absi(flour - mini(64, int(expect))) <= 2, "an hour at the wheel's power grinds what it should (%d, expected about %.0f)" % [flour, expect])
	Gathering.cure_entity(a, id, e, 50.0)
	var flour2 := 0
	for d in e["done"]:
		flour2 += int(d["count"])
	t.check(flour2 == 64 and Mills.loaded(e) == 0 and (e["load"] as Dictionary).is_empty(), "the curing pass catches a mill up: the whole hopper ground (%d)" % flour2)
	var lines := Mills.describe(e)
	t.check(lines[0].begins_with("Waterwheel mill") and lines[1].begins_with("turning"), "the target box says the wheel is turning (%s)" % " / ".join(lines))
	# Hold E: the flour, then the mill.
	r = TakeUp.route(a, 1, {"kind": "entity", "id": id})
	t.check(a.entities.get_entity(id).is_empty() and a.count_item(1, "grain_flour") == 64 and a.count_item(1, Mills.WATER_ITEM) == 1,
		"hold E takes the flour and the mill up in one go")


static func _views(t) -> void:
	MillViews.prewarm()
	for key in ["water.house", "water.wheel", "water.shaft", "wind.trestle", "wind.buck", "wind.sails"]:
		var m := MillViews.part_mesh(key)
		t.check(m != null and m.get_surface_count() == 1, "the mill part %s is one voxel mesh" % key)
	var shared_sails := MillViews.part_mesh("wind.sails")
	t.check(shared_sails != null and is_same(MillViews.part_mesh("wind.sails"), shared_sails), "mill parts are built once and shared")
	var mv := MillViews.new()
	var we := {"id": 9001, "type": "mill", "kind": "wind", "pos": Vector3(0, 10, 0), "yaw": 0.3, "w": 800.0}
	var root := Node3D.new()
	root.position = we["pos"]
	mv.build(we, root)
	var sails: Node3D = root.get_node("buck/sails")
	var mi: MeshInstance3D = sails.get_child(0)
	t.check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "turning sails cast no shadow")
	# The graphics card turns them from their speed (SpinParts): nothing moves the node.
	var st: Dictionary = mv._mills[9001]["spin"]
	mv.process(0.5, null, Vector3.ZERO, false)
	t.check(not is_equal_approx(SpinParts.angle(st, SpinParts.now() + 0.5), SpinParts.angle(st))
		and (mi.get_instance_shader_parameter("spin") as Vector4).w > 0.0, "turning sails turn, at the speed sent to the graphics card")
	we["w"] = 0.0
	t.check(mv.update(we), "a power change keeps the node and only changes the speed")
	mv.process(0.5, null, Vector3.ZERO, false)
	t.check(is_equal_approx(SpinParts.angle(st, SpinParts.now() + 0.5), SpinParts.angle(st))
		and is_zero_approx((mi.get_instance_shader_parameter("spin") as Vector4).w), "becalmed sails stand still")
	var ww := {"id": 9002, "type": "mill", "kind": "water", "pos": Vector3(4.5, 10, 4.5), "yaw": 0.0, "w": 40.0,
		"hub": Vector3(4.5, 10.7, 5.5), "spin": -1}
	var root2 := Node3D.new()
	root2.position = ww["pos"]
	mv.build(ww, root2)
	var wheel: Node3D = root2.get_node("frame/wheel")
	t.check(wheel.position.is_equal_approx(Vector3(0, 0.7, 1.0)), "the wheel hangs a block out from the house, over the water")
	root.free()
	root2.free()
