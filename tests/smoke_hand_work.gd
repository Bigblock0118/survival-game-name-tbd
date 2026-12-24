extends RefCounted
## Smoke checks for weaving and coil pots worked where they lie, and for the
## crafting window being gone (Block, 2026-12-20, questions 781 and 782): the
## mat shows its warp and each crossing woven, a look ray picks the crossing
## under the crosshair, the row being worked is marked with the pattern; the
## pot stands and grows coil by coil, the upright plane facing the player
## picks the coil's width whichever side you look from, the clay lump beside
## it shrinks; the crosshair boxes carry the keys; the pick list and its
## preview cover both. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- weaving and coil pots in the world")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for weaving and coiling in the world")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t.check(not ResourceLoader.exists("res://scripts/ui/craft_panel.gd"), "the crafting window is gone (question 782)")
	_weave(t, a, site)
	_interrupted_weave(t, a, site)
	_coil(t, a, site)
	_loom(t, a, site)
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _weave(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.8))
	a.give(1, "reeds", 16)
	t._select("reeds")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	t.check(wid >= 0, "reeds laid down to weave")
	if wid < 0:
		return
	var e: Dictionary = a.entities.get_entity(wid)
	# The pick list says how it is worked, and previews the mat's edge.
	var rows := CraftInWorld.rows(e, a, 1, true)
	var mat_row := {}
	for r in rows:
		if str(r["id"]) == "woven_mat":
			mat_row = r
	t.check(not mat_row.is_empty() and "\n".join(CraftInWorld.row_detail(e, mat_row)).contains("Woven where it lies"),
		"the pick list says a mat is woven where it lies")
	var pv := CraftInWorld.preview(e, "woven_mat")
	t.check(HandWorkModels.is_weave(pv) and str(e.get("recipe", "")) == "" and not HandWorkModels.weave_lines(pv, true)["row"].is_empty(),
		"highlighting the mat in the list previews its edge on the ground without choosing it")
	t.check(a.request_craft_choose(1, wid, "woven_mat").get("ok", false), "a woven mat chosen")
	e = a.entities.get_entity(wid)
	var w := int(e["w"])
	var r := Crafting.recipe_of(e)
	t.check(HandWorkModels.handles(e) and EntityManager.aabb_of(e).size.x >= w * HandWorkModels.weave_cell(e) - 0.001,
		"the mat is aimed at as a whole: its box covers every crossing")
	# Aim from where the player stands at a crossing's middle: that crossing.
	var eye: Vector3 = (a.players[1]["pos"] as Vector3) + Vector3(0, 1.6, 0)
	var want := 2
	var mid := HandWorkModels.cell_center(e, want, Vector3.FORWARD)
	var got := HandWorkModels.cell_at(e, eye, (mid - eye).normalized())
	var off := HandWorkModels.cell_at(e, eye, (mid + Vector3(2.0, 0, 0) - eye).normalized())
	t.check(got == want and off == -1, "aiming at the mat picks the crossing under the crosshair (%d, wanted %d; off it %d)" % [got, want, off])
	# The row being worked carries the pattern: one mark per crossing.
	var ln := HandWorkModels.weave_lines(e)
	var marks: int = (ln["over"] as PackedVector3Array).size() / 2 + (ln["under"] as PackedVector3Array).size() / 2
	var overs := (r["weave"][0] as String).count("X")
	t.check(marks == w and (ln["over"] as PackedVector3Array).size() / 2 == overs and not (ln["row"] as PackedVector3Array).is_empty(),
		"the row being worked is framed, with the pattern's over and under on each crossing (%d marks)" % marks)
	var m0 := HandWorkModels.weave_mesh(e)
	var v0 := _verts(m0)
	# Weave the first row as the pattern says.
	var ok := true
	for x in w:
		t.tick(1000)
		var over := Weaving.target(r, e, x) == "X"
		ok = ok and a.request_craft_weave(1, wid, x, over).get("ok", false)
	e = a.entities.get_entity(wid)
	t.check(ok and int(e["mistakes"]) == 0 and Weaving.current_row(e) == 1, "the first row woven crossing by crossing, matching the pattern")
	var v1 := _verts(HandWorkModels.weave_mesh(e))
	t.check(v0 > 0 and v1 == v0 + w * 36, "each crossing woven adds its strip of weft to the mat (%d -> %d vertices)" % [v0, v1])
	var ab := HandWorkModels.weave_mesh(e).get_aabb()
	t.check(ab.position.y >= -0.001 and ab.size.y < 0.05 and ab.size.x <= HandWorkModels.WEAVE_SPAN + 0.01,
		"the mat lies flat on the ground (%s)" % ab)
	var box := CraftInWorld.weave_target(a, 1, e, w)
	var keys := []
	for act in box[2]:
		keys.append(act[0])
	t.check(keys.has("LMB") and keys.has("RMB") and keys.has("E") and str(box[1]).contains("The pattern takes the weft"),
		"the crosshair box gives the keys and what the aimed crossing wants (%s)" % [keys])
	t.check(not bool(CraftInWorld.weave_target(a, 1, e, 0)[2][0][2]), "a crossing already woven can't be woven again")
	var take: Dictionary = CraftInWorld.rows(e, a, 1)[-1]
	t.check(str(take["label"]) == "Take it apart", "a started weave is taken apart, not lost (%s)" % take["label"])
	a.request_craft_take_back(1, wid)
	t.check(a.entities.get_entity(wid).is_empty() and a.count_item(1, "reeds") == 16, "taking the mat apart gives every reed back")


