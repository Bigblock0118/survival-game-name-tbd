extends RefCounted
## Smoke checks for the knapping and carving look (WorkpieceModels in the
## world): a part-worked chert hand axe and oak digging stick build one
## shaped piece of cubes that is thickest inside and thin at the rim, lie on
## the ground, and leave one flake or shaving per struck cell. (The crafting
## window's flying chips went with the window: Block, question 782.)
## Since 2026-12-20 (Block: "many models are missing like hides", "chert
## changes drastically from world model to crafting", "knapping and carving
## are too small"): the piece is drawn in its stone's own colours, its cells
## are bigger, and every other workpiece draws its stock's ground model. Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.


static func run(t) -> void:
	print("-- knapping and carving look")
	var s := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", "chert", "flawed"), Vector3.ZERO, "stone")
	Crafting.choose(s, "hand_axe")
	var wd := Crafting.make_workpiece(Gathering.stack_of("stick", "oak", "seasoned"), Vector3.ZERO, "wood")
	Crafting.choose(wd, "basic_digging_stick")
	t.check(CraftLook.kind_of(s) == "stone" and CraftLook.kind_of(wd) == "wood", "a chert workpiece is drawn as stone, a stick as wood")
	# Bigger than before (42 cm on the longer side whatever the grid).
	t.check(WorkpieceModels.span(s).x >= 0.5 and WorkpieceModels.span(wd).x >= 0.6 and WorkpieceModels.cell_size(s) >= 0.06,
		"knapping and carving pieces are drawn larger (stone %s, stick %s)" % [WorkpieceModels.span(s), WorkpieceModels.span(wd)])
	for e in [s, wd]:
		# Strike off two edge cells outside the outline.
		var g: String = e["grid"]
		var struck := 0
		for i in g.length():
			var x := i % int(e["w"])
			var y := i / int(e["w"])
			if struck < 2 and g[i] == "#" and Crafting.outline(e, x, y) != "#" and Crafting.on_edge(e, x, y):
				g[i] = "."
				struck += 1
		e["grid"] = g
		var d := WorkpieceModels.distances(e)
		var deep := 0
		for v in d:
			deep = maxi(deep, v)
		var m := WorkpieceModels.mesh(e)
		var ab := m.get_aabb() if m.get_surface_count() > 0 else AABB()
		t.check(m.get_surface_count() == 1 and absf(ab.position.y) < 0.001 and ab.size.y > 0.02 and ab.size.y <= WorkpieceModels.top_t(e) * 1.3 + 0.001 and deep >= 2,
			"%s: the worked piece is one shaped mesh on the ground, thickest inside (%s, depth %d)" % [CraftLook.kind_of(e), ab, deep])
		t.check(m.get_surface_count() == 1 and m.surface_get_material(0) == WorkpieceModels.material(WorkpieceModels.vox_size(e)),
			"%s: pieces share one cube material" % CraftLook.kind_of(e))
		var bits := WorkpieceModels.debitage(e)
		t.check(bits.size() == struck and WorkpieceModels.debitage(e) == bits,
			"%s: one flake or shaving lies by the piece per struck cell, in the same place each rebuild" % CraftLook.kind_of(e))
		# Striking where it lies: a look ray from above onto a cell's top
		# picks that cell, and its highlight box sits over it.
		e["pos"] = Vector3(3.0, 1.0, -2.0)
		var want := int(e["w"]) + 1
		var box := WorkpieceModels.cell_box(e, want)
		var mid := box.get_center()
		var eye := mid + Vector3(0.02, 1.2, 0.03)
		var got := WorkpieceModels.cell_at(e, eye, (Vector3(mid.x, box.end.y, mid.z) - eye).normalized())
		var miss := WorkpieceModels.cell_at(e, eye, (Vector3(mid.x + 2.0, 1.0, mid.z) - eye).normalized())
		t.check(got == want and miss == -1, "%s: aiming at the piece where it lies picks the cell under the crosshair (%d, wanted %d; off the piece %d)" % [CraftLook.kind_of(e), got, want, miss])
		t.check(box.end.y > 1.02 and box.end.y <= 1.0 + WorkpieceModels.top_t(e) * 1.3 + 0.001,
			"%s: the aimed cell's box reaches the piece's top there (%s)" % [CraftLook.kind_of(e), box])
		# Aiming low across the piece meets the nearer, taller cell first.
		var far := WorkpieceModels.cell_box(e, int(e["w"]) * (int(e["h"]) - 1) + int(e["w"]) / 2)
		var low_eye := Vector3(far.get_center().x, 1.02, far.get_center().z - 3.0)
		var first := WorkpieceModels.cell_at(e, low_eye, Vector3(0, 0, 1))
		t.check(first >= 0 and first / int(e["w"]) < int(e["h"]) - 1,
			"%s: a low look across the piece stops at the first cell it meets (%d)" % [CraftLook.kind_of(e), first])
	# The stone's own colours: the knapping piece is drawn from the palettes
	# its ground model was made from (data/items.json by_material "knap").
	var stones := {}
	for stone in ["chert", "flint", "quartzite", "quartz", "basalt", "obsidian"]:
		var wp := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", stone, "sound"), Vector3.ZERO, "stone")
		Crafting.choose(wp, "hand_axe")
		var pal := WorkpieceModels.palette(wp)
		var rind: Color = (pal["rind"] as Array)[0]
		stones[stone] = rind
		var on_ground := _model_has(ItemDefs.look_id(wp["src"]), rind)
		t.check(on_ground and (pal["inside"] as Array).size() >= 2,
			"%s: the knapping piece's outside is a colour of the stone's ground model" % stone)
	t.check(stones["obsidian"].get_luminance() < 0.3 and stones["quartz"].get_luminance() > 0.8,
		"each stone's piece is drawn in its own colours (dark obsidian, white quartz)")
	assembly_parts(t)
	var mesh_c := WorkpieceModels.mesh(s)
	var cols: PackedColorArray = mesh_c.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var rind_seen := false
	var want_tone := (WorkpieceModels.palette(s)["rind"] as Array)[0] as Color
	for c in cols:
		var tone := Color(want_tone.r * VoxelItems.SEEN, want_tone.g * VoxelItems.SEEN, want_tone.b * VoxelItems.SEEN)
		if absf(c.r - tone.r) + absf(c.g - tone.g) + absf(c.b - tone.b) < 0.03:
			rind_seen = true
			break
	t.check(rind_seen, "the chert piece shows its pale cortex where it hasn't been worked")
	var billet := Crafting.make_workpiece(Gathering.stack_of("billet", "oak", "seasoned"), Vector3.ZERO, "wood")
	t.check(bool(WorkpieceModels.palette(billet)["split"]) and not bool(WorkpieceModels.palette(wd)["split"]),
		"a split billet shows its split face on top, a stick its bark")
	# Every other workpiece is drawn as its stock lies on the ground, and is
	# as big to aim at: a scraped hide spreads over a metre.
	var hide := Crafting.make_workpiece(Quality.make_stack("red_deer_hide_scraped"), Vector3(0, 2, 0), "ground")
	var hb := WorkpieceModels.aabb(hide)
	t.check(hb.size.x > 1.0 and hb.size.z > 1.0, "a hide laid to work on is as big to aim at as the hide (%s)" % hb)
	var nod := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", "chert", "sound"), Vector3.ZERO, "stone")
	t.check(WorkpieceModels.aabb(nod).size.x >= 0.5 and WorkpieceModels.aabb(nod).size.y < 0.3,
		"an unchosen knapping stone is as big to aim at as it lies (%s)" % WorkpieceModels.aabb(nod))


