extends RefCounted
## Smoke checks for trail markers (TrailMarkers; Block, 2026-12-22: simple
## ways to mark a trail): a cairn started with C and built up stone by stone
## to its pointer, taken down again; a marker stick pushed in, tied and
## pulled up; a blaze cut into a tree, freshened, weathering and growing
## over; the refusals; maps recording them; the hints, models and views;
## a torch set in a cairn or tied to a stick for night, and the live minimap
## pointing home to your camp (Block chose all five markers, question 2110).


static func run(t, site: Vector3i) -> void:
	print("-- Trail markers: cairns, marker sticks, blazes")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	t.check(Systems.owns(TrailMarkers.CAIRN) and Systems.owns(TrailMarkers.STICK), "cairns and marker sticks are a registered placed system")
	var top_y := float(site.y + 1)
	var spot := Vector3(site.x + 0.5, top_y, site.z + 0.5)
	t._stand(spot + Vector3(0, 0, -1.2))
	a.players[1]["yaw"] = PI   # looking toward +z
	_cairn(t, a, site, spot)
	_stick(t, a, site, spot + Vector3(1.0, 0, 0))
	_blaze(t, a, site)
	_torch(t, a, site, spot + Vector3(-1.0, 0, 0))
	_home(t, a, site)
	t._clear_inv()


static func _ground(site: Vector3i, p: Vector3, marker: bool) -> Dictionary:
	var mc := Vector3i(floori(p.x * 2.0), (site.y + 1) * 2 - 1, floori(p.z * 2.0))
	var tg := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0), "position": p}
	if marker:
		tg["marker"] = true
	return tg


static func _cairn(t, a: GameAuthority, site: Vector3i, spot: Vector3) -> void:
	t._clear_inv()
	a.give(1, "granite_rubble", 8)
	t._select("granite_rubble")
	var plain := _ground(site, spot, false)
	var tg := _ground(site, spot, true)
	t.check(TrailMarkers.wants_place(a, "granite_rubble", tg) and not TrailMarkers.wants_place(a, "granite_rubble", plain),
		"a stone starts a cairn only with C set to mark the trail")
	t.check(RightClick.sends(a, 1, "granite_rubble", tg), "a stone set to mark is sent to the authority")
	var r: Dictionary = a.request_place(1, "", tg)
	var id := int(r.get("id", -1))
	var e := a.entities.get_entity(id)
	t.check(r.get("action", "") == "cairn" and e.get("type", "") == TrailMarkers.CAIRN and (e["stones"] as Array).size() == 1 and a.count_item(1, "granite_rubble") == 7,
		"right-clicking the ground starts a cairn with one stone (%s)" % [r])
	if id < 0:
		return
	t.check(TrailMarkers.cairn_rock(e) == "granite", "the cairn is drawn in its first stone's rock")
	r = a.request_place(1, "", tg)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("already"), "a second marker can't go on the same spot (%s)" % r.get("reason", ""))
	var on := {"kind": "entity", "id": id, "position": spot + Vector3(0, 0.2, 0)}
	var maxs := int(TrailMarkers.cfg("cairn")["max_stones"])
	for i in maxs - 1:
		r = a.request_place(1, "", on)
	t.check((e["stones"] as Array).size() == maxs and not e.has("pointer"), "stones right-clicked onto it build it up to %d" % maxs)
	var h_full := TrailMarkers.aabb(e).size.y
	a.players[1]["yaw"] = PI * 0.5   # looking toward -x
	r = a.request_place(1, "", on)
	t.check(r.get("action", "") == "cairn_pointer" and e.has("pointer") and absf(angle_difference(float(e["yaw"]), -PI * 0.5)) < 0.01,
		"one more stone is laid on top as a pointer, the way the player faces (%s, yaw %s)" % [r.get("action", ""), e.get("yaw")])
	t.check(TrailMarkers.aabb(e).size.y > h_full and h_full > 0.6, "the cairn's box grows with it (%.2f m)" % h_full)
	r = a.request_place(1, "", on)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("finished"), "a finished cairn takes no more stones")
	a.give(1, "stick", 1)
	t._select("stick")
	r = a.request_place(1, "", on)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("stones"), "only stones go on a cairn (%s)" % r.get("reason", ""))
	t._select("granite_rubble")
	# Hint, map, model.
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	c.look(on, a.players[1]["pos"], false)
	var b := HintBox.new()
	MarkerHints.fill(c, e, b)
	t.check(b.title == "Cairn" and b.info.contains("pointing"), "the target box names the cairn and its pointer (%s)" % b.info)
	var mesh := MarkerVoxels.cairn(maxs, "granite", true)
	t.check(mesh != null and mesh.get_surface_count() > 0 and MarkerVoxels.cairn(maxs, "granite", true) == mesh, "the cairn has a voxel model, shared per look")
	t.check(str(GameData.maps_cfg("marks").get(TrailMarkers.CAIRN, "")) == "waymark" and MapSigns.ids().has("waymark"), "maps that record marks show cairns with the trail marker sign")
	# E takes the pointer, then stone by stone; the last takes it away.
	var before := a.count_item(1, "granite_rubble")
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(not e.has("pointer") and a.count_item(1, "granite_rubble") == before + 1, "E takes the pointer stone back first")
	for i in maxs:
		r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(a.entities.get_entity(id).is_empty() and a.count_item(1, "granite_rubble") == 8, "taking the last stone takes the cairn away, every stone back (%s)" % [r])
	# A knapping stone starts one too; C on rubble cycles loose, fitted, cairn.
	t.check(TrailMarkers.is_stone("chert_nodule") and not TrailMarkers.is_stone("stick"), "a knapping stone is a cairn stone, a stick isn't")