## A weave pays its extras at completion; spending any during an
## interruption must not commit the last crossing without an output.
static func _interrupted_weave(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.8))
	a.give(1, "reeds", 16)
	t._select("reeds")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	t.check(wid >= 0, "interrupted weaving: laid stock")
	if wid < 0:
		return
	a.request_craft_choose(1, wid, "woven_mat")
	var e := a.entities.get_entity(wid)
	var r := Crafting.recipe_of(e)
	var last := Weaving.total(r) - 1
	var ok := true
	for i in last:
		t.tick(5000)
		ok = a.request_craft_weave(1, wid, i, Weaving.target(r, e, i) == "X").get("ok", false) and ok
	t.check(ok and Weaving.woven_count(e) == last, "interrupted weaving: only the last crossing remains")
	var extras := Inventory.take_item(a.inventory(1), "reeds", 1)
	var before := e.duplicate(true)
	var skill := a.skill_level(1, Skills.kind_of(r))
	t.tick(5000)
	var over := Weaving.target(r, e, last) == "X"
	var refused := a.request_craft_weave(1, wid, last, over)
	t.check(not refused.get("ok", true) and str(refused.get("reason", "")).contains("reeds") and e == before,
		"interrupted weaving: missing reed leaves the crossing and mistakes untouched")
	t.check(a.skill_level(1, Skills.kind_of(r)) == skill and a.count_item(1, "reeds") == 14,
		"interrupted weaving: refusal costs no extra stock or practice")
	for st in extras:
		a.give_stack(1, st)
	var finished := a.request_craft_weave(1, wid, last, over)
	t.check(finished.get("completed", false) and a.count_item(1, "woven_mat") == 1 and a.count_item(1, "reeds") == 0,
		"interrupted weaving: resupply retries the crossing and pays exactly once")
	t.check(a.entities.get_entity(wid).is_empty() and not a.request_craft_weave(1, wid, last, over).get("ok", true),
		"interrupted weaving: cannot finish the same piece twice")


