class_name PieceWork
extends RefCounted
## What each place worked does to a piece of stone, bone or antler
## (PieceMoveModels keeps the plan of the stage; plan approved by Block,
## 2026-12-28): columns are knocked flat, sunk, rubbed even, struck off,
## thinned to an edge or cut through. Looks only.

const HOLE := Color8(38, 32, 28)


## What a stage's done places do to the field. `now`: it is still being
## worked, so what is left to do shows too.
static func apply(field: Dictionary, plan: Dictionary, did: Array, loose: Array, thin: Array, now: bool) -> void:
	var own: Dictionary = plan["own"]
	var op := str(plan["op"])
	var lk: Dictionary = plan["lk"]
	var n := (plan["pts"] as Array).size()
	if MetalWork.OPS.has(op):
		MetalWork.apply(field, plan, did, loose, now)
		return
	if op in ["strike", "lay"]:
		_work_parts(field, plan, did, n)
		return
	for c: Vector2i in own:
		var k := int(own[c])
		if not field.has(c):
			continue
		var got := _done(plan, op, lk, c, field[c], did, loose.has(k), n) if _is_done(op, plan, k, did) else _waiting(plan, op, c, field[c]) if now else field[c] as Array
		if got.is_empty():
			field.erase(c)
		else:
			if thin.has(k) and op == "knock" and (plan["bumps"] as Dictionary).has(c):
				got = [(got[0] as Color).darkened(0.28), float(got[1]) - 0.014, got[2]]   # a dent
			field[c] = got
	if op == "part" and did.size() >= n:
		_apart(field)
	if op == "trim":
		var rim: Dictionary = plan["rim"]
		for c: Vector2i in rim:
			if did.has(int(rim[c])) and field.has(c):
				var s: Array = field[c]
				field[c] = [PieceMoveModels._fresh(s[0], c), float(s[1]) * 0.8, s[2]]


## A piece cut in two lies open: its halves are moved off each other.
static func _apart(field: Dictionary) -> void:
	var halves := HideMoveModels._pieces(field)
	halves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.size() > b.size())
	if halves.size() != 2 and (halves.size() < 2 or (halves[2] as Dictionary).size() > 6):
		return
	var mids := []
	for h: Dictionary in halves.slice(0, 2):
		var sum := Vector2.ZERO
		for c: Vector2i in h:
			sum += Vector2(c)
		mids.append(sum / h.size())
	var was := field.duplicate()
	field.clear()
	for i in 2:
		var off := Vector2i(((mids[i] - mids[1 - i]) as Vector2).normalized().round())
		for c: Vector2i in halves[i]:
			field[c + off] = was[c]


static func _is_done(op: String, plan: Dictionary, k: int, did: Array) -> bool:
	if op == "bore":
		for d in did:
			if int(d) % int(plan["holes"]) == k:
				return true
		return false
	return did.has(k)


