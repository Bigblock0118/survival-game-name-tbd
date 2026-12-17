extends RefCounted
## Smoke checks for the knapping and carving look (CraftLook on the craft
## panel, WorkpieceModels in the world): a part-worked chert hand axe and oak
## digging stick build one shaped piece that is thickest inside and thin at
## the rim, lie on the ground, and leave one flake or shaving per struck cell;
## chips thrown on the panel fly off and run out. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t) -> void:
	print("-- knapping and carving look")
	var s := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", "chert", "flawed"), Vector3.ZERO, "stone")
	Crafting.choose(s, "hand_axe")
	var wd := Crafting.make_workpiece(Gathering.stack_of("stick", "oak", "seasoned"), Vector3.ZERO, "wood")
	Crafting.choose(wd, "basic_digging_stick")
	t.check(CraftLook.kind_of(s) == "stone" and CraftLook.kind_of(wd) == "wood", "a chert workpiece is drawn as stone, a stick as wood")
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
		t.check(m.get_surface_count() == 1 and absf(ab.position.y) < 0.001 and ab.size.y > 0.01 and ab.size.y < 0.1 and deep >= 2,
			"%s: the worked piece is one shaped mesh on the ground, thickest inside (%s, depth %d)" % [CraftLook.kind_of(e), ab, deep])
		var bits := WorkpieceModels.debitage(e)
		t.check(bits.size() == struck and WorkpieceModels.debitage(e) == bits,
			"%s: one flake or shaving lies by the piece per struck cell, in the same place each rebuild" % CraftLook.kind_of(e))
		# Striking where it lies: a look ray from above onto a cell's middle
		# picks that cell, and its highlight box sits over it.
		e["pos"] = Vector3(3.0, 1.0, -2.0)
		var want := int(e["w"]) + 1
		var mid := WorkpieceModels.cell_box(e, want).get_center()
		var eye := mid + Vector3(0.3, 1.2, 0.4)
		var got := WorkpieceModels.cell_at(e, eye, (Vector3(mid.x, 1.0 + 0.03, mid.z) - eye).normalized())
		var miss := WorkpieceModels.cell_at(e, eye, (Vector3(mid.x + 2.0, 1.0, mid.z) - eye).normalized())
		t.check(got == want and miss == -1, "%s: aiming at the piece where it lies picks the cell under the crosshair (%d, wanted %d; off the piece %d)" % [CraftLook.kind_of(e), got, want, miss])
		var chips := CraftLook.make_chips(e, 0, 34.0)
		var start: Vector2 = chips[0][0]
		chips = CraftLook.step_chips(chips, 0.1)
		var moved := not chips.is_empty() and (chips[0][0] as Vector2).distance_to(start) > 1.0
		for k in 20:
			chips = CraftLook.step_chips(chips, 0.05)
		t.check(moved and chips.is_empty(), "%s: struck chips fly off the grid and run out" % CraftLook.kind_of(e))
