class_name HideBoatMeshes
extends RefCounted
## How EntityViews draws a hide boat (Boats; Kyle, 2026-12-24), like the Irish
## currach or the umiak: rawhides sewn over a frame of bent rods, in the
## blocky voxel style (VoxelShapes, 5 cm cells). The hull is a rounded shell
## with a raised bow, its hides joined by darker sewn seams, a wooden gunwale
## round the top, ribs showing inside and two thwarts to sit on. Built facing
## +Z (the bow), its bottom at y = 0, one shared mesh per size and colour.

const CELL := 0.05


static func node(e: Dictionary) -> MeshInstance3D:
	var length := snappedf(float(e.get("length", 4.5)), 0.25)
	var beam := snappedf(float(e.get("beam", 1.3)), 0.05)
	var hide := Color(0.76, 0.62, 0.43)   # greased rawhide
	var key := "hideboat.%s.%s.%s" % [length, beam, hide.to_html(false)]
	return VoxelShapes.cached_node(key, func() -> Mesh: return build(length, beam, hide))


## The hull's half width, the height of its bottom and of its gunwale at
## distance t (metres) along it from the stern (0) to the bow (length).
static func _section(t: float, length: float, beam: float) -> Vector3:
	var u := clampf(t / length, 0.0, 1.0)
	var s := 2.0 * u - 1.0                         # -1 stern .. 1 bow
	var w := beam * 0.5 * sqrt(maxf(0.0, 1.0 - pow(absf(s), 2.6)))
	var bottom := 0.05 + 0.35 * pow(absf(s), 3.0)
	var sheer := 0.55 + 0.08 * s * s + 0.22 * pow(maxf(s, 0.0), 4.0)   # the bow rides up
	return Vector3(w, bottom, sheer)


static func build(length: float, beam: float, hide: Color) -> Mesh:
	return shape(length, beam, hide).mesh()


## Its cells (also dumped into the ground model by tools/items/boat_cells.gd).
static func shape(length: float, beam: float, hide: Color) -> VoxelShapes:
	var g := VoxelShapes.new(CELL)
	var skin: Array = [hide, hide.darkened(0.06), hide.lightened(0.04)]
	var seam: Array = [hide.darkened(0.4)]
	var inner: Array = [hide.darkened(0.15), hide.darkened(0.2)]
	var wood := Color(0.42, 0.3, 0.18)
	var rail: Array = [wood, wood.darkened(0.1)]
	var rib: Array = [wood.lightened(0.08), wood]
	var nz := ceili(length / CELL)
	var nx := ceili(beam * 0.5 / CELL) + 1
	var ny := ceili(1.1 / CELL)
	for iz in nz:
		var t := (iz + 0.5) * CELL
		var sec := _section(t, length, beam)
		var w := sec.x
		if w < CELL * 0.5:
			continue
		var bottom := sec.y
		var sheer := sec.z
		var depth := sheer - bottom
		var is_rib := iz % 6 == 3
		var is_seam := iz % 22 == 11
		for ix in range(-nx, nx):
			var x := (ix + 0.5) * CELL
			for iy in ny:
				var y := (iy + 0.5) * CELL
				if y < bottom or y > sheer:
					continue
				# A round-bottomed section: the side curves in toward the keel.
				var h := clampf((y - bottom) / maxf(depth, 0.01), 0.0, 1.0)
				var half := w * sqrt(clampf(h * 1.6, 0.0, 1.0)) if h < 0.6 else w
				half = maxf(half, CELL)
				var ax := absf(x)
				if ax > half:
					continue
				var shell := ax > half - CELL * 2.0 or y < bottom + CELL
				var k := Vector3i(ix, iy, iz - nz / 2)   # centred along its length
				if y > sheer - CELL * 2.0 and ax > half - CELL * 2.0:
					g.put(k, rail)   # the gunwale, round the top edge only
				elif shell:
					g.put(k, seam if (is_seam or ix == 0) else skin)
				elif is_rib and ax > half - CELL * 2.2:
					g.put(k, rib)
				elif y < bottom + CELL * 2.0:
					g.put(k, inner)
	# Two thwarts across, to sit on.
	for u in [0.32, 0.62]:
		var t: float = u * length
		var sec := _section(t, length, beam)
		var y := sec.z - 0.18
		var z := t - length * 0.5
		g.box(Vector3(-sec.x + CELL, y, z - 0.1), Vector3(sec.x - CELL, y + CELL, z + 0.1), rail)
	return g
