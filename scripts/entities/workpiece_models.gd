class_name WorkpieceModels
extends RefCounted
## How a knapped or carved workpiece looks lying in the world (asked for by
## Block): the stock as one solid piece, thickest in the middle and thinning
## to its edges, built of small cubes like the voxel items (Block, 2026-12-20:
## the piece looked nothing like the stone on the ground). Stone is drawn in
## its own stone's colours (`knap` in its by_material entry, the same
## palettes its ground model was made from): pale cortex where the stone was
## never worked, the stone inside showing where flakes came off. Wood is
## drawn in its bark, with pale fresh wood where it was carved (a split
## billet or stave shows its split face on top). Pieces struck off lie
## round it as flakes or shavings (the debitage), in the same mesh.
##
## Sizes (Block, 2026-12-20: "knapping and carving are too small"): a grid
## cell is CELL_STONE_M or CELL_WOOD_M across, whatever the grid, so a
## knapping stone's 8 x 8 blank lies 56 cm across (it was 42) and a stick's
## 3 x 12 lies 72 cm long (it was 42); each cell is VOX_STONE or VOX_WOOD
## cubes across (a rebuild after each strike stays a few milliseconds).
##
## Reading what is left (Block, 2026-12-25: "Knapping voxels are to unclear
## some voxels look gone when they aren't"): every stone cell still there
## stands at least MIN_CUBES_STONE cubes tall, its top cubes along the
## stock's edge catch the light (RIM_LIGHT, as a knapped edge does; the
## sides facing open ground half as much), stone
## outside the outline is no longer drawn darker, and the flakes struck off
## are smaller and thinner and lie outside the blank, so nothing inside the
## blank's footprint is a flake and nothing there that is stock looks like a
## hole or a flake.
## Looks only: nothing here reads or changes game state.

const CELL_STONE_M := 0.07    # one grid cell of a knapping piece, metres
const CELL_WOOD_M := 0.06     # one grid cell of a carving piece
const VOX_STONE := 3          # cubes across a cell of stone
const VOX_WOOD := 2           # and of wood
const STONE_T := 0.15         # thickest point of a stone piece
const WOOD_T_CELLS := 1.6     # thickest point of a wooden piece, in cells
const EDGE_T := 0.18          # edge thickness as a share of the thickest point
const WASTE := 0.86           # wood outside the outline is drawn this much darker
const MIN_CUBES_STONE := 2    # the lowest a stone cell still there is drawn, in cubes
const RIM_LIGHT := 0.55       # how far a stone piece's edge cubes lean toward RIM_PALE
const RIM_PALE := Color8(236, 232, 224)
const FLAKE_STONE := Vector2(0.4, 0.3)   # a stone flake's size in cells: least, and the most added
const FLAKE_WOOD := Vector2(0.7, 0.6)    # and a shaving's
const META := "survival_workpiece_mats"
const TOPS_META := "survival_workpiece_tops"

## Colours (as in the icons, 0-255) when the stock has no palette of its own.
const STONE_RIND := [Color8(222, 216, 204), Color8(206, 200, 188), Color8(232, 228, 218)]
const STONE_INSIDE := [Color8(150, 144, 146), Color8(122, 116, 120)]
const STONE_SCAR := Color8(176, 170, 170)
const FRESH_WOOD := [Color8(214, 184, 140), Color8(200, 168, 124), Color8(226, 198, 156)]
## Stock split from a log: its top is a split face, not bark.
const SPLIT_STOCK := ["billet", "bow_stave"]


## The surface tint for a stock's colour (the woven mats and coil pots,
## HandWorkModels, which still draw with the textured material).
static func tint_of(e: Dictionary) -> Color:
	var c := EntityViews.item_color(e["src"]) * (1.25 / 0.7)
	c.a = 1.0
	return c


static func is_stone(e: Dictionary) -> bool:
	return CraftLook.kind_of(e) == "stone"


## One grid cell's size in metres.
static func cell_size(e: Dictionary) -> float:
	return CELL_STONE_M if is_stone(e) else CELL_WOOD_M


## The thickest the piece gets, in metres.
static func top_t(e: Dictionary) -> float:
	return STONE_T if is_stone(e) else CELL_WOOD_M * WOOD_T_CELLS


