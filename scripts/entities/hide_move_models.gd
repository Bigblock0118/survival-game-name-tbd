class_name HideMoveModels
extends RefCounted
## Hides, leather and cloth worked place by place (HandMoves slice 2, Block,
## 2026-12-28, question 109101): how the skin or the cut pattern looks as it
## is worked, and where its work spots lie. A hide is drawn from its own
## ground model (VoxelItems), square by square, and each patch worked takes
## the look of what it becomes. Sewn things are cut from the skin to a pattern
## (data/hand_moves/hides.json "shapes"), then laced and sewn along its seams.
## HandMoveModels asks here for every craft that names a "sheet". Looks only:
## nothing here reads or changes game state.
##
## What never changes while a stage is worked (the squares, the spots and
## which spot each square belongs to) is worked out once and kept (_plan).

const LOOKS := ["scrape", "dehair", "brush", "work_in", "stretch", "spiral", "cut_out", "holes",
	"lace", "sew", "stuff", "grease", "lay", "pin",
	"clean", "flatten", "tiers", "quilt", "lace_plates", "cut_plates"]   # LayerMoveModels.LOOKS
## Looks whose spots cover the whole face, in rows back and forth.
const FACE := ["scrape", "dehair", "brush", "work_in", "stretch", "stuff", "grease", "lay"]
## Looks that run along a seam of the pattern, and which of its letters.
const SEAM := {"holes": "a", "lace": "a", "sew": "b", "pin": "a"}
const META := "survival_hide_moves"
const PLANS_MAX := 48      # stages kept worked out at once
const FINE := 0.02         # m: the smallest square drawn
const COARSE := 22.0       # squares along a hide whose own model isn't made of squares
const PATTERN_M := 0.8     # the longest a pattern is laid out, m
const FLESH := Color8(172, 116, 102)
const FAT := Color8(222, 196, 158)
const SKIN := Color8(214, 186, 154)
const THIN := Color8(150, 128, 112)
const HOLE := Color8(58, 44, 34)


static func handles(e: Dictionary) -> bool:
	return HandMoves.craft(str(e.get("recipe", ""))).has("sheet")


static func _shape(e: Dictionary) -> String:
	return str(HandMoves.craft(str(e["recipe"]))["sheet"])


static func _hash(p: Vector2i, seed := 0) -> int:
	return absi(hash(Vector3i(p.x, p.y, seed)))


# --- the squares ----------------------------------------------------------

## An item's ground model seen from above: {"v": a square's side, "cells":
## {Vector2i: Color}} with the middle at (0, 0); one plain sheet when it has
## no box model.
static func _top(item: String, plain: Color) -> Dictionary:
	var boxes: Array = VoxelItems.boxes(item)
	if boxes.is_empty() or item == "cloth":   # cloth's own model is a folded length
		var cells := {}
		for x in range(-12, 12):
			for z in range(-10, 10):
				cells[Vector2i(x, z)] = plain if _hash(Vector2i(x, z)) % 3 != 0 else plain.darkened(0.06)
		return {"v": 0.04, "cells": cells}
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var least := INF
	for b in boxes:
		lo = lo.min(Vector2(b[0], b[2]))
		hi = hi.max(Vector2(b[3], b[5]))
		least = minf(least, minf(float(b[3]) - float(b[0]), float(b[5]) - float(b[2])))
	var span := maxf(hi.x - lo.x, hi.y - lo.y)
	var v := least if least > span / 40.0 and boxes.size() > 20 else span / COARSE
	var out := {}
	var high := {}
	var mid := (lo + hi) * 0.5
	var nx := ceili((hi.x - lo.x) / v / 2.0)
	var nz := ceili((hi.y - lo.y) / v / 2.0)
	for b in boxes:
		var x0 := maxi(-nx, ceili((float(b[0]) - mid.x) / v - 0.5 - 0.01))
		var x1 := mini(nx, floori((float(b[3]) - mid.x) / v - 0.5 + 0.01))
		var z0 := maxi(-nz, ceili((float(b[2]) - mid.y) / v - 0.5 - 0.01))
		var z1 := mini(nz, floori((float(b[5]) - mid.y) / v - 0.5 + 0.01))
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				var c := Vector2i(x, z)
				if float(b[4]) >= float(high.get(c, -1.0)):
					high[c] = float(b[4])
					out[c] = Color8(int(b[6]), int(b[7]), int(b[8]))
	return {"v": v, "cells": out}