static func _stick(t, a: GameAuthority, site: Vector3i, spot: Vector3) -> void:
	t._clear_inv()
	a.give(1, "stick", 2)
	a.give(1, "cut_grass", 1)
	a.give(1, "cloth", 1)
	t._select("stick")
	a.players[1]["yaw"] = PI
	var tg := _ground(site, spot, true)
	t.check(RightClick.sends(a, 1, "stick", tg), "a stick set to mark is sent to the authority")
	var r: Dictionary = a.request_place(1, "", tg)
	var id := int(r.get("id", -1))
	var e := a.entities.get_entity(id)
	t.check(r.get("action", "") == "marker_stick" and e.get("type", "") == TrailMarkers.STICK and a.count_item(1, "stick") == 1 and absf(angle_difference(float(e["yaw"]), 0.0)) < 0.01,
		"a stick is pushed in as a marker, leaning the way the player faces (%s)" % [r])
	if id < 0:
		return
	t.check(a.entities.within_xz(spot, 1.0, ["woodpile"]).is_empty(), "it doesn't start a woodpile")
	var on := {"kind": "entity", "id": id, "position": spot + Vector3(0, 1.0, 0)}
	t._select("cloth")
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	c.look(on, a.players[1]["pos"], false)
	var line = MarkerHints.rmb(c, on, Inventory.held(a.inventory(1)), "cloth", "cloth")
	t.check(line is Array and str(line[1]).contains("Tie") and bool(line[2]), "right-click with cloth says it ties it on (%s)" % [line])
	r = a.request_place(1, "", on)
	t.check(r.get("action", "") == "marker_tie" and e.has("tie") and str(e["tie"]["item"]) == "cloth" and a.count_item(1, "cloth") == 0, "cloth is tied to the top (%s)" % [r])
	t._select("cut_grass")
	r = a.request_place(1, "", on)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("already"), "only one tie a stick")
	var mesh := MarkerVoxels.stick("cloth", Color(0.6, 0.15, 0.2))
	t.check(mesh != null and mesh.get_surface_count() > 0 and MarkerVoxels.stick("cloth", Color(0.6, 0.15, 0.2)) == mesh and MarkerVoxels.stick("grass") != mesh,
		"the marker stick has a voxel model per tie and dye")
	var box := TrailMarkers.aabb(e)
	t.check(box.size.y > 1.0 and box.size.x < 0.6, "its aiming box is tall and thin (%s)" % box)
	t.check(str(GameData.maps_cfg("marks").get(TrailMarkers.STICK, "")) == "waymark", "maps record marker sticks too")
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(r.get("action", "") == "take_marker" and a.entities.get_entity(id).is_empty() and a.count_item(1, "stick") == 2 and a.count_item(1, "cloth") == 1,
		"E pulls it up, stick and tie back (%s)" % [r])


