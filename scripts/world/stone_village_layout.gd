class_name StoneVillageLayout
extends RefCounted
## The shape of an iron age stone village (Block, 2026-12-30: "a medieval stone
## village all dark stone and stone walls iron bars, cobble streets";
## docs/design/villages.md): a great hall, three large houses and a grain barn
## of dark stone under slate, round a cobbled square with a fire and a well; a
## field and an iron-barred pen; a battlemented wall with corner towers and a
## gatehouse whose barred gate StoneVillages lowers at night.
##
## The same questions are answered here as in VillageLayout, by the same names,
## so Villages asks whichever of the two the site is (VillageSites.layout). A
## place in it is (r, f): r blocks to the right of the way to the gate, f blocks
## toward it, y blocks above the ground. Two plots are left green for the mill
## (back left) and the smithy (front right), the next piece of the plan.

const R := 22          # the wall stands this far from the middle each way
const EDGE := 4        # ground levelled beyond it: the towers stand 2 out
const CLEAR_UP := 11   # air made above the levelled ground
const WALL_H := 4
const TOWER_H := 6
## The buildings: "at" the front middle, "back" the way in from the door, both in
## (r, f); "half" blocks either side of the middle, "deep" (odd, for a ridge)
## and "high" walls. "doors" and "windows" are places along the front, "sides"
## along the two ends, from the front. "chimney": a stack up the back wall.
const BUILDINGS := [
	{"at": Vector2i(0, -9), "back": Vector2i(0, -1), "half": 6, "deep": 9, "high": 4, "doors": [0], "windows": [-4, -2, 2, 4], "sides": [2, 6], "beds": [[-4, 5], [-4, 7], [4, 5], [4, 7]], "chimney": true},
	{"at": Vector2i(-9, -5), "back": Vector2i(-1, 0), "half": 3, "deep": 7, "high": 3, "doors": [0], "windows": [-2, 2], "sides": [3], "beds": [[-2, 4], [2, 4]], "chimney": true},
	{"at": Vector2i(-9, 4), "back": Vector2i(-1, 0), "half": 3, "deep": 7, "high": 3, "doors": [0], "windows": [-2, 2], "sides": [3], "beds": [[-2, 4], [2, 4]], "chimney": true},
	{"at": Vector2i(9, -5), "back": Vector2i(1, 0), "half": 3, "deep": 7, "high": 3, "doors": [0], "windows": [-2, 2], "sides": [3], "beds": [[-2, 4], [2, 4]], "chimney": true},
	{"at": Vector2i(-8, 14), "back": Vector2i(-1, 0), "half": 4, "deep": 9, "high": 3, "doors": [-1, 0, 1], "windows": [], "sides": [4], "beds": [], "chimney": false},
]
const PEN := Rect2i(7, 11, 10, 8)      # its bars run round the edge
const FIELD := Rect2i(9, -18, 9, 8)    # one crop to a strip
const WELL := Vector2i(-4, -3)
const SQUARE := 7                      # the cobbles reach this far from the middle
## The streets that leave the square, as rectangles in (r, f): to the gate, to
## the barn and to the pen.
const STREETS := [Rect2i(-1, 8, 3, 18), Rect2i(-7, 13, 6, 3), Rect2i(2, 14, 5, 2)]
const GATE_HALF := 1                   # the gateway is 3 wide
const GATE_H := 3


static func cell(s: Dictionary, r: int, f: int, y := 0) -> Vector3i:
	return VillageLayout.cell(s, r, f, y)


static func at(s: Dictionary, r: float, f: float) -> Vector3:
	return VillageLayout.at(s, r, f)


static func _way(s: Dictionary, d: Vector2i) -> Vector3i:
	return VillageLayout._way(s, d)


static func ground() -> Array:
	return VillageLayout.square(R + EDGE, -1)


static func felled() -> Array:
	return VillageLayout.square(R + EDGE + 4, R + EDGE)


## The (r, f) of place (i across, j in from the front) of building `b`.
static func _in(b: Dictionary, i: int, j: int) -> Vector2i:
	var n: Vector2i = b["back"]
	return (b["at"] as Vector2i) + Vector2i(-n.y, n.x) * i + n * j


