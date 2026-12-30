class_name VesselMoveModels
extends RefCounted
## Bark boxes, tubs and buckets and the log pail worked place by place
## (HandMoves; plan approved by Block, 2026-12-28): a sheet lies flat, each
## side is folded up along its line, holes are pierced round the rim and down
## the corners, a root is stitched through them and pitch run down each seam;
## a short log is hewn round and hollowed. HandMoveModels asks here for every
## craft that names a "vessel" in data/hand_moves/pitch.json. Looks only:
## nothing here reads or changes game state.
##
## A vessel is {"w", "d", "h"} in columns of V, "round" for the pail, "out"
## for which face of the bark is outside. It stands on the ground with its
## middle at the origin.

const LOOKS := ["fold", "pierce", "stitch", "lid", "handle", "seal", "hew", "hollow_log", "bore_rim", "seal_end", "pin_folds"]
const V := 0.02
const LID_H := 2           # columns: how deep a lid's sides are
const LID_GAP := 5
const ARC_M := 0.15        # how high a handle stands over the rim
const WHITE := [Color8(226, 218, 198), Color8(214, 206, 186), Color8(232, 226, 210)]
const TAN := [Color8(178, 126, 80), Color8(166, 114, 70), Color8(186, 136, 90)]
const HOLE := Color8(50, 36, 26)
const PITCH := [Color8(70, 40, 20), Color8(84, 50, 26), Color8(60, 34, 18)]
const PITCH_SHEEN := Color8(168, 112, 62)


static func handles(e: Dictionary) -> bool:
	return HandMoves.craft(str(e.get("recipe", ""))).has("vessel")


static func _spec(e: Dictionary) -> Dictionary:
	return HandMoves.craft(str(e["recipe"]))["vessel"]


static func _tone(pal: Array, a: int, b: int, seed := 0) -> Color:
	return pal[absi(hash(Vector3i(a, b, seed))) % pal.size()]


# --- where the work is ----------------------------------------------------

## The rim's columns, going round from the near left corner.
static func _rim(s: Dictionary) -> Array:
	var w := int(s["w"])
	var d := int(s["d"])
	var out := []
	if bool(s.get("round", false)):
		for c: Vector2i in _disc(w):
			if _depth(c, w) < 1.5:
				out.append(c)
		out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _turn_of(a) < _turn_of(b))
		return out
	var x0 := -floori(w / 2.0)
	var z0 := -floori(d / 2.0)
	for x in range(0, w):
		out.append(Vector2i(x0 + x, z0 + d - 1))
	for z in range(1, d):
		out.append(Vector2i(x0 + w - 1, z0 + d - 1 - z))
	for x in range(1, w):
		out.append(Vector2i(x0 + w - 1 - x, z0))
	for z in range(1, d - 1):
		out.append(Vector2i(x0, z0 + z))
	return out


static func _turn_of(c: Vector2i) -> float:
	return fposmod(-Vector2(c.x + 0.5, c.y + 0.5).angle() + PI, TAU)


static func _disc(w: int) -> Array:
	var out := []
	var m := ceili(w / 2.0)
	for x in range(-m, m):
		for z in range(-m, m):
			if Vector2(x + 0.5, z + 0.5).length() < w * 0.5:
				out.append(Vector2i(x, z))
	return out


## How many columns in from a round one's rim a column lies.
static func _depth(c: Vector2i, w: int) -> float:
	return w * 0.5 - Vector2(c.x + 0.5, c.y + 0.5).length()


## The four corners, in the order the rim passes them.
static func _corners(s: Dictionary) -> Array:
	var x0 := -floori(int(s["w"]) / 2.0)
	var z0 := -floori(int(s["d"]) / 2.0)
	var x1 := x0 + int(s["w"]) - 1
	var z1 := z0 + int(s["d"]) - 1
	return [Vector2i(x0, z1), Vector2i(x1, z1), Vector2i(x1, z0), Vector2i(x0, z0)]


## Which of `n` places a corner's seam is sealed at.
static func _corner_spot(i: int, n: int) -> int:
	return mini(i * n / 4, n - 1) if n < 4 else mini(i, n - 1)