static func _coil(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 1.8))
	a.give(1, "clay", 2)
	t._select("clay")
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	t.check(wid >= 0, "clay laid down to build a pot")
	if wid < 0:
		return
	var e: Dictionary = a.entities.get_entity(wid)
	var pv := CraftInWorld.preview(e, "unfired_bowl")
	t.check(HandWorkModels.is_coil(pv) and not HandWorkModels.coil_outline(pv, Vector3.FORWARD).is_empty(),
		"highlighting a bowl in the list previews its wall where it will stand")
	t.check(a.request_craft_choose(1, wid, "unfired_bowl").get("ok", false), "a coiled bowl chosen")
	e = a.entities.get_entity(wid)
	var r := Crafting.recipe_of(e)
	var w := int(e["w"])
	var h := int(e["h"])
	t.check(EntityManager.aabb_of(e).size.y >= h * HandWorkModels.COIL_ROW, "the pot is aimed at as a whole, up to its rim")
	var p: Vector3 = e["pos"]
	# Aim beside the pot at the base coil's height, as far out as the
	# outline: from the front and from the side, the same coil width.
	var half := Coiling.target_half(r, 0)
	var same := true
	for look in [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-0.6, 0, 0.8)]:
		var fr := HandWorkModels.coil_frame(look)
		var aim: Vector3 = p + (fr[1] as Vector3) * ((half - 0.5) * HandWorkModels.COIL_CELL) + Vector3(0, 0.5 * HandWorkModels.COIL_ROW, 0)
		var eye: Vector3 = aim - look * 1.4 + Vector3(0, 0.9, 0)
		var c := HandWorkModels.cell_at(e, eye, (aim - eye).normalized())
		same = same and c >= 0 and Coiling.coil_of(e, c) == 0 and Coiling.half_at(e, c) == half
	t.check(same, "aiming beside the pot picks the base coil's width under the crosshair, from any side")
	var eye2 := p + Vector3(0, 1.5, 1.4)
	t.check(HandWorkModels.cell_at(e, eye2, (p + Vector3(0, 0.6, 0) - eye2).normalized()) == -1, "aiming above the pot picks nothing")
	var outl := HandWorkModels.coil_outline(e, Vector3(0, 0, -1))
	var inside := outl.size() > 0
	for q in outl:
		inside = inside and q.y >= p.y - 0.001 and q.y <= p.y + h * HandWorkModels.COIL_ROW + 0.001 \
			and Vector2(q.x - p.x, q.z - p.z).length() <= w * 0.5 * HandWorkModels.COIL_CELL + 0.001
	t.check(inside, "the wall's outline is drawn dashed beside the pot, as high as it will stand (%d dashes)" % (outl.size() / 2))
	# Build it: lay each coil on the outline and smooth it in.
	var share0 := HandWorkModels.lump_share(e)
	var ok := true
	for k in h:
		t.tick(1000)
		ok = ok and a.request_craft_weave(1, wid, Coiling.row_of(e, k) * w + w / 2 + Coiling.target_half(r, k) - 1, true).get("ok", false)
		if k == 1:
			var mesh := HandWorkModels.coil_mesh(e)
			t.check(mesh.get_aabb().size.y >= 2 * HandWorkModels.COIL_ROW - 0.001 and HandWorkModels.lump_share(e) < share0,
				"the pot rises coil by coil and the clay beside it shrinks (%s)" % mesh.get_aabb())
			var box := CraftInWorld.coil_target(a, 1, e, 0)
			var rmb := {}
			for act in box[2]:
				if act[0] == "RMB":
					rmb = {"ok": act[2], "label": act[1]}
			t.check(bool(rmb.get("ok", false)) and str(rmb.get("label", "")).begins_with("Smooth coil 2"),
				"the crosshair box offers to smooth the new coil in (%s)" % [rmb])
		if k > 0 and ok:
			t.tick(1000)
			ok = ok and a.request_craft_weave(1, wid, 0, false).get("ok", false)
	t.check(ok and a.entities.get_entity(wid).is_empty() and a.count_item(1, "unfired_bowl") == 1,
		"the bowl built coil by coil where it stands goes into the inventory")


