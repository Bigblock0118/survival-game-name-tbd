class_name ChunkVisibility
extends RefCounted
## Chunks nobody can see are not drawn (question 1623, decided by Block,
## 2026-12-21: "build the face-connection search now"). The search Minecraft
## uses for caves (Tommaso Checchi's "advanced cave culling"):
##
## - Each chunk keeps which pairs of its six faces are joined by open space
##   inside it (`faces_of`, 15 bits, worked out by the mesher on a worker
##   thread): open means anything not an opaque full block (air, water, cells
##   of a dug block, shaped pieces), so a chunk is never wrongly hidden.
## - From the camera's chunk, a breadth-first search steps into a
##   neighbouring chunk through a face only if the chunk it is in joins the
##   face it came in by to the face it leaves by, and never steps back
##   against a direction it has already gone (`search_grid`, on a worker
##   thread). A chunk the search doesn't reach can't be seen from the
##   camera's chunk.
## - `ChunkRenderer` draws such a chunk's own node for shadows only, so the
##   shadows it casts on ground that can be seen stay the same.
##
## Chunks without a mesh count as open when they are all air and closed when
## they are all opaque; chunks not known yet count as open.
## Faces are numbered as in the mesher: 0 +x, 1 -x, 2 +y, 3 -y, 4 +z, 5 -z.

const ALL := 0x7FFF               # every pair of faces joined
const P := 18                     # the mesher's padded edge (ChunkMesher.P)
const P2 := 324
const DIRS := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


## Bit of the pair of faces a and b (a != b).
static func pair_bit(a: int, b: int) -> int:
	var lo := mini(a, b)
	var hi := maxi(a, b)
	# Pairs in order (0,1) (0,2) .. (0,5) (1,2) .. (4,5).
	var i := lo * 5 - (lo * (lo - 1)) / 2 + (hi - lo - 1)
	return 1 << i


static func joins(conn: int, a: int, b: int) -> bool:
	return (conn & pair_bit(a, b)) != 0


## Which pairs of the chunk's faces are joined by open space inside it, from
## the mesher's padded materials (`pad`, edge P) and its opaque table.
## Worker thread: packed arrays and locals only.
static func faces_of(pad: PackedInt32Array, op: PackedByteArray) -> int:
	var n := 16
	var seen := PackedByteArray()
	seen.resize(n * n * n)
	var open := 0
	var shut := 0
	for y in n:
		for z in n:
			for x in n:
				if op[pad[(x + 1) + (z + 1) * P + (y + 1) * P2]] == 1:
					seen[x + z * n + y * n * n] = 1
					shut += 1
				else:
					open += 1
	if shut == 0:
		return ALL
	if open == 0:
		return 0
	var conn := 0
	var stack := PackedInt32Array()
	for start in n * n * n:
		if seen[start] == 1:
			continue
		seen[start] = 1
		stack.resize(0)
		stack.append(start)
		var faces := 0
		while not stack.is_empty():
			Crumb.n = 129
			var i: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			var x := i % n
			var z := (i / n) % n
			var y := i / (n * n)
			if x == n - 1:
				faces |= 1
			elif seen[i + 1] == 0:
				seen[i + 1] = 1
				stack.append(i + 1)
			if x == 0:
				faces |= 2
			elif seen[i - 1] == 0:
				seen[i - 1] = 1
				stack.append(i - 1)
			if y == n - 1:
				faces |= 4
			elif seen[i + n * n] == 0:
				seen[i + n * n] = 1
				stack.append(i + n * n)
			if y == 0:
				faces |= 8
			elif seen[i - n * n] == 0:
				seen[i - n * n] = 1
				stack.append(i - n * n)
			if z == n - 1:
				faces |= 16
			elif seen[i + n] == 0:
				seen[i + n] = 1
				stack.append(i + n)
			if z == 0:
				faces |= 32
			elif seen[i - n] == 0:
				seen[i - n] = 1
				stack.append(i - n)
		for a in 6:
			if faces & (1 << a) == 0:
				continue
			for b in range(a + 1, 6):
				if faces & (1 << b) != 0:
					conn |= pair_bit(a, b)
		if conn == ALL:
			break
	return conn


