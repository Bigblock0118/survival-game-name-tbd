class_name VoxelShapes
extends RefCounted
## Placed pieces built in the blocky voxel style (asked for by Block,
## 2026-12-20, question 961): the round parts that pieces used to draw with
## cylinders, spheres and rings (traps, sap spouts, rack poles, the loom,
## hauler rope, fire and store parts) are filled into a grid of cubes of
## one cell size instead, each cell its own flat colour, and drawn like the
## hand-built voxel tools (VoxelItems.grid_mesh: square pixels, faces between
## two cells left out). Colours are given as in the icons and come out in
## the same tone as the voxel ground items (see mesh()).
##
## Use: `var g := VoxelShapes.new(0.015)`, add parts (`box`, `rod`, `ring`,
## `tube`, `ball`), then `g.mesh()`. A colour argument is a Color, an Array
## of Colors (picked per cell by a hash of the cell, so wood and stone read
## speckled rather than flat) or a Callable taking the cell (Vector3i) and
## returning its Color (weave, plank seams). Build once per look and keep the mesh:
## `VoxelShapes.cached(key, builder)` shares it through Engine metadata.
## Main thread; building costs a few milliseconds at most per look, so a
## piece that can be built ahead goes in EntityViews.prewarm_models.

const META := "survival_voxel_shapes"

var v := 0.02
var cells := {}   # Vector3i -> Color
var worn := ModelWear.USED


## `natural`: not a made thing (a nest, shore life, food, fire), so its mesh
## has no wear (ModelWear).
func _init(cell: float = 0.02, natural := false) -> void:
	v = maxf(cell, 0.002)
	worn = ModelWear.NONE if natural else ModelWear.USED


## The cell holding point p.
func at(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / v), floori(p.y / v), floori(p.z / v))


## The centre of cell k.
func centre(k: Vector3i) -> Vector3:
	return (Vector3(k) + Vector3(0.5, 0.5, 0.5)) * v


func _pick(col: Variant, k: Vector3i) -> Color:
	if col is Color:
		return col
	if col is Callable:
		return (col as Callable).call(k)
	var arr: Array = col
	if arr.is_empty():
		return Color.MAGENTA
	var h := absi((k.x * 73856093) ^ (k.y * 19349663) ^ (k.z * 83492791))
	return arr[h % arr.size()]


## Sets cell k to col (a Color or an Array of Colors).
func put(k: Vector3i, col: Variant) -> void:
	cells[k] = _pick(col, k)


## Fills the box from a to b (cells whose centre is inside it, and at least
## one cell across in each direction).
func box(a: Vector3, b: Vector3, col: Variant) -> void:
	var lo := a.min(b)
	var hi := a.max(b)
	var k0 := Vector3i(roundi(lo.x / v), roundi(lo.y / v), roundi(lo.z / v))
	var k1 := Vector3i(roundi(hi.x / v), roundi(hi.y / v), roundi(hi.z / v))
	k1 = Vector3i(maxi(k1.x, k0.x + 1), maxi(k1.y, k0.y + 1), maxi(k1.z, k0.z + 1))
	for x in range(k0.x, k1.x):
		for y in range(k0.y, k1.y):
			for z in range(k0.z, k1.z):
				put(Vector3i(x, y, z), col)


## Fills a box turned by basis b round c, half_size across on its own axes
## (a stone propped at a slant, a door on its hinge).
func obox(c: Vector3, b: Basis, half_size: Vector3, col: Variant) -> void:
	var ext := b.x.abs() * half_size.x + b.y.abs() * half_size.y + b.z.abs() * half_size.z
	var inv := b.inverse()
	var k0 := at(c - ext)
	var k1 := at(c + ext)
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			for z in range(k0.z, k1.z + 1):
				var k := Vector3i(x, y, z)
				var q := inv * (centre(k) - c)
				if absf(q.x) <= half_size.x and absf(q.y) <= half_size.y and absf(q.z) <= half_size.z:
					put(k, col)
	put(at(c), col)


## A rod from a to b of radius r (at least one cell thick and unbroken),
## tapering to r * tip at b. A rod thinner than a cell is a line of cells.
func rod(a: Vector3, b: Vector3, r: float, col: Variant, tip: float = 1.0) -> void:
	if r >= v * 0.75:
		tube(a, b, r, r * tip, col)
	# The line of cells along its middle too, so a slanted rod never breaks up.
	var length := a.distance_to(b)
	var steps := maxi(1, ceili(length / (v * 0.5)))
	for s in steps + 1:
		put(at(a.lerp(b, float(s) / steps)), col)