static func _blaze(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	# A tree of our own beside the site, so nothing else's state matters.
	var tp := Vector3(site.x + 4.5, float(site.y + 1), site.z + 4.5)
	var tid := a.entities.add({"type": "tree", "species": "birch", "pos": tp, "height": 10.0, "radius": 0.18, "stage": "mature"})
	a.give(1, "chert_flake", 1)
	t._select("chert_flake")
	t._stand(tp + Vector3(0, 0, -1.2))
	var on := {"kind": "entity", "id": tid, "position": tp + Vector3(0, 1.5, -0.2)}
	t.check(TrailMarkers.cuts_blaze("chert_flake") and not TrailMarkers.cuts_blaze("stick"), "a flake cuts a blaze, a stick doesn't")
	t.check(RightClick.sends(a, 1, "chert_flake", on), "a blade right-clicked at a tree is sent to the authority")
	var r: Dictionary = a.request_place(1, "", on)
	var e := a.entities.get_entity(tid)
	var bl := TrailMarkers.blazes(e)
	t.check(r.get("action", "") == "blaze" and bl.size() == 1 and absf(angle_difference(float(bl[0][0]), PI)) < 0.05,
		"a blaze is cut facing the player (%s, %s)" % [r.get("action", r.get("reason", "")), bl])
	# Views: the blazed tree is drawn near, not far.
	var v := BlazeViews.new()
	v.setup(a, null)
	v.scan(tp)
	t.check(v.drawn_count() == 1, "the blaze view draws it near the tree")
	v.scan(tp + Vector3(500, 0, 0))
	t.check(v.drawn_count() == 0, "and lets it go far away")
	# Again from the same side freshens it; from the far side adds a second.
	a.clock.hours += 24.0 * 40.0
	t.check(TrailMarkers.blaze_age(float(bl[0][1]), a.clock.hours) > 0.3, "after 40 days it has weathered")
	r = a.request_place(1, "", on)
	bl = TrailMarkers.blazes(e)
	t.check(bl.size() == 1 and TrailMarkers.blaze_age(float(bl[0][1]), a.clock.hours) == 0.0, "cutting it again freshens it")
	t._stand(tp + Vector3(0, 0, 1.2))
	r = a.request_place(1, "", {"kind": "entity", "id": tid, "position": tp + Vector3(0, 1.5, 0.2)})
	bl = TrailMarkers.blazes(e)
	t.check(bl.size() == 2, "a blaze on the far side for the way back")
	t.check(TrailMarkers.blaze_age(0.0, 24.0 * 300.0) > 1.0, "after the heal days the bark has grown over it")
	var mesh := MarkerVoxels.blaze(0.18, 0.0)
	t.check(mesh != null and mesh.get_surface_count() > 0 and MarkerVoxels.blaze(0.18, 1.0) != mesh, "the blaze has a voxel model, fresh and weathered")
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	c.look(on, a.players[1]["pos"], false)
	var line = MarkerHints.rmb(c, on, Inventory.held(a.inventory(1)), "chert_flake", "flake")
	t.check(line is Array and str(line[1]).contains("blaze"), "the right-click line at a tree with a blade says it cuts a blaze (%s)" % [line])
	v.free()
	a.entities.remove(tid)


static func _torch(t, a: GameAuthority, site: Vector3i, spot: Vector3) -> void:
	t._clear_inv()
	t._stand(spot + Vector3(0, 0, -1.2))
	a.players[1]["yaw"] = PI
	a.give(1, "granite_rubble", 3)
	a.give(1, "pitch_torch", 1)
	a.give(1, "stick", 1)
	t._select("granite_rubble")
	var r: Dictionary = a.request_place(1, "", _ground(site, spot, true))
	var id := int(r.get("id", -1))
	var e := a.entities.get_entity(id)
	var on := {"kind": "entity", "id": id, "position": spot + Vector3(0, 0.1, 0)}
	a.request_place(1, "", on)
	t._select("pitch_torch")
	var held = Inventory.held(a.inventory(1))
	Lights._light_on(a, held)
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	c.look(on, a.players[1]["pos"], false)
	var line = MarkerHints.rmb(c, on, held, "pitch_torch", "torch")
	t.check(line is Array and str(line[1]).contains("torch") and bool(line[2]), "a torch at a cairn says it sets it in (%s)" % [line])
	r = a.request_place(1, "", on)
	var lid := TrailMarkers.torch_of(a, e)
	var light := a.entities.get_entity(lid)
	t.check(r.get("action", "") == "marker_torch" and lid >= 0 and light.get("type", "") == Lights.PLACED and Lights.is_lit(a, light["stack"]) and a.count_item(1, "pitch_torch") == 0,
		"a lit torch right-clicked onto a cairn is set in it, still burning (%s)" % [r])
	var h0 := (light.get("pos", Vector3.ZERO) as Vector3).y - spot.y
	t.check(h0 > 0.1 and absf(h0 - MarkerVoxels.cairn_height(2, false)) < 0.1, "it stands on top of the stones (%.2f m up)" % h0)
	t.check(not Lights.glow_of(light["stack"]).is_empty(), "and gives light like any torch set down")
	t._select("granite_rubble")
	a.request_place(1, "", on)
	t.check((light["pos"] as Vector3).y - spot.y > h0 + 0.05, "a stone added lifts the torch with the cairn's top")
	a.give(1, "bark_torch", 1)
	t._select("bark_torch")
	r = a.request_place(1, "", on)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("already"), "one torch a marker (%s)" % r.get("reason", ""))
	c.look(on, a.players[1]["pos"], false)
	var b := HintBox.new()
	MarkerHints.fill(c, e, b)
	t.check(b.info.contains("torch") and str(b.acts.back()[1]).contains("torch"), "the target box shows the torch and E takes it back (%s)" % b.info)
	r = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(a.entities.get_entity(lid).is_empty() and a.count_item(1, "pitch_torch") == 1 and (e["stones"] as Array).size() == 3 and TrailMarkers.torch_of(a, e) < 0,
		"E on the cairn takes the torch back first, stones left (%s)" % [r])
	# Tied to a marker stick, unlit; taken back on its own, the stick forgets it.
	t._select("stick")
	r = a.request_place(1, "", _ground(site, spot + Vector3(0, 0, 0.8), true))
	var sid := int(r.get("id", -1))
	var se := a.entities.get_entity(sid)
	t._select("bark_torch")
	r = a.request_place(1, "", {"kind": "entity", "id": sid, "position": spot + Vector3(0, 1.0, 0.8)})
	var slid := TrailMarkers.torch_of(a, se)
	t.check(r.get("action", "") == "marker_torch" and slid >= 0 and (a.entities.get_entity(slid)["pos"] as Vector3).y - spot.y > 0.6,
		"a torch is tied high on a marker stick (%s)" % [r])
	if slid >= 0:
		r = a.request_interact(1, {"kind": "entity", "id": slid})
		t.check(r.get("action", "") == "take_light" and TrailMarkers.torch_of(a, se) < 0, "taking the torch itself leaves the stick without one")
	a.request_interact(1, {"kind": "entity", "id": sid})
	for i in 3:
		a.request_interact(1, {"kind": "entity", "id": id})
	t.check(a.entities.get_entity(id).is_empty() and a.entities.get_entity(sid).is_empty(), "both markers taken down again")


