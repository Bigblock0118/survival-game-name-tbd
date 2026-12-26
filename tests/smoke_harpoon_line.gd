extends RefCounted
## Smoke checks for the harpoon on a line (HarpoonLines; asked for by Kyle,
## 2026-12-24). Run from smoke_test.gd with `t` = the smoke test.


static func _fresh_deer(t, site: Vector3i, dx: float) -> Dictionary:
	var d := Animals.make("red_deer", Vector3(site.x + dx, site.y + 1, site.z + 0.5))
	var id: int = t.entities.add(d)
	return t.entities.get_entity(id)


static func _throw_at(t, e: Dictionary) -> Dictionary:
	var a: GameAuthority = t.authority
	t.tick(5000)
	var dir := (Animals.aabb_of(e).get_center() - a._eye(1)).normalized()
	return Hunting.throw(a, 1, dir, 0.0)


static func run(t, site: Vector3i) -> void:
	print("-- Harpoon on a line")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the harpoon line tests")

	# Data: the throw reaches as far as the line (Kyle, 2026-12-24), a bone point.
	var th: Dictionary = ToolDefs.tool_data("harpoon_line")["throw"]
	t.check(HarpoonLines.is_line_tool("harpoon_line") and not HarpoonLines.is_line_tool("harpoon")
		and is_equal_approx(float(th["range_m"]), float(th["line_m"])),
		"the harpoon on a line throws exactly as far as its line (%.0f m)" % float(th["line_m"]))
	var rb := GameData.recipe("bone_barbs")
	t.check(str(rb.get("input", "")) == "bone_splinter" and str(rb.get("output", "")) == "barbed_point"
		and str(GameData.recipe("harpoon_line").get("output", "")) == "harpoon_line",
		"a barbed point is ground from a bone splinter, and a harpoon on a line is made from a pole")
	t.check(ReplicaAuthority.FORWARDED.has("request_haul_line"), "co-op clients can haul a line in")
	t.check(HeldModels.has_model("harpoon_line") and VoxelItems.is_voxelized("harpoon_line"), "the harpoon on a line has its voxel model")

	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at)
	t._hold("harpoon_line")
	var inv := a.inventory(1)

	# A miss is hauled back: the harpoon stays in the hand.
	t.tick(5000)
	var rm := Hunting.throw(a, 1, Vector3(0, 0.2, -1).normalized(), 0.0)
	var held = Inventory.held(inv)
	t.check(rm.get("ok", false) and rm.get("hauled_back", false) and held != null and str(held["item"]) == "harpoon_line",
		"a missed harpoon is hauled back on its line, not left lying")
	# Kyle, 2026-12-26: "it won't throw and it's not clear how to use it".
	# The cast is drawn (out along the line, then back) and the box says what
	# right click does wherever the harpoon is aimed.
	var lc = a.players[1].get("line_cast")
	t.check(lc is Dictionary and (lc["at"] as Array).size() == 3 and float(lc["s"]) > 0.0
		and Vector3(float(lc["at"][0]), float(lc["at"][1]), float(lc["at"][2])).distance_to(at) > 3.0,
		"a missed throw leaves a cast for the view to draw, out where the harpoon flew")
	var hv := HarpoonLineViews.new()
	hv.setup(a, null)
	var head: Array = hv._cast_head(1, a.players[1])
	t.check(head.size() == 2 and (head[0] as Vector3).distance_to(head[1]) < 0.5,
		"the drawn cast starts at the hand and flies out from there")
	hv.free()
	var hc := HintCtx.new()
	hc.authority = a
	hc.entities = a.entities
	hc.pid = 1
	var throw_hint = ItemHints.rmb_throw(hc, {"kind": "voxel"}, Inventory.held(inv), "harpoon_line", "harpoon on a line")
	t.check(throw_hint is Array and str(throw_hint[0]) == "RMB" and str(throw_hint[1]).begins_with("Throw the harpoon"),
		"aimed at the ground or water, the box says right click throws the harpoon")
	var spear_hint = ItemHints.rmb_throw(hc, {"kind": "voxel"}, Quality.make_stack("wooden_spear"), "wooden_spear", "wooden spear")
	t.check(spear_hint is Array and str(spear_hint[1]) == "Throw the wooden spear", "the box says right click throws a spear too")
	t.tick(6000)
	HarpoonLines.tick(a)
	t.check(not a.players[1].has("line_cast"), "a drawn cast is dropped from the player a few seconds later")

	# A hit that doesn't kill makes it fast.
	var deer := _fresh_deer(t, site, 6.5)
	var did := int(deer["id"])
	var r := _throw_at(t, deer)
	held = Inventory.held(inv)
	t.check(r.get("hit", false) and not r.get("killed", false) and int(r.get("fast", -1)) == did
		and int(a.players[1].get("line_to", -1)) == did and deer.has("line")
		and held != null and str(held["item"]) == "harpoon_line",
		"a harpoon that strikes a deer stays fast in it, the line still in the hand")
	t.check(not _throw_at(t, deer).get("ok", false), "a second throw is refused while the line is out")
	t.check(Animals.describe(a, deer).contains("harpoon line"), "the target box says the deer is on a line")

	# Fleeing, it never gets further than the line.
	var far_d := 0.0
	for i in 200:
		Animals.step_all(a, 0.1)
		far_d = maxf(far_d, (deer["pos"] as Vector3).distance_to(a.players[1]["pos"]))
	t.check(not ents.get_entity(did).is_empty() and far_d <= float(th["line_m"]) + 0.5,
		"the struck deer runs but is held within the line (furthest %.1f m)" % far_d)

	# Hauling a spent deer brings it in and takes in line.
	deer["stam"] = 0.05
	deer["stam_h"] = a.clock.hours
	deer["line"]["strain"] = 0.0
	deer["state"] = "idle"
	var d0 := (deer["pos"] as Vector3).distance_to(a.players[1]["pos"])
	var hauled := 0
	for i in 6:
		t.tick(1000)
		if a.request_haul_line(1).get("ok", false):
			hauled += 1
	var d1 := (deer["pos"] as Vector3).distance_to(a.players[1]["pos"])
	t.check(hauled == 6 and d1 < d0 - 1.0 and float(deer["line"]["len"]) < float(th["line_m"]),
		"hauling a spent deer brings it in (%.1f m to %.1f m) and takes in line" % [d0, d1])
	t.check(not a.request_haul_line(1).get("ok", false), "hauls come no faster than one a beat")

	# Killed on the line: the line comes home with the harpoon.
	Animals.hurt(a, deer, 1000.0, 1)
	ents.remove(did)
	HarpoonLines.tick(a)
	held = Inventory.held(inv)
	t.check(not a.players[1].has("line_to") and held != null and str(held["item"]) == "harpoon_line",
		"once the animal is dead the line is free and the harpoon is still in the hand")

	# Letting go (another slot) tears the head out: the harpoon lies there.
	var deer2 := _fresh_deer(t, site, 6.5)
	var r2 := _throw_at(t, deer2)
	t.check(int(r2.get("fast", -1)) == int(deer2["id"]), "a second deer is struck and held")
	inv["sel"] = 1
	HarpoonLines.tick(a)
	var lying := 0
	var dp: Vector3 = deer2["pos"]
	for id in ents.item_ids_in_square(Vector2(dp.x - 2.0, dp.z - 2.0), 4.0):
		if str(ents.get_entity(int(id)).get("item", "")) == "harpoon_line":
			lying += 1
			ents.remove(int(id))
	t.check(not a.players[1].has("line_to") and not deer2.has("line") and lying == 1
		and Inventory.count_item(inv, "harpoon_line") == 0,
		"letting go of the line leaves the harpoon lying where the deer was")
	ents.remove(int(deer2["id"]))

	# A fresh, strong animal hauled hard snaps the line: a pole is left.
	t._clear_inv()
	t._hold("harpoon_line")
	inv = a.inventory(1)
	var deer3 := _fresh_deer(t, site, 6.5)
	var r3 := _throw_at(t, deer3)
	t.check(int(r3.get("fast", -1)) == int(deer3["id"]), "a third deer is struck and held")
	deer3["line"]["strain"] = HarpoonLines.snap_at(-1.0) - 0.01
	deer3.erase("stam")
	t.tick(1000)
	var rs := a.request_haul_line(1)
	t.check(rs.get("snapped", false) and not a.players[1].has("line_to") and Inventory.count_item(inv, "harpoon_line") == 0
		and Inventory.count_item(inv, "pole") == 1,
		"hauling a fresh deer on a strained line snaps it, leaving the shaft as a pole")
	ents.remove(int(deer3["id"]))

	# The line drawn in the world sags when slack and is straight when taut.
	var slack := HarpoonLineViews.points(Vector3.ZERO, Vector3(10, 0, 0), 14.0)
	var taut := HarpoonLineViews.points(Vector3.ZERO, Vector3(10, 0, 0), 10.0)
	t.check(slack[HarpoonLineViews.SEGMENTS / 2].y < -0.5 and absf(taut[HarpoonLineViews.SEGMENTS / 2].y) < 0.001,
		"the drawn line sags when slack and runs straight when taut")
	t._clear_inv()