## The nearest colour of `from` (a _top) at a place in metres.
static func _sample(from: Dictionary, at: Vector2) -> Color:
	var cells: Dictionary = from["cells"]
	var c := Vector2i(floori(at.x / float(from["v"])), floori(at.y / float(from["v"])))
	for r in 4:
		for o in [Vector2i(0, 0), Vector2i(-r, 0), Vector2i(r, 0), Vector2i(0, -r), Vector2i(0, r)]:
			if cells.has(c + o):
				return cells[c + o]
	return cells.values()[_hash(c) % cells.size()]


## A pattern's squares: {"v", "cells": {Vector2i: letter}}, as large as the
## skin it is cut from takes, at most PATTERN_M long.
static func _pattern(name: String, within: Vector2) -> Dictionary:
	var rows: Array = HandMoves.cfg()["shapes"][name]
	var w := 0
	for r in rows:
		w = maxi(w, str(r).length())
	var v := clampf(minf(PATTERN_M / maxi(w, rows.size()), minf(within.x / w, within.y / rows.size())), FINE, 0.06)
	var cells := {}
	for z in rows.size():
		var row := str(rows[z])
		for x in row.length():
			if row[x] != ".":
				cells[Vector2i(x - floori(w / 2.0), z - floori(rows.size() / 2.0))] = row[x]
	return {"v": v, "cells": cells}


static func _extent(cells: Dictionary, v: float) -> Vector2:
	var hi := Vector2.ZERO
	for c: Vector2i in cells:
		hi = hi.max(Vector2(absf(c.x + 0.5), absf(c.y + 0.5)))
	return hi * 2.0 * v


## What stage `i` is worked on: {"v", "cells": {Vector2i: letter}, "pts",
## "own": {Vector2i: spot}, "from" and "to": the looks of the stock and of
## what the craft makes}.
static func _plan(e: Dictionary, i: int, n: int) -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var plans: Dictionary = Engine.get_meta(META)
	var lk := HandMoves.look_of(str(e["recipe"]), i)
	var stock: Dictionary = HandMoveModels._used(e, i) if lk.has("shape") else e["src"]   # cut from its own sheet
	var item := str(stock["item"])
	var plain := EntityViews.item_color(stock) if item == "cloth" else Color.WHITE
	var key := "%s:%d:%d:%s:%s" % [e["recipe"], i, n, item, plain.to_html(false)]
	if plans.has(key):
		return plans[key]
	if plans.size() >= PLANS_MAX:
		plans.clear()
	var from := LayerMoveModels.sheet(item) if HandMoves.craft(str(e["recipe"])).has("spread") else _top(item, Color(minf(1.0, plain.r * 1.25), minf(1.0, plain.g * 1.25), minf(1.0, plain.b * 1.25)))
	var look := str(lk["look"])
	var out := {"from": from, "look": look}
	var shape := str(lk.get("shape", _shape(e)))
	if shape == "hide":
		out["v"] = from["v"]
		out["cells"] = from["cells"]
		var makes := _makes(e)
		out["to"] = _top(makes, SKIN) if VoxelItems.boxes(makes).size() > 0 and makes != "cordage" else from
	else:
		var pat := _pattern(shape, _extent(from["cells"], float(from["v"])) * 0.96)
		out["v"] = pat["v"]
		out["cells"] = pat["cells"]
		if _cuts(look):
			_offcuts(out, pat, from)
	var at := _spots(out, look, n, str(lk.get("seam", SEAM.get(look, ""))))
	out["pts"] = at[0]
	out["own"] = at[1]
	plans[key] = out
	return out