## True when voxel model `look` has a box of colour c.
static func _model_has(look: String, c: Color) -> bool:
	for b in VoxelItems.boxes(look):
		if Color8(int(b[6]), int(b[7]), int(b[8])).is_equal_approx(c):
			return true
	return false


## Assembly work shows the parts already taken lying beside the stock (Block,
## question 1182): a haft taken in stage one lies beside the axe head.
static func assembly_parts(t) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var base := Crafting.make_workpiece(Quality.make_stack("stone_axe_head"), Vector3(2, 0, 2), "wood")
	Crafting.choose(base, "hafted_stone_axe")
	var plain := ents.add(base.duplicate(true), false)
	var with := base.duplicate(true)
	with["pos"] = Vector3(6, 0, 2)
	with["taken"] = {"haft": [Quality.make_stack("stick")]}
	var haft := ents.add(with, false)
	var crowd := base.duplicate(true)
	crowd["pos"] = Vector3(10, 0, 2)
	crowd["taken"] = {"haft": [Quality.make_stack("stick"), Quality.make_stack("stick"), Quality.make_stack("stick")],
		"glue": [Quality.make_stack("stick"), Quality.make_stack("stick"), Quality.make_stack("stick"), Quality.make_stack("stick"), Quality.make_stack("stick")]}
	var many := ents.add(crowd, false)
	var n_plain := _meshes(views._nodes.get(plain))
	var n_haft := _meshes(views._nodes.get(haft))
	var n_many := _meshes(views._nodes.get(many))
	t.check(n_plain >= 1 and n_haft == n_plain + 1,
		"a part already taken (the haft) is drawn lying beside the stock (%d meshes, %d without)" % [n_haft, n_plain])
	t.check(n_many == n_plain + EntityViews.ASSEMBLY_PARTS_MAX,
		"a crowded piece draws at most %d parts beside the stock (%d)" % [EntityViews.ASSEMBLY_PARTS_MAX, n_many - n_plain])
	var xs := []
	for mi in _mesh_nodes(views._nodes.get(many)):
		xs.append(snappedf(mi.position.x, 0.01))
	var spread := absf(float(xs.max()) - float(xs.min()))
	t.check(spread >= EntityViews.ASSEMBLY_GAP * 2.0, "the parts are spread on both sides of the stock (%.2f m wide)" % spread)
	views.queue_free()
	ents.queue_free()


static func _mesh_nodes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n == null:
		return out
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_mesh_nodes(c))
	return out


static func _meshes(n: Node) -> int:
	return _mesh_nodes(n).size()