## The size of one cube.
static func vox_size(e: Dictionary) -> float:
	return cell_size(e) / vox_of(e)


## Cubes across one cell.
static func vox_of(e: Dictionary) -> int:
	return VOX_STONE if is_stone(e) else VOX_WOOD


## The fewest cubes a cell still there is drawn tall, so a thin rim cell
## never reads as struck off.
static func min_cubes(e: Dictionary) -> int:
	return MIN_CUBES_STONE if is_stone(e) else 1


## The piece's footprint on the ground (x across the grid's width, z down
## its rows), in metres.
static func span(e: Dictionary) -> Vector2:
	var cs := cell_size(e)
	return Vector2(int(e.get("w", 0)) * cs, int(e.get("h", 0)) * cs)


## The box the piece takes in the world (aiming at it and picking it up):
## the shaped piece once knapping or carving is chosen, else the stock as it
## lies on the ground (a hide spreads over a metre), at least half a metre
## across.
static func aabb(e: Dictionary) -> AABB:
	var p: Vector3 = e["pos"]
	var r := Crafting.recipe_of(e)
	if not r.is_empty() and r["kind"] == "pattern" and int(e.get("w", 0)) > 0:
		var s := span(e) * 0.5 + Vector2(0.06, 0.06)
		return AABB(p - Vector3(s.x, 0, s.y), Vector3(s.x * 2.0, top_t(e) + 0.02, s.y * 2.0))
	var half := Vector2(0.25, 0.25)
	var tall := 0.12
	var look := ItemDefs.look_id(e["src"])
	if VoxelItems.has_model(look) and not VoxelItems.is_voxelized(look):
		var m := VoxelItems.mesh(look)
		if m != null:
			var b := m.get_aabb()
			var gs := GroundLook.scale_for(GroundLook.longest_of(m))
			# Turned by its id where it lies: the longer side either way.
			var reach := maxf(b.size.x, b.size.z) * gs * 0.5
			half = Vector2(maxf(half.x, reach), maxf(half.y, reach))
			tall = maxf(tall, b.size.y * gs)
	return AABB(p - Vector3(half.x, 0, half.y), Vector3(half.x * 2.0, tall, half.y * 2.0))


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


## Thickness at each cell centre: a lens (stone) or a round (wood) profile
## up to `top` metres, 0 where there is no stock.
static func cell_heights(dist: PackedInt32Array, stone: bool, top: float) -> PackedFloat32Array:
	var maxd := 1
	for v in dist:
		maxd = maxi(maxd, v)
	var cell_t := PackedFloat32Array()
	cell_t.resize(dist.size())
	for i in dist.size():
		if dist[i] <= 0:
			continue
		var f := float(dist[i]) / float(maxd)
		var s := sqrt(f) if not stone else f * (2.0 - f)
		cell_t[i] = top * (EDGE_T + (1.0 - EDGE_T) * s)
	return cell_t


## The height of each cell's top as drawn (its centre's thickness, to whole
## cubes), for aiming, the aimed-cell box and the outline.
## Kept for the last few pieces looked at, since aiming asks every frame.
static func cell_tops(e: Dictionary) -> PackedFloat32Array:
	if not Engine.has_meta(TOPS_META):
		Engine.set_meta(TOPS_META, {})
	var cache: Dictionary = Engine.get_meta(TOPS_META)
	var key := "%s|%s|%s|%s" % [e.get("id", 0), e["src"].get("item", ""), e.get("w", 0), e.get("grid", "")]
	if cache.has(key):
		return cache[key]
	var v := vox_size(e)
	var low := float(min_cubes(e))
	var t := cell_heights(distances(e), is_stone(e), top_t(e))
	for i in t.size():
		if t[i] > 0.0:
			t[i] = maxf(low, roundf(t[i] / v)) * v
	if cache.size() >= 16:
		cache.clear()
	cache[key] = t
	return t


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
	var cs := cell_size(e)
	var p: Vector3 = e["pos"]
	var tops := cell_tops(e)
	for y in h:
		for x in w:
			if (Crafting.cell(e, x, y) if rim else Crafting.outline(e, x, y)) != "#":
				continue
			var t := tops[y * w + x] + 0.006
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