## A ring round c in the plane across axis, of radius big, as thick as a
## rod of radius r.
func ring(c: Vector3, axis: Vector3, big: float, r: float, col: Variant) -> void:
	var n := axis.normalized()
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := n.cross(u)
	var steps := maxi(8, ceili(TAU * big / (v * 0.7)))
	var prev := c + u * big
	for s in range(1, steps + 1):
		var ang := TAU * s / steps
		var p := c + (u * cos(ang) + w * sin(ang)) * big
		rod(prev, p, r, col)
		prev = p


## A tapered round body along a to b, radius r0 at a and r1 at b. With a
## wall above zero only a shell that thick is filled (a basket, a bucket);
## open_a / open_b leave that end without a bottom.
func tube(a: Vector3, b: Vector3, r0: float, r1: float, col: Variant, wall: float = 0.0, open_a: bool = false, open_b: bool = false) -> void:
	var axis := b - a
	var length := axis.length()
	if length < 0.0001:
		return
	var dir := axis / length
	var rmax := maxf(r0, r1)
	var lo := a.min(b) - Vector3.ONE * rmax
	var hi := a.max(b) + Vector3.ONE * rmax
	var k0 := at(lo)
	var k1 := at(hi)
	var shell := maxf(wall, v * 1.01)
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			for z in range(k0.z, k1.z + 1):
				var k := Vector3i(x, y, z)
				var q := centre(k) - a
				var along := q.dot(dir)
				if along < 0.0 or along > length:
					continue
				var t := along / length
				var r := lerpf(r0, r1, t)
				var d := (q - dir * along).length()
				if d > r:
					continue
				if wall > 0.0 and d < r - shell:
					var cap_a := not open_a and along < shell
					var cap_b := not open_b and along > length - shell
					if not (cap_a or cap_b):
						continue
				put(k, col)


## A ball of radius r round c, squashed by scale (1, 1, 1 for round).
func ball(c: Vector3, r: float, col: Variant, scale: Vector3 = Vector3.ONE) -> void:
	var ext := scale * r
	var k0 := at(c - ext)
	var k1 := at(c + ext)
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			for z in range(k0.z, k1.z + 1):
				var k := Vector3i(x, y, z)
				var q := (centre(k) - c) / ext
				if q.length_squared() <= 1.0:
					put(k, col)
	put(at(c), col)


## Removes every cell inside the box from a to b.
func clear_box(a: Vector3, b: Vector3) -> void:
	var lo := a.min(b)
	var hi := a.max(b)
	for k: Vector3i in cells.keys():
		var p := centre(k)
		if p.x >= lo.x and p.x <= hi.x and p.y >= lo.y and p.y <= hi.y and p.z >= lo.z and p.z <= hi.z:
			cells.erase(k)


## The mesh of every cell so far (null when there are none).
func mesh() -> Mesh:
	# Tone matched to the voxel ground items (VoxelItems.material): their
	# colour, dimmed by SEEN, is a `source_color` uniform, so the shader reads
	# it as sRGB and turns it linear. grid_mesh turns cell colours from sRGB
	# to linear the same way, so give it the dimmed sRGB colour as it is
	# (an extra linear_to_srgb here drew every placed piece about twice as pale).
	var tone := {}
	for k: Vector3i in cells:
		var c: Color = cells[k]
		tone[k] = VoxelItems.seen(c)
	return VoxelItems.grid_mesh(tone, v, Vector3.ZERO, false, "", true, 0.0, worn)


## A node drawing the mesh.
func node(name: String = "Voxel") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh()
	return mi


## The mesh for look `key`, built by `builder` (a Callable returning a Mesh)
## the first time and shared after that.
static func cached(key: String, builder: Callable) -> Mesh:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var d: Dictionary = Engine.get_meta(META)
	if d.has(key):
		return d[key]
	var m: Mesh = builder.call()
	d[key] = m
	return m


## A node drawing the shared mesh for look `key`.
static func cached_node(key: String, builder: Callable) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Voxel_" + key
	mi.mesh = cached(key, builder)
	return mi


## Colour from 0-255 values, as the icon generators write them.
static func rgb(r: int, g: int, b: int) -> Color:
	return Color8(r, g, b)