static func _cuts(look: String) -> bool:
	return look == "cut_out" or look in LayerMoveModels.CUT


static func _makes(e: Dictionary) -> String:
	var o = Crafting.recipe_of(e).get("output", "")
	return str((o as Dictionary).get("item", "")) if o is Dictionary else str(o)


## The rest of the skin round a pattern, in squares of the pattern's size.
static func _offcuts(out: Dictionary, pat: Dictionary, from: Dictionary) -> void:
	var v := float(pat["v"])
	var fv := float(from["v"])
	var ext := _extent(from["cells"], fv)
	var waste := {}
	for x in range(-ceili(ext.x / v / 2.0), ceili(ext.x / v / 2.0)):
		for z in range(-ceili(ext.y / v / 2.0), ceili(ext.y / v / 2.0)):
			var c := Vector2i(x, z)
			var m := Vector2(x + 0.5, z + 0.5) * v
			if not (pat["cells"] as Dictionary).has(c) and (from["cells"] as Dictionary).has(Vector2i(floori(m.x / fv), floori(m.y / fv))):
				waste[c] = true
	out["waste"] = waste


# --- the spots ------------------------------------------------------------

## [the n spots (Vector2, metres) in working order, which spot each square
## belongs to] for a look.
static func _spots(plan: Dictionary, look: String, n: int, seam: String) -> Array:
	var cells: Dictionary = plan["cells"]
	var v := float(plan["v"])
	if look in FACE or look in LayerMoveModels.FACE:
		return _face(cells, v, n)
	var path := []
	if look == "spiral":
		path = _spiral(cells)
	elif _cuts(look):
		path = _edge(cells)
	else:
		path = _seam(cells, seam)
	var pts := []
	var own := {}
	var mids := {}
	for k in n:
		var c: Vector2i = path[clampi(floori((k + 0.5) / n * path.size()), 0, path.size() - 1)]
		pts.append(Vector2(c.x + 0.5, c.y + 0.5) * v)
		mids[c] = true
	plan["mids"] = mids
	if _cuts(look):
		for c: Vector2i in plan["waste"]:
			own[c] = _nearest(pts, Vector2(c.x + 0.5, c.y + 0.5) * v)
	for j in path.size():
		own[path[j]] = mini(n - 1, floori(float(j) * n / path.size()))
	return [pts, own]


static func _nearest(pts: Array, p: Vector2) -> int:
	var best := 0
	for k in pts.size():
		if p.distance_squared_to(pts[k]) < p.distance_squared_to(pts[best]):
			best = k
	return best


## Spots over the whole face: rows back and forth, so a sweep goes over it
## like a scraper does.
static func _face(cells: Dictionary, v: float, n: int) -> Array:
	var ext := _extent(cells, v)
	var rows := clampi(roundi(sqrt(n * ext.y / maxf(0.01, ext.x))), 1, n)
	var order := cells.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var pts := []
	var own := {}
	var from := 0
	for r in rows:
		var to := roundi(float(order.size()) * (r + 1) / rows)
		var here := roundi(float(n) * (r + 1) / rows) - pts.size()
		var band: Array = order.slice(from, to)
		var flip := r % 2 == 1
		band.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a.x > b.x if flip else a.x < b.x) or (a.x == b.x and a.y < b.y))
		for k in here:
			var part: Array = band.slice(roundi(float(band.size()) * k / here), roundi(float(band.size()) * (k + 1) / here))
			var mid := Vector2.ZERO
			for c: Vector2i in part:
				mid += Vector2(c.x + 0.5, c.y + 0.5) * v
				own[c] = pts.size()
			pts.append(mid / maxi(1, part.size()))
		from = to
	return [pts, own]


static func _is_edge(cells: Dictionary, c: Vector2i) -> bool:
	return not (cells.has(c + Vector2i.LEFT) and cells.has(c + Vector2i.RIGHT) and cells.has(c + Vector2i.UP) and cells.has(c + Vector2i.DOWN))