## The stock's palettes: {rind: [Color], inside: [Color], scar: Color} for
## stone (from its by_material "knap" entry), {rind: bark, inside: fresh
## wood, split: bool} for wood.
static func palette(e: Dictionary) -> Dictionary:
	var src: Dictionary = e["src"]
	if is_stone(e):
		var k: Dictionary = ItemDefs.by_material(src).get("knap", {})
		return {"rind": _cols(k.get("rind", []), STONE_RIND), "inside": _cols(k.get("inside", []), STONE_INSIDE),
			"scar": (_cols([k["scar"]], [STONE_SCAR]) as Array)[0] if k.has("scar") else STONE_SCAR}
	var parts: Array = src.get("state", {}).get("parts", [])
	var mat := str((parts[0] as Dictionary).get("material", "")) if not parts.is_empty() else ""
	# The stock's own colour (as it lies on the ground), leaning toward its
	# species' bark (paler birch, darker oak), raised to the warm tan the
	# stick and billet models show in the world (the item colour alone came
	# out a dull grey under the sky's light).
	var bark := EntityViews.item_color(src)
	if TreeLogic.SPECIES.has(mat):
		bark = bark.lerp(TreeLogic.SPECIES[mat]["bark"], 0.3)
	bark = Color(minf(1.0, bark.r * 1.5), minf(1.0, bark.g * 1.5), minf(1.0, bark.b * 1.5))
	var barks := [bark, bark.darkened(0.12), bark.lightened(0.08)]
	return {"rind": barks, "inside": FRESH_WOOD, "scar": FRESH_WOOD[0], "split": str(src["item"]) in SPLIT_STOCK}


static func _cols(arr: Array, fallback: Array) -> Array:
	if arr.is_empty():
		return fallback
	var out := []
	for c in arr:
		out.append(Color8(int(c[0]), int(c[1]), int(c[2])))
	return out


static func _pick(arr: Array, n: int) -> Color:
	return arr[absi(n) % arr.size()]


