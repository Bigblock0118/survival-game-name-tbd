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
