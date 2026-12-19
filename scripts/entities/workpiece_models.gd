class_name WorkpieceModels
extends RefCounted
## How a knapped or carved workpiece looks lying in the world (asked for by
## Block): the stock as one solid piece, thickest in the middle and thinning
## to its edges, instead of a cube per grid cell. Stone gets a lens-shaped
## biface with flat facets (flake scars), a pale cortex where the nodule was
## never worked and a dark fresh edge where it was; wood is rounded like a
## stick, with pale fresh-cut faces where it was carved and bark elsewhere.
## Pieces struck off lie scattered round it as flakes or shavings (the
## debitage). Looks only: nothing here reads or changes game state.

const SPAN_M := 0.42          # the grid's longer side, in metres
const STONE_T := 0.06         # thickest point of a stone piece
const WOOD_T := 0.05
const EDGE_T := 0.12          # edge thickness as a share of the thickest point
const BODY := 0.7             # vertex colour of the piece's body
const WASTE := Color(0.62, 0.58, 0.56)   # stock outside the outline, darker


## The surface tint for a workpiece's stock (see the vertex colours in mesh).
static func tint_of(e: Dictionary) -> Color:
	var c := EntityViews.item_color(e["src"]) * (1.25 / BODY)
	c.a = 1.0
	return c


## Thickness profile over the grid: each present cell's distance (in cells)
## to the nearest cell that isn't stock, by breadth-first search.
static func distances(e: Dictionary) -> PackedInt32Array:
	var w := int(e["w"])
	var h := int(e["h"])
	var d := PackedInt32Array()
	d.resize(w * h)
	var queue: Array[int] = []
	for y in h:
		for x in w:
			var i := y * w + x
			if Crafting.cell(e, x, y) != "#":
				d[i] = 0
				continue
			d[i] = -1
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if Crafting.cell(e, x + o.x, y + o.y) != "#":
					d[i] = 1
					break
			if d[i] == 1:
				queue.append(i)
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % w
		var y := i / w
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + o.x
			var ny: int = y + o.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var j := ny * w + nx
			if d[j] == -1:
				d[j] = d[i] + 1
				queue.append(j)
	return d


## Thickness at each cell centre from `distances`: a lens (stone) or a round
## (wood) profile, 0 where there is no stock.
static func cell_heights(dist: PackedInt32Array, stone: bool) -> PackedFloat32Array:
	var maxd := 1
	for v in dist:
		maxd = maxi(maxd, v)
	var top_t := STONE_T if stone else WOOD_T
	var cell_t := PackedFloat32Array()
	cell_t.resize(dist.size())
	for i in dist.size():
		if dist[i] <= 0:
			continue
		var f := float(dist[i]) / float(maxd)
		var s := sqrt(f) if not stone else f * (2.0 - f)
		cell_t[i] = top_t * (EDGE_T + (1.0 - EDGE_T) * s)
	return cell_t