## Chunks the camera could see, on a grid of `w` x `w` chunk columns (x, z)
## `h` chunks high: `conn` holds each chunk's faces_of at
## x + z * w + y * w * w (ALL where not known). Returns a byte per chunk,
## 1 where a line from the start chunk could reach it.
## A straight line of sight never turns back on an axis, so a step never goes
## against a direction the path has already gone; and it passes from the face
## a chunk was entered by to the face it leaves by only through open space,
## so only if the chunk joins those faces. Unlike the usual one visit per
## chunk, a chunk is visited again when reached with fewer directions used up
## (a path that already went up can't come down, one that didn't still can),
## so no chunk a line can reach is left out.
## Worker thread: packed arrays and locals only.
static func search_grid(conn: PackedInt32Array, w: int, h: int, sx: int, sy: int, sz: int) -> PackedByteArray:
	var n := w * w * h
	var reached := PackedByteArray()
	reached.resize(n)
	# Per chunk and entry face (6 = any, for chunks open all through), a bit
	# for each set of directions it was reached with.
	var seen := PackedInt64Array()
	seen.resize(n * 7)
	var step := PackedInt32Array([1, -1, w * w, -w * w, w, -w])
	var q := PackedInt32Array()
	var start := sx + sz * w + sy * w * w
	reached[start] = 1
	q.append(start * 512 + 6 * 64)
	var head := 0
	while head < q.size():
		Crumb.n = 130
		var st: int = q[head]
		head += 1
		var i := st >> 9
		var came := (st >> 6) & 7
		var went := st & 63
		var c: int = conn[i]
		var x := i % w
		var z := (i / w) % w
		var y := i / (w * w)
		for f in 6:
			if went & (1 << (f ^ 1)) != 0:
				continue
			if came < 6 and c != ALL and (c & pair_bit(came, f)) == 0:
				continue
			if f == 0 and x == w - 1 or f == 1 and x == 0 or f == 2 and y == h - 1 \
					or f == 3 and y == 0 or f == 4 and z == w - 1 or f == 5 and z == 0:
				continue
			var j := i + step[f]
			var nw := went | (1 << f)
			var ncame := 6 if conn[j] == ALL else (f ^ 1)
			# Skip if reached already through this face with a subset of these
			# directions (that path can go everywhere this one can).
			var vis: int = seen[j * 7 + ncame]
			var sub := nw
			var covered := false
			while true:
				Crumb.n = 131
				if vis & (1 << sub) != 0:
					covered = true
					break
				if sub == 0:
					break
				sub = (sub - 1) & nw
			if covered:
				continue
			seen[j * 7 + ncame] = vis | (1 << nw)
			reached[j] = 1
			q.append(j * 512 + ncame * 64 + nw)
	return reached


## Chunks whose reach changed between two search grids (each with its corner
## column `o`, chunk coords, and width `w`; `h` high): x, y, z, 1 if now hidden
## or 0 if now seen, four ints a chunk. A chunk off a grid counts as seen.
## Worker thread: packed arrays and locals only.
static func changes(prev: PackedByteArray, po: Vector2i, pw: int, cur: PackedByteArray, co: Vector2i, cw: int, h: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for y in h:
		for z in cw:
			for x in cw:
				var now_hidden := cur[x + z * cw + y * cw * cw] == 0
				var px := x + co.x - po.x
				var pz := z + co.y - po.y
				var was_hidden := false
				if not prev.is_empty() and px >= 0 and pz >= 0 and px < pw and pz < pw:
					was_hidden = prev[px + pz * pw + y * pw * pw] == 0
				if now_hidden != was_hidden:
					out.append_array(PackedInt32Array([x + co.x, y, z + co.y, 1 if now_hidden else 0]))
	if prev.is_empty():
		return out
	for y in h:
		for z in pw:
			for x in pw:
				var cx := x + po.x - co.x
				var cz := z + po.y - co.y
				if cx >= 0 and cz >= 0 and cx < cw and cz < cw:
					continue
				if prev[x + z * pw + y * pw * pw] == 0:
					out.append_array(PackedInt32Array([x + po.x, y, z + po.y, 0]))
	return out
