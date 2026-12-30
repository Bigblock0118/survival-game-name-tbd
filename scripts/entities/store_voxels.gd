class_name StoreVoxels
extends RefCounted
## Stores and work pieces set down, in the blocky voxel style (Block,
## 2026-12-20, question 961; the last group of round placed pieces): the
## stone mortar, the compost bin, the hide liner in a boiling pit, the
## drying rack's poles and the wrapped bundles in a storage pit. Each look
## (how full, how far along) is built once from VoxelShapes and shared. Same
## sizes and places as the shapes they replace. Look only.

const STONE := [Color8(164, 162, 156), Color8(150, 148, 142), Color8(140, 138, 132), Color8(156, 152, 146)]
const STONE_DARK := [Color8(96, 92, 88), Color8(84, 80, 76)]
const MEAL_FINE := [Color8(214, 198, 160), Color8(204, 188, 150)]
const MEAL_COARSE := [Color8(132, 102, 66), Color8(118, 90, 58), Color8(146, 114, 74)]
const WITHY_L := Color8(204, 172, 128)
const WITHY := Color8(170, 140, 92)
const WITHY_D := Color8(120, 94, 62)
const STAKE := [Color8(146, 116, 84), Color8(128, 100, 72)]
const HEAP_FRESH := [Color8(108, 104, 56), Color8(96, 90, 50), Color8(126, 118, 64)]
const HEAP_ROTTED := [Color8(72, 54, 36), Color8(62, 46, 30), Color8(84, 64, 42)]
const HIDE := [Color8(190, 160, 112), Color8(176, 146, 100), Color8(204, 174, 124)]
const PEG := [Color8(144, 108, 72), Color8(122, 92, 66)]
const WATER := [Color8(52, 76, 88), Color8(58, 84, 96)]
const WATER_BOIL := [Color8(216, 224, 230), Color8(200, 210, 218)]
const POLE := [Color8(122, 92, 66), Color8(96, 72, 52), Color8(144, 108, 72)]
const CORD := [Color8(196, 164, 112), Color8(164, 132, 86)]
const WRAP := [Color8(132, 108, 76), Color8(150, 124, 88), Color8(118, 96, 66)]
const SNOW := [Color8(244, 247, 252), Color8(234, 240, 249), Color8(250, 251, 253), Color8(220, 230, 244)]
const SNOW_CELL := 0.03
const SNOW_BANK := 0.11   # how far the packed snow reaches out from the store


## The mortar: a squat tapered stone, a darker worn hollow in its top, and a
## heap of meal in it ("" none, "coarse" while loaded, "fine" once ground,
## "low" for a little under lumps).
static func mortar(meal: String) -> Mesh:
	return VoxelShapes.cached("store.mortar." + meal, _mortar.bind(meal))


static func _mortar(meal: String) -> Mesh:
	var g := VoxelShapes.new(0.025)
	g.tube(Vector3.ZERO, Vector3(0, 0.2, 0), 0.25, 0.21, STONE)
	g.clear_box(Vector3(-0.16, 0.15, -0.16), Vector3(0.16, 0.25, 0.16))
	# The worn floor of the hollow.
	g.tube(Vector3(0, 0.125, 0), Vector3(0, 0.15, 0), 0.155, 0.155, STONE_DARK)
	if meal == "low":   # ground already, with lumps still to pound on it (StationMarks)
		g.ball(Vector3(0, 0.145, 0), 0.14, MEAL_FINE, Vector3(1.0, 0.2, 1.0))
	elif meal != "":
		g.ball(Vector3(0, 0.15, 0), 0.11, MEAL_FINE if meal == "fine" else MEAL_COARSE, Vector3(1.0, 0.45, 1.0))
	return g.mesh()


## The compost bin: six stakes round a woven withy wall, open at the top,
## with a heap inside `rows` cells deep (0 for none), fresh green-brown or
## crumbly dark once rotted.
static func compost(rows: int, rotted: bool) -> Mesh:
	return VoxelShapes.cached("store.compost.%d.%s" % [rows, rotted], _compost.bind(rows, rotted))


const COMPOST_R := 0.36
const COMPOST_H := 0.42
const COMPOST_CELL := 0.03


static func _compost(rows: int, rotted: bool) -> Mesh:
	var g := VoxelShapes.new(COMPOST_CELL, true)
	var r := COMPOST_R
	var h := COMPOST_H
	# The woven wall: withies over and under, row by row.
	var weave := func(k: Vector3i) -> Color:
		var t := (k.y + (k.x + k.z) / 2) % 3
		return WITHY_D if t == 0 else (WITHY_L if t == 1 else WITHY)
	g.tube(Vector3.ZERO, Vector3(0, h, 0), r + 0.02, r + 0.02, weave, COMPOST_CELL, false, true)
	if rows > 0:
		var top := minf(COMPOST_CELL * (rows + 1), h)
		g.tube(Vector3(0, COMPOST_CELL, 0), Vector3(0, top, 0), r - 0.01, r - 0.02, HEAP_ROTTED if rotted else HEAP_FRESH)
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var c := Vector3(cos(ang) * (r + 0.03), 0.0, sin(ang) * (r + 0.03))
		g.box(c + Vector3(-0.03, 0, -0.03), c + Vector3(0.03, h + 0.12, 0.03), STAKE)
	return g.mesh()


## Cells the compost heap's top can rise to.
static func compost_rows() -> int:
	return int(COMPOST_H / COMPOST_CELL) - 1