## One column of a place that is worked, or [] when it is gone.
static func _done(plan: Dictionary, op: String, lk: Dictionary, c: Vector2i, s: Array, did: Array, loose: bool, n: int) -> Array:
	var col: Color = s[0]
	var h := float(s[1])
	match op:
		"knock":
			if not (plan["bumps"] as Dictionary).has(c):
				return s
			return [PieceMoveModels._fresh(plan["src"], c), float(plan["bumps"][c]) - 0.004 * floorf(PieceMoveModels._rand(c, 9) * 2.0), s[2]]
		"peck":
			return [PieceMoveModels._fresh(col, c) if PieceMoveModels._rand(c, 13) < 0.22 else col.lerp(plan["src"], 0.5), h - 0.004 * floorf(PieceMoveModels._rand(c, 15) * 2.0), s[2]]
		"hollow", "dish":
			var deep := float(lk.get("deep", PieceMoveModels.DEEP_CM)) * 0.01
			var share := 1.0 if op == "hollow" else clampf(float(plan["deep"][c]) * 1.4, 0.2, 1.0)
			if loose:
				share *= 0.55
			if bool(lk.get("through", false)):
				return [HOLE, 0.008, s[2]]
			return [PieceMoveModels._fresh(col, c).darkened(0.16 + 0.16 * PieceMoveModels._rand(c, 17)), maxf(0.008, h - deep * share - 0.006 * floorf(PieceMoveModels._rand(c, 19) * 2.0)), s[2]]
		"rub":
			if loose and PieceMoveModels._rand(c, 21) < 0.5:
				return s   # skipped over: still rough
			var even := float(plan["even"][c])
			var tone: Color = Color.html(str(lk["tone"])) if lk.has("tone") else (plan["src"] as Color).lightened(0.1)
			var streak := posmod(c.x + c.y * 2, 7) == 0
			if h < even - 0.012 or bool(lk.get("low", false)):
				tone = tone.darkened(0.22) if (plan["src"] as Color).get_luminance() > 0.36 else tone.lightened(0.16)   # down in a hollow
			return [tone.lightened(0.16 if lk["look"] == "polish" else 0.06) if streak else tone, even, s[2]]
		"trim":
			if loose and PieceMoveModels._rand(c, 23) < 0.4 and (plan["rim"] as Dictionary).keys().any(func(q: Vector2i) -> bool: return absi(q.x - c.x) + absi(q.y - c.y) == 1):
				return s
			return []
		"edge":
			var chip := posmod(c.x + c.y, 3) == 0
			if loose:
				return [col.darkened(0.12) if chip else PieceMoveModels._fresh(col, c), h * 0.75, s[2]]
			return [PieceMoveModels._fresh(col, c).lightened(0.12 if chip else 0.0), maxf(0.006, h * (0.36 if chip and str(lk["move"]) == "strike" else 0.46)), s[2]]
		"groove":
			return [col.darkened(0.5), h * 0.6, s[2]]
		"part":
			return [] if did.size() >= n else [col.darkened(0.55), h * 0.4, s[2]]
		"layers":
			return [PieceMoveModels._fresh(col, c), h * 0.6, s[2]]
		"bore":
			var turns := did.filter(func(d: int) -> bool: return d % int(plan["holes"]) == int(plan["own"][c])).size()
			var through := turns * int(plan["holes"]) / float(n)   # deeper with each turn
			return [HOLE if through >= 0.99 else col.darkened(0.5), h * (1.0 - 0.7 * minf(1.0, through)), s[2]]
	return s


## One column of a place still to be worked: the charcoal line to follow, a
## blunt edge, the waste to take off.
static func _waiting(plan: Dictionary, op: String, c: Vector2i, s: Array) -> Array:
	var col: Color = s[0]
	match op:
		"hollow":
			return [col.darkened(0.62), s[1], s[2]] if HideMoveModels._is_edge(plan["region"], c) else s
		"trim":
			return [col.darkened(0.2), s[1], s[2]]
		"edge":
			return [col.darkened(0.3 if PieceMoveModels._rand(c, 25) < 0.6 else 0.14), s[1], s[2]]
		"groove", "part", "bore":
			return [col.darkened(0.38), s[1], s[2]]
	return s


## Blades struck off, stones stacked, a wick laid in: whole parts at a time.
static func _work_parts(field: Dictionary, plan: Dictionary, did: Array, n: int) -> void:
	var own: Dictionary = plan["own"]
	var lk: Dictionary = plan["lk"]
	var form := str(lk["form"])
	var all := PieceForms.parts(form).size()
	for c: Vector2i in own:
		if did.has(int(own[c])) and field.has(c):
			if plan["op"] == "lay":
				field.erase(c)
			else:
				var s: Array = field[c]
				field[c] = [PieceMoveModels._fresh(s[0], c), float(s[1]) * 0.7, s[2]]
	for j in all:
		if n >= all and did.has(j * n / all) or n < all and did.has(j * n / all):
			PieceMoveModels._put_part(field, form, j, plan, 100 + j)


## Chips and curls lying round the piece, two for each place struck or cut.
static func chips(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, plan: Dictionary, did: Array, half: Vector3, stage: int) -> void:
	for k in did:
		var p: Vector3 = plan["pts"][k]
		for j in 2:
			var q := Vector2i(int(k), j)
			var side := 1.0 if p.z > 0.0 or (absf(p.z) < 0.01 and j == 0) else -1.0
			var x := p.x + (PieceMoveModels._rand(q, stage + 31) - 0.5) * 0.12
			var z := side * (half.z + 0.01 + 0.05 * PieceMoveModels._rand(q, stage + 33))
			var s := 0.006 + 0.009 * PieceMoveModels._rand(q, stage + 35)
			HandMoveModels._put(verts, norms, cols, x - s, x + s, 0.0, 0.007, z - s * 0.7, z + s * 0.7, HideMoveModels._col(PieceMoveModels._fresh(PieceMoveModels._base(plan["lk"], plan["src"]), q)))