## The squares from the rim inward, ring by ring, each ring round the middle.
static func _spiral(cells: Dictionary) -> Array:
	var left := cells.duplicate()
	var out := []
	while not left.is_empty():
		var ring := []
		for c: Vector2i in left:
			if _is_edge(left, c):
				ring.append(c)
		ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a.x + 0.5, a.y + 0.5).angle() < Vector2(b.x + 0.5, b.y + 0.5).angle())
		for c: Vector2i in ring:
			left.erase(c)
		out.append_array(ring)
	return out


## The pattern's outline, one piece of it after the other, each gone round.
static func _edge(cells: Dictionary) -> Array:
	var out := []
	for piece: Dictionary in _pieces(cells):
		var mid := Vector2.ZERO
		for c: Vector2i in piece:
			mid += Vector2(c)
		mid /= piece.size()
		var rim := []
		for c: Vector2i in piece:
			if _is_edge(piece, c):
				rim.append(c)
		rim.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (Vector2(a) - mid).angle() < (Vector2(b) - mid).angle())
		out.append_array(rim)
	return out


static func _pieces(cells: Dictionary) -> Array:
	var left := cells.duplicate()
	var out := []
	while not left.is_empty():
		var piece := {}
		var todo := [left.keys()[0]]
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			if not left.has(c):
				continue
			left.erase(c)
			piece[c] = true
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				todo.append(c + d)
		out.append(piece)
	return out


## A seam's squares in sewing order: on to the nearest one left each time.
static func _seam(cells: Dictionary, letter: String) -> Array:
	var left := []
	for c: Vector2i in cells:
		if str(cells[c]) == letter:
			left.append(c)
	var out := []
	var at := Vector2i(-99, -99)
	while not left.is_empty():
		var best := 0
		for k in left.size():
			if (left[k] - at).length_squared() < (left[best] - at).length_squared():
				best = k
		at = left[best]
		out.append(at)
		left.remove_at(best)
	return out


