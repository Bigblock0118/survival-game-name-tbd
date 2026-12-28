extends RefCounted
## Smoke checks for the grindstones (automation step 3's first machine; Block,
## questions 100807 (a), 101906 and 101917, 2026-12-28; docs/design/grindstones.md):
## the recipes and items; what the stone grinds and refuses; a treadle
## grindstone set down and a worn ground stone axe ground keen on it a stroke
## at a time, losing less than a whetstone; a powered grindstone set down
## beside a shaft turning its stub to it, refusing while its drive is still and
## grinding a bronze axe once a walked treadwheel turns it; and the drawn
## parts. Found by itself.


static func run(t) -> void:
	print("-- Grindstones: treadle and powered, grinding by hand (Block, 2026-12-28)")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_data(t)
	_refusals(t)
	var site: Vector3i = t._find_flat_site(640, 380)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the grindstones")
	if site != Vector3i(-1, -1, -1):
		_treadle(t, a, site)
		_powered(t, a, site)
	_views(t)
	t._clear_inv()
	t._stand(saved_pos)


static func _data(t) -> void:
	for rid in ["treadle_grindstone", "grindstone"]:
		var r := GameData.recipe(rid)
		t.check(not r.is_empty() and str(r.get("output", "")) == rid and not GameData.item(rid).is_empty(), "%s is an item with a recipe" % rid)
	var tr := GameData.recipe("treadle_grindstone")
	var pr := GameData.recipe("grindstone")
	if not tr.is_empty() and not pr.is_empty():
		var ts := Crafting.stages(tr)
		var ok := true
		for s in ts:
			if str((s as Dictionary).get("edge", "")) == "metal":
				ok = false
		t.check(ok and Crafting.tool_ok(ts[1], "hafted_stone_adze"), "the treadle grindstone is made with stone tools (question 101906: stone age)")
		var ps := Crafting.stages(pr)
		t.check(not Crafting.tool_ok(ps[1], "hafted_stone_adze") and Crafting.tool_ok(ps[1], "copper_axe"), "the powered grindstone needs a copper edge (question 101906: copper)")
	t.check(Systems.owns(Grindstones.TYPE) and Grindstones.is_grindstone_item("treadle_grindstone") and Grindstones.is_grindstone_item("grindstone"),
		"the grindstones are their own registered system")
	t.check(DriveTrain.NODE_TYPES.has(Grindstones.TYPE), "a grindstone takes part in the drive networks")
	t.check(float(Grindstones.cfg("treadle").get("q_loss", 9.0)) < float(Whetting.cfg().get("q_loss", 1.0))
		and float(Grindstones.cfg("powered").get("stroke_s", 9.0)) < float(Grindstones.cfg("treadle").get("stroke_s", 0.0)),
		"a grindstone loses less than a whetstone, and the powered one strokes faster than the treadle")


static func _worn(item: String, metal := "") -> Dictionary:
	var st := Quality.make_stack(item)
	if metal != "":
		for p in st.get("state", {}).get("parts", []):
			if ToolDefs.is_edge_role(str(p.get("role", ""))):
				p["material"] = metal
	st["dur"] = maxi(1, Durability.max_of(st) / 2)
	return st


static func _refusals(t) -> void:
	t.check(Grindstones.refusal(_worn("hafted_ground_axe")) == "", "a ground stone axe can be reground")
	t.check(Grindstones.refusal(_worn("hafted_stone_adze")) == "", "a ground stone adze can be reground")
	t.check(Grindstones.refusal(_worn("socketed_axe")) == "", "a bronze axe can be ground")
	t.check(Grindstones.refusal(_worn("socketed_axe", "wrought_iron")) == "", "an iron edge can be ground")
	t.check(Grindstones.refusal(_worn("copper_axe")).contains("hammer"), "copper is refused with a pointer to the hammer (question 3466)")
	t.check(Grindstones.refusal(_worn("stone_knife")).contains("knapped"), "a knapped edge is refused")
	t.check(Grindstones.refusal(null) != "", "an empty hand is refused")


