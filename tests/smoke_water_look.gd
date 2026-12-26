extends RefCounted
## Smoke checks for the water look (water.gdshader): the mesher writes each
## water top corner's depth and bank share for the depth tint and shore foam,
## and the flow map's white water marks steps in the water surface. Own file
## so parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t) -> void:
	print("-- water look")
	# A padded 18x18x18 block: water 3 deep over a bed in x < 9, dry bank beyond.
	var pad := PackedInt32Array()
	pad.resize(ChunkMesher.P * ChunkMesher.P2)
	pad.fill(VoxelDefs.AIR)
	for z in ChunkMesher.P:
		for x in ChunkMesher.P:
			for y in 5:
				var p := x + z * ChunkMesher.P + y * ChunkMesher.P2
				if y < 2 or x >= 9:
					pad[p] = VoxelDefs.LIMESTONE
				else:
					pad[p] = VoxelDefs.WATER
	var open := ChunkMesher._water_corner(pad, 4, 4, 4)
	var shore := ChunkMesher._water_corner(pad, 9, 4, 4)
	t.check(is_equal_approx(open.x, 3.0) and is_zero_approx(open.y), "open water corners carry its depth and no bank (%s)" % open)
	t.check(shore.y > 0.4 and shore.x < open.x, "a corner on the bank is shallower and marked as shore (%s)" % shore)
	_own_depth(t)
	# White water: a 6-wide strip whose surface drops a block halfway.
	var w := 6
	var d := 12
	var tops := PackedInt32Array()
	tops.resize(w * d)
	var wet := PackedInt32Array()
	for z in d:
		for x in w:
			tops[x + z * w] = 20 if z < 6 else 19
			wet.append(x + z * w)
	var white := ChunkRenderer.white_water(tops, wet, w, d)
	t.check(white[2 + 5 * w] >= 0.99 and white[2 + 6 * w] >= 0.99, "white water at the lip and foot of a step in the surface")
	t.check(white[2 + 0 * w] < 0.01 and white[2 + 11 * w] < 0.01, "no white water far from the step")
	t.check(white[2 + 8 * w] > 0.0 and white[2 + 8 * w] < white[2 + 6 * w], "it fades away from the step")


## A sea bed that steps down half a metre (Kyle, 2026-12-26: a "Sea" block
## at the shore with no water to be seen): water 1 m deep over whole blocks
## in x < 9, 1.5 m deep over wet half blocks beyond. The half counts in the
## corner depths, and every water top is marked with its own column's depth,
## which the tide is taken from.
static func _own_depth(t) -> void:
	var pad := PackedInt32Array()
	pad.resize(ChunkMesher.P * ChunkMesher.P2)
	pad.fill(VoxelDefs.LIMESTONE)
	var coff := PackedInt32Array()
	coff.resize(pad.size())
	coff.fill(-1)
	var cells := PackedInt32Array()
	for z in ChunkMesher.P:
		for x in ChunkMesher.P:
			var p := x + z * ChunkMesher.P + 5 * ChunkMesher.P2
			pad[p] = VoxelDefs.WATER
			if x >= 9:
				var q := p - ChunkMesher.P2
				pad[q] = ChunkMesher.SUBDIV
				coff[q] = cells.size()
				for i in 8:
					cells.append(VoxelDefs.WATER if i >= 4 else VoxelDefs.LIMESTONE)
	var shallow := ChunkMesher._water_corner(pad, 5, 5, 5, coff, cells).x
	var edge := ChunkMesher._water_corner(pad, 9, 5, 5, coff, cells).x
	var deeper := ChunkMesher._water_corner(pad, 13, 5, 5, coff, cells).x
	t.check(is_equal_approx(shallow, 1.0) and is_equal_approx(edge, 1.25) and is_equal_approx(deeper, 1.5),
		"a wet half block under the water counts in its depth (%s, %s, %s)" % [shallow, edge, deeper])
	var marks: Array[float] = []
	for x: int in [8, 9]:   # the two columns that meet at the step
		var wc := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
		var p := x + 5 * ChunkMesher.P + 5 * ChunkMesher.P2
		wc = _marked(wc, pad, coff, cells, p)
		marks.append(snappedf(wc[0].r * ChunkMesher.WATER_OWN, 0.01))
		t.check(is_equal_approx(wc[0].r, wc[3].r) and is_equal_approx(wc[0].a, 1.0), "all of a water top carries its own column's depth, its daylight kept")
	t.check(is_equal_approx(marks[0], 1.0) and is_equal_approx(marks[1], 1.5),
		"at a step in the bed each side keeps its own depth, so a tide 1 m out bares only the shallow side (%s)" % [marks])
	var src := FileAccess.get_file_as_string("res://scripts/world/water.gdshader")
	t.check(src.contains("uniform float own_m = %.1f;" % ChunkMesher.WATER_OWN), "the water shader reads the depth at the mesher's scale")


static func _marked(wc: PackedColorArray, pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array, p: int) -> PackedColorArray:
	ChunkMesher._mark_own(wc, 0, pad, coff, cells, 0.0, p, 0, 0)
	return wc
