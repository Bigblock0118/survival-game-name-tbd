extends RefCounted
## Smoke checks for the big water mill (automation step 3, slice 2; Block's
## bronze landmark and questions 1474 (b) and 101914, 2026-12-28;
## docs/design/water-mill.md): the recipes and items; the overshot wheel
## refused with no dam and set down below a full dam's spill, its wheelhouse
## beside it and its flume to the spill; its power from the dam's stream and
## the wheel's fall, nothing once the pool stops spilling; a shaft laid from
## the wheelhouse taking its power to a powered winch beside a hoist, which
## winds the hook up on the lever and lets it down on a pull of the rope; and
## the drawn parts. The dam is a pool written into the authority for the
## test (smoke_dams builds real ones), taken out again. Found by itself.

const DAM_ID := 99901
const B := preload("res://tests/smoke_build_sites.gd")
const BM := preload("res://tests/smoke_build_machines.gd")


static func run(t) -> void:
	print("-- the big water mill: overshot wheel and powered winch (Block, 2026-12-28)")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_data(t)
	var site := _site(t, a)
	t.check(site.y >= 0, "found level ground for the wheel and its house")
	if site.y >= 0:
		_mill(t, a, site)
		_built(t, a, site)
		_flipped(t, a, site)
	_views(t)
	a.dams.erase(DAM_ID)
	t._clear_inv()
	t._stand(saved_pos)


static func _data(t) -> void:
	for rid in [OvershotWheels.ITEM, Winches.ITEM]:
		var r := GameData.recipe(rid)
		t.check(not r.is_empty() and str(r.get("output", "")) == rid and not GameData.item(rid).is_empty(), "%s is an item with a recipe" % rid)
	var ov := GameData.recipe(OvershotWheels.ITEM)
	var cop := Quality.make_stack("copper_cake")
	var bro := Quality.make_stack("copper_cake")
	for p in bro.get("state", {}).get("parts", []):
		p["material"] = "bronze"
	t.check(not Crafting.metal_ok(ov, cop) and Crafting.metal_ok(ov, bro), "the overshot wheel takes bronze, not copper (Block's bronze landmark)")
	t.check(Mills.is_mill_item(OvershotWheels.ITEM) and Machines.is_machine_item(Winches.ITEM), "the wheel is a mill and the winch a powered machine")
	t.check(absf(OvershotWheels.need_head_m() - 4.65) < 0.01 and is_equal_approx(OvershotWheels.fall_m(), 4.0),
		"the pool must stand over the wheel's top and flume (%.2f m); the wheel's own 4 m fall counts" % OvershotWheels.need_head_m())


## A ground block with five level grass blocks along x and three along +z
## or -z from the middle one (the wheel's column), none of it near things.
static func _site(t, a: GameAuthority) -> Vector3i:
	var w: VoxelWorld = t.world
	for z in range(360, 520):
		for x in range(600, 700):
			var y := w.surface_block_y(x, z)
			var ok := true
			for dx in range(-2, 4):   # the wheel along x, and the spill's column three out at +x
				if w.surface_block_y(x + dx, z) != y or w.get_block(x + dx, y, z) != VoxelDefs.GRASS:
					ok = false
					break
			if not ok:
				continue
			for dz in [1, 2, 3, 4]:
				if w.surface_block_y(x, z + dz) != y or w.get_block(x, y, z + dz) != VoxelDefs.GRASS \
						or w.surface_block_y(x + 1, z + dz) != y:
					ok = false
					break
			if not ok:
				continue
			var clear := true
			for box in t.entities.colliders_near(Vector3(x + 0.5, y + 1, z + 2.5)):
				if (box as AABB).grow(5.0).has_point(Vector3(x + 0.5, y + 1, z + 2.5)):
					clear = false
			if clear and PlacedThings.is_free(a, Vector3(x + 0.5, y + 1, z + 2.5), 8.0) and a.entities.near(Vector3(x + 0.5, y + 1, z + 2.5), 8.0, Mills.TYPE).is_empty():
				return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)