## Which sides fold `k` of `n` brings up: "f", "b", "l", "r", and "t" for the
## rim turned over.
static func _sides(k: int, n: int) -> String:
	match n:
		1:
			return "fblr"
		2:
			return ["fb", "lr"][k]
		3:
			return ["b", "f", "lr"][k]
		4:
			return ["b", "l", "f", "r"][k]
	return ["b", "l", "f", "r", "t"][mini(k, 4)]


static func _at(c: Vector2i, y: float) -> Vector3:
	return Vector3((c.x + 0.5) * V, y, (c.y + 0.5) * V)


## The middle of a side's flap while it lies flat.
static func _flap_mid(s: Dictionary, side: String) -> Vector3:
	var hw := int(s["w"]) * V * 0.5
	var hd := int(s["d"]) * V * 0.5
	var up := int(s["h"]) * V * 0.7
	match side:
		"f":
			return Vector3(0, 0.014, hd + up)
		"b":
			return Vector3(0, 0.014, -hd - up)
		"l":
			return Vector3(-hw - up, 0.014, 0)
		"r":
			return Vector3(hw + up, 0.014, 0)
	return Vector3(0, int(s["h"]) * V, hd)


static func _lid_of(s: Dictionary) -> Dictionary:
	return {"w": int(s["w"]) + 2, "d": int(s["d"]) + 2, "h": LID_H}


static func _lid_at(s: Dictionary) -> Vector3:
	return Vector3((int(s["w"]) + LID_GAP + LID_H) * V, 0, 0)


## The current stage's `n` places, in order.
static func spots(e: Dictionary, n: int) -> PackedVector3Array:
	var s := _spec(e)
	var look := str(HandMoves.stage_look(e).get("look", ""))
	var top := int(s["h"]) * V
	var hw := int(s["w"]) * V * 0.5
	var out := PackedVector3Array()
	var rim := _rim(s) if look in ["pierce", "stitch"] else []
	for k in n:
		match look:
			"fold":
				out.append(_flap_mid(s, _sides(k, n)[0]))
			"lid":
				out.append(_lid_at(s) + _flap_mid(_lid_of(s), _sides(k, n)[-1]))
			"pierce", "stitch":
				out.append(_at(rim[floori(k * rim.size() / float(n))], top))
			"handle":
				out.append(_arc(s, (k + 0.5) / n))
			"seal", "pin_folds":
				for i in 4:
					if _corner_spot(i, n) == k:
						out.append(_at(_corners(s)[i], top))
						break
			"hew":
				var a := TAU * (k + 0.5) / n
				out.append(Vector3(cos(a) * hw, top, sin(a) * hw))
			"hollow_log":
				out.append(_scoop(k, n, hw) + Vector3(0, top, 0))
			"bore_rim":
				out.append(Vector3((-hw if k == 0 else hw) * 0.94, top, 0.03 if k > 1 else 0.0))
			"seal_end":
				out.append(Vector3(-hw * 0.5 if k == 0 else hw * 0.5, top, 0.0))
	return out


## Where scoop `k` of a hollow is taken: round the wall and then the middle.
static func _scoop(k: int, n: int, hw: float) -> Vector3:
	var outer := n - 3 if n > 6 else n
	if k < outer:
		var a := TAU * k / outer
		return Vector3(cos(a), 0, sin(a)) * hw * 0.62
	var b := TAU * (k - outer) / (n - outer)
	return Vector3(cos(b), 0, sin(b)) * hw * 0.24


static func _arc(s: Dictionary, f: float) -> Vector3:
	var a := PI * (1.0 - f)
	return Vector3(cos(a) * int(s["w"]) * V * 0.47, int(s["h"]) * V + sin(a) * ARC_M, 0.0)


## Half its size on the ground and how tall it stands, flaps and lid too.
static func size(e: Dictionary) -> Vector3:
	var s := _spec(e)
	var out := Vector3(int(s["w"]) * V * 0.5, int(s["h"]) * V + 0.03, int(s["d"]) * V * 0.5)
	var looks := []
	for i in int(e.get("stage", 0)) + 1:
		looks.append(str(HandMoves.look_of(str(e["recipe"]), i).get("look", "")))
	if looks[-1] == "fold":
		out += Vector3(int(s["h"]) * V, 0, int(s["h"]) * V)
	if looks.has("lid"):
		out.x += (int(s["w"]) + 2 * LID_GAP) * V
	if looks.has("handle"):
		out.y += ARC_M
	return out + Vector3(0.05, 0.0, 0.05)


