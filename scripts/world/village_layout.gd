class_name VillageLayout
extends RefCounted
## The shape of a timber farming village (Block, 2026-12-30: "The timber
## village from my first sketch arrives in the farming age";
## docs/design/villages.md): five timber-framed houses with thatch roofs round
## a green with a fire and a well, fields and a pen of goats and sheep on the
## gate side, and a log wall with its gate all round.
##
## Everything here follows from the site ({"pos": ground point at the middle,
## "fwd": toward the gate}); a place in it is (r, f): r blocks to the right of
## the way to the gate, f blocks toward it, y blocks above the ground.

const R := 15          # the log wall stands this far from the middle each way
const EDGE := 2        # ground levelled beyond the wall
const CLEAR_UP := 8    # air made above the levelled ground
## The houses as [front middle, the way back from the door] in (r, f).
const HOUSES := [[Vector2i(-7, -7), Vector2i(0, -1)], [Vector2i(0, -7), Vector2i(0, -1)], [Vector2i(7, -7), Vector2i(0, -1)],
	[Vector2i(-7, 0), Vector2i(-1, 0)], [Vector2i(7, 0), Vector2i(1, 0)]]
const PEN := Rect2i(4, 4, 9, 9)       # its hurdles run round the edge
const FIELD := Rect2i(-11, 5, 7, 7)   # one crop to a strip
const WELL := Vector2i(-4, -3)


static func cell(s: Dictionary, r: int, f: int, y := 0) -> Vector3i:
	var p: Vector3 = s["pos"]
	var fwd: Vector3i = s["fwd"]
	return Vector3i(floori(p.x), roundi(p.y) + y, floori(p.z)) + Vector3i(-fwd.z, 0, fwd.x) * r + fwd * f


## A point on the ground (r, f) from the middle, fractions allowed.
static func at(s: Dictionary, r: float, f: float) -> Vector3:
	var fwd := Vector3(s["fwd"])
	return (s["pos"] as Vector3) + Vector3(-fwd.z, 0, fwd.x) * r + fwd * f


static func _way(s: Dictionary, d: Vector2i) -> Vector3i:
	return cell(s, d.x, d.y) - cell(s, 0, 0)


## Every (r, f) of the ground the village levels.
static func ground() -> Array:
	return square(R + EDGE, -1)


## Every (r, f) within `far` of the middle each way and more than `inner` from it.
static func square(far: int, inner: int) -> Array:
	var out: Array = []
	for f in range(-far, far + 1):
		for r in range(-far, far + 1):
			if maxi(absi(r), absi(f)) > inner:
				out.append(Vector2i(r, f))
	return out


## The (r, f) just outside the levelled ground where trees are felled, so the
## wall and the gate can be seen.
static func felled() -> Array:
	return square(R + EDGE + 4, R + EDGE)


## Blocks set in the ground (one below the air): [[block, block name]].
static func floors(s: Dictionary) -> Array:
	var out: Array = []
	for f in range(-R + 1, R):   # the green is trodden bare of tall grass; the pen keeps its grazing
		for r in range(-R + 1, R):
			if not PEN.has_point(Vector2i(r, f)):
				out.append([cell(s, r, f, -1), "trodden_grass"])
	for h: Array in HOUSES:
		var n: Vector2i = h[1]
		var side := Vector2i(-n.y, n.x)
		for j in range(0, 5):
			for i in range(-2, 3):
				var q: Vector2i = h[0] + side * i + n * j
				out.append([cell(s, q.x, q.y, -1), "dirt"])
	for f in range(FIELD.position.y, FIELD.end.y):
		for r in range(FIELD.position.x, FIELD.end.x):
			out.append([cell(s, r, f, -1), "tilled_soil"])
	return out


static func well(s: Dictionary) -> Vector3i:
	return cell(s, WELL.x, WELL.y, -1)


## The buildings, wall and pen are made in groups, small enough that building the
## village makes one in a frame: the houses, the wall's four sides, the posts
## with the gate's beam, then the pen and the well.
const GROUPS := 11


## All of them, as [[block, state, what taking it gives or null]], lower pieces
## before what rests on them. The last village asked for is kept: taking down a
## block beside one looks through it (don't change what is returned).
static var _kept: Array = []
static var _kept_of: Array = []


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


