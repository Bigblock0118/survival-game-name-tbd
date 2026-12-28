extends RefCounted
## Smoke checks for automation step 2's drive parts (asked for by Block,
## 2026-12-28; questions 100805 (a) and 100806 (a), and 1525 (c) for the
## leather belt; docs/roadmap/automation.md, docs/design/drive-parts.md):
## the recipes and items; a crown gear beside a mill's shaft, upright shafts
## stood on it and a crown gear on top carrying the drive up; a flywheel
## running its network on the mill's power over the last few minutes; a
## full-bin trip throwing itself out when the store on its board fills and
## back in when it has room; a leather belt losing less than a rope; a
## treadwheel stepped into, turning a stamp mill, stepped out of and taken
## up; and the drawn parts. Found by itself.


static func run(t) -> void:
	print("-- Drive parts: crown gears, upright shafts, flywheel, full-bin trip, leather belt, treadwheel (Block, 2026-12-28)")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_data(t)
	var site: Vector3i = t._find_flat_site(600, 380)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the drive parts")
	if site != Vector3i(-1, -1, -1):
		_upright(t, a, site)
		_flywheel(t, a, site)
		_trip(t, a, site)
		_leather(t, a, site)
		_treadwheel(t, a, site)
	_views(t)
	t._clear_inv()
	t._stand(saved_pos)


static func _data(t) -> void:
	for rid in ["upright_shaft", "crown_gear", "flywheel", "bin_trip", "treadwheel", "leather_drive_belt"]:
		var r := GameData.recipe(rid)
		t.check(not r.is_empty() and str(r.get("output", "")) == rid and not GameData.item(rid).is_empty(), "%s is an item with a recipe" % rid)
	for rid in ["upright_shaft", "crown_gear", "flywheel", "bin_trip", "treadwheel"]:
		var r := GameData.recipe(rid)
		if r.is_empty():
			continue
		# Wooden drive parts like the shafts and gear boxes: stone tools (question 1524).
		t.check(Crafting.tool_ok(Crafting.stages(r)[0], "hafted_stone_adze"), "%s: hewn with a stone adze" % rid)
	for rid in ["upright_shaft", "crown_gear", "flywheel", "bin_trip"]:
		t.check(DriveTrain.is_drive_item(rid) and DriveTrain.kind_of_item(rid) == DriveParts.ITEMS[rid], "%s is a drive piece of its own kind" % rid)
	t.check(Treadwheels.is_tread_item("treadwheel") and not DriveTrain.is_drive_item("treadwheel") and Systems.owns(Treadwheels.TYPE),
		"the treadwheel is its own registered system")
	t.check(DriveTrain.is_belt_item("leather_drive_belt") and DriveTrain.is_belt_item("rope"), "a leather drive belt goes on pulleys like rope")
	t.check(DriveTrain.NODE_TYPES.has(Treadwheels.TYPE), "a treadwheel takes part in the drive networks")
	t.check(is_equal_approx(DriveParts.smooth_h(5), DriveParts.smooth_h(int(DriveParts.cfg()["max_flywheels"])))
		and DriveParts.smooth_h(2) > DriveParts.smooth_h(1), "each flywheel lengthens the lull it carries, up to a few")


static func _clear(a: GameAuthority, ids: Array) -> void:
	for id in ids:
		if not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))


static func _mill(a: GameAuthority, site: Vector3i) -> int:
	var mill := {"type": Mills.TYPE, "kind": "wind", "pos": Vector3(site.x + 0.5, site.y + 1, site.z + 0.5), "yaw": 0.0, "load": {}, "work": 0.0,
		"done": [], "w": 0.0, "w_h": -INF, "stack": Quality.make_stack(Mills.WIND_ITEM)}
	return a.entities.add(mill)


static func _place(t, a: GameAuthority, item: String, target: Dictionary) -> Dictionary:
	t._select(item)
	return a.request_place(1, "", target)