static func floors(s: Dictionary) -> Array:
	var out: Array = []
	for f in range(-R + 1, R):
		for r in range(-R + 1, R):
			if not PEN.has_point(Vector2i(r, f)):
				out.append([cell(s, r, f, -1), "trodden_grass"])
	for b: Dictionary in BUILDINGS:
		for j in int(b["deep"]):
			for i in range(-int(b["half"]), int(b["half"]) + 1):
				var q := _in(b, i, j)
				out.append([cell(s, q.x, q.y, -1), "packed_earth"])
	for f in range(FIELD.position.y, FIELD.end.y):
		for r in range(FIELD.position.x, FIELD.end.x):
			out.append([cell(s, r, f, -1), "tilled_soil"])
	for r in range(-GATE_HALF, GATE_HALF + 1):
		out.append([cell(s, r, R, -1), "dark_stone_block"])   # the sill the gate comes down on
	return out


static func well(s: Dictionary) -> Vector3i:
	return cell(s, WELL.x, WELL.y, -1)


## Made in groups, small enough to make one in a frame: each building's walls,
## then its roof, the four sides of the wall, the four towers, the gatehouse,
## the cobbles a strip at a time, then the pen with the well.
const STRIPS := 5
const GROUPS := 5 * 2 + 4 + 4 + 1 + STRIPS + 1


static var _kept: Array = []
static var _kept_of: Array = []


## All of them, as [[block, state, what taking it gives or null]], lower pieces
## before what rests on them. Kept for the last village asked for.
static func pieces(s: Dictionary) -> Array:
	var key := [s["pos"], s["fwd"]]
	if _kept_of != key:
		var out: Array = []
		var l := loot_table()
		for g in GROUPS:
			out.append_array(pieces_of(s, g, l))
		_kept = out
		_kept_of = key
	return _kept


static func pieces_of(s: Dictionary, g: int, l: Dictionary) -> Array:
	var out: Array = []
	var n := BUILDINGS.size()
	if g < n * 2:
		if g % 2 == 0:
			_walls(out, s, BUILDINGS[g / 2], l)
		else:
			_roof(out, s, BUILDINGS[g / 2], l)
		return out
	g -= n * 2
	if g < 4:
		_wall(out, s, g, l)
	elif g < 8:
		_tower(out, s, Vector2i(R if g % 2 == 0 else -R, R if g < 6 else -R), l)
	elif g == 8:
		_gatehouse(out, s, l)
	elif g < 9 + STRIPS:
		_cobbles(out, s, g - 9, l)
	else:
		_pen(out, s, l)
		_well_rim(out, s, l)
	return out


## What taking each kind of piece gives, with the shape each item is placed as
## (slow to look up, so once for all). The states are looked up once too.
static func loot_table() -> Dictionary:
	return {
		"stone": Quality.make_stack("dark_stone_block"), "stone_state": BlockRegistry.state_of("dark_stone_block"),
		"cobble": Quality.make_stack("cobble_paving"), "cobble_state": BlockRegistry.state_of("cobble_paving"),
		"roof": Camps._loot({"item": "roofing_slate", "count": 4}),
		"iron_bars": Quality.make_stack("iron_bars"), "shape:iron_bars": ItemDefs.places_shape("iron_bars"),
		"plank_door": Quality.make_stack("plank_door"), "shape:plank_door": ItemDefs.places_shape("plank_door"),
	}


static func _stone(out: Array, s: Dictionary, q: Vector2i, y: int, l: Dictionary) -> void:
	out.append([cell(s, q.x, q.y, y), l["stone_state"], l["stone"]])


