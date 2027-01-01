extends RefCounted
## Smoke checks for the water lifter, a noria (automation slice 7; Block,
## questions 100807, 101906, 101907 and 101914, and the card of 2027-01-01:
## "Build it as planned"; docs/design/noria.md): the recipe and its numbers;
## a lifter set over a dug channel at the end of a walked treadwheel's shaft,
## its spout on the far bank; it waits with nowhere for the water, then fills
## the pit dug under its spout a layer at a time and drains the flooded
## channel it stands in, a layer for each layer's worth lifted, until its
## pots reach no water; it waits when its spout is full and with no power;
## wide water never runs dry; lifted water never makes a channel run, a
## fulling mill beside it fills, and load's clean-up leaves it; it saves
## and is taken up; and its drawn parts. smoke_build_machines puts it up
## piece by piece over the same channel (`dig`). Found by itself.


static func run(t) -> void:
	print("-- Water lifter: lifts a channel's water two blocks (Block, 2027-01-01)")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_data(t)
	var site: Vector3i = t._find_flat_site(760, 470)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the water lifter")
	if site != Vector3i(-1, -1, -1):
		var was := dig(a.world, site)
		_works(t, a, site)
		undig(a.world, was)
	_views(t)
	t._clear_inv()
	t._stand(saved_pos)
	a.survival_frozen = false


static func _data(t) -> void:
	var r := GameData.recipe("noria")
	t.check(str(r.get("output", "")) == "noria" and str(r.get("kind", "")) == "steps" and Crafting.stages(r).size() == 5, "the water lifter is put up in five steps")
	t.check(BuildParts.craft("noria").get("site", {}).get("as", {}).get("kind", "") == Norias.KIND, "it is put up piece by piece where it will stand")
	t.check(Machines.ITEMS.get("noria", "") == Norias.KIND and Machines.kind_name(Norias.KIND) == "Water lifter", "the water lifter is a machine")
	t.check(Crafting.stages(r).any(func(sg: Dictionary) -> bool: return (sg.get("uses", {}) as Dictionary).has("bronze_shaft")), "it needs a bronze drive shaft, so it comes with bronze (question 101906)")
	t.check(Crafting.stages(r).any(func(sg: Dictionary) -> bool: return int((sg.get("uses", {}) as Dictionary).get("clay_pot", 0)) > 0), "its pots are fired clay pots")
	t.check(float(Machines.cfg(Norias.KIND)["max_w"]) <= float(DriveTrain.cfg()["tiers"]["wood"]["watts"]), "its greatest draw fits a wooden run")
	var lph := float(Machines.cfg(Norias.KIND)["max_w"]) * 3600.0 * Norias.litres_per_j()
	t.check(absf(lph - 1000.0) < 1.0, "at 300 W it lifts about a cubic metre a game hour (%s)" % Units.volume(lph, 0))
	t.check(Norias.lift_m() == 2.0 and int(Machines.cfg(Norias.KIND)["spout_blocks"]) == 2, "it lifts 2 m to a spout two blocks out")
	t.check(Machines.entry(Norias.KIND, "clay").is_empty() and Machines.entry(Norias.KIND, "cloth").is_empty(), "it takes nothing in")


## A channel three blocks long along z for the wheel, one block wide at
## x + 3, dug two blocks down and flooded a block deep (a pit: nothing feeds
## it), the air cleared over the site, and its banks left at the site's top.
## What was there, to put back (`undig`).
static func dig(w: VoxelWorld, site: Vector3i) -> Dictionary:
	var was := {}
	var y := site.y
	for x in range(site.x, site.x + 8):
		for z in range(site.z - 2, site.z + 3):
			for h in range(1, 6):
				_put(w, was, Vector3i(x, y + h, z), VoxelDefs.AIR)
	for z in range(site.z - 1, site.z + 2):
		_put(w, was, Vector3i(site.x + 3, y, z), VoxelDefs.AIR)
		_put(w, was, Vector3i(site.x + 3, y - 1, z), VoxelDefs.WATER)
	return was


static func _put(w: VoxelWorld, was: Dictionary, b: Vector3i, m: int) -> void:
	if not was.has(b):
		was[b] = w.get_block(b.x, b.y, b.z)
	w.set_block(b.x, b.y, b.z, m)


static func undig(w: VoxelWorld, was: Dictionary) -> void:
	for b: Vector3i in was:
		w.set_block(b.x, b.y, b.z, int(was[b]))


static func _wet(w: VoxelWorld, mx: int, my: int, mz: int) -> bool:
	return w.get_micro(mx, my, mz) == VoxelDefs.WATER


