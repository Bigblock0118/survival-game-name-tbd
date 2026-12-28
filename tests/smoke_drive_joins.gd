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


static func _clear(a: GameAuthority, ids: Array) -> void:
	for id in ids:
		if int(id) >= 0 and not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))
