extends RefCounted
## Smoke checks for Block's 2026-12-20 art answers: placed pieces that were
## built from cylinders, spheres and rings are voxel cubes now (question
## 961: traps, sap taps, rack and loom frames, hauler extras, fire parts,
## stores), and the voxel tools' chert is warmed to the game's chert red
## (question 962). Own file; run from smoke_test.gd with `t` = the smoke test.

const ROUND := ["CylinderMesh", "SphereMesh", "TorusMesh", "CapsuleMesh"]


## Names of the round primitive meshes anywhere under n.
static func _round_parts(n: Node) -> Array[String]:
	var out: Array[String] = []
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var m := (c as MeshInstance3D).mesh
		if m != null and m.get_class() in ROUND:
			out.append("%s:%s" % [c.name, m.get_class()])
	return out


## True when every filled cell of g touches another (a rod that doesn't break up).
static func _joined(g: VoxelShapes) -> bool:
	if g.cells.is_empty():
		return false
	var seen := {}
	var todo: Array[Vector3i] = [g.cells.keys()[0]]
	while not todo.is_empty():
		var k: Vector3i = todo.pop_back()
		if seen.has(k):
			continue
		seen[k] = true
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					var n := k + Vector3i(dx, dy, dz)
					if g.cells.has(n) and not seen.has(n):
						todo.append(n)
	return seen.size() == g.cells.size()