static func _walls(out: Array, s: Dictionary, b: Dictionary, l: Dictionary) -> void:
	var half := int(b["half"])
	var deep := int(b["deep"])
	var back := _way(s, b["back"])
	var n: Vector2i = b["back"]
	var side := Vector2i(-n.y, n.x)
	for y in int(b["high"]):
		for j in deep:
			for i in range(-half, half + 1):
				if absi(i) != half and j != 0 and j != deep - 1:
					continue
				var q := _in(b, i, j)
				if j == 0 and i in (b["doors"] as Array) and y < 2:
					if (b["doors"] as Array).size() > 1:
						continue   # the barn stands open
					if y == 0:
						VillageLayout._item(out, l, "plank_door", cell(s, q.x, q.y), -back, "flush")
				elif y == 1 and j == 0 and i in (b["windows"] as Array):
					VillageLayout._item(out, l, "iron_bars", cell(s, q.x, q.y, y), -back)
				elif y == 1 and absi(i) == half and j in (b["sides"] as Array):
					VillageLayout._item(out, l, "iron_bars", cell(s, q.x, q.y, y), _way(s, side * signi(i)))
				else:
					_stone(out, s, q, y, l)
	for j in range(1, deep - 1):   # the gable ends, up to the slates
		for i in [-half, half]:
			for y in mini(j, deep - 1 - j):
				_stone(out, s, _in(b, i, j), int(b["high"]) + y, l)
	if bool(b["chimney"]):
		for y in int(b["high"]) + deep / 2 + 1:
			_stone(out, s, _in(b, 0, deep), y, l)


## Steep slates on rafters, the ridge across.
static func _roof(out: Array, s: Dictionary, b: Dictionary, l: Dictionary) -> void:
	var half := int(b["half"])
	var deep := int(b["deep"])
	var high := int(b["high"])
	var back := _way(s, b["back"])
	var n: Vector2i = b["back"]
	var axis := "x" if _way(s, Vector2i(-n.y, n.x)).x != 0 else "z"
	var ups := [Beams._facing_of(Vector3(back)), Beams._facing_of(-Vector3(back))]
	var cap := BlockRegistry.state_of("slate_cap", {"axis": axis, "level": "low"})
	var slope := {}
	for up: String in ups:
		for frame: String in ["rafter", "none"]:
			slope[up + frame] = BlockRegistry.state_of("slate_roof", {"facing": up, "pitch": "1_1", "part": "low", "frame": frame, "corner": "none"})
	for i in range(-half, half + 1):
		var frame := "rafter" if (i + half) % 2 == 0 else "none"
		for k in deep / 2:
			for e in 2:
				var q := _in(b, i, k if e == 0 else deep - 1 - k)
				out.append([cell(s, q.x, q.y, high + k), slope[str(ups[e]) + frame], l["roof"]])
		var m := _in(b, i, deep / 2)
		out.append([cell(s, m.x, m.y, high + deep / 2), cap, l["roof"]])


## One side of the wall, with battlements: back, front (round the gatehouse),
## left, right.
static func _wall(out: Array, s: Dictionary, i: int, l: Dictionary) -> void:
	var outward: Vector2i = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)][i]
	for k in range(-R + 3, R - 2):   # towers stand at the corners
		if outward == Vector2i(0, 1) and absi(k) <= GATE_HALF + 3:
			continue
		var q := Vector2i(k, outward.y * R) if outward.x == 0 else Vector2i(outward.x * R, k)
		for y in WALL_H + (1 if k % 2 == 0 else 0):
			_stone(out, s, q, y, l)


## A hollow corner tower five wide, its doorway on the inside, decked over and
## battlemented.
static func _tower(out: Array, s: Dictionary, mid: Vector2i, l: Dictionary) -> void:
	var inward := Vector2i(0, -signi(mid.y))
	for y in TOWER_H:
		for j in range(-2, 3):
			for i in range(-2, 3):
				var edge := maxi(absi(i), absi(j)) == 2
				if not edge and y != TOWER_H - 1:
					continue
				if Vector2i(i, j) == inward * 2 - Vector2i(signi(mid.x), 0) and y < 2:
					continue
				_stone(out, s, mid + Vector2i(i, j), y, l)
	for j in range(-2, 3):
		for i in range(-2, 3):
			if maxi(absi(i), absi(j)) == 2 and (i + j) % 2 == 0:
				_stone(out, s, mid + Vector2i(i, j), TOWER_H, l)


## Two square towers and the arch between them, over the barred gate.
static func _gatehouse(out: Array, s: Dictionary, l: Dictionary) -> void:
	var wide := GATE_HALF + 3
	for y in TOWER_H:
		for f in range(R - 1, R + 2):
			for r in range(-wide, wide + 1):
				if absi(r) <= GATE_HALF and y <= GATE_H:
					if y == GATE_H and f == R:   # the gate's top row shows under the arch when it is up
						VillageLayout._item(out, l, "iron_bars", cell(s, r, f, y), _way(s, Vector2i(0, 1)))
					continue
				_stone(out, s, Vector2i(r, f), y, l)
	for f in [R - 1, R + 1]:
		for r in range(-wide, wide + 1, 2):
			_stone(out, s, Vector2i(r, f), TOWER_H, l)