## The outline to keep, drawn on the piece where it lies (knapping and
## carving in the world; Block, 2026-12-19): pairs of points, a dash along
## each cell edge between a cell inside the outline and one outside it (or
## the stock's rim), just above the surface there. With `rim`, the edge of
## the stock itself instead (the blank, for the pick list's preview while the
## piece still lies as it was laid).
static func outline_lines(e: Dictionary, rim := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var r := Crafting.recipe_of(e)
	if r.is_empty() or r["kind"] != "pattern" or int(e.get("w", 0)) == 0:
		return out
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := SPAN_M / float(maxi(w, h))
	var p: Vector3 = e["pos"]
	var stone := CraftLook.kind_of(e) == "stone"
	var cell_t := cell_heights(distances(e), stone)
	var lift := 0.004 + (STONE_T if stone else WOOD_T) * 0.06
	for y in h:
		for x in w:
			if (Crafting.cell(e, x, y) if rim else Crafting.outline(e, x, y)) != "#":
				continue
			var t := cell_t[y * w + x] * (1.22 if stone else 1.0) + lift
			var x0 := p.x + (x - w * 0.5) * cs
			var z0 := p.z + (y - h * 0.5) * cs
			# [neighbour offset, edge start, edge end] in cells from (x0, z0).
			for side in [[Vector2i(0, -1), Vector2(0, 0), Vector2(1, 0)], [Vector2i(0, 1), Vector2(0, 1), Vector2(1, 1)],
					[Vector2i(-1, 0), Vector2(0, 0), Vector2(0, 1)], [Vector2i(1, 0), Vector2(1, 0), Vector2(1, 1)]]:
				var n: Vector2i = side[0]
				var nk := Crafting.cell(e, x + n.x, y + n.y) if rim else Crafting.outline(e, x + n.x, y + n.y)
				if nk == "#" and x + n.x >= 0 and y + n.y >= 0 and x + n.x < w and y + n.y < h:
					continue
				var a: Vector2 = side[1]
				var b: Vector2 = side[2]
				# A dash: the middle 70% of the edge, so corners read as a dashed line.
				var da := a.lerp(b, 0.15)
				var db := a.lerp(b, 0.85)
				out.append(Vector3(x0 + da.x * cs, p.y + t, z0 + da.y * cs))
				out.append(Vector3(x0 + db.x * cs, p.y + t, z0 + db.y * cs))
	return out


## The piece's top surface as a height field over the grid's corners, its
## rim walls down to the ground, coloured per vertex (cortex or bark, worked
## faces, body). Stone is flat shaded so the facets show.
static func mesh(e: Dictionary) -> ArrayMesh:
	var w := int(e["w"])
	var h := int(e["h"])
	var stone := CraftLook.kind_of(e) == "stone"
	var cs := SPAN_M / float(maxi(w, h))
	var dist := distances(e)
	var top_t := STONE_T if stone else WOOD_T
	var cell_t := cell_heights(dist, stone)
	# Corner heights: the mean of the present cells around each corner, with
	# a little seeded wobble on stone (uneven flake scars).
	var ch := PackedFloat32Array()
	ch.resize((w + 1) * (h + 1))
	var shift := PackedVector2Array()   # outer corners pulled in, so the rim is no staircase
	shift.resize((w + 1) * (h + 1))
	var corner_col := []   # per corner: worked, skin or body
	corner_col.resize((w + 1) * (h + 1))
	for cy in h + 1:
		for cx in w + 1:
			var sum := 0.0
			var n := 0
			var open := false
			var pull := Vector2.ZERO
			var cc := 0   # 2 worked, 1 skin, 0 body
			for o in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
				var x: int = cx + o.x
				var y: int = cy + o.y
				var g := Crafting.cell(e, x, y)
				if x >= 0 and y >= 0 and x < w and y < h and dist[y * w + x] > 0:
					sum += cell_t[y * w + x]
					n += 1
					pull += Vector2(o) + Vector2(0.5, 0.5)
				else:
					open = true
					cc = maxi(cc, 2 if g == "." else 1)
			corner_col[cy * (w + 1) + cx] = cc
			if n == 1:
				shift[cy * (w + 1) + cx] = pull * 0.45 * cs
			var t := sum / maxf(1.0, n)
			if open:
				t = minf(t, top_t * EDGE_T * 1.4)
			elif stone:
				t *= 1.0 + 0.4 * (_hash(cx * 7 + cy * 13 + int(e.get("id", 0))) - 0.5)
			ch[cy * (w + 1) + cx] = t
	# Vertex colours stay within 0..1 (stored as bytes): the material's tint
	# is raised by 1 / BODY to make up for it (tint_of).
	var body := Color(BODY, BODY, BODY)
	if not stone:
		body = Color(0.42, 0.36, 0.3)   # an uncarved stick is all bark
	var worked := Color(0.5, 0.5, 0.53) if stone else Color(1.0, 0.94, 0.84)
	var skin := Color(0.88, 0.85, 0.8) if stone else Color(0.36, 0.3, 0.26)
	var cols := [body, skin, worked]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not stone:
		st.set_smooth_group(0)
	var marked := not Crafting.recipe_of(e).is_empty()
	var ox := -w * 0.5 * cs
	var oz := -h * 0.5 * cs
	var corner := func(cx: int, cy: int) -> Vector3:
		var k := cy * (w + 1) + cx
		return Vector3(ox + cx * cs + shift[k].x, ch[k], oz + cy * cs + shift[k].y)
	var ccol := func(cx: int, cy: int) -> Color:
		return cols[int(corner_col[cy * (w + 1) + cx])]
	for y in h:
		for x in w:
			if dist[y * w + x] <= 0:
				continue
			var a: Vector3 = corner.call(x, y)
			var b: Vector3 = corner.call(x + 1, y)
			var cc: Vector3 = corner.call(x + 1, y + 1)
			var d: Vector3 = corner.call(x, y + 1)
			if stone:
				st.set_smooth_group(0xFFFFFFFF)   # flat: each triangle its own facet
			# Split the quad along its higher diagonal so ridges run lengthwise.
			var ca: Color = ccol.call(x, y)
			var cb: Color = ccol.call(x + 1, y)
			var cc2: Color = ccol.call(x + 1, y + 1)
			var cd: Color = ccol.call(x, y + 1)
			if marked and Crafting.outline(e, x, y) != "#":
				# Stock still to come off: a little darker, so the shape to
				# keep shows on the piece itself.
				ca *= WASTE
				cb *= WASTE
				cc2 *= WASTE
				cd *= WASTE
			if (a.y + cc.y) >= (b.y + d.y):
				_tri3(st, a, b, cc, ca, cb, cc2)
				_tri3(st, a, cc, d, ca, cc2, cd)
			else:
				_tri3(st, a, b, d, ca, cb, cd)
				_tri3(st, b, cc, d, cb, cc2, cd)
			# Rim walls down to the ground on open sides.
			var rim := (worked if stone else skin) * 0.85
			if Crafting.cell(e, x, y - 1) != "#":
				_wall(st, b, a, rim)
			if Crafting.cell(e, x + 1, y) != "#":
				_wall(st, cc, b, rim)
			if Crafting.cell(e, x, y + 1) != "#":
				_wall(st, d, cc, rim)
			if Crafting.cell(e, x - 1, y) != "#":
				_wall(st, a, d, rim)
	st.generate_normals()
	var m := st.commit()
	return m if m.get_surface_count() > 0 else ArrayMesh.new()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	# Godot's front faces wind clockwise seen from outside.
	for v in [a, b, c]:
		st.set_color(col)
		st.add_vertex(v)


static func _tri3(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


static func _wall(st: SurfaceTool, a: Vector3, b: Vector3, col: Color) -> void:
	var a0 := Vector3(a.x, 0.0, a.z)
	var b0 := Vector3(b.x, 0.0, b.z)
	_tri(st, a, b0, a0, col)
	_tri(st, a, b, b0, col)


## The cell of a pattern workpiece under a look ray (striking it where it
## lies; asked for by Block), or -1: the ray meets the piece's working plane
## a little above the ground over a cell of the grid.
static func cell_at(e: Dictionary, origin: Vector3, dir: Vector3) -> int:
	var r := Crafting.recipe_of(e)
	if r.is_empty() or r["kind"] != "pattern" or int(e.get("w", 0)) == 0 or absf(dir.y) < 0.05:
		return -1
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := SPAN_M / float(maxi(w, h))
	var p: Vector3 = e["pos"]
	var plane_y := p.y + 0.6 * (STONE_T if CraftLook.kind_of(e) == "stone" else WOOD_T)
	var t := (plane_y - origin.y) / dir.y
	if t <= 0.0:
		return -1
	var hit := origin + dir * t - p
	var x := floori(hit.x / cs + w * 0.5)
	var y := floori(hit.z / cs + h * 0.5)
	if x < 0 or y < 0 or x >= w or y >= h:
		return -1
	return y * w + x


## A cell's box in the world (for the aimed-cell highlight), up to the
## piece's height there.
static func cell_box(e: Dictionary, i: int) -> AABB:
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := SPAN_M / float(maxi(w, h))
	var p: Vector3 = e["pos"]
	var top := STONE_T if CraftLook.kind_of(e) == "stone" else WOOD_T
	return AABB(p + Vector3((i % w - w * 0.5) * cs, 0.0, (i / w - h * 0.5) * cs), Vector3(cs, top * 0.8, cs))


## Where the struck-off pieces lie: one [position, yaw, size] per removed cell
## ('.'), thrown a little outward from where it came off, seeded by the
## workpiece and cell so they stay put between rebuilds.
static func debitage(e: Dictionary) -> Array:
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := SPAN_M / float(maxi(w, h))
	var out := []
	var seed := int(e.get("id", 0)) * 977
	for y in h:
		for x in w:
			if Crafting.cell(e, x, y) != ".":
				continue
			var i := y * w + x
			var p := Vector2((x - w * 0.5 + 0.5) * cs, (y - h * 0.5 + 0.5) * cs)
			var out_dir := p.normalized() if p.length() > 0.001 else Vector2(1, 0)
			out_dir = out_dir.rotated((_hash(seed + i) - 0.5) * 1.6)
			p += out_dir * (0.04 + 0.12 * _hash(seed + i * 3 + 1))
			out.append([Vector3(p.x, 0.0, p.y), _hash(seed + i * 5 + 2) * TAU, cs * (0.7 + 0.6 * _hash(seed + i * 7 + 3))])
	return out


## A small chip or shaving lying flat: a thin wedge (stone) or curled sliver.
static func chip_mesh(stone: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if stone:
		var pts := [Vector3(0.6, 0.004, 0), Vector3(-0.35, 0.004, 0.45), Vector3(-0.4, 0.004, -0.4)]
		var top := Vector3(-0.05, 0.12, 0.0)
		var c := Color(BODY, BODY, BODY)
		_tri(st, pts[0], pts[1], top, c)
		_tri(st, pts[1], pts[2], top, c)
		_tri(st, pts[2], pts[0], top, c)
	else:
		# A curl: a strip bent round an arc.
		var n := 6
		for k in n:
			var a0 := PI * 1.2 * k / n
			var a1 := PI * 1.2 * (k + 1) / n
			var p0 := Vector3(cos(a0) * 0.3, 0.02 + sin(a0) * 0.18 + 0.18, 0)
			var p1 := Vector3(cos(a1) * 0.3, 0.02 + sin(a1) * 0.18 + 0.18, 0)
			var dz := Vector3(0, 0, 0.35)
			_tri(st, p0 - dz, p1 - dz, p1 + dz, Color(1.0, 0.95, 0.85))
			_tri(st, p0 - dz, p1 + dz, p0 + dz, Color(1.0, 0.95, 0.85))
			_tri(st, p1 + dz, p1 - dz, p0 - dz, Color(1.0, 0.95, 0.85))
			_tri(st, p0 + dz, p1 + dz, p0 - dz, Color(1.0, 0.95, 0.85))
	st.generate_normals()
	return st.commit()


static func _hash(n: int) -> float:
	var x := (n * 374761393 + 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float(x % 10007) / 10007.0