## Group `g` (0 to GROUPS - 1) of them; `loot` is loot_table().
static func pieces_of(s: Dictionary, g: int, loot: Dictionary) -> Array:
	var out: Array = []
	if g < HOUSES.size():
		_house(out, s, HOUSES[g], loot)
	elif g < HOUSES.size() + 4:
		_wall(out, s, g - HOUSES.size(), loot)
	elif g == HOUSES.size() + 4:
		_posts(out, s, loot)
	else:
		_pen(out, s, loot)
	return out


## One side of the log wall, two high: back, front (with the gate), left, right.
static func _wall(out: Array, s: Dictionary, i: int, loot: Dictionary) -> void:
	var outward: Vector2i = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)][i]
	for k in range(-R + 1, R):   # posts stand at the corners
		if outward == Vector2i(0, 1) and absi(k) <= 2:
			continue   # the gate, and a post either side of it
		var q := Vector2i(k, outward.y * R) if outward.x == 0 else Vector2i(outward.x * R, k)
		for y in 2:
			_item(out, loot, "wall_log", cell(s, q.x, q.y, y), _way(s, outward))


static func _posts(out: Array, s: Dictionary, loot: Dictionary) -> void:
	var post := BlockRegistry.state_of("post")
	var gate_axis := "x" if _way(s, Vector2i(1, 0)).x != 0 else "z"
	for q: Vector2i in [Vector2i(-R, -R), Vector2i(R, -R), Vector2i(-R, R), Vector2i(R, R), Vector2i(-2, R), Vector2i(2, R)]:
		for y in (2 if absi(q.x) == 2 else 3):
			out.append([cell(s, q.x, q.y, y), post, loot["post"]])
	for r in range(-2, 3):   # the gate's beam, resting on its two posts
		out.append([cell(s, r, R, 2), BlockRegistry.state_of("beam", {"axis": gate_axis, "level": "low"}),
			loot["hewn_beam"]])


## The way out over the side of `pen` that (r, f) is on, or zero inside it.
static func edge_of(pen: Rect2i, q: Vector2i) -> Vector2i:
	if q.y == pen.position.y:
		return Vector2i(0, -1)
	if q.y == pen.end.y - 1:
		return Vector2i(0, 1)
	if q.x == pen.position.x:
		return Vector2i(-1, 0)
	return Vector2i(1, 0) if q.x == pen.end.x - 1 else Vector2i.ZERO


static func _pen(out: Array, s: Dictionary, loot: Dictionary) -> void:
	for f in range(PEN.position.y, PEN.end.y):
		for r in range(PEN.position.x, PEN.end.x):
			var edge := edge_of(PEN, Vector2i(r, f))
			if edge != Vector2i.ZERO:
				_item(out, loot, "pen_hurdle", cell(s, r, f), _way(s, edge))
	for f in range(-1, 2):   # a paved rim round the well
		for r in range(-1, 2):
			if r != 0 or f != 0:
				out.append([cell(s, WELL.x + r, WELL.y + f), BlockRegistry.state_of("shale_paving"), loot["shale_slab"]])