static func _mill(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var g := float(site.y + 1)
	var made := []
	t._stand(Vector3(site.x + 0.5, g, site.z + 3.5))
	a.give(1, OvershotWheels.ITEM, 1)
	t._select(OvershotWheels.ITEM)
	var r0 := a.request_place(1, "", t._top_target(site))
	t.check(not bool(r0.get("ok", true)) and str(r0.get("reason", "")).contains("spill"), "with no dam spilling the wheel is refused (%s)" % r0.get("reason", ""))
	# A pool whose surface stands too low over the ground is refused too.
	var sp := Vector2i(site.x + 3, site.z)
	a.dams[DAM_ID] = {"seed": sp, "base": site.y, "level": site.y + 2, "cols": {}, "spill": [sp], "q": 0.3, "due": INF}
	var r1 := a.request_place(1, "", t._top_target(site))
	t.check(not bool(r1.get("ok", true)) and str(r1.get("reason", "")).contains("too low"), "a pool too low over the ground is refused (%s)" % r1.get("reason", ""))
	a.dams[DAM_ID]["level"] = site.y + 5   # its surface 5 m over the wheel's foot
	var r := a.request_place(1, "", t._top_target(site))
	t.check(bool(r.get("ok", false)) and str(r.get("kind", "")) == OvershotWheels.KIND, "the wheel is set below the dam's spill (%s)" % r.get("reason", ""))
	if not bool(r.get("ok", false)):
		return
	var id := int(r["id"])
	made.append(id)
	var e := a.entities.get_entity(id)
	var out := Vector2i(int(e["out"][0]), int(e["out"][1]))
	t.check(Vector2i(int(e["f"][0]), int(e["f"][1])) == Vector2i(1, 0) and out == Vector2i(0, 1),
		"it faces the spill, its house on its right as you face the dam (f %s, out %s)" % [str(e["f"]), str(e["out"])])
	t.check((e["pos"] as Vector3).is_equal_approx(Vector3(site.x + 0.5, g, site.z + 3.5)) and int(e["flume"][0]) == 3,
		"the wheelhouse stands three blocks out, the drive's cell at its far end")
	t.check(DriveTrain.ports(e) == [out], "the drive leaves only from the wheelhouse's far wall")
	var expect := 1000.0 * 9.81 * 0.3 * float(OvershotWheels.cfg()["share"]) * 4.0 * float(WaterPower.cfg()["overshot_eff"])
	t.check(absf(float(e["w"]) - expect) < 1.0, "it turns on the dam's stream falling the wheel's height (%s, expected %s)" % [Units.power(float(e["w"])), Units.power(expect)])
	t.check(Mills.describe(e)[0] == "Overshot waterwheel" and Mills.describe(e)[1].begins_with("turning"), "the target box names it and says it turns")
	a.give(1, "barley_grain", 4)
	t._select("barley_grain")
	var rg := a.request_place(1, "", {"kind": "entity", "id": id})
	t.check(not bool(rg.get("ok", true)) and Mills.loaded(e) == 0, "it takes no grain: it has no millstones")
	# The pool stops spilling (drained, broken): no power.
	a.dams[DAM_ID]["spill"] = []
	Mills.refresh_power(a, e, true)
	t.check(is_zero_approx(float(e["w"])), "with the dam no longer spilling it stands still")
	a.dams[DAM_ID]["spill"] = [sp]
	Mills.refresh_power(a, e, true)
	# A shaft from the wheelhouse, then a winch beside a hoist at its end.
	var p: Vector3 = e["pos"]
	var sc := Vector3i(floori(p.x) + out.x, site.y, floori(p.z) + out.y)
	t._clear_inv()
	a.give(1, "bronze_shaft", 1)
	t._select("bronze_shaft")
	t._stand(Vector3(sc.x + 1.5, g, sc.z + 0.5))
	var rs := a.request_place(1, "", t._top_target(sc))
	t.check(bool(rs.get("ok", false)), "a shaft is laid on from the wheelhouse's far wall (%s)" % rs.get("reason", ""))
	if bool(rs.get("ok", false)):
		made.append(int(rs["id"]))
	var wc := sc + Vector3i(out.x, 0, out.y)
	var hoist := {"type": Hoists.TYPE, "pos": Vector3(wc.x + 1.5, g + 3.0, wc.z + 0.5), "bottom": g, "hook": g,
		"blocks": [Quality.make_stack(Hoists.ITEM)], "rope": Quality.make_stack(Hoists.ROPE), "goods": [Quality.make_stack("plank", 4)], "by": 1}
	var hid := a.entities.add(hoist, true)
	made.append(hid)
	var h := a.entities.get_entity(hid)
	a.give(1, Winches.ITEM, 1)
	t._select(Winches.ITEM)
	var rw := a.request_place(1, "", t._top_target(wc))
	t.check(bool(rw.get("ok", false)), "a powered winch is set beside the hoist at the shaft's end (%s)" % rw.get("reason", ""))
	if not bool(rw.get("ok", false)):
		_clear(a, made)
		return
	var wid := int(rw["id"])
	made.append(wid)
	var we := a.entities.get_entity(wid)
	t.check(int(we.get("hoist", 0)) == hid and Winches.winch_for(a, h) == wid, "it works that hoist")
	var shaft := a.entities.get_entity(int(rs.get("id", 0)))
	if not shaft.is_empty():
		var stack: Dictionary = shaft["stack"]
		stack["item"] = "line_shaft"
		a.drive_nets.clear()
		var wood_net := DriveTrain.net_for(a, wid)
		t.check(not (wood_net.get("sources", []) as Array).has(id), "the overshot wheel does not feed a wooden shaft")
		t.check(is_zero_approx(float(wood_net.get("eta", {}).get(wid, -1.0))), "the winch refuses a wooden drive")
		stack["item"] = "bronze_shaft"
		a.drive_nets.clear()
	var net := DriveTrain.net_for(a, wid)
	t.check(not net.is_empty() and (net["sources"] as Array).has(id) and (net["consumers"] as Array).has(wid), "the wheel drives the winch down the shaft")
	t.check(Machines.demand(we) == [0.0, 0.0], "it asks nothing of the drive while it holds the hook")
	var rl := a.request_interact(1, {"kind": "entity", "id": wid})
	t.check(bool(rl.get("ok", false)) and str(we.get("call", "")) == "up", "E throws the lever: from the bottom the hook is called up (%s)" % rl.get("reason", ""))
	Machines.step(a, wid, we, 0.0005)
	var mid := float(h["hook"])
	t.check(mid > g + 0.01 and mid < Hoists.top_of(h) and float(we["w"]) > 0.0, "the drum winds it up on the wheel's power (%.2f m in 2 s, %s)" % [mid - g, Units.power(float(we["w"]))])
	Machines.step(a, wid, we, 0.05)
	t.check(Hoists.at_top(h) and str(we["call"]) == "", "it stops at the pulley")
	# The pull cord at the bottom: a pull on the rope sends it back down.
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var rc := Hoists.pull(a, 1, hid, h, "", 0.0)
	t.check(bool(rc.get("ok", false)) and str(we.get("call", "")) == "down" and Hoists.at_top(h), "a pull on the rope tugs the winch's cord instead of hauling")
	Machines.step(a, wid, we, 0.1)
	t.check(Hoists.at_bottom(h) and str(we["call"]) == "", "its brake lets the hook down to the bottom")
	# Too heavy for it: refused.
	h["goods"] = [Quality.make_stack("plank", 1)]
	(h["goods"][0] as Dictionary)["count"] = 1
	var heavy := float(Winches.cfg()["lift_kg"]) + 50.0
	h["goods"].append({"item": "granite_rubble", "count": int(ceil(heavy / maxf(0.1, float(GameData.item("granite_rubble").get("weight", 1.0)))))})
	var rh := Winches.lever(a, 1, wid, we)
	t.check(not bool(rh.get("ok", true)) and str(we.get("call", "")) == "", "a load past what it lifts is refused (%s)" % rh.get("reason", ""))
	# Hold E takes the winch and the wheel back up.
	t._clear_inv()
	var tw := TakeUp.route(a, 1, {"kind": "entity", "id": wid})
	t.check(a.entities.get_entity(wid).is_empty() and a.count_item(1, Winches.ITEM) == 1, "hold E takes the winch up whole (%s)" % tw.get("reason", ""))
	var tk := TakeUp.route(a, 1, {"kind": "entity", "id": id})
	t.check(a.entities.get_entity(id).is_empty() and a.count_item(1, OvershotWheels.ITEM) == 1, "and the wheel with its house (%s)" % tk.get("reason", ""))
	t._clear_inv()
	_clear(a, made)


## Both go up piece by piece where they will stand (Block chose that the water
## mill waits for it, 2026-12-28; BuildSites, data/hand_moves/water_mill.json):
## the wheel's outline at its own foot below the spill, finished into the same
## wheel set down by hand; the winch beside the hoist.
static func _built(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var g := float(site.y + 1)
	var made := []
	var skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	a.players[1]["skills"] = {}
	var sp := Vector2i(site.x + 3, site.z)
	a.dams[DAM_ID] = {"seed": sp, "base": site.y, "level": site.y + 5, "cols": {}, "spill": [sp], "q": 0.3, "due": INF}
	t._stand(Vector3(site.x + 0.5, g, site.z + 3.5))
	a.players[1][BuildSites.PLAN] = OvershotWheels.ITEM
	BM._stock(a, OvershotWheels.ITEM)
	t.tick(1000)
	var at := BuildSites.spot(a, 1, OvershotWheels.ITEM, t._top_target(site))
	t.check(bool(at["ok"]) and (at["pos"] as Vector3).is_equal_approx(Vector3(site.x + 0.5, g, site.z + 0.5)) and absf(angle_difference(float(at["yaw"]), atan2(-1.0, 0.0))) < 0.01,
		"the wheel's outline stands at its own foot below the spill, facing the dam (%s)" % str(at))
	var r := a.request_place(1, "", t._top_target(site))
	t.check(str(r.get("action", "")) == "site", "the wheel is started where its outline stood (%s)" % str(r))
	if str(r.get("action", "")) != "site":
		a.players[1]["skills"] = skills
		return
	var done := B._through(t, a, OvershotWheels.ITEM, int(r["id"]))
	var wheel := {}
	for e: Dictionary in a.entities.entities.values():
		if OvershotWheels.is_overshot(e):
			wheel = e
	t.check(done.get("completed", false) and not wheel.is_empty() and (wheel["at"] as Vector3).is_equal_approx(Vector3(site.x + 0.5, g, site.z + 0.5))
		and (wheel["pos"] as Vector3).is_equal_approx(Vector3(site.x + 0.5, g, site.z + 3.5)), "finished, the wheel stands in its pit with its house beside it, as if set down by hand")
	if wheel.is_empty():
		a.players[1]["skills"] = skills
		return
	made.append(int(wheel["id"]))
	# The winch beside a hoist, at the end of a shaft from the wheelhouse.
	var wc := Vector3i(site.x, site.y, site.z + 5)
	var hoist := {"type": Hoists.TYPE, "pos": Vector3(wc.x + 1.5, g + 3.0, wc.z + 0.5), "bottom": g, "hook": g,
		"blocks": [Quality.make_stack(Hoists.ITEM)], "rope": Quality.make_stack(Hoists.ROPE), "goods": [], "by": 1}
	made.append(a.entities.add(hoist, true))
	t._clear_inv()
	t._stand(Vector3(wc.x - 1.5, g, wc.z + 0.5))
	a.players[1][BuildSites.PLAN] = Winches.ITEM
	BM._stock(a, Winches.ITEM)
	t.tick(1000)
	var rw := a.request_place(1, "", t._top_target(wc))
	t.check(str(rw.get("action", "")) == "site", "the winch is started beside the hoist (%s)" % str(rw))
	if str(rw.get("action", "")) == "site":
		B._through(t, a, Winches.ITEM, int(rw["id"]))
		var w := {}
		for e: Dictionary in a.entities.entities.values():
			if Winches.is_winch(e):
				w = e
		t.check(not w.is_empty() and int(w.get("hoist", 0)) == int(made[1]), "finished, it works that hoist")
		if not w.is_empty():
			made.append(int(w["id"]))
	a.players[1]["skills"] = skills
	t._clear_inv()
	_clear(a, made)


## The house on the wheel's left, picked with C (Block on question 1311:
## "It should be switchable"): the dam's spill three blocks the other way,
## so the left-hand house stands on the same level ground; the outline and
## the parts are the plain ones mirrored, and the finished wheel says so.
static func _flipped(t, a: GameAuthority, site: Vector3i) -> void:
	var rid := OvershotWheels.ITEM
	var plain := BuildParts.craft(rid)
	var flip := BuildParts.craft(rid + BuildParts.FLIPPED)
	var m0 := BuildParts.marks(rid, 0)
	var f0 := BuildParts.marks(rid + BuildParts.FLIPPED, 0)
	t.check(m0.size() == f0.size() and f0[1].is_equal_approx(Vector3(-m0[1].x, m0[1].y, m0[1].z))
		and is_equal_approx(float(flip["site"]["size"][0]), -float(plain["site"]["size"][3])),
		"the left-hand layout is the plain one mirrored across the wheel")
	t.check((HandMoves.craft(rid)["site"]["size"] as Array)[0] == plain["site"]["size"][0], "and the plain one is left as written")
	t._clear_inv()
	var g := float(site.y + 1)
	var made := []
	var skills: Dictionary = a.players[1].get("skills", {}).duplicate(true)
	a.players[1]["skills"] = {}
	var sp := Vector2i(site.x - 3, site.z)
	a.dams[DAM_ID] = {"seed": sp, "base": site.y, "level": site.y + 5, "cols": {}, "spill": [sp], "q": 0.3, "due": INF}
	t._stand(Vector3(site.x + 0.5, g, site.z + 3.5))
	a.players[1][BuildSites.PLAN] = rid
	BM._stock(a, rid)
	t.tick(1000)
	t.check(BuildFlip.ways(a, 1, "copper_cake").size() == 2 and BuildFlip.words(a, 1, "copper_cake", true) == "house on the left"
		and CKeyHints.text("copper_cake", {"flip": BuildFlip.words(a, 1, "copper_cake", false)}) == "house on the right",
		"C turns the wheel's house to either side, and its line says which")
	var aim: Dictionary = t._top_target(site)
	aim["flip"] = true
	var at := BuildSites.spot(a, 1, rid, aim)
	t.check(bool(at["ok"]) and str(at["layout"]) == rid + BuildParts.FLIPPED and absf(angle_difference(float(at["yaw"]), atan2(1.0, 0.0))) < 0.01,
		"with the house on the left the outline is the mirrored one, still facing the dam (%s)" % str(at))
	var r := a.request_place(1, "", aim)
	t.check(str(r.get("action", "")) == "site" and str(a.entities.get_entity(int(r.get("id", -1))).get("layout", "")) == rid + BuildParts.FLIPPED,
		"it is started the other way round (%s)" % str(r))
	if str(r.get("action", "")) == "site":
		var done := B._through(t, a, rid, int(r["id"]))
		var wheel := {}
		for e: Dictionary in a.entities.entities.values():
			if OvershotWheels.is_overshot(e):
				wheel = e
		t.check(done.get("completed", false) and not wheel.is_empty() and bool(wheel.get("mirror", false))
			and (wheel["pos"] as Vector3).is_equal_approx(Vector3(site.x + 0.5, g, site.z + 3.5)) and wheel["out"] == [0, 1],
			"finished, its house stands on the wheel's left as you face the dam (%s)" % str(wheel.get("pos", "")))
		if not wheel.is_empty():
			made.append(int(wheel["id"]))
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	var a_keys := BuildPieces.pieces(views, rid).keys()
	var b_keys := BuildPieces.pieces(views, rid + BuildParts.FLIPPED).keys()
	a_keys.sort()
	b_keys.sort()
	t.check(a_keys == b_keys, "the mirrored wheel is cut into the same pieces (%d)" % b_keys.size())
	views.free()
	ents.free()
	a.players[1]["skills"] = skills
	a.players[1].erase(BuildSites.PLAN)
	t._clear_inv()
	_clear(a, made)


static func _clear(a: GameAuthority, ids: Array) -> void:
	for id in ids:
		if int(id) >= 0 and not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))


