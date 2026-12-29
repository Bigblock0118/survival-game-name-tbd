class_name StationMarks
extends RefCounted
## The places worked on a mortar, crushing stone, quern or threshing floor
## (StationWork; docs/design/stations-by-hand.md): where they lie, how they look
## whole and worked, which one a look line is on, and their gold marks. Drawn
## from what the station keeps, so every player sees the same. Looks only.

const NODE := "Lumps"
const REACH_M := 3.6
const CELL := 0.02
const EAR := [Color8(228, 186, 96), Color8(212, 168, 80), Color8(238, 202, 120)]   # ripe, full of grain
## Where the places are on each station, before it is turned, y from its top.
const AT := {
	StationWork.MORTAR: [Vector3(-0.065, 0.07, -0.06), Vector3(0.07, 0.07, -0.05), Vector3(-0.055, 0.07, 0.07), Vector3(0.065, 0.07, 0.065)],
	Pounding.FLOOR: [Vector3(-0.36, 0.06, -0.19), Vector3(-0.36, 0.06, 0.12), Vector3(-0.13, 0.06, -0.17), Vector3(-0.13, 0.06, 0.14), Vector3(0.09, 0.06, -0.2), Vector3(0.09, 0.06, 0.11)],
	Pounding.STONE: [Vector3(-0.17, 0.12, -0.09), Vector3(-0.06, 0.12, 0.1), Vector3(-0.235, 0.05, -0.1), Vector3(-0.105, 0.05, -0.09), Vector3(-0.12, 0.05, 0.11), Vector3(0.02, 0.05, 0.1)],
	Pounding.QUERN: [Vector3(-0.27, 0.055, -0.09), Vector3(-0.09, 0.055, -0.09), Vector3(0.09, 0.055, -0.09), Vector3(0.27, 0.055, -0.09)],
}
const TOP := {StationWork.MORTAR: 0.15, Pounding.FLOOR: 0.0, Pounding.STONE: PoundingVoxels.STONE_H, Pounding.QUERN: PoundingVoxels.QUERN_H - PoundingVoxels.CELL}
## How near the look line has to pass, and half a mark's side.
const SNAP := {StationWork.MORTAR: 0.055, Pounding.FLOOR: 0.13, Pounding.STONE: 0.075, Pounding.QUERN: 0.1}
const SIDE := {StationWork.MORTAR: 0.02, Pounding.FLOOR: 0.04, Pounding.STONE: 0.028, Pounding.QUERN: 0.032}


static func place(e: Dictionary) -> Transform3D:
	var b := Basis(Vector3.UP, PI * 0.5) if e["type"] == Pounding.TYPE and PoundingVoxels.turned(e) else Basis.IDENTITY
	return Transform3D(b, e["pos"])


## The top of place `k`, in the station's own frame.
static func spot(e: Dictionary, k: int) -> Vector3:
	var s := StationWork.station(e)
	var at: Array = AT[s]
	var p: Vector3 = at[k if k < at.size() else at.size() * 2 - 1 - k]   # the quern: back along the dish
	return p + Vector3(0, float(TOP[s]) + (PoundingVoxels.CELL if s == Pounding.FLOOR and not (e["stack"] as Dictionary).is_empty() else 0.0), 0)


# --- aiming -------------------------------------------------------------------

## The open place a look line works, {"spot", "pos"}, or {}.
static func aim(e: Dictionary, origin: Vector3, dir: Vector3) -> Dictionary:
	var xf := place(e)
	var snap: float = SNAP[StationWork.station(e)]
	var best := {}
	var best_d := INF
	var free := StationWork.open(e)
	for k: int in free:
		var p := xf * spot(e, k)
		var d := CarcassMarks._off(origin, dir, p)
		if origin.distance_to(p) > REACH_M or d > snap:
			continue
		if k == free[0]:
			d *= 0.7   # the gold one wins where two are near
		if d < best_d:
			best_d = d
			best = {"spot": k, "pos": p}
	return best


## Whether a look line that slid off the station is still at the work.
static func near(e: Dictionary, origin: Vector3, dir: Vector3) -> bool:
	return origin.distance_to(e["pos"]) < REACH_M and EntityManager.aabb_of(e).grow(0.15).intersects_ray(origin, dir) != null


## The marks: gold for the next place, paler for the others, white under the
## aim, and the way the quern's stone goes.
static func draw_marks(im: ImmediateMesh, e: Dictionary, aimed: int) -> void:
	var free := StationWork.open(e)
	if free.is_empty():
		return
	var xf := place(e)
	var s := StationWork.station(e)
	var side: float = SIDE[s]
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if s == Pounding.QUERN:
		var at := int(free[0])
		var end := 3 if at < 4 else 7
		if at < end:
			CarcassMarks._strip(im, xf * spot(e, at), xf * spot(e, end), Vector3.UP, side * 0.16, Color(HandMoveModels.GOLD, 0.5))
	for k: int in free:
		CarcassMarks.square(im, xf * spot(e, k), Vector3.UP, xf.basis.z, side, k == free[0], k == aimed)
	im.surface_end()


# --- the lumps ----------------------------------------------------------------

## The heap slot drawn as lumps and not as a heap, or -1.
static func slot(e: Dictionary) -> int:
	if e.get("type", "") != Pounding.TYPE:
		return -1
	var s := StationWork.step(e)
	if s == "":
		return -1
	return (e["heap"] as Array).find(StationWork.stock(e, s))