static func _home(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var me := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(me)
	var inv := a.inventory(1)
	a.give_stack(1, Quality.make_stack("map_bark"))
	t._select("map_bark")
	a.request_offhand_swap(1)
	a.players[1].erase("map_live_at")
	Maps.step_live(a)
	var had = a.players[1].get("camp")
	a.players[1].erase("camp")
	var v := Maps.minimap_view(a, 1)
	t.check(not v.is_empty() and not v.has("home"), "with no camp the minimap points nowhere")
	var far := me + Vector3(400.0, 0, 0)
	a.players[1]["camp"] = {"bed": Vector3i(far), "pos": far}
	v = Maps.minimap_view(a, 1)
	t.check(v.has("home") and absf(float(v["home"]["d"]) - 400.0) < 1.0, "with a camp the live minimap knows where it is and how far (%s)" % [v.get("home")])
	t.check(not Maps.view(a, 1, Hands.OFFHAND).is_empty() and Maps.view(a, 1, Hands.OFFHAND).has("home"), "the off-hand map's view carries it")
	var r := Rect2(10, 10, 100, 100)
	var east := MapCanvas.home_edge(r, Vector2(60, 60), Vector2(900, 60))
	var nw := MapCanvas.home_edge(r, Vector2(60, 60), Vector2(-500, -500))
	t.check(east.distance_to(Vector2(110, 60)) < 0.01 and nw.distance_to(Vector2(10, 10)) < 0.01, "the home arrow sits where the line to camp leaves the page (%s, %s)" % [east, nw])
	var canvas := MapCanvas.new()
	canvas.size = Vector2(210, 210)
	canvas.show_view(v)
	t.check(canvas.view.has("home"), "the minimap canvas takes the view with home in it")
	canvas.free()
	if had is Dictionary:
		a.players[1]["camp"] = had
	else:
		a.players[1].erase("camp")
	inv["offhand"][0] = null
	a.inventory_changed.emit(1)
