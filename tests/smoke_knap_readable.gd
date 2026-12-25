extends RefCounted
## Smoke checks that a part-knapped stone reads clearly (Block, 2026-12-25:
## "Knapping voxels are to unclear some voxels look gone when they aren't"),
## for every knapping stone: each cell still there stands at least
## WorkpieceModels.MIN_CUBES_STONE cubes tall, the flakes struck off lie
## outside the blank and lower than any stock, the stock's edge cubes catch
## the light, and stone outside the outline is drawn in its plain colours
## (not darker). Found and run by tests/step_finder.gd as smoke_knap_readable.


static func run(t) -> void:
	print("-- knapping pieces read clearly")
	for stone in ["chert", "flint", "quartzite", "quartz", "basalt", "obsidian"]:
		var e := Crafting.make_workpiece(Gathering.stack_of("chert_nodule", stone, "flawed"), Vector3.ZERO, "stone")
		Crafting.choose(e, "hand_axe")
		e["id"] = 41
		var w := int(e["w"])
		var h := int(e["h"])
		# Strike off every other edge cell outside the outline, twice round.
		for pass_n in 2:
			var g: String = e["grid"]
			for i in g.length():
				if g[i] == "#" and (i + pass_n) % 2 == 0 and Crafting.outline(e, i % w, i / w) != "#" and Crafting.on_edge(e, i % w, i / w):
					g[i] = "."
			e["grid"] = g
		var grid: String = e["grid"]
		var v := WorkpieceModels.vox_size(e)
		var tops := WorkpieceModels.cell_tops(e)
		var low := INF
		var all_tall := true
		for i in grid.length():
			if grid[i] == "#":
				low = minf(low, tops[i])
				all_tall = all_tall and tops[i] >= WorkpieceModels.MIN_CUBES_STONE * v - 0.0001
		t.check(all_tall and low < INF, "%s: every cell still there stands at least %d cubes tall (lowest %.3f m)" % [stone, WorkpieceModels.MIN_CUBES_STONE, low])
		var bits := WorkpieceModels.debitage(e)
		var outside := not bits.is_empty()
		for b in bits:
			var at: Vector3 = b[0]
			var cs := WorkpieceModels.cell_size(e)
			outside = outside and Crafting.cell(e, floori(at.x / cs + w * 0.5), floori(at.z / cs + h * 0.5)) == " "
		t.check(outside, "%s: the %d flakes struck off lie outside the blank" % [stone, bits.size()])
		# The mesh's top faces: plain or lit palette colours only, some lit.
		var pal := WorkpieceModels.palette(e)
		var plain: Array = WorkpieceModels._toned(pal["rind"]) + WorkpieceModels._toned(pal["inside"]) + WorkpieceModels._toned([pal["scar"]])
		var lit: Array = WorkpieceModels._toned(WorkpieceModels._lit(pal["rind"])) + WorkpieceModels._toned(WorkpieceModels._lit(pal["inside"])) \
			+ WorkpieceModels._toned(WorkpieceModels._lit([pal["scar"]]))
		var m := WorkpieceModels.mesh(e)
		var arr := m.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var floor_y := WorkpieceModels.MIN_CUBES_STONE * v - 0.001
		var n_lit := 0
		var stray := 0
		var flake_top := 0.0
		for i in verts.size():
			if norms[i].y < 0.99:
				continue
			var c := cols[i]
			if verts[i].y < floor_y:
				flake_top = maxf(flake_top, verts[i].y)
				continue
			if _has(lit, c):
				n_lit += 1
			elif not _has(plain, c):
				stray += 1
		t.check(n_lit > 0 and stray == 0, "%s: the stock's edge cubes catch the light and no top is drawn darker (%d lit, %d other)" % [stone, n_lit, stray])
		t.check(flake_top > 0.0 and flake_top < floor_y, "%s: the flakes lie lower than any stock (%.3f vs %.3f m)" % [stone, flake_top, floor_y])


## Vertex colours come back from the mesh as 8 bits a channel.
static func _has(arr: Array, c: Color) -> bool:
	for a: Color in arr:
		if absf(a.r - c.r) < 0.006 and absf(a.g - c.g) < 0.006 and absf(a.b - c.b) < 0.006:
			return true
	return false