## What is being worked, whole and broken, as a node under the station's; null
## when nothing is.
static func lumps(e: Dictionary) -> MeshInstance3D:
	var s := StationWork.step(e)
	if s == "":
		return null
	var g := VoxelShapes.new(CELL)
	var item := str(StationWork.stock(e, s)["item"])
	var whole := PoundingVoxels.shades(item)
	var fine := PoundingVoxels.shades(_made(e, item, s))
	var did := StationWork.done(e)
	var all := StationWork.places(e)
	match StationWork.station(e):
		StationWork.MORTAR:
			for k: int in all:
				var c := spot(e, k) - Vector3(0, 0.07, 0)
				if did.has(k):
					g.ball(c, 0.06, fine, Vector3(1, 0.3, 1))
				else:
					g.ball(c + Vector3(0, 0.02, 0), 0.043, whole)
		Pounding.FLOOR:
			for k: int in all:
				_ear(g, spot(e, k) - Vector3(0, 0.06, 0), EAR, fine, did.has(k), k % 2 == 1)
		Pounding.STONE:
			for k: int in all:
				_piece(g, e, k, whole, fine, did)
		Pounding.QUERN:
			_dish(g, e, whole, fine.map(func(col: Color) -> Color: return col.lightened(0.2)), did.size())
	var mi := MeshInstance3D.new()
	mi.name = NODE
	mi.mesh = g.mesh()
	if e["type"] == Pounding.TYPE and PoundingVoxels.turned(e):
		mi.rotation.y = PI * 0.5
	return mi


static func _made(e: Dictionary, item: String, s: String) -> String:
	if StationWork.station(e) == StationWork.MORTAR:
		return str(GameData.item(item)["grinds_into"])
	return str(Pounding.how(item, str(Pounding.steps_of(str(e["kind"]))[s]["key"]))["item"])


## An ear on its stalk: plump and raised, or beaten flat with the grain beside it.
static func _ear(g: VoxelShapes, c: Vector3, whole: Array, grain: Array, beaten: bool, other: bool) -> void:
	var way := -1.0 if other else 1.0
	if beaten:
		for i in 5:   # the straw, knocked about
			var z := (i - 2) * 0.034
			var x := 0.012 * ((i * 7) % 5 - 2)
			g.box(c + Vector3(x - 0.1, 0, z), c + Vector3(x + 0.08, CELL, z + CELL), PoundingVoxels.STALK)
		for i in 7:
			var a := i * 2.4
			g.put(g.at(c + Vector3(0.07 * way + cos(a) * 0.045, CELL * 0.5, sin(a) * 0.085)), grain)
		return
	for i in 3:   # three stalks, each with a fat ear at the end and its whiskers
		var z := (i - 1) * 0.06
		var x := 0.02 * (i % 2)
		g.box(c + Vector3(-0.12 * way, 0.0, z), c + Vector3(x * way, CELL, z + CELL), PoundingVoxels.STALK)
		g.box(c + Vector3(x * way, 0.0, z - CELL * 0.5), c + Vector3((x + 0.06) * way, CELL * 3, z + CELL * 1.5), whole)
		g.box(c + Vector3((x + 0.06) * way, 0.0, z), c + Vector3((x + 0.09) * way, CELL * 2, z + CELL), whole)
		g.box(c + Vector3((x + 0.09) * way, CELL, z), c + Vector3((x + 0.13) * way, CELL * 2, z + CELL), PoundingVoxels.STALK)


## A piece on the crushing stone: a big one until it is split, then its two
## halves, then what they crumble to.
static func _piece(g: VoxelShapes, e: Dictionary, k: int, whole: Array, fine: Array, did: Array) -> void:
	var foot := spot(e, k)
	foot.y = float(TOP[Pounding.STONE])
	if not StationWork.PART_OF.has(k):
		if not did.has(k):
			g.ball(foot + Vector3(0, 0.045, 0), 0.082, whole, Vector3(1.15, 0.85, 0.95))
		return
	if not did.has(StationWork.PART_OF[k]):
		return
	if not did.has(k):
		g.ball(foot + Vector3(0, 0.018, 0), 0.046, whole, Vector3(1.0, 0.85, 1.1))
		return
	for i in 9:
		var a := i * 2.4 + k
		g.put(g.at(foot + Vector3(cos(a) * 0.017 * (i % 4 + 1), CELL * 0.5, sin(a) * 0.017 * (i % 4 + 1))), fine)


## The quern's dish: grain ahead of the stone, half ground behind it on the way
## out, flour behind it on the way back.
static func _dish(g: VoxelShapes, e: Dictionary, whole: Array, fine: Array, did: int) -> void:
	var foot := spot(e, 0) - Vector3(0, 0.055, 0)
	for x in range(-16, 16):
		var part := clampi((x + 16) / 8, 0, 3)
		var passes := (1 if did > part else 0) + (1 if did > 7 - part else 0)
		for z in range(-3, 4):
			var h := absi((x * 7 + z * 13) % 5)
			if absi(z) == 3 and h > 1:
				continue
			var p := Vector3((x + 0.5) * CELL, foot.y + CELL * 0.5, foot.z + z * CELL)
			g.put(g.at(p), whole if passes == 0 or (passes == 1 and h < 2) else fine)
			if passes == 0 and h == 0:
				g.put(g.at(p + Vector3(0, CELL, 0)), whole)