static func run(t) -> void:
	print("-- voxel placed pieces (961) and warm chert (962)")
	# VoxelShapes: thin slanted rods stay whole, tubes can be hollow, looks are shared.
	var g := VoxelShapes.new(0.02)
	g.rod(Vector3(0, 0, 0), Vector3(0.37, 0.61, 0.23), 0.004, Color.WHITE)
	var g2 := VoxelShapes.new(0.02)
	g2.rod(Vector3(0, 0, 0), Vector3(-0.5, 0.2, 0.9), 0.03, Color.WHITE)
	t.check(_joined(g) and _joined(g2) and g.cells.size() >= 20, "voxel rods, thin or thick, are unbroken lines of cubes (%d cells)" % g.cells.size())
	var solid := VoxelShapes.new(0.02)
	solid.tube(Vector3.ZERO, Vector3(0, 0.3, 0), 0.2, 0.2, Color.WHITE)
	var shell := VoxelShapes.new(0.02)
	shell.tube(Vector3.ZERO, Vector3(0, 0.3, 0), 0.2, 0.2, Color.WHITE, 0.02, false, true)
	t.check(shell.cells.size() > 0 and shell.cells.size() < solid.cells.size() / 2 and not shell.cells.has(shell.at(Vector3(0, 0.2, 0))),
		"a tube with a wall is a hollow shell, open at the top (%d of %d cells)" % [shell.cells.size(), solid.cells.size()])
	var built := [0]
	var maker := func() -> Mesh:
		built[0] += 1
		return g.mesh()
	var m1 := VoxelShapes.cached("smoke.voxel_pieces.rod", maker)
	var m2 := VoxelShapes.cached("smoke.voxel_pieces.rod", maker)
	t.check(m1 != null and m1 == m2 and built[0] == 1, "a voxel look is built once and shared")

	# Traps: every kind and state builds, and no round primitives are left.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var bad: Array[String] = []
	var p := Vector3(2, 0, 2)
	var trap_ids := []
	for kind in ["snare", "gorge_line", "fish_trap", "fishing_net", "pit_cover", "box_trap", "deadfall"]:
		for caught in ["", "hare"]:
			var e := {"type": "trap", "kind": kind, "pos": p, "stack": Quality.make_stack(kind), "kept": [Quality.make_stack("granite_rubble")],
				"rolled_h": 0.0, "catch": caught, "caught_h": 0.0 if caught != "" else -1.0, "sprung": caught != ""}
			var id := ents.add(e, false)
			trap_ids.append(id)
			var node: Node3D = views._nodes.get(id)
			if node == null or TrapVoxels.mesh(e) == null:
				bad.append(kind + " (no model)")
				continue
			for r in _round_parts(node):
				if not r.begins_with("Carcass"):
					bad.append(kind + " " + r)
	t.check(bad.is_empty(), "every set trap is drawn in voxel cubes, with no round shapes (%s)" % ", ".join(bad))
	var a1 := TrapVoxels.mesh({"kind": "snare"})
	var a2 := TrapVoxels.mesh({"kind": "snare", "pos": Vector3(9, 0, 9)})
	t.check(a1 == a2 and TrapVoxels.mesh({"kind": "box_trap", "catch": "hare"}) != TrapVoxels.mesh({"kind": "box_trap"}),
		"traps share one mesh per look; a shut box trap looks different from a set one")
	for id in trap_ids:
		ents.remove(int(id))

	# Sap taps on a birch: spout, hung cup with sap, scars.
	var tree := TreeLogic.make_tree("birch", Vector3(30, 0, 30), 12.0, 0.25)
	tree["id"] = 999901
	tree["tap"] = {"h": 0.0, "ang": 0.0, "spout": Quality.make_stack("sap_spout"), "last_h": 0.0}
	tree["tap_scars"] = [1.0]
	var vs := Quality.make_stack("bark_bucket")
	vs["water_l"] = 4.0
	tree["tap"]["vessel"] = vs
	var tap := SapViews.build(tree, 0.0)
	var sap_parts := tap.find_children("*", "MeshInstance3D", true, false).size()
	t.check(_round_parts(tap).is_empty() and sap_parts >= 5, "a sap tap, its hung bucket of sap and a scar are voxel cubes (%d parts)" % sap_parts)
	tap.free()

	# Racks, the loom and the haulers' extras.
	for item in ["clothes_rack", "tool_rack", "warp_loom"]:
		var st := Quality.make_stack(item)
		var slots := []
		slots.resize(int(Storage.cdef(item).get("slots", 1)))
		st["contents"] = slots
		var rack := RackModels.build({"type": "storage", "pos": p, "item": st, "web": {"share": 0.4, "mat": "nettle"} if item == "warp_loom" else {}})
		t.check(_round_parts(rack).is_empty(), "the %s frame is voxel cubes (%s)" % [item, ", ".join(_round_parts(rack))])
		rack.free()
	var hauler_bad: Array[String] = []
	for item in ["travois", "plank_sledge"]:
		var st := Quality.make_stack(item)
		var slots := []
		slots.resize(int(Storage.cdef(item).get("slots", 1)))
		slots[0] = Quality.make_stack("firewood", 2)
		st["contents"] = slots
		var id := ents.add({"type": "storage", "pos": p, "item": st, "yaw": 0.0, "log": {"radius": 0.18, "length": 2.5, "species": "pine"}}, false)
		var node: Node3D = views._nodes.get(id)
		if node == null:
			hauler_bad.append(item + " (not drawn)")
		else:
			for r in _round_parts(node):
				hauler_bad.append(item + " " + r)
		ents.remove(id)
	t.check(hauler_bad.is_empty(), "a loaded pole drag sled and sledge with a lashed log have no round shapes (%s)" % ", ".join(hauler_bad))

	# Fires: a lay with tinder, a hardening stick, heating stones, embers.
	var fire_bad: Array[String] = []
	for stage in ["laid", "tinder", "kindling", "embers"]:
		var fe := Fires.make_fire(p)
		fe["stage"] = stage
		fe["tinder"] = Quality.make_stack("dry_grass")
		fe["lay"] = [Quality.make_stack("kindling"), Quality.make_stack("stick"), Quality.make_stack("firewood")]
		fe["stones"] = [{"hot": true}, {"hot": false}]
		fe["harden"] = [{"stack": Quality.make_stack("digging_stick_improvised"), "h": 0.0}]
		var id := ents.add(fe, false)
		var node: Node3D = views._nodes.get(id)
		if node == null:
			fire_bad.append(stage + " (not drawn)")
		else:
			for r in _round_parts(node):
				fire_bad.append(stage + " " + r)
		ents.remove(id)
	t.check(fire_bad.is_empty(), "a fire's lay, tinder, sticks, stones and coals are voxel cubes (%s)" % ", ".join(fire_bad))

	# Stores and work pieces.
	var store_bad: Array[String] = []
	var store_ids := []
	for item in ["bark_basket", "cloth_sack"]:
		var st := Quality.make_stack(item)
		var slots := []
		slots.resize(int(Storage.cdef(item).get("slots", 1)))
		st["contents"] = slots
		store_ids.append([item, ents.add({"type": "storage", "pos": p, "item": st}, false)])
	var pit_slots := []
	pit_slots.resize(9)
	pit_slots[0] = Quality.make_stack("meat_raw", 2)
	store_ids.append(["pit", ents.add({"type": "storage", "pos": p, "item": Quality.make_stack("bark_box"), "pit": "birch_bark", "contents": pit_slots}, false)])
	store_ids.append(["drying rack", ents.add({"type": "rack", "pos": p, "rack": Quality.make_stack("drying_rack"), "stacks": [Quality.make_stack("fish_raw", 2)]}, false)])
	store_ids.append(["mortar", ents.add({"type": "mortar", "pos": p, "stack": Quality.make_stack("mortar_stone"), "load": {"item": "acorns", "count": 2}, "work": 0.0, "done": []}, false)])
	store_ids.append(["compost", ents.add({"type": Compost.TYPE, "pos": p, "stack": Quality.make_stack("compost_bin"), "loads": [[12, 0.0]], "done": 0}, false)])
	var liner := Quality.make_stack("hide_pit_liner")
	liner["water_l"] = 10.0
	store_ids.append(["liner", ents.add({"type": "vessel", "pos": p, "stack": liner, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, false)])
	for pair in store_ids:
		var node: Node3D = views._nodes.get(int(pair[1]))
		if node == null:
			store_bad.append(str(pair[0]) + " (not drawn)")
		else:
			for r in _round_parts(node):
				store_bad.append(str(pair[0]) + " " + r)
		ents.remove(int(pair[1]))
	t.check(store_bad.is_empty(), "baskets, a stocked pit, the drying rack, mortar, compost bin and liner are voxel cubes (%s)" % ", ".join(store_bad))
	var depth := HotStones.PIT_DEPTH_M
	t.check(StoreVoxels.liner(depth, 6, false).get_aabb().size.y == StoreVoxels.liner(depth, 0, false).get_aabb().size.y
		and StoreVoxels.liner(depth, 6, false) != StoreVoxels.liner(depth, 2, false)
		and StoreVoxels.compost(8, false) != StoreVoxels.compost(2, false) and StoreVoxels.compost(8, true) != StoreVoxels.compost(8, false),
		"a liner's water and a compost heap rise a row of cubes at a time; rotted compost looks different")
	views.queue_free()
	ents.queue_free()

	# Question 962: the voxel stone tools' chert is grey times HeldModels.CHERT_RED.
	var cold: Array[String] = []
	for id in ["chert_flake", "scraper", "stone_hand_axe", "stone_knife", "hafted_stone_axe", "stone_tipped_spear", "arrow", "dart"]:
		var d: Dictionary = (VoxelItems._cache()["cells"] as Dictionary).get(id, {})
		var warm := 0
		for c in d.get("c", []):
			var r := int(c[3])
			var gg := int(c[4])
			var b := int(c[5])
			# Chert cells: warm grey, red over green over blue in CHERT_RED's ratios.
			if r > gg and gg > b and absf(float(r) / maxf(1.0, gg) - HeldModels.CHERT_RED.r / HeldModels.CHERT_RED.g) < 0.04 \
					and absf(float(gg) / maxf(1.0, b) - HeldModels.CHERT_RED.g / HeldModels.CHERT_RED.b) < 0.03:
				warm += 1
		if warm < 3:
			cold.append(id)
	t.check(cold.is_empty(), "the voxel stone tools' chert is warmed to CHERT_RED (%s)" % ", ".join(cold))