static func _verts(m: ArrayMesh) -> int:
	if m.get_surface_count() == 0:
		return 0
	return (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()


## Cloth on a loom is woven on the loom's own upright web, aimed on its face
## (question 1001; Block, 2026-12-21).
static func _loom(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 2.4))
	a.give(1, "warp_loom", 1)
	a.give(1, "thread", 16)
	t._select("warp_loom")
	var r: Dictionary = a.request_place(1, "", t._top_target(site))
	var lid := int(r.get("id", -1))
	t.check(lid >= 0 and Looms.is_loom(a.entities.get_entity(lid)), "a loom is set up to weave on (%s)" % r.get("reason", ""))
	if lid < 0:
		return
	t._select("thread")
	r = a.request_place(1, "", {"kind": "entity", "id": lid})
	var wp := Looms.web_piece(a, lid)
	t.check(not wp.is_empty() and wp.has("loom_yaw") and is_equal_approx(float(wp["loom_yaw"]), float(a.entities.get_entity(lid).get("yaw", 0.0))),
		"spun thread warps the loom: the cloth's workpiece keeps the loom's facing (%s)" % r.get("reason", ""))
	if wp.is_empty():
		return
	var e: Dictionary = a.entities.get_entity(int(wp["id"]))
	if str(e.get("recipe", "")) == "":
		Crafting.choose(e, "cloth")
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := HandWorkModels.weave_cell(e)
	t.check(HandWorkModels.on_loom(e) and w > 0 and h > 0 and cs > 0.02 and cs * w <= HandWorkModels.LOOM_WEB_SPAN + 0.001,
		"cloth on a loom is a weave on the loom's web (%d x %d crossings of %.1f cm)" % [w, h, cs * 100.0])
	var wf := HandWorkModels.web_frame(e)
	var yaw := float(e["loom_yaw"])
	var front := Vector3(sin(yaw), 0.0, cos(yaw))
	# The web stands up on the warp plane: facing out of the loom, leaning back.
	t.check(wf.basis.y.dot(front) > 0.9 and wf.basis.y.y > 0.05 and absf(wf.basis.x.dot(front)) < 0.01 and wf.basis.z.y < -0.9,
		"the web faces out of the loom, leaning back, its rows running down from the beam")
	var top := HandWorkModels.cell_center(e, 0, Vector3.FORWARD)
	var bottom := HandWorkModels.cell_center(e, w * (h - 1), Vector3.FORWARD)
	t.check(top.y > bottom.y + 0.3 and top.y <= (e["pos"] as Vector3).y + RackModels.LOOM_BEAM_Y,
		"the first row of the cloth is at the top, by the beam (%.2f m, last row %.2f m)" % [top.y, bottom.y])
	# A look ray from in front of the loom onto a crossing picks it.
	var want := (h / 2) * w + w / 2
	var mid := HandWorkModels.cell_center(e, want, Vector3.FORWARD)
	var eye := mid + front * 1.2 + Vector3(0.0, 0.1, 0.0)
	var got := HandWorkModels.cell_at(e, eye, (mid - eye).normalized())
	var miss := HandWorkModels.cell_at(e, eye, (mid + Vector3(3.0, 0.0, 3.0) - eye).normalized())
	t.check(got == want and miss == -1, "aiming at the web from the loom's front picks the crossing under the crosshair (%d, wanted %d; off it %d)" % [got, want, miss])
	t.check(HandWorkModels.crossing_box(e, want).has_point(mid), "the aimed crossing's box sits on the web")
	var lines := HandWorkModels.weave_lines(e)
	var on_web := not (lines["row"] as PackedVector3Array).is_empty()
	for pt in lines["row"]:
		if absf((pt - wf.origin).dot(wf.basis.y)) > 0.03:
			on_web = false
	t.check(on_web, "the row being woven is marked on the web, not on the ground")
	# The cloth is the thing aimed at, not the loom's frame behind it.
	var wbox := EntityManager.aabb_of(e)
	var lbox := EntityManager.aabb_of(a.entities.get_entity(lid))
	t.check(wbox.has_point(mid) and wbox.size.x > lbox.size.x and wbox.size.y < lbox.size.y,
		"the web's aiming box stands a little proud of the loom's across the cloth, so the cloth is picked")
	var ray := a.entities.raycast(mid + front * 1.5, -front, 3.0)
	t.check(int(ray.get("id", -1)) == int(e["id"]), "a ray at the cloth picks the cloth, not the loom (%s)" % ray.get("id", -1))
	# Weaving works on the upright web: one crossing woven.
	a.players[1]["pos"] = mid + front * 0.8 - Vector3(0, 1.6, 0)
	t.tick(1000)
	var res: Dictionary = a.request_craft_weave(1, int(e["id"]), Weaving.current_row(e) * w, Weaving.target(Crafting.recipe_of(e), e, Weaving.current_row(e) * w) == "X")
	t.check(res.get("ok", false) and (a.entities.get_entity(int(e["id"])).get("woven", "") as String).strip_edges() != "",
		"a crossing can be woven on the web (%s)" % res.get("reason", "woven"))
	# The loom itself leaves the frame's cloth to the workpiece.
	var loom: Dictionary = a.entities.get_entity(lid)
	t.check(bool((loom.get("web", {}) as Dictionary).get("up", false)), "the loom hands drawing the cloth to its workpiece")
	# Cloth warped before this (no facing kept) stays flat in front of the loom.
	var old := e.duplicate(true)
	old.erase("loom_yaw")
	t.check(not HandWorkModels.on_loom(old) and HandWorkModels.web_frame(old).basis.is_equal_approx(Basis.IDENTITY), "cloth warped before this stays a flat mat")
	a.entities.remove(int(e["id"]))
	Looms.on_removed(a, e)
	a.entities.remove(lid)