## A rawhide liner pegged into a boiling pit `depth` deep: a hide bowl from
## the floor up to the rim, four pegs, and the water `rows` cells deep
## (white while it boils).
static func liner(depth: float, rows: int, boiling: bool) -> Mesh:
	return VoxelShapes.cached("store.liner.%.2f.%d.%s" % [depth, rows, boiling], _liner.bind(depth, rows, boiling))


const LINER_CELL := 0.025


static func _liner(depth: float, rows: int, boiling: bool) -> Mesh:
	var g := VoxelShapes.new(LINER_CELL)
	g.tube(Vector3.ZERO, Vector3(0, depth, 0), 0.16, 0.24, HIDE, LINER_CELL, false, true)
	for k in 4:
		var ang := k * PI * 0.5 + 0.4
		var p := Vector3(cos(ang) * 0.27, depth - 0.03, sin(ang) * 0.27)
		g.rod(p, p + Vector3(0, 0.12, 0), 0.012, PEG)
	if rows > 0:
		var top := minf(LINER_CELL * (rows + 1), depth - LINER_CELL)
		g.tube(Vector3(0, LINER_CELL, 0), Vector3(0, top, 0), 0.16 - LINER_CELL, lerpf(0.16, 0.24, top / depth) - LINER_CELL, WATER_BOIL if boiling else WATER)
	return g.mesh()


## Cells the liner's water can rise to in a pit `depth` deep.
static func liner_rows(depth: float) -> int:
	return int(depth / LINER_CELL) - 2


## A drying rack's poles: two A-frame legs either end and a crossbar at
## 0.85 m, or (hung from a beam) only the cord loop and its knot bar.
static func drying_rack(hung: bool) -> Mesh:
	return VoxelShapes.cached("store.drying_rack.%s" % hung, _drying_rack.bind(hung))


static func _drying_rack(hung: bool) -> Mesh:
	var g := VoxelShapes.new(0.02)
	if hung:
		g.rod(Vector3(-0.17, 0.85, 0), Vector3(0.17, 0.85, 0), 0.008, CORD)
		g.rod(Vector3(-0.17, 0.85, 0), Vector3(0, 0.98, 0), 0.007, CORD)
		g.rod(Vector3(0.17, 0.85, 0), Vector3(0, 0.98, 0), 0.007, CORD)
		return g.mesh()
	# Each leg is the old 0.9 m rod tipped by 0.25 rad about x, centred at 0.43 m.
	for side: float in [-0.45, 0.45]:
		for lean: float in [-0.25, 0.25]:
			var half := Vector3(0, cos(lean), sin(lean)) * 0.45
			var c := Vector3(side, 0.43, 0)
			g.rod(c - half, c + half, 0.025, POLE)
	g.rod(Vector3(-0.5, 0.85, 0), Vector3(0.5, 0.85, 0), 0.025, POLE)
	for side: float in [-0.45, 0.45]:
		var c := Vector3(side, 0.85, 0)
		g.box(c - Vector3(0.03, 0.035, 0.035), c + Vector3(0.03, 0.035, 0.035), CORD)
	return g.mesh()


## Snow packed round a store (ColdStores): a lumpy bank from half sizes
## `hx`, `hz` out to SNOW_BANK further, higher against the store, `level`
## (1-4) high.
static func snow_bank(level: int, hx: float, hz: float) -> Mesh:
	return VoxelShapes.cached("store.snow.%d.%.2f.%.2f" % [level, hx, hz], _snow_bank.bind(level, hx, hz))


static func _snow_bank(level: int, hx: float, hz: float) -> Mesh:
	var g := VoxelShapes.new(SNOW_CELL, true)
	var nx := ceili((hx + SNOW_BANK) / SNOW_CELL)
	var nz := ceili((hz + SNOW_BANK) / SNOW_CELL)
	var tall := 1.0 + 1.5 * level   # cells against the store
	for x in range(-nx, nx):
		for z in range(-nz, nz):
			var px := absf((x + 0.5) * SNOW_CELL)
			var pz := absf((z + 0.5) * SNOW_CELL)
			var out := maxf(px - hx, pz - hz)   # metres beyond the store's side
			if out < 0.0 or out > SNOW_BANK:
				continue
			var dip := 1 if absi(hash(Vector2i(x, z))) % 3 == 0 else 0   # an uneven top, not a checker
			var top := maxi(1, roundi(tall * (1.0 - 0.6 * out / SNOW_BANK)) - dip)
			for y in top:
				g.put(Vector3i(x, y, z), SNOW)
	return g.mesh()


## Up to four wrapped food bundles on a storage pit's floor.
static func pit_bundles(n: int) -> Mesh:
	return VoxelShapes.cached("store.pit_bundles.%d" % n, _pit_bundles.bind(n))


static func _pit_bundles(n: int) -> Mesh:
	var g := VoxelShapes.new(0.02)
	var xs := [-0.1, 0.09, -0.06, 0.1]
	var zs := [-0.08, -0.06, 0.1, 0.09]
	for i in mini(n, 4):
		var c := Vector3(float(xs[i]), 0.07, float(zs[i]))
		g.ball(c, 0.07, WRAP, Vector3(1.0, 0.57, 1.0))
		g.box(c + Vector3(-0.072, -0.01, -0.01), c + Vector3(0.072, 0.045, 0.01), CORD)
	return g.mesh()