## A timber-framed house five wide and five deep: the door in the middle of its
## front, and a thatch roof on rafters, its ridge across.
static func _house(out: Array, s: Dictionary, h: Array, loot: Dictionary) -> void:
	var n: Vector2i = h[1]
	var side := Vector2i(-n.y, n.x)
	var back := _way(s, n)
	for y in 2:
		for j in 5:
			for i in range(-2, 3):
				if absi(i) != 2 and j != 0 and j != 4:
					continue
				var q: Vector2i = h[0] + side * i + n * j
				var b := cell(s, q.x, q.y, y)
				if i == 0 and j == 0:
					if y == 0:
						_item(out, loot, "plank_door", b, -back, "flush")   # in line with the front
				else:
					var outward := _way(s, side * signi(i)) if absi(i) == 2 else (back if j == 4 else -back)
					_item(out, loot, "framed_wall", b, outward)
	for i in [-2, 2]:   # the gable ends, under the ridge
		var q: Vector2i = h[0] + side * i + n * 2
		_item(out, loot, "framed_wall", cell(s, q.x, q.y, 2), _way(s, side * signi(i)))
	var axis := "x" if _way(s, side).x != 0 else "z"
	var front_up := Beams._facing_of(Vector3(back))
	var back_up := Beams._facing_of(-Vector3(back))
	for i in range(-2, 3):
		var frame := "rafter" if i % 2 == 0 else "none"
		for row: Array in [[0, "low", front_up], [1, "high", front_up], [3, "high", back_up], [4, "low", back_up]]:
			var q: Vector2i = h[0] + side * i + n * int(row[0])
			out.append([cell(s, q.x, q.y, 2), BlockRegistry.state_of("thatch_roof",
				{"facing": row[2], "pitch": "1_2", "part": row[1], "frame": frame, "corner": "none"}), loot["roof"]])
		var m: Vector2i = h[0] + side * i + n * 2
		out.append([cell(s, m.x, m.y, 3), BlockRegistry.state_of("thatch_cap", {"axis": axis, "level": "low"}), loot["roof"]])


## What taking each kind of piece gives, made once and shared by every piece of
## that kind (copied when set), with the shape each item is placed as. Both are
## slow to look up: once a piece, they cost 0.1 s for the whole village.
static func loot_table() -> Dictionary:
	var kinds: Dictionary = Camps.cfg().get("lean_to_pieces", {})
	var out := {"post": Camps._loot(kinds["post"]), "roof": Camps._loot(kinds["roof"])}
	for item in ["wall_log", "framed_wall", "plank_door", "pen_hurdle", "hewn_beam", "shale_slab"]:
		out[item] = Quality.make_stack(item)
		out["shape:" + item] = ItemDefs.places_shape(item)
	return out


## The placed piece of `item` at `b`, turned as set down while facing `look`.
static func _item(out: Array, loot: Dictionary, item: String, b: Vector3i, look: Vector3i, inset := "") -> void:
	var parts := Shapes.piece_parts(Shapes.state_for(loot["shape:" + item], Vector3(look), inset), b)
	for k in parts.size():
		out.append([parts[k][0], int(parts[k][1]), loot[item] if k == 0 else null])


## Each house's bed: [foot block, the way it lies].
static func beds(s: Dictionary) -> Array:
	var out: Array = []
	for h: Array in HOUSES:
		var n: Vector2i = h[1]
		var q: Vector2i = h[0] + Vector2i(-n.y, n.x) * -1 + n * 2
		out.append([cell(s, q.x, q.y), _way(s, n)])
	return out


## The field's plots: [block the plot is, which crop strip (0 to 6)].
static func plots(s: Dictionary) -> Array:
	return plots_in(s, FIELD)


static func plots_in(s: Dictionary, field: Rect2i) -> Array:
	var out: Array = []
	for f in range(field.position.y, field.end.y):
		for r in range(field.position.x, field.end.x):
			out.append([cell(s, r, f, -1), r - field.position.x])
	return out


static func strips() -> int:
	return FIELD.size.x


## Where the pen's animals start, spread inside it.
static func pen_spot(s: Dictionary, i: int) -> Vector3:
	return at(s, PEN.position.x + 2.0 + float(i % 3) * 2.2, PEN.position.y + 2.5 + float(i / 3) * 2.5)


## Where the people keep to, as [spot, what they face]; the first two are by
## the fire, for the night. All on the green, so nobody walks through a wall.
static func spots(s: Dictionary) -> Array:
	var fire: Vector3 = s["pos"]
	var out: Array = [[at(s, 1.8, 0.3), fire], [at(s, -1.8, -0.3), fire], [at(s, 0.4, 1.9), fire]]
	for p: Array in [[3.2, 3.0, 8.0, 8.0], [-3.0, 3.0, -8.0, 8.0], [-2.6, -3.0, -4.0, -3.0], [3.0, -3.5, 6.0, -8.0],
			[0.0, 6.0, 0.0, 15.0], [5.0, 0.5, 9.0, 0.0], [-5.0, 0.5, -9.0, 0.0], [0.5, -5.0, 0.0, -9.0]]:
		out.append([at(s, p[0], p[1]), at(s, p[2], p[3])])
	return out