## The current stage's spots, in order.
static func spots(e: Dictionary, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var plan := _plan(e, int(e.get("stage", 0)), n)
	for p: Vector2 in plan["pts"]:
		out.append(Vector3(p.x, _thick(float(plan["v"])), p.y))
	return out


static func _thick(v: float) -> float:
	return clampf(v * 0.6, 0.014, 0.045)


static func half(e: Dictionary) -> Vector2:
	var from := _top_of(e)
	return _extent(from["cells"], float(from["v"])) * 0.5 + Vector2(0.05, 0.05)


static func _top_of(e: Dictionary) -> Dictionary:
	return _plan(e, int(e.get("stage", 0)), maxi(1, int(Crafting.current_stage(e).get("hits", 1))))["from"]


# --- the look -------------------------------------------------------------

## The boxes of the piece as it is now, into the arrays of HandMoveModels.mesh.
static func build(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, e: Dictionary, did: Array, n: int) -> void:
	var now := int(e.get("stage", 0))
	var plan := _plan(e, now, n)
	var v := float(plan["v"])
	var h := _thick(v)
	var look := str(plan["look"])
	var lk := HandMoves.stage_look(e)
	var loose := HandMoves.loose_of(did) if bool(lk.get("order", false)) else []
	var thin: Array = e.get("thin", [])
	var shown := {}   # square: [colour, height, shift]
	var own: Dictionary = plan["own"]
	if _shape(e) == "hide":
		for c: Vector2i in plan["cells"]:
			var k := int(own.get(c, -1))
			var got := _hide_square(plan, look, c, did.has(k), thin.has(k), h)
			if not got.is_empty():
				shown[c] = got
	else:
		_pattern_squares(shown, e, plan, look, did, loose, now, n, h)
	_lay_down(verts, norms, cols, shown, v)
	if look in ["scrape", "dehair"]:
		_scraps(verts, norms, cols, plan, did, v, look == "dehair")


## One square of a hide: its flesh, hair or wet skin until its patch is
## worked, then what it becomes.
static func _hide_square(plan: Dictionary, look: String, c: Vector2i, on: bool, worn: bool, h: float) -> Array:
	var v := float(plan["v"])
	var m := Vector2(c.x + 0.5, c.y + 0.5) * v
	var was: Color = plan["cells"][c]
	var to := _sample(plan["to"], m)
	var r := _hash(c)
	if worn:
		return [THIN if r % 4 != 0 else THIN.darkened(0.25), h * 0.35]
	match look:
		"scrape":
			if on:
				return [SKIN if r % 5 != 0 else SKIN.darkened(0.08), h * 0.7]
			return [FAT if r % 4 == 0 else FLESH.darkened(0.1 * (r % 3)), h * (1.25 if r % 4 == 0 else 1.0)]
		"brush":
			return [was.lightened(0.12), h * (1.1 + 0.35 * (r % 3))] if on else [was.darkened(0.35 if r % 3 == 0 else 0.22), h * 0.8]
		"work_in":
			var wet := was.lerp(Color8(196, 160, 146), 0.45).darkened(0.22 if r % 3 != 0 else 0.3)
			return [wet, h] if on else [was, h * 0.8]
		"stretch":
			var soaked := was.lerp(Color8(196, 160, 146), 0.45).darkened(0.22 if r % 3 != 0 else 0.3)
			return [to, h * 0.7] if on else [soaked, h * (0.8 + 0.3 * (r % 3))]
		"spiral":
			if on and _ring(plan, c) % 2 == 1:
				return []   # the cut between one turn of the strip and the next
			return [was.lightened(0.12) if on else was, h * 0.8]
		_:   # dehair
			return [to, h * 0.7] if on else [was if r % 3 != 0 else was.darkened(0.15), h * (1.0 + 0.3 * (r % 3))]


## How many squares in from the rim one lies (kept in the plan).
static func _ring(plan: Dictionary, c: Vector2i) -> int:
	if not plan.has("rings"):
		var rings := {}
		var left := (plan["cells"] as Dictionary).duplicate()
		var r := 0
		while not left.is_empty():
			var ring := []
			for q: Vector2i in left:
				if _is_edge(left, q):
					ring.append(q)
			for q: Vector2i in ring:
				left.erase(q)
				rings[q] = r
			r += 1
		plan["rings"] = rings
	return int(plan["rings"][c])


## A sewn thing's squares: the skin with its pattern on it while it is cut,
## then the pattern alone with each seam as far as it has come.
static func _pattern_squares(shown: Dictionary, e: Dictionary, plan: Dictionary, look: String, did: Array, loose: Array, now: int, n: int, h: float) -> void:
	var v := float(plan["v"])
	var own: Dictionary = plan["own"]
	for c: Vector2i in plan["cells"]:
		var side := 1 if c.x >= 0 else -1
		var gap := side * 0.1 * (1.0 - did.size() / float(n)) if look == "lay" else 0.0
		shown[c] = [_sample(plan["from"], Vector2(c.x + 0.5, c.y + 0.5) * v), h, Vector2(gap, 0.0)]
		if look in LayerMoveModels.FACE and not did.has(int(own.get(c, -1))):
			LayerMoveModels.before(shown[c], look, c, h, _extent(plan["cells"], v) * 0.5 / v)
	if _cuts(look):   # the outline is drawn on in charcoal; what is cut loses it and the skin round it
		for c: Vector2i in own:
			if did.has(int(own[c])):
				continue
			if (plan["cells"] as Dictionary).has(c):
				shown[c][0] = (shown[c][0] as Color).darkened(0.55)
			else:
				shown[c] = [_sample(plan["from"], Vector2(c.x + 0.5, c.y + 0.5) * v).darkened(0.12), h * 0.8]
	var ss := Crafting.stages(Crafting.recipe_of(e))
	for i in now + 1:
		if i < now and not HandMoveModels._worked(e, i):
			continue
		var pl := plan if i == now else _plan(e, i, int(ss[i]["hits"]))
		var look_i := str(pl["look"])
		if look_i in ["cut_out", "cut_plates", "lay"]:
			continue
		var used := EntityViews.item_color(HandMoveModels._used(e, i))
		used = Color(minf(1.0, used.r * 1.3), minf(1.0, used.g * 1.3), minf(1.0, used.b * 1.3))
		var o: Dictionary = pl["own"]
		for c: Vector2i in o:
			if i == now and not did.has(int(o[c])):
				continue
			_sewn(shown, look_i, c, used, h, i == now and loose.has(int(o[c])), (pl.get("mids", {}) as Dictionary).has(c))


## What one done place of a seam, a stuffing or a greasing does to a square.
static func _sewn(shown: Dictionary, look: String, c: Vector2i, used: Color, h: float, slack: bool, mid: bool) -> void:
	var r := _hash(c)
	var dot := (c.x + c.y) % 2 == 0
	match look:
		"holes":
			if dot or mid:
				shown[c] = [HOLE, h * 0.6, Vector2.ZERO]
		"lace":
			shown[c] = [used if dot else used.darkened(0.3), h + (0.022 if slack else 0.01 if dot else 0.004), Vector2.ZERO]
		"sew":
			if dot:
				shown[c] = [Color8(236, 224, 196), h + (0.018 if slack else 0.005), Vector2.ZERO]
			else:
				shown[c][0] = (shown[c][0] as Color).darkened(0.25)
		"stuff":
			shown[c][1] = h * 1.7
			if r % 7 == 0:
				shown[c] = [used, h * 2.1, Vector2.ZERO]
		"grease":
			shown[c][0] = (shown[c][0] as Color).darkened(0.2)
		"pin":
			shown[c] = [WorkpieceModels.FRESH_WOOD[r % 3], h + 0.02, Vector2.ZERO]
		_:
			LayerMoveModels.after(shown, look, c, used, h, slack)


## A square's colour as the mesh takes it: as bright as the hide lying on the
## ground, whose own model isn't dimmed either.
static func _col(c: Color) -> Color:
	return c.srgb_to_linear()


## Squares of one colour and height beside each other are drawn as one box.
static func _lay_down(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, shown: Dictionary, v: float) -> void:
	var order := shown.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var i := 0
	while i < order.size():
		var c: Vector2i = order[i]
		var s: Array = shown[c]
		var j := i + 1
		while j < order.size() and order[j] == c + Vector2i(j - i, 0) and shown[order[j]] == s:
			j += 1
		var off: Vector2 = s[2] if s.size() > 2 else Vector2.ZERO
		HandMoveModels._put(verts, norms, cols, c.x * v + off.x, (c.x + j - i) * v + off.x, 0.0, float(s[1]),
			c.y * v + off.y, (c.y + 1) * v + off.y, _col(s[0]))
		i = j


## Scrapings lying beside the skin, or tufts of hair.
static func _scraps(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, plan: Dictionary, did: Array, v: float, hair: bool) -> void:
	var ext := _extent(plan["cells"], v) * 0.5
	var fur: Color = (plan["cells"] as Dictionary).values()[0]
	for k in did:
		var p: Vector2 = plan["pts"][k]
		for j in 2:
			var q := _hash(Vector2i(int(k), j), 7)
			var x := p.x + ((q % 100) / 100.0 - 0.5) * 0.2
			var z := (ext.y + 0.04 + (q % 37) / 37.0 * 0.07) * (1.0 if p.y >= 0.0 else -1.0)
			var s := 0.012 + (q % 11) / 11.0 * 0.014
			var c := fur.darkened(0.1 * j) if hair else (FAT if j == 0 else FLESH)
			HandMoveModels._put(verts, norms, cols, x - s, x + s, 0.0, 0.01, z - s * 0.6, z + s * 0.6, _col(c))
