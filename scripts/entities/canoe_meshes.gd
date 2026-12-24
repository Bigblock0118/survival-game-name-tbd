class_name CanoeMeshes
extends RefCounted
## How EntityViews draws a dugout canoe (Canoes; Block, question 3531): the
## log it was hollowed from, in the blocky voxel style (VoxelShapes), with
## its bow and stern drawn in to blunt points, the bottom rising toward both
## ends, a hollow worked out between solid end blocks, and charred patches
## left on the floor. Built facing +Z (the bow), its bottom at y = 0, one
## shared mesh per length, thickness and wood colour.

const CELL := 0.05


## A node drawing canoe `e` (its length, radius and wood come from the log).
static func node(e: Dictionary) -> MeshInstance3D:
	var length := snappedf(float(e.get("length", 4.0)), 0.25)
	var r := snappedf(float(e.get("radius", 0.3)), 0.05)
	var wood := EntityViews.item_color(e["item"]) if e.has("item") else Color(0.55, 0.42, 0.27)
	var key := "canoe.%s.%s.%s" % [length, r, wood.to_html(false)]
	return VoxelShapes.cached_node(key, func() -> Mesh: return build(length, r, wood))


## The hull's half width and the height of its bottom at distance t (metres)
## from the nearer end.
static func _section(t: float, r: float) -> Vector2:
	var k := clampf(t / maxf(r * 2.2, 0.01), 0.0, 1.0)
	return Vector2(r * (0.35 + 0.65 * sqrt(k)), r * 0.45 * (1.0 - k) * (1.0 - k))


static func build(length: float, r: float, wood: Color) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var outer: Array = [wood.darkened(0.25), wood.darkened(0.3), wood.darkened(0.2)]
	var inner: Array = [wood.lightened(0.08), wood, wood.lightened(0.12)]
	var rim: Array = [wood.lightened(0.15), wood.lightened(0.1)]
	var char_c: Array = [Color(0.16, 0.12, 0.1), Color(0.22, 0.17, 0.13)]
	var top := r * 1.25
	var wall := 0.06
	var floor_h := 0.08
	var end_m := minf(0.35, length * 0.1)
	var nz := ceili(length * 0.5 / CELL)
	var nx := ceili(r / CELL) + 1
	var ny := ceili((top + r * 0.2) / CELL) + 1
	for iz in range(-nz, nz):
		var z := (iz + 0.5) * CELL
		var t := length * 0.5 - absf(z)
		if t < 0.0:
			continue
		var sec := _section(t, r)
		var w := sec.x
		var rise := sec.y
		var sheer := top + r * 0.18 * (1.0 - clampf(t / (r * 2.2), 0.0, 1.0))
		var hollow := t > end_m
		for ix in range(-nx, nx):
			var x := (ix + 0.5) * CELL
			for iy in range(0, ny):
				var y := (iy + 0.5) * CELL
				if y > sheer:
					continue
				var d := Vector2(x, y - (w + rise)).length()
				if d > w:
					continue
				var inside := hollow and y >= rise + floor_h and d < w - wall
				if inside:
					continue
				var k := Vector3i(ix, iy, iz)
				var col: Array = outer
				if y > sheer - CELL:
					col = rim
				elif hollow and d >= w - wall - CELL and d < w - wall + CELL and y >= rise + floor_h - CELL:
					col = inner
				elif hollow and y < rise + floor_h + CELL and y >= rise + floor_h - CELL and d < w - wall:
					# The floor: hewn wood with the char of the burning-out left in patches.
					col = char_c if (absi(ix * 7 + iz * 13) % 9) < 2 else inner
				g.put(k, col)
	return g.mesh()