## The gate's bars when it is down, the lowest row first: [[block, state]].
static func gate(s: Dictionary, l: Dictionary) -> Array:
	var made: Array = []
	for y in GATE_H:
		for r in range(-GATE_HALF, GATE_HALF + 1):
			VillageLayout._item(made, l, "iron_bars", cell(s, r, R, y), _way(s, Vector2i(0, 1)))
	return made


static func _cobbled(q: Vector2i) -> bool:
	if q == Vector2i.ZERO or maxi(absi(q.x - WELL.x), absi(q.y - WELL.y)) <= 1:
		return false   # the fire, and the well with its rim
	if q.y == R:
		return false   # the gate's sill
	if maxi(absi(q.x), absi(q.y)) <= SQUARE:
		return true
	if q.y == -8 and absi(q.x) <= 1 or absi(q.x) == 8 and (absi(q.y + 5) <= 1 or q.x < 0 and absi(q.y - 4) <= 1):
		return true   # the doorsteps
	for st: Rect2i in STREETS:
		if st.has_point(q):
			return true
	return false


static func _cobbles(out: Array, s: Dictionary, strip: int, l: Dictionary) -> void:
	var span := (R + EDGE + 1 + 8) / STRIPS + 1
	for f in range(-8 + strip * span, mini(-8 + (strip + 1) * span, R + EDGE)):
		for r in range(-8, 9):
			if _cobbled(Vector2i(r, f)):
				out.append([cell(s, r, f), l["cobble_state"], l["cobble"]])


static func _pen(out: Array, s: Dictionary, l: Dictionary) -> void:
	for f in range(PEN.position.y, PEN.end.y):
		for r in range(PEN.position.x, PEN.end.x):
			var edge := VillageLayout.edge_of(PEN, Vector2i(r, f))
			if edge != Vector2i.ZERO:
				VillageLayout._item(out, l, "iron_bars", cell(s, r, f), _way(s, edge))


static func _well_rim(out: Array, s: Dictionary, l: Dictionary) -> void:
	for f in range(-1, 2):
		for r in range(-1, 2):
			if r != 0 or f != 0:
				_stone(out, s, WELL + Vector2i(r, f), 0, l)


## Each bed: [foot block, the way it lies].
static func beds(s: Dictionary) -> Array:
	var out: Array = []
	for b: Dictionary in BUILDINGS:
		for p: Array in b["beds"]:
			var q := _in(b, int(p[0]), int(p[1]))
			out.append([cell(s, q.x, q.y), _way(s, Vector2i((b["back"] as Vector2i)) * -1)])
	return out


## The field's plots: [block the plot is, which crop strip].
static func plots(s: Dictionary) -> Array:
	return VillageLayout.plots_in(s, FIELD)


static func strips() -> int:
	return FIELD.size.x


static func pen_spot(s: Dictionary, i: int) -> Vector3:
	return at(s, PEN.position.x + 2.0 + float(i % 4) * 2.0, PEN.position.y + 2.2 + float(i / 4) * 2.4)


## Where the people keep to, as [spot, what they face]; the first two are by
## the fire, for the night. All on the square, so nobody walks through a wall.
static func spots(s: Dictionary) -> Array:
	var fire: Vector3 = s["pos"]
	var out: Array = [[at(s, 1.8, 0.3), fire], [at(s, -1.8, -0.3), fire], [at(s, 0.4, 1.9), fire]]
	for p: Array in [[5.5, 5.5, 9.0, 9.0], [-5.5, 4.0, -9.0, 4.0], [-2.2, -3.0, -4.0, -3.0], [3.0, -6.5, 0.0, -9.0],
			[0.0, 6.5, 0.0, 15.0], [6.3, -5.0, 9.0, -5.0], [-6.3, -5.5, -9.0, -5.0], [1.5, -6.0, 5.0, -2.0], [5.0, 1.0, 0.0, 0.0],
			[-5.0, 1.0, 0.0, 0.0], [3.2, 3.4, 0.0, 8.0]]:
		out.append([at(s, p[0], p[1]), at(s, p[2], p[3])])
	return out