## A shaft from a mill into a crown gear, two upright shafts stood on it and
## a crown gear on top: the top gear is in the mill's drive, and a level
## shaft beside it too.
static func _upright(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var made := [_mill(a, site)]
	t._stand(Vector3(site.x + 2.5, y + 1, site.z + 2.5))
	a.give(1, "line_shaft", 2)
	a.give(1, "crown_gear", 2)
	a.give(1, "upright_shaft", 2)
	var s := _place(t, a, "line_shaft", t._top_target(Vector3i(site.x + 1, y, site.z)))
	made.append(int(s.get("id", -1)))
	var g := _place(t, a, "crown_gear", t._top_target(Vector3i(site.x + 2, y, site.z)))
	t.check(bool(g.get("ok", false)) and bool(g.get("linked", false)), "a crown gear at the end of the shaft joins the mill's drive (%s)" % g.get("reason", ""))
	if not bool(g.get("ok", false)):
		_clear(a, made)
		return
	made.append(int(g["id"]))
	var ge := a.entities.get_entity(int(g["id"]))
	t.check(not ge.has("axis") and DriveParts.vports(ge) == [1, -1] and DriveParts.level_ports(ge).size() == 4, "a crown gear has no axis: four level sides, up and down")
	var bad := _place(t, a, "line_shaft", {"kind": "entity", "id": int(g["id"])})
	t.check(not bool(bad.get("ok", true)), "a level shaft can't be stood on a crown gear")
	var u1 := _place(t, a, "upright_shaft", {"kind": "entity", "id": int(g["id"])})
	t.check(bool(u1.get("ok", false)), "an upright shaft stands on the crown gear (%s)" % u1.get("reason", ""))
	if not bool(u1.get("ok", false)):
		_clear(a, made)
		return
	made.append(int(u1["id"]))
	var u1e := a.entities.get_entity(int(u1["id"]))
	t.check(DriveTrain.cell_of(u1e) == DriveTrain.cell_of(ge) + Vector3i(0, 1, 0) and is_equal_approx((u1e["pos"] as Vector3).y, (ge["pos"] as Vector3).y + 1.0),
		"it stands a block above the gear")
	t.check(DriveTrain.ports(u1e).is_empty(), "an upright shaft has no level sides")
	var u2 := _place(t, a, "upright_shaft", {"kind": "entity", "id": int(u1["id"])})
	made.append(int(u2.get("id", -1)))
	var g2 := _place(t, a, "crown_gear", {"kind": "entity", "id": int(u2.get("id", -1))})
	t.check(bool(u2.get("ok", false)) and bool(g2.get("ok", false)), "another upright shaft and a crown gear stack on top")
	if not bool(g2.get("ok", false)):
		_clear(a, made)
		return
	made.append(int(g2["id"]))
	var top := a.entities.get_entity(int(g2["id"]))
	var net := DriveTrain.net_for(a, int(g2["id"]))
	t.check(not net.is_empty() and net["sources"] == [made[0]] and int(net["pieces"]) == 5,
		"the crown gear three blocks up turns with the mill: one network of five pieces")
	# A level shaft beside the top gear (on a floor up there) takes the drive off.
	var tc := DriveTrain.cell_of(top)
	var upper := {"type": DriveTrain.TYPE, "kind": "shaft", "axis": "x", "pos": Vector3(tc.x + 1.5, (top["pos"] as Vector3).y, tc.z + 0.5), "stack": Quality.make_stack("line_shaft")}
	var uid := int(a.entities.add(upper, true))
	made.append(uid)
	var un := DriveTrain.net_for(a, uid)
	t.check(not un.is_empty() and un["sources"] == [made[0]], "a level shaft beside the top crown gear is in the mill's drive")
	var lines := DriveTrain.describe(a, u1e)
	t.check(lines[0] == "Upright shaft", "the target box names the upright shaft")
	# Taking an upright shaft out parts the run.
	a.entities.remove(int(u1["id"]))
	t.check((DriveTrain.net_for(a, uid).get("sources", []) as Array).is_empty(), "with the lower upright shaft gone the top is out of the drive")
	_clear(a, made)


## A flywheel in a run: the stamp mill runs on the mill's power over the
## last few minutes, so a lull doesn't stop it.
static func _flywheel(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var mid := _mill(a, site)
	var made := [mid]
	t._stand(Vector3(site.x + 2.5, y + 1, site.z + 2.5))
	a.give(1, "flywheel", 1)
	a.give(1, "line_shaft", 1)
	a.give(1, "stamp_mill", 1)
	var f := _place(t, a, "flywheel", t._top_target(Vector3i(site.x + 1, y, site.z)))
	t.check(bool(f.get("ok", false)) and bool(f.get("linked", false)), "a flywheel lies beside the mill like a shaft, joined (%s)" % f.get("reason", ""))
	made.append(int(f.get("id", -1)))
	var s := _place(t, a, "line_shaft", t._top_target(Vector3i(site.x + 2, y, site.z)))
	made.append(int(s.get("id", -1)))
	var m := _place(t, a, "stamp_mill", t._top_target(Vector3i(site.x + 3, y, site.z)))
	made.append(int(m.get("id", -1)))
	t.check(bool(m.get("ok", false)) and bool(m.get("linked", false)), "a stamp mill past the flywheel is in gear")
	if not bool(m.get("ok", false)) or not bool(f.get("ok", false)):
		_clear(a, made)
		return
	var net := DriveTrain.net_for(a, int(m["id"]))
	t.check(net.get("flys", []) == [int(f["id"])], "the network knows its flywheel")
	var mill := a.entities.get_entity(mid)
	var n := int(DriveParts.cfg()["smooth_samples"])
	var win := DriveParts.smooth_h(1)
	# Look back over the past days for the deepest lull of the wind (the
	# tests' air is still unless the climate runs).
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	var now := a.clock.hours
	var best_t := now
	var best_gap := -INF
	var h := now - 240.0
	while h < now:
		var raw := Mills.power_at(a, mill, h)
		var sm := DriveParts.smoothed_w(a, [mid], 1, h)
		if sm - raw > best_gap:
			best_gap = sm - raw
			best_t = h
		h += 0.05
	var mean := 0.0
	for i in n:
		mean += Mills.power_at(a, mill, best_t - win * (float(i) + 0.5) / float(n))
	mean /= float(n)
	var through := DriveTrain.power_at(a, net, best_t)
	var raw_at := Mills.power_at(a, mill, best_t)
	t.check(is_equal_approx(through, mean), "with a flywheel the drive gets the mill's mean over the last %s h (%.0f W)" % [str(snappedf(win, 0.01)), through])
	print("  flywheel: deepest lull in 10 days %.0f W from the wind, %.0f W through the flywheel" % [raw_at, through])
	t.check(best_gap > 0.0 and through > raw_at, "in a lull the flywheel gives more than the wind does at that moment")
	# Without the flywheel the drive goes by the wind at each moment.
	a.entities.remove(int(f["id"]))
	var sh := {"type": DriveTrain.TYPE, "kind": "shaft", "axis": "x", "pos": Vector3(site.x + 1.5, y + 1, site.z + 0.5), "stack": Quality.make_stack("line_shaft")}
	made.append(int(a.entities.add(sh, true)))
	var plain := DriveTrain.net_for(a, int(m["id"]))
	t.check((plain.get("flys", []) as Array).is_empty() and is_equal_approx(DriveTrain.power_at(a, plain, best_t), raw_at),
		"with a plain shaft in its place the drive follows the wind")
	Climate.set_fixed(was_fixed)
	_clear(a, made)


## A full-bin trip with a basket on its board: full, it throws the run out;
## emptied, back in.
static func _trip(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var mid := _mill(a, site)
	var made := [mid]
	t._stand(Vector3(site.x + 2.5, y + 1, site.z + 2.5))
	a.give(1, "bin_trip", 1)
	a.give(1, "line_shaft", 1)
	a.give(1, "stamp_mill", 1)
	var tr := _place(t, a, "bin_trip", t._top_target(Vector3i(site.x + 1, y, site.z)))
	t.check(bool(tr.get("ok", false)) and bool(tr.get("linked", false)), "a full-bin trip lies in the run beside the mill (%s)" % tr.get("reason", ""))
	made.append(int(tr.get("id", -1)))
	made.append(int(_place(t, a, "line_shaft", t._top_target(Vector3i(site.x + 2, y, site.z))).get("id", -1)))
	var m := _place(t, a, "stamp_mill", t._top_target(Vector3i(site.x + 3, y, site.z)))
	made.append(int(m.get("id", -1)))
	if not bool(tr.get("ok", false)) or not bool(m.get("ok", false)):
		_clear(a, made)
		return
	var tid := int(tr["id"])
	var te := a.entities.get_entity(tid)
	var bc := DriveParts.board_cell(te)
	t.check(bc == DriveTrain.cell_of(te) + Vector3i(0, 0, -1), "its board lies on the block beside it, away from the player")
	t.check(not DriveParts.step(a, tid, te, 0.1) and DriveTrain.engaged(te), "with no store on its board it stays thrown in")
	var basket := Quality.make_stack("grass_basket")
	var slots := []
	slots.resize(6)
	basket["contents"] = slots
	var sid := int(a.entities.add({"type": "storage", "pos": Vector3(bc.x + 0.5, y + 1, bc.z + 0.5), "item": basket, "by": 1}, true))
	made.append(sid)
	var st := a.entities.get_entity(sid)
	t.check(is_same(DriveParts.store_of(a, te), st), "the trip finds the basket on its board")
	var lim := Inventory.stack_limit("granite_rubble")
	var arr: Array = Storage.contents(st)
	for i in arr.size():
		arr[i] = Quality.make_stack("granite_rubble", lim)
	t.check(is_equal_approx(DriveParts.fill(st), 1.0), "a basket of full stacks is full")
	t.check(DriveParts.step(a, tid, te, 0.1) and not DriveTrain.engaged(te), "full, its weight throws the trip out")
	var net := DriveTrain.net_for(a, int(m["id"]))
	t.check(net.is_empty() or (net["sources"] as Array).is_empty(), "thrown out, the stamp mill beyond it is out of the drive")
	t.check(Array(DriveTrain.describe(a, te)).has("thrown out: the store is full, the run beyond stands"), "the target box says why it's out")
	arr[0] = null
	t.check(not DriveParts.step(a, tid, te, 0.1) and not DriveTrain.engaged(te), "one stack taken out isn't room enough to throw it back in")
	arr[1] = null
	t.check(DriveParts.step(a, tid, te, 0.1) and DriveTrain.engaged(te), "with room again the stone on the lever throws it back in")
	net = DriveTrain.net_for(a, int(m["id"]))
	t.check(not net.is_empty() and net["sources"] == [mid], "and the stamp mill is back in the mill's drive")
	_clear(a, made)


## Pulleys belted with leather lose less than with rope.
static func _leather(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var mid := _mill(a, site)
	var made := [mid]
	t._stand(Vector3(site.x + 2.5, y + 1, site.z + 2.5))
	a.give(1, "belt_pulley", 2)
	a.give(1, "stamp_mill", 1)
	a.give(1, "leather_drive_belt", 2)
	a.give(1, "rope", 2)
	var m := _place(t, a, "stamp_mill", t._top_target(Vector3i(site.x + 2, y, site.z + 2)))
	var p1 := _place(t, a, "belt_pulley", t._top_target(Vector3i(site.x + 1, y, site.z)))
	var p2 := _place(t, a, "belt_pulley", t._top_target(Vector3i(site.x + 1, y, site.z + 2)))
	made.append(int(p1.get("id", -1)))
	made.append(int(p2.get("id", -1)))
	made.append(int(m.get("id", -1)))
	if not bool(p1.get("ok", false)) or not bool(p2.get("ok", false)) or not bool(m.get("ok", false)):
		t.check(false, "two pulleys and a stamp mill are laid for the belt (%s %s %s)" % [p1.get("reason", ""), p2.get("reason", ""), m.get("reason", "")])
		_clear(a, made)
		return
	var etas := {}
	for item in ["rope", "leather_drive_belt"]:
		t._select(item)
		var before := a.count_item(1, item)
		a.request_place(1, "", {"kind": "entity", "id": int(p1["id"])})
		var r := a.request_place(1, "", {"kind": "entity", "id": int(p2["id"])})
		t.check(str(r.get("action", "")) == "belt", "a %s belts the two pulleys (%s)" % [item, r.get("reason", "")])
		var net := DriveTrain.net_for(a, int(m["id"]))
		etas[item] = float((net.get("eta", {}) as Dictionary).get(int(m["id"]), 0.0))
		if item == "leather_drive_belt":
			t.check(Array(DriveTrain.describe(a, a.entities.get_entity(int(p1["id"])))).has("belted with a leather belt"), "the target box says the belt is leather")
		var off := a.request_interact(1, {"kind": "entity", "id": int(p2["id"])})
		t.check(str(off.get("action", "")) == "take_belt" and a.count_item(1, item) == before, "E takes the %s back off whole" % item)
	var bc: Dictionary = DriveTrain.cfg()["belt"]
	var keep_ratio := (1.0 - float((bc["loss_by_item"] as Dictionary)["leather_drive_belt"])) / (1.0 - float(bc["loss"]))
	t.check(float(etas["leather_drive_belt"]) > float(etas["rope"]) and absf(float(etas["leather_drive_belt"]) / maxf(float(etas["rope"]), 1e-6) - keep_ratio) < 1e-4,
		"a leather belt passes more of the drive than rope (%.3f against %.3f)" % [float(etas["leather_drive_belt"]), float(etas["rope"])])
	_clear(a, made)


## A treadwheel set down, a shaft and a stamp mill off its axle, stepped
## into, walked, stepped out of and taken up.
static func _treadwheel(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var made := []
	t._stand(Vector3(site.x + 4.5, y + 1, site.z + 0.5))
	a.give(1, "treadwheel", 1)
	a.give(1, "line_shaft", 1)
	a.give(1, "stamp_mill", 1)
	var recovery = load("res://tests/smoke_no_free_items.gd")
	var prior: Dictionary = recovery.snapshot(a)
	var w := _place(t, a, "treadwheel", t._top_target(Vector3i(site.x + 1, y, site.z)))
	t.check(bool(w.get("ok", false)) and str(w.get("action", "")) == "set_tread", "a treadwheel stands on level ground (%s)" % w.get("reason", ""))
	if not bool(w.get("ok", false)):
		return
	var wid := int(w["id"])
	made.append(wid)
	var we := a.entities.get_entity(wid)
	t.check(str(we.get("axis", "")) == "x", "its axle points the way the player faces")
	var s := _place(t, a, "line_shaft", t._top_target(Vector3i(site.x + 2, y, site.z)))
	t.check(bool(s.get("ok", false)), "a shaft is laid at the end of its axle")
	made.append(int(s.get("id", -1)))
	var m := _place(t, a, "stamp_mill", t._top_target(Vector3i(site.x + 3, y, site.z)))
	t.check(bool(m.get("ok", false)), "a stamp mill is laid at the end of the shaft")
	made.append(int(m.get("id", -1)))
	if not bool(m.get("ok", false)):
		_clear(a, made)
		return
	var net := DriveTrain.net_for(a, int(m["id"]))
	t.check(not net.is_empty() and net["sources"] == [wid], "the treadwheel is the stamp mill's power source")
	t.check(is_zero_approx(DriveTrain.power_at(a, net, a.clock.hours)), "with nobody in it the wheel gives nothing")
	t.check(Array(DriveTrain.describe(a, a.entities.get_entity(int(s["id"])))).has("still: nobody is walking the treadwheel"), "the shaft says nobody walks the wheel")
	var r := a.request_interact(1, {"kind": "entity", "id": wid})
	t.check(str(r.get("action", "")) == "tread_in" and int(a.players[1].get("tread", -1)) == wid and r.has("position"), "E steps into the wheel")
	var c := Treadwheels.cfg()
	var expect := float(c["walk_w"]) * (1.0 if a.can_sprint(1) else float(c["tired_share"]))
	t.check(is_equal_approx(DriveTrain.power_at(a, net, a.clock.hours), expect), "walking it gives %.0f W to the drive" % expect)
	t.check(Treadwheels.activity(a, 1) >= float(Survival.cfg("activity").get("walk", 1.0)), "walking a wheel tires like hard work")
	var crush := Machines.entry("stamp_mill", "granite_rubble")
	a.give(1, "granite_rubble", maxi(1, int(crush.get("takes", 1))) * 2)
	t._select("granite_rubble")
	a.request_place(1, "", {"kind": "entity", "id": int(m["id"])})
	var e0 := DriveTrain.energy_j(a, int(m["id"]), 0.1)
	t.check(e0 > 0.0, "the stamp mill gets work from the wheel (%.0f J in 6 minutes)" % e0)
	var take := a.request_take_up(1, {"kind": "entity", "id": wid}) if a.has_method("request_take_up") else {}
	t.check(not bool(take.get("ok", false)), "nobody can take the wheel up while it's walked")
	r = a.request_tread(1, false)
	t.check(str(r.get("action", "")) == "tread_out" and not a.players[1].has("tread") and not we.has("walker"), "Space steps out")
	t.check(is_zero_approx(DriveTrain.power_at(a, net, a.clock.hours)) and Treadwheels.activity(a, 1) < 0.0, "stepped out, the wheel gives nothing")
	t.check(not bool(a.request_tread(1, true).get("ok", true)), "stepping in only goes by E")
	# Taken up, nothing comes back that didn't go in.
	_clear(a, [int(m["id"]), int(s["id"])])
	a.give(1, "line_shaft", 1)
	a.give(1, "stamp_mill", 1)
	var got: Dictionary = Treadwheels.take(a, 1, wid, we)
	t.check(bool(got.get("ok", false)) and a.entities.get_entity(wid).is_empty() and a.count_item(1, "treadwheel") == 1, "hold E takes the wheel back up")
	recovery.returned(t, a, prior, {}, "setting a treadwheel, shaft and stamp mill down and taking them up")
	_clear(a, made)


static func _views(t) -> void:
	DriveViews.prewarm()
	for key in ["belt.leather", "upright.frame", "upright.rod", "crown.frame", "crown.wheel", "crown.pinion", "flywheel.wheel", "bintrip.frame", "bintrip.lever", "tread.frame", "tread.wheel"]:
		var mm := DriveViews.part_mesh(key)
		t.check(mm != null and mm.get_surface_count() == 1, "the drive part %s is one voxel mesh" % key)
	var dv := DriveViews.new()
	var ents := [
		{"id": 9201, "type": "drive", "kind": "upright", "pos": Vector3(0, 10, 0), "stack": Quality.make_stack("upright_shaft")},
		{"id": 9202, "type": "drive", "kind": "crown", "pos": Vector3(2, 10, 0), "stack": Quality.make_stack("crown_gear")},
		{"id": 9203, "type": "drive", "kind": "flywheel", "axis": "z", "pos": Vector3(4, 10, 0), "w": 300.0, "stack": Quality.make_stack("flywheel")},
		{"id": 9204, "type": "drive", "kind": "trip", "axis": "x", "board": [0, -1], "engaged": false, "pos": Vector3(6, 10, 0), "stack": Quality.make_stack("bin_trip")},
		{"id": 9205, "type": "tread", "axis": "z", "pos": Vector3(8, 10, 0), "w": 90.0, "walker": 1, "stack": Quality.make_stack("treadwheel")},
	]
	var roots := []
	for e in ents:
		var root := Node3D.new()
		dv.build(e, root)
		roots.append(root)
		t.check(root.get_child_count() > 0, "a %s is drawn" % str(e.get("kind", e["type"])))
	var trip_rec: Dictionary = dv._pieces.get(9204, {})
	t.check(trip_rec.has("lever") and is_equal_approx(float(trip_rec.get("to", 0.0)), 1.0), "a thrown-out trip's lever is drawn tipped down under the full store")
	dv.process(0.3, null, Vector3.ZERO, false)
	for root in roots:
		(root as Node3D).free()