## Walks the treadwheel and steps the lifter `n` times (hours a step), or
## until `until` says so.
static func _run(a: GameAuthority, wid: int, we: Dictionary, mid: int, me: Dictionary, n: int, until: Callable) -> int:
	for k in n:
		Treadwheels.step(a, wid, we, a.clock.hours)
		Machines.step(a, mid, me, 0.05)
		if until.call():
			return k + 1
	return n


static func _works(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var w := a.world
	var y := site.y
	var made := []
	t._stand(Vector3(site.x + 2.5, y + 1, site.z + 1.5))
	a.give(1, "treadwheel", 1)
	a.give(1, "line_shaft", 1)
	a.give(1, "noria", 1)
	t._select("treadwheel")
	var tw := a.request_place(1, "", t._top_target(Vector3i(site.x + 1, y, site.z)))
	t.check(bool(tw.get("ok", false)), "a treadwheel stands beside the channel (%s)" % tw.get("reason", ""))
	if not bool(tw.get("ok", false)):
		return
	var wid := int(tw["id"])
	made.append(wid)
	t._select("line_shaft")
	made.append(int(a.request_place(1, "", t._top_target(Vector3i(site.x + 2, y, site.z))).get("id", -1)))
	t._select("noria")
	var flat := a.request_place(1, "", t._top_target(Vector3i(site.x + 6, y, site.z)))
	t.check(not bool(flat.get("ok", false)) and str(flat.get("reason", "")).contains("channel"), "on flat ground it is refused: it stands over a channel (%s)" % flat.get("reason", ""))
	var over := {"kind": "voxel", "micro": Vector3i((site.x + 4) * 2, (y + 1) * 2 - 1, site.z * 2), "normal": Vector3i(0, 1, 0)}
	var g := a.request_place(1, "", over)
	t.check(bool(g.get("ok", false)), "aimed at the far bank, a water lifter is set down over the channel (%s)" % g.get("reason", ""))
	if not bool(g.get("ok", false)):
		_clear(a, made)
		return
	var mid := int(g["id"])
	made.append(mid)
	var me := a.entities.get_entity(mid)
	var sx := site.x + 5
	var sz := site.z
	t.check(Norias.is_noria(me) and Norias.col(me) == Vector2i(site.x + 3, site.z) and str(me["axis"]) == "x", "it stands in the channel, its axle across it")
	t.check(Norias.spout_col(me) == Vector2i(sx, sz), "its spout is over the far bank's side, two blocks out")
	var net := DriveTrain.net_for(a, mid)
	t.check(not net.is_empty() and (net["consumers"] as Array).has(mid) and net["sources"] == [wid], "it is on the treadwheel's drive through its axle's end")
	var target := {"kind": "entity", "id": mid}
	a.give(1, "cloth", 1)
	t._select("cloth")
	var r := a.request_place(1, t._addr_of("cloth"), target)
	t.check(not bool(r.get("ok", false)) and a.count_item(1, "cloth") == 1, "it takes nothing in (%s)" % r.get("reason", ""))
	t._clear_inv()
	# Nowhere for the water yet.
	Machines.step(a, mid, me, 0.05)
	t.check(str(me["why"]) == "nowhere" and DriveTrain.demand(me) == [0.0, 0.0], "with no ground dug under its spout it waits and asks nothing of the drive")
	t.check(Array(Machines.describe(me)).any(func(l: String) -> bool: return l.contains("nowhere for the water")), "the target box says why")
	var i := Norias.intake(a, me)
	t.check(not bool(i["endless"]) and (i["cells"] as PackedInt32Array).size() == 24, "the flooded channel is a pit: 12 cells in its top layer")
	var cap := int(Machines.cfg(Norias.KIND)["drain_cells"])
	Machines.cfg(Norias.KIND)["drain_cells"] = 4
	t.check(bool(Norias.intake(a, me)["endless"]), "wide water never runs dry")
	Machines.cfg(Norias.KIND)["drain_cells"] = cap
	# A pit dug under the spout, two blocks long.
	for x in [sx, sx + 1]:
		w.set_block(x, y, sz, VoxelDefs.AIR)
	Machines.step(a, mid, me, 0.05)
	t.check(str(me["why"]) == "power" and Array(Machines.describe(me)).any(func(l: String) -> bool: return l.contains("too little power")), "with no one walking the wheel it waits for power (%s)" % me["why"])
	var we := a.entities.get_entity(wid)
	we["walker"] = 1
	a.players[1]["tread"] = wid
	var bottom := y * 2
	var steps := _run(a, wid, we, mid, me, 400, func() -> bool: return _wet(w, sx * 2, bottom, sz * 2))
	var first := float(me.get("lift_l", 0.0))
	t.check(_wet(w, sx * 2, bottom, sz * 2) and _wet(w, sx * 2 + 3, bottom, sz * 2 + 1) and not _wet(w, sx * 2, bottom + 1, sz * 2),
		"the spout's pit fills its bottom layer, all of it at once (%d steps)" % steps)
	t.check(first >= 1000.0 and first < 1100.0, "once a layer's worth is lifted: 8 cells, %s" % Units.volume(first, 0))
	t.check(Norias.lifting(me) and Norias.look(me) == "lift" and str(me["src"]) == "pit", "it is drawn lifting, from a pit")
	t.check(Array(Machines.describe(me)).any(func(l: String) -> bool: return l.contains("drains")), "the target box says the pit drains")
	var top := (y - 1) * 2 + 1
	steps = _run(a, wid, we, mid, me, 400, func() -> bool: return str(me["why"]) == "intake")
	var all := float(me["lift_l"])
	t.check(str(me["why"]) == "intake" and not _wet(w, (site.x + 3) * 2, top, site.z * 2) and _wet(w, (site.x + 3) * 2, top - 1, site.z * 2),
		"the channel loses its top layer once as much is lifted, and the pots reach no more (%d steps, %s)" % [steps, Units.volume(all, 0)])
	t.check(all >= 1500.0 and all < 1600.0 and not _wet(w, sx * 2, bottom + 1, sz * 2), "no more water came out than went in")
	t.check(DriveTrain.demand(me) == [0.0, 0.0] and not Norias.lifting(me), "with no water under its pots it stands still")
	# Lifted water stands still, and things beside it use it.
	WaterFlow.note_edits(a, -1)
	t.check(w.water_surface(sx, sz) < 0 and w.race_at(sx, sz).is_empty(), "lifted water is dug water: it never makes a channel run")
	t.check(FullingMills.beside_water(a, {"pos": Vector3(sx + 0.5, y + 1, sz + 1.5)}), "a fulling mill beside the spout's pit fills its trough from it")
	WaterFlow.drain_stranded(w, [Vector3i(sx >> 4, y >> 4, sz >> 4)], Norias.spout_cols(a.entities))
	t.check(_wet(w, sx * 2, bottom, sz * 2), "load's clean-up leaves the water a lifter pours")
	# Its spout full.
	for x in [sx, sx + 1]:
		for k in 4:
			w.set_micro(x * 2 + (k & 1), bottom + 1, sz * 2 + (k >> 1), VoxelDefs.WATER)
	for z in range(site.z - 1, site.z + 2):
		w.set_block(site.x + 3, y - 1, z, VoxelDefs.WATER)
	Machines.step(a, mid, me, 0.05)
	t.check(str(me["why"]) == "full", "with the pit under its spout full to the brim it waits (%s)" % me["why"])
	var back = bytes_to_var(var_to_bytes(a.entities.to_save()))
	var kept := false
	for d: Dictionary in (back as Dictionary)["list"]:
		if int(d.get("id", -1)) == mid:
			kept = str(d.get("kind", "")) == Norias.KIND and absf(float(d.get("lift_l", 0.0)) - all) < 0.01 and d.get("out", []) == [1, 0]
	t.check(kept, "it saves, with how much it lifted and its spout's side")
	a.players[1].erase("tread")
	we.erase("walker")
	r = a.request_interact(1, target)
	t.check(bool(r.get("ok", false)) and a.count_item(1, "noria") == 1, "E takes the water lifter back up (%s)" % r.get("reason", ""))
	t._clear_inv()
	_clear(a, made)


static func _clear(a: GameAuthority, ids: Array) -> void:
	for id in ids:
		if int(id) >= 0 and not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))


static func _views(t) -> void:
	DriveViews.prewarm()
	for key in ["noria.frame", "noria.wheel", "noria.water"]:
		var mm := DriveViews.part_mesh(key)
		t.check(mm != null and mm.get_surface_count() == 1, "the water lifter part %s is one voxel mesh" % key)
	var dv := DriveViews.new()
	var e := {"id": 9403, "type": "machine", "kind": "noria", "pos": Vector3(0, 10, 0), "yaw": 0.0, "axis": "x", "out": [1, 0], "w": 120.0, "why": "",
		"load": {}, "done": [], "stack": Quality.make_stack("noria")}
	var root := Node3D.new()
	dv.build(e, root)
	t.check(root.find_child("noria_wheel", true, false) != null and root.find_child("noria_water", true, false) != null, "it is drawn with its wheel, and water running while it lifts")
	t.check(dv.update(e), "it needs no redraw while nothing changes")
	e["why"] = "intake"
	t.check(not dv.update(e), "it is drawn again once it stops")
	root.free()