## Grind until keen (or `most` strokes), the rate wait skipped between strokes.
static func _grind_out(t, a: GameAuthority, id: int, most: int) -> Array:
	var out := []
	for _i in most:
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
		var r := a.request_grind(1, id)
		out.append(r)
		if not bool(r.get("ok", false)) or bool(r.get("keen", false)):
			break
	return out


static func _treadle(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	t._stand(Vector3(site.x + 0.5, y + 1, site.z + 2.5))
	a.give(1, "treadle_grindstone", 1)
	t._select("treadle_grindstone")
	var r := a.request_place(1, "", t._top_target(Vector3i(site.x, y, site.z)))
	t.check(bool(r.get("ok", false)) and str(r.get("action", "")) == "set_grindstone" and str(r.get("kind", "")) == "treadle",
		"a treadle grindstone stands on level ground (%s)" % r.get("reason", ""))
	if not bool(r.get("ok", false)):
		return
	var id := int(r["id"])
	var e := a.entities.get_entity(id)
	t.check(Grindstones.ports(e).is_empty(), "the treadle grindstone takes no drive")
	var axe := _worn("hafted_ground_axe")
	var q0 := float(axe.get("q", 50.0))
	a.give_stack(1, axe)
	t._select("hafted_ground_axe")
	var strokes := _grind_out(t, a, id, 40)
	var last: Dictionary = strokes[-1] if not strokes.is_empty() else {}
	var held = Inventory.held(a.inventory(1))
	t.check(bool(last.get("keen", false)) and held != null and int(held.get("dur", 0)) == Durability.max_of(held), "holding right click grinds the worn axe keen (%d strokes)" % strokes.size())
	t.check(strokes.size() > 1, "it takes several strokes, a stroke at a time")
	if held != null:
		var lost := q0 - float(held.get("q", q0))
		t.check(lost > 0.0 and lost < float(Whetting.cfg().get("q_loss", 1.0)), "it loses %.2f quality, less than a whetstone's %.1f" % [lost, float(Whetting.cfg().get("q_loss", 1.0))])
	t.check(float(e.get("w", 0.0)) > 0.0, "the stone is drawn turning while it grinds")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	t.check(str(a.request_grind(1, id).get("reason", "")).contains("keen"), "a keen edge is not ground again")
	t.check(not Grindstones.step(a, id, e, 0.01) and float(e.get("w", 0.0)) > 0.0, "it keeps turning just after a stroke")
	e["w_h"] = a.clock.hours - 1.0
	t.check(Grindstones.step(a, id, e, 0.01) and is_zero_approx(float(e.get("w", 1.0))), "it runs down a while after the last stroke")
	t._clear_inv()
	a.give_stack(1, _worn("copper_axe"))
	t._select("copper_axe")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var rc := a.request_grind(1, id)
	t.check(not bool(rc.get("ok", true)) and str(rc.get("reason", "")).contains("hammer"), "a copper axe is refused at the stone")
	t._clear_inv()
	var got := Grindstones.take(a, 1, id, e)
	t.check(bool(got.get("ok", false)) and a.entities.get_entity(id).is_empty() and a.count_item(1, "treadle_grindstone") == 1, "hold E takes it back up")
	t._clear_inv()


static func _powered(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var y := site.y
	var made := []
	t._stand(Vector3(site.x + 4.5, y + 1, site.z + 0.5))
	a.give(1, "treadwheel", 1)
	a.give(1, "line_shaft", 1)
	a.give(1, "grindstone", 1)
	t._select("treadwheel")
	var w := a.request_place(1, "", t._top_target(Vector3i(site.x + 1, y, site.z)))
	t.check(bool(w.get("ok", false)), "a treadwheel stands beside the site (%s)" % w.get("reason", ""))
	if not bool(w.get("ok", false)):
		return
	var wid := int(w["id"])
	made.append(wid)
	t._select("line_shaft")
	var s := a.request_place(1, "", t._top_target(Vector3i(site.x + 2, y, site.z)))
	made.append(int(s.get("id", -1)))
	t._select("grindstone")
	var g := a.request_place(1, "", t._top_target(Vector3i(site.x + 3, y, site.z)))
	t.check(bool(g.get("ok", false)) and str(g.get("kind", "")) == "powered", "a powered grindstone is set down at the end of the shaft (%s)" % g.get("reason", ""))
	if not bool(g.get("ok", false)):
		_clear(a, made)
		return
	var gid := int(g["id"])
	made.append(gid)
	var ge := a.entities.get_entity(gid)
	t.check(Grindstones.ports(ge) == [Vector2i(-1, 0)], "it turns its stub to the shaft beside it")
	t.check(Grindstones.side_of_yaw(float(ge["yaw"])) == Vector2i(-1, 0), "its drawn stub faces the shaft too")
	var net := DriveTrain.net_for(a, gid)
	t.check(not net.is_empty() and (net["consumers"] as Array).has(gid) and net["sources"] == [wid], "it is on the treadwheel's drive")
	t.check(DriveTrain.demand(ge) == [0.0, 0.0], "it asks nothing of the drive while nobody grinds")
	var axe := _worn("socketed_axe")
	a.give_stack(1, axe)
	t._select("socketed_axe")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	var r0 := a.request_grind(1, gid)
	t.check(not bool(r0.get("ok", true)) and str(r0.get("reason", "")).contains("isn't turning"), "a still drive won't grind")
	# Someone walks the treadwheel (as E would) and its reading is taken.
	var we := a.entities.get_entity(wid)
	we["walker"] = 1
	a.players[1]["tread"] = wid
	Treadwheels.step(a, wid, we, a.clock.hours)
	var strokes := _grind_out(t, a, gid, 40)
	var last: Dictionary = strokes[-1] if not strokes.is_empty() else {}
	var held = Inventory.held(a.inventory(1))
	t.check(bool(last.get("keen", false)) and held != null and int(held.get("dur", 0)) == Durability.max_of(held), "with the wheel walked it grinds the bronze axe keen (%d strokes)" % strokes.size())
	t.check(not ge.has("busy") and DriveTrain.demand(ge) == [0.0, 0.0], "it lets go of the drive between strokes")
	a.players[1].erase("tread")
	we.erase("walker")
	t._clear_inv()
	var got := Grindstones.take(a, 1, gid, ge)
	t.check(bool(got.get("ok", false)) and a.count_item(1, "grindstone") == 1, "hold E takes the powered grindstone back up")
	t._clear_inv()
	_clear(a, made)


static func _clear(a: GameAuthority, ids: Array) -> void:
	for id in ids:
		if int(id) >= 0 and not a.entities.get_entity(int(id)).is_empty():
			a.entities.remove(int(id))


static func _views(t) -> void:
	DriveViews.prewarm()
	for key in ["grind.treadle.frame", "grind.treadle.wheel", "grind.powered.frame", "grind.powered.wheel", "grind.powered.stub"]:
		var mm := DriveViews.part_mesh(key)
		t.check(mm != null and mm.get_surface_count() == 1, "the grindstone part %s is one voxel mesh" % key)
	var dv := DriveViews.new()
	var ents := [
		{"id": 9301, "type": "grindstone", "kind": "treadle", "pos": Vector3(0, 10, 0), "yaw": 0.0, "side": [1, 0], "w": 60.0, "stack": Quality.make_stack("treadle_grindstone")},
		{"id": 9302, "type": "grindstone", "kind": "powered", "pos": Vector3(2, 10, 0), "yaw": PI * 0.5, "side": [0, -1], "w": 0.0, "stack": Quality.make_stack("grindstone")},
	]
	for e in ents:
		var root := Node3D.new()
		dv.build(e, root)
		t.check(root.get_child_count() > 0, "a %s grindstone is drawn" % str(e["kind"]))
		t.check(float((dv._pieces.get(int(e["id"]), {}) as Dictionary).get("rate", -1.0)) == (DriveViews.GRIND_RAD_S if float(e["w"]) > 0.0 else 0.0),
			"its stone turns only while it grinds")
		root.free()
	t.check(VoxelItems.has_model("treadle_grindstone") and VoxelItems.has_model("grindstone"), "both grindstones have a model on the ground")