## The piece as a field of cube columns: the top of each column follows the
## thickness profile (each corner the mean of the cells around it, the rim
## thin, a little seeded wobble on stone), the outer corners of the blank cut
## off, faces coloured per cube from the stock's palettes. The struck-off
## flakes or shavings lie round it in the same mesh. Base at y = 0, centred.
static func mesh(e: Dictionary) -> ArrayMesh:
	var w := int(e["w"])
	var h := int(e["h"])
	if w == 0 or h == 0:
		return ArrayMesh.new()
	var stone := is_stone(e)
	var cs := cell_size(e)
	var VOX := vox_of(e)
	var v := cs / VOX
	var top := top_t(e)
	var dist := distances(e)
	var cell_t := cell_heights(dist, stone, top)
	var pal := palette(e)
	var seed := int(e.get("id", 0))
	# Corner heights.
	var ch := PackedFloat32Array()
	ch.resize((w + 1) * (h + 1))
	var outer := PackedByteArray()   # 1 where only one cell meets the corner
	outer.resize((w + 1) * (h + 1))
	for cy in h + 1:
		for cx in w + 1:
			var sum := 0.0
			var n := 0
			for o in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
				var x: int = cx + o.x
				var y: int = cy + o.y
				if x >= 0 and y >= 0 and x < w and y < h and dist[y * w + x] > 0:
					sum += cell_t[y * w + x]
					n += 1
			var t := sum / maxf(1.0, n)
			if n < 4:
				t = minf(t, top * EDGE_T * 1.4)
			elif stone:
				t *= 1.0 + 0.3 * (_hash(cx * 7 + cy * 13 + seed) - 0.5)
			ch[cy * (w + 1) + cx] = t
			outer[cy * (w + 1) + cx] = 1 if n == 1 else 0
	# Where flakes came off: cells beside a struck one show the stone inside
	# (or fresh wood) on top.
	var fresh := PackedByteArray()
	fresh.resize(w * h)
	for y in h:
		for x in w:
			for o in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				if Crafting.cell(e, x + o.x, y + o.y) == ".":
					fresh[y * w + x] = 1
	var marked := not Crafting.recipe_of(e).is_empty()
	var low := min_cubes(e)
	# Column heights in cubes over the whole grid.
	var gw := w * VOX
	var gh := h * VOX
	var hv := PackedInt32Array()
	hv.resize(gw * gh)
	for y in h:
		for x in w:
			if dist[y * w + x] <= 0:
				continue
			var c00 := ch[y * (w + 1) + x]
			var c10 := ch[y * (w + 1) + x + 1]
			var c01 := ch[(y + 1) * (w + 1) + x]
			var c11 := ch[(y + 1) * (w + 1) + x + 1]
			for j in VOX:
				for i in VOX:
					# The blank's outer corners cut off (no staircase rim).
					var ci := -1
					if i == 0 and j == 0:
						ci = y * (w + 1) + x
					elif i == VOX - 1 and j == 0:
						ci = y * (w + 1) + x + 1
					elif i == 0 and j == VOX - 1:
						ci = (y + 1) * (w + 1) + x
					elif i == VOX - 1 and j == VOX - 1:
						ci = (y + 1) * (w + 1) + x + 1
					if ci >= 0 and outer[ci] == 1:
						continue
					var u := (i + 0.5) / VOX
					var q := (j + 0.5) / VOX
					var t := lerpf(lerpf(c00, c10, u), lerpf(c01, c11, u), q)
					hv[(y * VOX + j) * gw + x * VOX + i] = maxi(low, roundi(t / v))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var ox := -w * 0.5 * cs
	var oz := -h * 0.5 * cs
	var split := bool(pal.get("split", false))
	# Per cell, worked out once: what each cell is (0 not stock, 1 stock,
	# 2 struck off), how dark (wood outside the outline), and whether its
	# top shows the inside.
	var kind := PackedByteArray()
	kind.resize(w * h)
	var dims := PackedFloat32Array()
	dims.resize(w * h)
	var inner := PackedByteArray()
	inner.resize(w * h)
	var grid: String = e["grid"]
	for ci in w * h:
		var g := grid[ci]
		kind[ci] = 1 if g == "#" else (2 if g == "." else 0)
		dims[ci] = WASTE if marked and not stone and Crafting.outline(e, ci % w, ci / w) != "#" else 1.0
		inner[ci] = 1 if fresh[ci] == 1 or split else 0
	# Palettes in the voxel ground items' tone (see _quad).
	var rind := _toned(pal["rind"])
	var inside := _toned(pal["inside"])
	var scar: Color = (_toned([pal["scar"]]) as Array)[0]
	# The same, lit, for a stone piece's edge cubes.
	var rind_lit := _toned(_lit(pal["rind"]))
	var inside_lit := _toned(_lit(pal["inside"]))
	var scar_lit: Color = (_toned(_lit([pal["scar"]])) as Array)[0]
	var nr := rind.size()
	var ni := inside.size()
	for gz in gh:
		for gx in gw:
			var hc := hv[gz * gw + gx]
			if hc <= 0:
				continue
			var x := gx / VOX
			var y := gz / VOX
			var ci := y * w + x
			var dim := dims[ci]
			var hsh := absi((gx * 73856093) ^ (gz * 19349663) ^ seed)
			var x0 := ox + gx * v
			var z0 := oz + gz * v
			var x1 := x0 + v
			var z1 := z0 + v
			# A stone column with no stock beside it (struck off, the blank's
			# rim or a cut corner) is on the edge, and its top catches the light.
			var edge := false
			if stone:
				edge = gx == 0 or gz == 0 or gx == gw - 1 or gz == gh - 1 \
					or hv[gz * gw + gx - 1] == 0 or hv[gz * gw + gx + 1] == 0 \
					or hv[(gz - 1) * gw + gx] == 0 or hv[(gz + 1) * gw + gx] == 0
			# The top: cortex or bark where untouched, the inside where worked.
			var tc: Color
			if inner[ci] == 1:
				if stone and hsh % 7 == 0:
					tc = scar_lit if edge else scar
				else:
					tc = inside_lit[hsh % ni] if edge else inside[hsh % ni]
			else:
				tc = rind_lit[hsh % nr] if edge else rind[hsh % nr]
			var yt := hc * v
			_quad(verts, norms, cols, Vector3(x0, yt, z0), Vector3(x1, yt, z0), Vector3(x1, yt, z1), Vector3(x0, yt, z1), Vector3.UP, tc * dim)
			# The sides down to the next column (or the ground).
			for di in 4:
				var nx := gx + (1 if di == 0 else (-1 if di == 1 else 0))
				var nz := gz + (1 if di == 2 else (-1 if di == 3 else 0))
				var hn := 0
				var nkind := 0
				if nx >= 0 and nz >= 0 and nx < gw and nz < gh:
					hn = hv[nz * gw + nx]
					var nci := (nz / VOX) * w + nx / VOX
					nkind = 1 if nci == ci else kind[nci]
				if hn >= hc:
					continue
				# A side on the rim shows cortex or bark where the blank was
				# never struck, the inside where a piece came off.
				var worked := nkind == 2 or (nkind == 1 and inner[ci] == 1)
				var shade := dim * (0.94 if di >= 2 else 0.88)   # a little shade on the sides
				# One face for the whole step (the shader breaks it into pixels).
				var sh := absi(hsh + di * 83492791)
				var sc: Color = (inside[sh % ni] if worked else rind[sh % nr]) * shade
				# A stone side facing open ground is the edge too: half lit.
				if stone and hn == 0:
					sc = sc.lerp((inside_lit[sh % ni] if worked else rind_lit[sh % nr]) * shade, 0.5)
				var y0 := hn * v
				var y1 := yt
				if true:
					match di:
						0:
							_quad(verts, norms, cols, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.RIGHT, sc)
						1:
							_quad(verts, norms, cols, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3.LEFT, sc)
						2:
							_quad(verts, norms, cols, Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3.BACK, sc)
						_:
							_quad(verts, norms, cols, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3.FORWARD, sc)
	# The flakes or shavings struck off, lying round it.
	var chip_col: Array = pal["inside"]
	for b in debitage(e):
		var at: Vector3 = b[0]
		var s := float(b[2])
		var turn := int(floor(float(b[1]) / (PI * 0.5))) % 2 == 1
		var lx := s * (0.55 if stone else 0.75)
		var lz := s * (0.4 if stone else 0.22)
		if turn:
			var tmp := lx
			lx = lz
			lz = tmp
		var c: Color = (_toned([_pick(chip_col, int(float(b[1]) * 1000.0))]) as Array)[0]
		_box(verts, norms, cols, at - Vector3(lx * 0.5, 0, lz * 0.5), at + Vector3(lx * 0.5, v * (0.4 if stone else 0.5), lz * 0.5), c)
	var m := ArrayMesh.new()
	if verts.is_empty():
		return m
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, material(v))
	return m