# --- the look -------------------------------------------------------------

## The boxes of the piece as it is now, into the arrays of HandMoveModels.mesh.
static func build(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, e: Dictionary, did: Array, n: int) -> void:
	var s := _spec(e)
	var to := [verts, norms, cols]
	var now := int(e.get("stage", 0))
	var ss := Crafting.stages(Crafting.recipe_of(e))
	var up := {}       # the stages worked, by look: [places done, how many, loose ones, stage]
	for i in now + 1:
		if i < now and not HandMoveModels._worked(e, i):
			continue
		var lk := HandMoves.look_of(str(e["recipe"]), i)
		var all := n if i == now else int(ss[i]["hits"])
		var here := did if i == now else range(all)
		up[str(lk["look"])] = [here, all, HandMoves.loose_of(here) if i == now and bool(lk.get("order", false)) else [], i]
	if bool(s.get("round", false)):
		_log(to, e, s, up)
	else:
		var fold: Array = up["fold"]
		_box(to, s, fold[0], fold[1], fold[2], Vector3.ZERO, now * 7)
		_seams(to, e, s, up)
		if up.has("lid"):
			var lid: Array = up["lid"]
			_box(to, _lid_of(s).merged({"out": s.get("out", "tan")}), lid[0], lid[1], lid[2], _lid_at(s), 3)
	if up.has("handle"):
		var h: Array = up["handle"]
		_handle(to, s, h, ClayMoveModels._palette(str(HandMoveModels._used(e, int(h[3]))["item"]))[0])


static func _cube(to: Array, a: Vector3, b: Vector3, c: Color) -> void:
	HandMoveModels._put(to[0], to[1], to[2], a.x, b.x, a.y, b.y, a.z, b.z, HideMoveModels._col(c))


## A bark box: its floor, and each side lying flat or folded up.
static func _box(to: Array, s: Dictionary, did: Array, n: int, loose: Array, at: Vector3, seed: int) -> void:
	var white_out := str(s.get("out", "tan")) == "white"
	var inside: Array = TAN if white_out else WHITE
	var outside: Array = WHITE if white_out else TAN
	var hw := int(s["w"]) * V * 0.5
	var hd := int(s["d"]) * V * 0.5
	var h := int(s["h"])
	for x in int(s["w"]):
		_cube(to, at + Vector3(-hw + x * V, 0.0, -hd), at + Vector3(-hw + (x + 1) * V, 0.01, hd), _tone(inside, floori(x / 2.0), seed))
	var folded := ""
	var slack := ""
	for k in did:
		folded += _sides(int(k), n)
		if loose.has(k):
			slack += _sides(int(k), n)
	for side in "fblr":
		var stands := folded.contains(side)
		var lean := 0.012 if slack.contains(side) else 0.0
		for j in h:
			var out_c := _tone(outside, j, seed + side.unicode_at(0))
			var in_c := _tone(inside, floori(j / 2.0), seed + side.unicode_at(0))
			var y0 := j * V
			var y1 := (j + 1) * V
			var o := lean * j / float(h)
			match side:
				"f", "b":
					var m := 1.0 if side == "f" else -1.0
					if stands:
						_slab(to, at, -hw, hw, y0, y1, m * (hd - 0.007 + o), m * (hd - 0.014 + o), in_c, false)
						_slab(to, at, -hw, hw, y0, y1, m * (hd + o), m * (hd - 0.007 + o), out_c, false)
					else:
						_slab(to, at, -hw, hw, 0.0, 0.01, m * (hd + y1), m * (hd + y0), in_c, false)
				_:
					var m := 1.0 if side == "r" else -1.0
					if stands:
						_slab(to, at, -hd, hd, y0, y1, m * (hw - 0.007 + o), m * (hw - 0.014 + o), in_c, true)
						_slab(to, at, -hd, hd, y0, y1, m * (hw + o), m * (hw - 0.007 + o), out_c, true)
					else:
						_slab(to, at, -hd, hd, 0.0, 0.01, m * (hw + y1), m * (hw + y0), in_c, true)
	if folded.contains("t"):   # the rim turned over, its other face showing
		var y := h * V
		for m in [-1.0, 1.0]:
			_slab(to, at, -hw - 0.004, hw + 0.004, y - 0.022, y + 0.006, m * (hd + 0.005), m * (hd - 0.016), _tone(inside, 1, seed), false)
			_slab(to, at, -hd - 0.004, hd + 0.004, y - 0.022, y + 0.006, m * (hw + 0.005), m * (hw - 0.016), _tone(inside, 1, seed), true)


