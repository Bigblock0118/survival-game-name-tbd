class_name ShoreDamp
extends RefCounted
## The damp band on the ground beside water (asked for by Block, 2026-12-28):
## about 0.35 m of bank, beach and shore darker and glossier than the rest, so
## land doesn't meet water in a hard dry cut. Worked out by the mesher on its
## worker threads (static, touches only its arguments): each vertex carries how
## near a water surface's edge it lies, 2 on it, 1 half a metre off, 0 further,
## in the bits of UV.x under the face's look (128ths; ChunkMesher._layer), and
## blocks.gdshader draws the band from the value between the vertices. No new
## vertex data, no texture and no draw call.

const P := 18                # the padded chunk's side (ChunkMesher)
const P2 := P * P
const S := 41                # the half-metre lattice's side: 2 a block, and room for the reach
const WATER := 10            # VoxelDefs.WATER, SUBDIV (literals: this runs on worker threads)
const SUBDIV := 255
const STEP := 1.0 / 128.0


## Mark the block mesh's vertices `vv` in `uu`. Returns how many were marked.
static func mark(vv: PackedVector3Array, uu: PackedVector2Array, pad: PackedInt32Array, coff: PackedInt32Array, cells: PackedInt32Array) -> int:
	if vv.is_empty() or not (pad.has(WATER) or cells.has(WATER)):
		return 0
	var near := PackedByteArray()
	var low := S
	var high := -1
	# Each piece of a water surface's edge, as the lattice point of its top's
	# low corner (block (1, 1, 1) starts at point (4, 4, 4)) and its width.
	var at := PackedInt32Array()
	for y in P:
		for z in P:
			var row := z * P + y * P2
			for x in P:
				var p := row + x
				var m: int = pad[p]
				if m == WATER:
					if y < P - 1 and pad[p + P2] == WATER:
						continue
					if x > 0 and x < P - 1 and z > 0 and z < P - 1 and pad[p - 1] == WATER and pad[p + 1] == WATER \
							and pad[p - P] == WATER and pad[p + P] == WATER and pad[p - P - 1] == WATER and pad[p - P + 1] == WATER \
							and pad[p + P - 1] == WATER and pad[p + P + 1] == WATER:
						continue   # open water all round
					at.append_array([x * 2 + 2, y * 2 + 4, z * 2 + 2, 2])
				elif m == SUBDIV:
					var co: int = coff[p]
					for c in 8:
						if cells[co + c] == WATER and (cells[co + c + 4] != WATER if c < 4 else (y == P - 1 or pad[p + P2] != WATER)):
							at.append_array([x * 2 + 2 + (c & 1), y * 2 + 3 + (c >> 2), z * 2 + 2 + ((c >> 1) & 1), 1])
	if at.is_empty():
		return 0
	near.resize(S * S * S)
	for i in range(0, at.size(), 4):
		var y: int = at[i + 1]
		low = mini(low, y)
		high = maxi(high, y + 1)
		for up in 2:
			for z in range(at[i + 2] - 1, at[i + 2] + at[i + 3] + 2):
				var k := (y + up) * S * S + z * S + at[i] - 1
				for n in at[i + 3] + 3:
					near[k + n] = 1
	for i in range(0, at.size(), 4):
		for z in range(at[i + 2], at[i + 2] + at[i + 3] + 1):
			var k := at[i + 1] * S * S + z * S + at[i]
			for n in at[i + 3] + 1:
				near[k + n] = 2
	var y0 := (low - 4) * 0.5 - 0.01
	var y1 := (high - 4) * 0.5 + 0.01
	var marked := 0
	for i in vv.size():
		var v: Vector3 = vv[i]
		if v.y < y0 or v.y > y1:
			continue
		var n: int = near[(roundi(v.y * 2.0) + 4) * S * S + (roundi(v.z * 2.0) + 4) * S + roundi(v.x * 2.0) + 4]
		if n > 0:
			uu[i] += Vector2(n * STEP, 0.0)
			marked += 1
	return marked