## The shared material for pieces of cube size v: the voxel items' square
## pixels (voxel_pixel.gdshader), vertex colours (linear) drawn as given.
static func material(v: float) -> Material:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var mats: Dictionary = Engine.get_meta(META)
	var key := snappedf(v, 0.0001)
	if not mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(VoxelItems.SHADER)
		m.set_shader_parameter("albedo", Color.WHITE)
		m.set_shader_parameter("texel", v * 0.5)
		m.set_shader_parameter("amount", 0.08)
		mats[key] = m
	return mats[key]


## A quad a b c d (counter-clockwise seen from outside, like the voxel
## items' faces), one colour, already toned (_toned).
static func _quad(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	verts.append(a)
	verts.append(b)
	verts.append(c)
	verts.append(a)
	verts.append(c)
	verts.append(d)
	for i in 6:
		norms.append(n)
		cols.append(col)


## Colours given as in the icons, in the voxel ground items' tone, as vertex
## colours (linear, as VoxelItems.grid_mesh gives them to voxel_pixel.gdshader).
static func _toned(arr: Array) -> Array:
	var out := []
	for c: Color in arr:
		out.append(VoxelItems.seen(c).srgb_to_linear())
	return out


## Colours given as in the icons, leaned toward RIM_PALE (a stone piece's
## edge, catching the light).
static func _lit(arr: Array) -> Array:
	var out := []
	for c: Color in arr:
		out.append(c.lerp(RIM_PALE, RIM_LIGHT))
	return out


static func _box(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, a: Vector3, b: Vector3, col: Color) -> void:
	_quad(verts, norms, cols, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.UP, col)
	var sc := col * 0.85
	_quad(verts, norms, cols, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3.RIGHT, sc)
	_quad(verts, norms, cols, Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3.LEFT, sc)
	_quad(verts, norms, cols, Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3.BACK, sc)
	_quad(verts, norms, cols, Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3.FORWARD, sc)


## The cell of a pattern workpiece under a look ray (striking it where it
## lies; asked for by Block), or -1: the nearest stock cell whose column the
## ray passes through, else the cell where the ray meets the ground under the
## piece (a struck-off cell).
static func cell_at(e: Dictionary, origin: Vector3, dir: Vector3) -> int:
	var r := Crafting.recipe_of(e)
	if r.is_empty() or r["kind"] != "pattern" or int(e.get("w", 0)) == 0:
		return -1
	var w := int(e["w"])
	var h := int(e["h"])
	var tops := cell_tops(e)
	var cs := cell_size(e)
	var p: Vector3 = e["pos"]
	var best := -1
	var best_d := INF
	for i in w * h:
		if tops[i] <= 0.0:
			continue
		var box := AABB(p + Vector3((i % w - w * 0.5) * cs, 0.0, (i / w - h * 0.5) * cs), Vector3(cs, tops[i], cs))
		var hit = box.intersects_ray(origin, dir)
		if hit == null:
			continue
		var dd := origin.distance_squared_to(hit)
		if dd < best_d:
			best_d = dd
			best = i
	if best >= 0 or absf(dir.y) < 0.05:
		return best
	var t := (p.y + 0.01 - origin.y) / dir.y
	if t <= 0.0:
		return -1
	var at := origin + dir * t - p
	var x := floori(at.x / cs + w * 0.5)
	var y := floori(at.z / cs + h * 0.5)
	if x < 0 or y < 0 or x >= w or y >= h:
		return -1
	return y * w + x


## A cell's box in the world (for aiming and the aimed-cell highlight), up
## to the piece's height there (`tops` from cell_tops, worked out when not
## given).
static func cell_box(e: Dictionary, i: int, tops := PackedFloat32Array()) -> AABB:
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := cell_size(e)
	var p: Vector3 = e["pos"]
	if tops.is_empty():
		tops = cell_tops(e)
	var t := tops[i] if i >= 0 and i < tops.size() else 0.0
	return AABB(p + Vector3((i % w - w * 0.5) * cs, 0.0, (i / w - h * 0.5) * cs), Vector3(cs, maxf(t, vox_size(e)), cs))


## Where the struck-off pieces lie: one [position, yaw, size] per removed cell
## ('.'), thrown a little outward from where it came off and on past the
## blank's footprint (struck cells included), so a flake never lies where
## the stock is or was, seeded by the workpiece and cell so they stay put
## between rebuilds.
static func debitage(e: Dictionary) -> Array:
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := cell_size(e)
	var out := []
	var seed := int(e.get("id", 0)) * 977
	var fs := FLAKE_STONE if is_stone(e) else FLAKE_WOOD
	for y in h:
		for x in w:
			if Crafting.cell(e, x, y) != ".":
				continue
			var i := y * w + x
			var p := Vector2((x - w * 0.5 + 0.5) * cs, (y - h * 0.5 + 0.5) * cs)
			var out_dir := p.normalized() if p.length() > 0.001 else Vector2(1, 0)
			out_dir = out_dir.rotated((_hash(seed + i) - 0.5) * 1.6)
			var size := cs * (fs.x + fs.y * _hash(seed + i * 7 + 3))
			p += out_dir * (0.5 * cs + 0.03 + 0.09 * _hash(seed + i * 3 + 1))
			var steps := 0
			while steps < 24 and _on_blank(e, p, size * 0.5):
				p += out_dir * cs * 0.5
				steps += 1
			out.append([Vector3(p.x, 0.0, p.y), _hash(seed + i * 5 + 2) * TAU, size])
	return out


## Is any of the square of half-width r round p (metres from the piece's
## centre) over a cell of the blank, stock or struck off?
static func _on_blank(e: Dictionary, p: Vector2, r: float) -> bool:
	var w := int(e["w"])
	var h := int(e["h"])
	var cs := cell_size(e)
	for o in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r), Vector2.ZERO]:
		var q: Vector2 = p + o
		if Crafting.cell(e, floori(q.x / cs + w * 0.5), floori(q.y / cs + h * 0.5)) != " ":
			return true
	return false


static func _hash(n: int) -> float:
	var x := (n * 374761393 + 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float(x % 10007) / 10007.0