## A wall board from `a` to `b` along x (or z when `turned`), between p and q
## across.
static func _slab(to: Array, at: Vector3, a: float, b: float, y0: float, y1: float, p: float, q: float, c: Color, turned: bool) -> void:
	var lo := minf(p, q)
	var hi := maxf(p, q)
	if turned:
		_cube(to, at + Vector3(lo, y0, a), at + Vector3(hi, y1, b), c)
	else:
		_cube(to, at + Vector3(a, y0, lo), at + Vector3(b, y1, hi), c)


## Holes, stitches and pitch along the rim and down the corners.
static func _seams(to: Array, e: Dictionary, s: Dictionary, up: Dictionary) -> void:
	var top := int(s["h"]) * V
	var rim := _rim(s)
	var corners := _corners(s)
	for look in ["pierce", "stitch"]:
		if not up.has(look) or (look == "pierce" and up.has("stitch") and (up["stitch"][0] as Array).size() >= int(up["stitch"][1])):
			continue
		var did: Array = up[look][0]
		var n := int(up[look][1])
		var loose: Array = up[look][2]
		var col := HOLE if look == "pierce" else EntityViews.item_color(HandMoveModels._used(e, int(up[look][3])))
		for j in rim.size():
			var k := mini(n - 1, floori(j * n / float(rim.size())))
			var at_corner := corners.has(rim[j])
			if not did.has(k) or (j % 2 == 1 and not at_corner):
				continue
			var p := _at(rim[j], 0.0)
			var fat := 0.012 if look == "pierce" else 0.017
			if look == "pierce":
				_cube(to, Vector3(p.x - 0.005, top - 0.034, p.z - fat), Vector3(p.x + 0.005, top - 0.022, p.z + fat), col)
				_cube(to, Vector3(p.x - fat, top - 0.034, p.z - 0.005), Vector3(p.x + fat, top - 0.022, p.z + 0.005), col)
				_cube(to, Vector3(p.x - 0.005, top, p.z - 0.005), Vector3(p.x + 0.005, top + 0.002, p.z + 0.005), col)
			else:
				var lift := 0.016 if loose.has(k) else 0.005
				var c := col if j % 4 < 2 else col.darkened(0.18)
				_cube(to, Vector3(p.x - 0.007, top - 0.032, p.z - fat), Vector3(p.x + 0.007, top + lift, p.z + fat), c)
				_cube(to, Vector3(p.x - fat, top - 0.032, p.z - 0.007), Vector3(p.x + fat, top + lift, p.z + 0.007), c)
			if at_corner:
				for y in range(1, int(s["h"]) - 2, 2):
					var g := 0.0118 if look == "pierce" else 0.014
					_cube(to, Vector3(p.x - g, y * V, p.z - g), Vector3(p.x + g, y * V + (0.008 if look == "pierce" else 0.012), p.z + g), col)
	if up.has("pin_folds"):   # a split twig over each corner's fold
		for i in 4:
			if (up["pin_folds"][0] as Array).has(_corner_spot(i, int(up["pin_folds"][1]))):
				var p := _at(corners[i], 0.0)
				_cube(to, Vector3(p.x - 0.03, top - 0.03, p.z - 0.017), Vector3(p.x + 0.03, top + 0.03, p.z - 0.006), WorkpieceModels.FRESH_WOOD[i % 3])
				_cube(to, Vector3(p.x - 0.03, top - 0.03, p.z + 0.006), Vector3(p.x + 0.03, top + 0.03, p.z + 0.017), WorkpieceModels.FRESH_WOOD[(i + 1) % 3])
				_cube(to, Vector3(p.x - 0.008, top + 0.018, p.z - 0.019), Vector3(p.x + 0.008, top + 0.04, p.z + 0.019), WorkpieceModels.FRESH_WOOD[i % 3].darkened(0.2))
	if not up.has("seal"):
		return
	var sealed: Array = up["seal"][0]
	var loose: Array = up["seal"][2]
	for i in 4:
		var k := _corner_spot(i, int(up["seal"][1]))
		if not sealed.has(k):
			continue
		var p := _at(corners[i], 0.0)
		for y in int(s["h"]):
			if loose.has(k) and y % 4 == 2:
				continue   # a gap in the seam
			var c := PITCH_SHEEN if (y + i) % 5 == 1 else _tone(PITCH, y, i)
			_cube(to, Vector3(p.x - 0.017, y * V, p.z - 0.017), Vector3(p.x + 0.017, (y + 1) * V - (0.018 if y == int(s["h"]) - 1 else 0.0), p.z + 0.017), c)