static func _views(t) -> void:
	MillViews.prewarm()
	for key in ["overshot.wheel", "overshot.house", "overshot.flume", "overshot.leg", "overshot.gate"]:
		var mm := MillViews.part_mesh(key)
		t.check(mm != null and mm.get_surface_count() == 1, "the overshot wheel part %s is one voxel mesh" % key)
	DriveViews.prewarm()
	for key in ["winch.frame", "winch.drum"]:
		var dm := DriveViews.part_mesh(key)
		t.check(dm != null and dm.get_surface_count() == 1, "the winch part %s is one voxel mesh" % key)
	var e := {"id": 9401, "type": Mills.TYPE, "kind": OvershotWheels.KIND, "pos": Vector3(3.5, 10, 0.5), "at": Vector3(0.5, 10, 0.5),
		"hub": Vector3(0.5, 12.3, 0.5), "f": [0, -1], "out": [-1, 0], "mirror": true, "flume": [6, 15.0], "legs": [0.0, 0.5, 1.0],
		"yaw": 0.0, "w": 3000.0, "stack": Quality.make_stack(OvershotWheels.ITEM)}
	var mv := MillViews.new()
	var root := Node3D.new()
	mv.build(e, root)
	var frame := root.get_node_or_null("frame") as Node3D
	t.check(frame != null and frame.scale.x < 0.0 and frame.get_child_count() == 1 + 1 + 3 + 3 + 1,
		"the wheel, house, three flume lengths on their legs and the gate are drawn, mirrored for a house on the left (%d)" % (frame.get_child_count() if frame != null else -1))
	t.check(MillViews.rate_of(e) > 0.0 and MillViews.rate_of(e) < MillViews.rate_of({"kind": "water", "w": 3000.0}), "the big wheel turns slower than a small one at the same power")
	root.free()
