extends RefCounted
## Smoke checks for how machines join the drive (DriveJoins; Block,
## 2026-12-28, on the forge test: "none of the mechanical stuff seems to
## attach together"): a machine set beside a shaft's side lies the same way
## and a short belt joins it, drawn; turned across the shaft it isn't joined
## and says why; a machine set down alone turns to meet a shaft laid to its
## end afterwards; and one already joined along its own shaft keeps it.
## Found by itself.


static func run(t) -> void:
	print("-- drive joins: machines turn to the shaft that drives them, and say why when nothing joins")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	var site: Vector3i = t._find_flat_site(560, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the drive")
	if site != Vector3i(-1, -1, -1):
		_joins(t, a, site)
	t._clear_inv()
	t._stand(saved_pos)


static func _put(t, a: GameAuthority, item: String, b: Vector3i, made: Array) -> Dictionary:
	a.give(1, item, 1)
	t._select(item)
	var r := a.request_place(1, "", t._top_target(b))
	if bool(r.get("ok", false)):
		made.append(int(r["id"]))
	return r


static func _joins(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var made := []
	t._stand(Vector3(site.x + 3.5, y + 1, site.z + 2.5))
	var w := _put(t, a, "treadwheel", Vector3i(site.x, y, site.z), made)
	var s1 := _put(t, a, "line_shaft", Vector3i(site.x + 1, y, site.z), made)
	var s2 := _put(t, a, "line_shaft", Vector3i(site.x + 2, y, site.z), made)
	t.check(bool(w.get("ok", false)) and bool(s1.get("ok", false)) and bool(s2.get("ok", false)), "a treadwheel and two shafts are laid in a run (%s %s %s)" % [w.get("reason", ""), s1.get("reason", ""), s2.get("reason", "")])
	if made.size() < 3:
		_clear(a, made)
		return
	var se := a.entities.get_entity(int(s1["id"]))
	t.check(str(se.get("axis", "")) == "x", "the shafts run along x from the treadwheel")
	# Block's case: a machine set beside the middle of the run, looking at it
	# across the shaft. It lies the same way as the shaft and a short belt joins it.
	t._stand(Vector3(site.x + 1.5, y + 1, site.z + 3.5))
	var side := _put(t, a, "saw_mill", Vector3i(site.x + 1, y, site.z + 1), made)
	t.check(bool(side.get("ok", false)) and bool(side.get("linked", false)), "a saw mill set beside the shaft's side joins it by a belt (%s)" % side.get("reason", ""))
	if bool(side.get("ok", false)):
		var me := a.entities.get_entity(int(side["id"]))
		t.check(str(me.get("axis", "")) == "x", "it lies the same way as the shaft")
		var cells: Dictionary = DriveTrain.nets(a.entities, a.drive_nets)["cell"]
		t.check(DriveJoins.side_of(a.entities, cells, me) == [int(s1["id"])], "the side belt joins it to the shaft beside it")
		var net := DriveTrain.net_for(a, int(side["id"]))
		t.check(not net.is_empty() and is_equal_approx(float(net["eta"][int(side["id"])]), DriveJoins.side_keep() * DriveTrain.pass_share(se)), "the belt loses a little of the power (%s)" % str(net.get("eta", {})))
		# Turned across the shaft (by hand, as an old save may hold it) it isn't joined, and says why.
		me["axis"] = "z"
		a.entities.bump_type(Machines.TYPE)
		var why := DriveJoins.why_unjoined(a, me)
		t.check(why.contains("lies across the shaft beside it"), "turned across the shaft it says why: %s" % why)
		var box := HintBox.new()
		var ctx := HintCtx.new()
		ctx.authority = a
		ctx.entities = a.entities
		me["w"] = 0.0
		PowerHints.fill_machine(ctx, me, box)
		t.check(box.info.contains("not joined: its shaft lies across"), "its target box says so too (%s)" % box.info)
		# The view draws the belt: two small pulleys and two strands.
		var root := Node3D.new()
		var dv := DriveViews.new()
		dv._ents = a.entities
		me["axis"] = "x"
		a.entities.bump_type(Machines.TYPE)
		dv.build(me, root)
		var strands := 0
		for ch in root.get_node("frame").get_children():
			if str(ch.name).begins_with("side_belt"):
				strands += 1
		t.check(strands == 2, "the machine is drawn with a short belt to the shaft (%d strands)" % strands)
		root.free()
		a.entities.remove(int(side["id"]))
		made.erase(int(side["id"]))
	# A machine set down alone, then a shaft laid to it: it turns to meet it.
	t._stand(Vector3(site.x + 4.5, y + 1, site.z + 2.5))   # looking along z, so it first lies along z
	var lone := _put(t, a, "saw_mill", Vector3i(site.x + 4, y, site.z), made)
	t.check(bool(lone.get("ok", false)) and not bool(lone.get("linked", true)), "a saw mill set down alone is not joined (%s)" % lone.get("reason", ""))
	if not bool(lone.get("ok", false)):
		_clear(a, made)
		return
	var le := a.entities.get_entity(int(lone["id"]))
	t.check(str(le.get("axis", "")) == "z", "lying alone it takes the way the player looks")
	t._stand(Vector3(site.x + 3.5, y + 1, site.z + 2.5))
	var s3 := _put(t, a, "line_shaft", Vector3i(site.x + 3, y, site.z), made)
	t.check(bool(s3.get("ok", false)) and bool(s3.get("linked", false)), "a shaft laid on to it joins the run (%s)" % s3.get("reason", ""))
	t.check(str(le.get("axis", "")) == "x", "and the saw mill turns its shaft to meet it")
	var net := DriveTrain.net_for(a, int(lone["id"]))
	t.check(not net.is_empty() and (net["consumers"] as Array).has(int(lone["id"])), "it is on the treadwheel's drive")
	# A second machine beside the first's side does not turn the first.
	t._stand(Vector3(site.x + 4.5, y + 1, site.z + 3.5))
	var s4 := _put(t, a, "line_shaft", Vector3i(site.x + 4, y, site.z + 1), made)
	t.check(bool(s4.get("ok", false)) and str(le.get("axis", "")) == "x", "a shaft laid to its side leaves a machine joined along its own shaft as it is")
	t._clear_inv()
	_clear(a, made)
	_ends(t, site)
	_together(t, site)


## Nothing stands apart from the shaft that drives it (Block, 2026-12-28, on
## the forging video: "The shaft needs a visual connection"): a fan's axle is
## in line with the shaft, which runs on into it, and a machine whose own axle
## lies elsewhere is joined to the shaft's end by a short belt.
static func _ends(t, site: Vector3i) -> void:
	for fan in ["fan_blower", "iron_fan"]:
		var at := DriveViews.pivot(fan + ".pulley")
		t.check(is_equal_approx(at.y, DriveViews.LINE_Y) and is_zero_approx(at.z), "the %s's axle is in line with a shaft (%s)" % [fan, str(at)])
	var ents := EntityManager.new()
	var p := Vector3(site) + Vector3(0.5, 0, 0.5)
	for row in [["fan", "fan_blower"], ["fan", "iron_fan"], ["bellows", "mill_bellows"], ["stamp_mill", "stamp_mill"], ["thresher", "thresher"], ["trip_hammer", "trip_hammer"]]:
		for axis in ["x", "z"]:
			var dir := Vector3(1, 0, 0) if axis == "x" else Vector3(0, 0, 1)
			var id := ents.add({"type": Machines.TYPE, "kind": row[0], "pos": p, "yaw": 0.0 if axis == "x" else -PI * 0.5, "axis": axis, "w": 0.0, "load": {}, "mid": {}, "done": [], "work": 0.0, "stack": {"item": row[1], "count": 1}})
			var root := Node3D.new()
			var dv := DriveViews.new()
			dv._ents = ents
			dv.build(ents.get_entity(id), root)
			var alone := _drawn(root)
			var shaft := func(side: float) -> int:
				return ents.add({"type": DriveTrain.TYPE, "kind": "shaft", "pos": p + dir * side, "axis": axis, "stack": {"item": "line_shaft", "count": 1}})
			var look := func() -> int:
				dv._rate_t = DriveViews.RATE_S
				dv.process(0.0, ents, p, false)
				return _drawn(root)
			var s1: int = shaft.call(1.0)
			var one: int = look.call()
			var s2: int = shaft.call(-1.0)
			var two: int = look.call()
			ents.remove(s1)
			ents.remove(s2)
			var gone: int = look.call()
			t.check(alone == 0 and one > 0 and two == one * 2 and gone == 0, "a %s lying along %s is drawn joined to each shaft at its ends, and no longer once they are taken up (%d, %d, %d, %d)" % [row[1], axis, alone, one, two, gone])
			root.free()
			ents.remove(id)


## A machine goes round the same way and as fast as the shaft that drives it,
## whichever way it faces (Block, 2026-12-28: "The shaft spins opposite to the
## blower"), and what joins them turns with the shaft even while it stands idle.
static func _together(t, site: Vector3i) -> void:
	var p := Vector3(site) + Vector3(0.5, 0, 0.5)
	for row in [["fan", "fan_blower"], ["fan", "iron_fan"], ["bellows", "mill_bellows"], ["stamp_mill", "stamp_mill"], ["trip_hammer", "trip_hammer"]]:
		for turn in (4 if str(row[0]) in ["fan", "bellows"] else 2):
			for side in [1.0, -1.0]:
				var yaw := float(turn) * PI * 0.5
				var axis := "x" if turn % 2 == 0 else "z"
				var dir := Vector3(1, 0, 0) if axis == "x" else Vector3(0, 0, 1)
				var ents := EntityManager.new()
				var tread := ents.add({"type": Treadwheels.TYPE, "kind": "treadwheel", "pos": p + dir * side * 2.0, "axis": axis, "w": 150.0, "stack": {"item": "treadwheel", "count": 1}})
				var sid := ents.add({"type": DriveTrain.TYPE, "kind": "shaft", "pos": p + dir * side, "axis": axis, "stack": {"item": "line_shaft", "count": 1}})
				var id := ents.add({"type": Machines.TYPE, "kind": row[0], "pos": p, "yaw": yaw, "axis": axis, "w": 60.0, "load": {}, "mid": {}, "done": [], "work": 0.0, "stack": {"item": row[1], "count": 1}})
				var dv := DriveViews.new()
				dv._ents = ents
				var roots := []
				for k in [tread, sid, id]:
					var root := Node3D.new()
					dv.build(ents.get_entity(k), root)
					roots.append(root)
				SpinParts.follow((dv._pieces[sid]["parts"] as Array)[0], {"a0": 1.0, "rate": 0.0, "t0": 0.0})   # laid at another moment
				var step := func() -> void:
					dv._rate_t = DriveViews.RATE_S
					dv.process(0.0, ents, p, false)
				step.call()
				var shaft: Vector3 = _spin(roots[1], (dv._pieces[sid]["parts"] as Array)[0])
				var wrong := []
				for s: Dictionary in (dv._pieces[id]["parts"] as Array) + (dv._pieces[id]["line"]["parts"] as Array):
					if float(s["lift"]) == 0.0 and float(s["rock"]) == 0.0 and not _spin(roots[2], s).is_equal_approx(shaft):
						wrong.append(_spin(roots[2], s))
				t.check(shaft.length() > 0.1 and wrong.is_empty() and not (dv._pieces[id]["line"]["parts"] as Array).is_empty(), "a %s facing %d with its shaft at %d turns with it, the same way and as fast (shaft %s, wrong %s)" % [row[1], turn * 90, int(side), str(shaft), str(wrong)])
				var off := 0.0
				var at := SpinParts.now()
				for s: Dictionary in (dv._pieces[id]["parts"] as Array) + (dv._pieces[id]["line"]["parts"] as Array):
					off = maxf(off, absf(angle_difference(SpinParts.angle(s, at), SpinParts.angle((dv._pieces[sid]["parts"] as Array)[0], at))))
				t.check(off < 0.01, "and stands at the shaft's own angle, so the shaft runs straight on into it (%.3f)" % off)
				ents.get_entity(id)["w"] = 0.0
				step.call()
				var join := _spin(roots[2], (dv._pieces[id]["line"]["parts"] as Array)[0])
				t.check(join.is_equal_approx(shaft) and (float(dv._pieces[id]["rate"]) > 0.0) == (str(row[0]) == "fan"), "idle, what joins the %s to the shaft still turns with it" % row[1])
				for root in roots:
					root.free()


## How a part goes round in the world: its axis times its speed.
static func _spin(root: Node3D, s: Dictionary) -> Vector3:
	return (root.get_node("frame") as Node3D).basis * (s["axis"] as Vector3) * float(s["rate"])


## How many parts join a machine to its shafts' ends.
static func _drawn(root: Node3D) -> int:
	var ends := root.get_node("frame").get_node_or_null("ends")
	return 0 if ends == null else ends.get_child_count()


static func _clear(a: GameAuthority, ids: Array) -> void:
	for id in ids:
		if int(id) >= 0 and not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))