static func _handle(to: Array, s: Dictionary, h: Array, col: Color) -> void:
	var n := int(h[1])
	var m := 28
	for j in m:
		var k := mini(n - 1, floori(j * n / float(m)))
		if not (h[0] as Array).has(k):
			continue
		var r := 0.011 if j % 3 != 0 else 0.013
		var p := _arc(s, (j + 0.5) / m)
		if (h[2] as Array).has(k):
			p.z += 0.02
		_cube(to, p - Vector3(r, r, r), p + Vector3(r, r, r), col if j % 2 == 0 else col.darkened(0.16))


## The log pail: a rough length of log standing up, hewn round, hollowed.
static func _log(to: Array, e: Dictionary, s: Dictionary, up: Dictionary) -> void:
	var w := int(s["w"])
	var hw := w * V * 0.5
	var top := int(s["h"]) * V
	var rind: Array = WorkpieceModels.palette({"src": e["src"]})["rind"]
	var pale: Array = WorkpieceModels.FRESH_WOOD
	var hewn: Array = up["hew"]
	var cut: Array = up.get("hollow_log", [[], 1, [], 0])
	var end: Array = up.get("seal_end", [[], 1, [], 0])
	var cells := {}
	for c: Vector2i in _disc(w):
		cells[c] = true
	for c: Vector2i in _disc(w + 2):
		var k := mini(int(hewn[1]) - 1, floori(fposmod(Vector2(c.x + 0.5, c.y + 0.5).angle(), TAU) / TAU * int(hewn[1])))
		if not cells.has(c) and (hewn[0] as Array).has(k):
			continue   # the bark side is hewn off here
		var bark := not cells.has(c)
		var y := top
		var col: Color = _tone(pale, c.x, c.y)
		if bark:
			col = _tone(rind, c.x + c.y, c.x)
		elif int(Vector2(c.x + 0.5, c.y + 0.5).length()) % 3 == 1:
			col = col.darkened(0.1)   # the rings of the end grain
		if _depth(c, w) > 1.6 and not (cut[0] as Array).is_empty():
			var best := 0
			var p := Vector3((c.x + 0.5) * V, 0, (c.y + 0.5) * V)
			for q in int(cut[1]):
				if p.distance_squared_to(_scoop(q, int(cut[1]), hw)) < p.distance_squared_to(_scoop(best, int(cut[1]), hw)):
					best = q
			if (cut[0] as Array).has(best):
				y = 0.05 + 0.008 * (absi(hash(c)) % 3)
				col = col.darkened(0.22)
		_cube(to, Vector3(c.x * V, 0.0, c.y * V), Vector3((c.x + 1) * V, y, (c.y + 1) * V), col)
		if (end[0] as Array).has(0 if c.x < 0 else int(end[1]) - 1) and not bark:   # only on the end grain
			_cube(to, Vector3(c.x * V, y, c.y * V), Vector3((c.x + 1) * V, y + 0.004, (c.y + 1) * V),
				PITCH_SHEEN if absi(hash(c)) % 9 == 0 else _tone(PITCH, c.x, c.y))
	if up.has("bore_rim"):
		for k in up["bore_rim"][0]:
			var x := -hw if int(k) == 0 else hw
			var z := 0.03 if int(k) > 1 else 0.0
			_cube(to, Vector3(x - 0.034, top - 0.05, z - 0.01), Vector3(x + 0.034, top - 0.03, z + 0.01), HOLE)
			_cube(to, Vector3(x * 0.92 - 0.006, top, z - 0.006), Vector3(x * 0.92 + 0.006, top + 0.002, z + 0.006), HOLE)
