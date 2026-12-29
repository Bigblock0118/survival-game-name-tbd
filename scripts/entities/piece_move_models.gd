class_name PieceMoveModels
extends RefCounted
## Stone, bone, antler, shell and tusk worked place by place (HandMoves slice
## 4; plan approved by Block, 2026-12-28): the piece is a bed of small columns
## seen from above, and each place worked changes the ones round it. High
## spots are knocked down, hollows chipped and rubbed smooth, waste struck or
## whittled off to the outline, grooves cut and edges flaked or ground.
## HandMoveModels asks here for every craft that names a "piece". Looks only:
## nothing here reads or changes game state.
##
## A field is {Vector2i: [colour, height in metres, which part of the form]}.
## What a stage starts from, its places and which columns belong to each are
## worked out once a stage and kept (_plan).

## Each look, and how it changes the piece.
const LOOKS := {"knock": "knock", "peck": "peck", "chip_hollow": "hollow", "chip_dish": "dish", "rub": "rub", "polish": "rub",
	"strike_shape": "trim", "whittle": "trim", "snap_off": "trim", "grind_shape": "trim", "flake_edge": "edge", "grind_edge": "edge",
	"score": "groove", "break_open": "part", "split_layers": "layers", "drill": "bore", "strike_blades": "strike", "prise": "strike",
	"lay_on": "lay", "twist_on": "lay",
	"hammer_out": "reshape", "roll_out": "reshape", "cut_to": "reshape", "bend_to": "reshape", "break_out": "reshape", "set_in": "reshape",
	"hammer_edge": "thin", "hammer_true": "bright", "shine": "bright", "pitch_on": "coat", "punch": "holes", "wind": "wind",
	"hew_down": "reshape", "shave_to": "reshape", "cut_in": "reshape", "wedge_in": "reshape", "saw_along": "reshape", "slide_on": "reshape", "knock_on": "reshape",
	"press_on": "reshape", "stretch_on": "reshape", "carve_to": "trim", "lay_down": "lay", "peg_in": "lay", "bind_on": "wind", "dress": "bright", "rub_over": "coat"}
## What a stage must name for each.
const NEEDS := {"hollow": ["form"], "dish": ["form"], "trim": ["form"], "edge": ["at"], "groove": ["at"], "part": ["at"],
	"bore": ["at"], "strike": ["at", "form"], "lay": ["form"],
	"reshape": ["at"], "thin": ["at"], "bright": ["at"], "coat": ["at", "of"], "holes": ["at", "holes"], "wind": ["form"]}
const META := "survival_piece_moves"
const PLANS_MAX := 64
const V_CM := 1.25         # a column's side, unless the craft says another ("v")
const BUMP_M := 0.022      # how far a high spot stands up
const DEEP_CM := 2.6       # how deep a hollow is
const DUSTY := Color8(226, 220, 206)


static func handles(e: Dictionary) -> bool:
	return HandMoves.craft(str(e.get("recipe", ""))).has("piece")


static func _v(e: Dictionary) -> float:
	return float(HandMoves.craft(str(e["recipe"])).get("v", V_CM)) * 0.01


static func _rand(c: Vector2i, seed := 0) -> float:
	return (absi(hash(Vector3i(c.x, c.y, seed + 11))) % 1000) / 1000.0


static func _mid(c: Vector2i, v: float) -> Vector2:
	return Vector2(c.x + 0.5, c.y + 0.5) * v


# --- the plan of a stage --------------------------------------------------

## What stage `i` works on: "start" (the field before it), "pts" (metres),
## "own" {column: place}, "region", "op", "lk", and what its look needs.
static func _plan(e: Dictionary, i: int, n: int) -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var plans: Dictionary = Engine.get_meta(META)
	var src := _tone(MetalWork.src_color(e["src"]))
	var left_out := range(i).filter(func(k: int) -> bool: return not HandMoveModels._worked(e, k) and k < int(e.get("stage", 0)))
	var key := "%s:%d:%d:%s:%s" % [e["recipe"], i, n, src.to_html(false), left_out]
	if plans.has(key):
		return plans[key]
	if plans.size() >= PLANS_MAX:
		plans.clear()
	var v := _v(e)
	var lk := HandMoves.look_of(str(e["recipe"]), i)
	var out := {"v": v, "lk": lk, "op": LOOKS[str(lk["look"])], "src": src}
	var field := {}
	if i > 0:
		var ss := Crafting.stages(Crafting.recipe_of(e))
		var was := _plan(e, i - 1, int(ss[i - 1]["hits"]))
		field = (was["start"] as Dictionary).duplicate()
		if not left_out.has(i - 1):   # an optional step can be left out
			PieceWork.apply(field, was, range((was["pts"] as Array).size()), [], [], false)
	_parts_of_stage(field, str(HandMoves.craft(str(e["recipe"]))["piece"]), i, out)
	out["start"] = field
	_lay_out(out, n)
	plans[key] = out
	return out


## Puts in the parts of the stock that come with stage `i`, and takes out those
## that were only there before it.
static func _parts_of_stage(field: Dictionary, form: String, i: int, plan: Dictionary) -> void:
	var ps := PieceForms.parts(form)
	for c: Vector2i in field.keys():
		var k := int(field[c][2])
		if k < ps.size() and int((ps[k] as Dictionary).get("until", 99)) < i:
			field.erase(c)
	for k in ps.size():
		if int((ps[k] as Dictionary).get("from", 0)) == i:
			_put_part(field, form, k, plan, k)


static func _put_part(field: Dictionary, form: String, k: int, plan: Dictionary, tag: int) -> void:
	var p: Dictionary = PieceForms.parts(form)[k]
	var cells: Dictionary = PieceForms.cells(form, plan["v"])[k]
	var base := _base(p, plan["src"])
	var h := float(p.get("h", 4.0)) * 0.01
	var round := bool(p.get("round", false))
	var course := float(p.get("course", 0.0)) * 0.01   # laid in courses this high, a dark joint round each stone
	for c: Vector2i in cells:
		var y := h
		if round:
			y = h * snappedf(0.45 + 0.55 * sqrt(minf(1.0, float(cells[c]) * 1.6)), 0.12)
		if not field.has(c) or float(field[c][1]) <= y or bool(p.get("cut", false)):
			field[c] = [_shade(base, c, k), y, tag]
			if course > 0.0:
				field[c] = [_shade(base, c, k).darkened(0.14 if HideMoveModels._is_edge(cells, c) else 0.0), y, tag, course]


static func _base(p: Dictionary, src: Color) -> Color:
	var of := str(p.get("of", ""))
	if of == "":
		return src
	return Color.html(of) if Color.html_is_valid(of) else _tone(EntityViews.item_color({"item": of}))


## Bone and white stone a little darker, so a fresh cut still shows on them.
static func _tone(c: Color) -> Color:
	return c.darkened(clampf((c.get_luminance() - 0.4) * 0.28, 0.0, 0.13))


## A colour and a little of what lies in it.
static func _shade(c: Color, at: Vector2i, seed := 0) -> Color:
	var r := _rand(Vector2i(floori(at.x / 2.0), at.y), seed)
	return c.darkened(0.1) if r < 0.2 else c.lightened(0.08) if r > 0.82 else c


## Freshly struck or cut: paler than its old skin.
static func _fresh(c: Color, at: Vector2i) -> Color:
	return c.lerp(DUSTY, 0.42 if _rand(at, 3) < 0.6 else 0.26)


## Fills in the stage's places, and which columns belong to each.
static func _lay_out(out: Dictionary, n: int) -> void:
	var v: float = out["v"]
	var start: Dictionary = out["start"]
	var lk: Dictionary = out["lk"]
	var pts := []
	var own := {}
	match str(out["op"]):
		"knock", "peck", "rub", "hollow", "dish":
			var region := _region(out)
			out["region"] = region
			if bool(lk.get("each", false)):
				pts = PiecePlaces.each(PieceForms.all(str(lk["by"]), v) if lk.has("by") else region, n, v)
				own = PiecePlaces.nearest(region.keys(), pts, v)
			elif out["op"] == "hollow":
				pts = PiecePlaces.spread(PiecePlaces.path(PiecePlaces.rim(region)), n, v)
				own = PiecePlaces.nearest(region.keys(), pts, v)
			else:
				var at := HideMoveModels._face(region, v, n)
				pts = at[0]
				own = at[1]
				if PiecePlaces.tight(pts):
					pts = PiecePlaces.scatter(region.keys(), n, v)
					own = PiecePlaces.nearest(region.keys(), pts, v)
			if out["op"] in ["hollow", "dish"]:
				out["deep"] = _deep(region)
			if out["op"] == "rub":
				out["even"] = _even(start, region)
			if out["op"] == "knock":
				_raise(out, pts, own)
		"trim":
			var to := PieceForms.all(str(lk["form"]), v)
			var waste := []
			var rim := []
			for c: Vector2i in start:
				if not to.has(c):
					waste.append(c)
			for c: Vector2i in to:
				if start.has(c) and _beside(c, start, to):
					rim.append(c)
			if bool(lk.get("each", false)):
				pts = PiecePlaces.each(to, n, v)
			else:
				pts = PiecePlaces.spread(PiecePlaces.path(rim), n, v)
				if PiecePlaces.tight(pts):   # a short cut has no room for them: over what comes off
					pts = PiecePlaces.scatter(waste, n, v)
			own = PiecePlaces.nearest(waste, pts, v)
			out["rim"] = PiecePlaces.nearest(rim, pts, v)
		"edge", "groove", "part":
			pts = PieceForms.along(lk["at"], n)
			var wide := float(lk.get("w", 2.6 if out["op"] == "edge" else 1.4)) * 0.01
			var near := []
			for c: Vector2i in start:
				if PieceForms.off_lines(lk["at"], _mid(c, v)) <= maxf(wide * 0.5, v * 0.55):
					near.append(c)
			own = PiecePlaces.nearest(near, pts, v)
		"layers":
			var rim := PiecePlaces.rim(start)
			pts = PiecePlaces.spread(PiecePlaces.path(rim), n, v)
			own = PiecePlaces.nearest(rim, pts, v)
		"bore":
			var at := PieceForms.points(lk["at"])
			var r := float(lk.get("w", 1.8)) * 0.005
			for k in n:
				var turn := Vector2.from_angle(TAU * k / n) * 0.014 if n > at.size() else Vector2.ZERO   # several strokes at one hole
				pts.append(at[k % at.size()] * 0.01 + turn)
			for c: Vector2i in start:
				for k in at.size():
					if _mid(c, v).distance_to(at[k] * 0.01) <= maxf(r, v * 0.71):
						own[c] = k
			out["holes"] = at.size()
		"strike", "lay":
			_lay_out_parts(out, pts, own, n)
		_:
			var got := MetalWork.lay_out(out, n)
			pts = got[0]
			own = got[1]
	var up := PackedVector3Array()
	for p: Vector2 in pts:
		up.append(Vector3(p.x, _top_at(start, p, v), p.y))
	out["pts"] = Array(up)
	out["own"] = own


## Parts that come off or go on: each has the place it is struck from ("at"),
## the stones it is taken from ("takes"), or where it goes.
static func _lay_out_parts(out: Dictionary, pts: Array, own: Dictionary, n: int) -> void:
	var v: float = out["v"]
	var lk: Dictionary = out["lk"]
	var form := str(lk["form"])
	var ps := PieceForms.cells(form, v)
	if out["op"] == "strike":
		pts.append_array(PieceForms.along(lk["at"], n))
		var near := []
		for c: Vector2i in out["start"]:
			if PieceForms.off_lines(lk["at"], _mid(c, v)) <= float(lk.get("w", 3.0)) * 0.005:
				near.append(c)
		own.merge(PiecePlaces.nearest(near, pts, v))
		return
	for k in n:
		var here := []
		if bool(lk.get("takes", false)):
			for c: Vector2i in out["start"]:
				if int(out["start"][c][2]) * n / ps.size() == k:
					here.append(c)
					own[c] = k
		else:
			for j in ps.size():
				if j * n / ps.size() == k:
					here.append_array((ps[j] as Dictionary).keys())
		var sum := Vector2.ZERO
		for c: Vector2i in here:
			sum += _mid(c, v)
		pts.append(sum / maxi(1, here.size()))


## The columns a face look goes over: a form's, or all of the piece that isn't
## hollowed ("sunk" keeps out what lies low).
static func _region(out: Dictionary) -> Dictionary:
	var start: Dictionary = out["start"]
	var lk: Dictionary = out["lk"]
	var form := PieceForms.all(str(lk["form"]), out["v"]) if lk.has("form") else {}
	var top := 0.0
	for c: Vector2i in start:
		top = maxf(top, float(start[c][1]))
	var region := {}
	for c: Vector2i in start:
		if (form.is_empty() and (not bool(lk.get("top", false)) or float(start[c][1]) > top - 0.015)) or form.has(c):
			region[c] = true
	return region


static func _beside(c: Vector2i, start: Dictionary, to: Dictionary) -> bool:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if start.has(c + d) and not to.has(c + d):
			return true
	return false


## How deep each column of a hollow goes, 0 to 1: less at its rim.
static func _deep(region: Dictionary) -> Dictionary:
	var out := {}
	var left := region.duplicate()
	var r := 1
	while not left.is_empty():
		var ring := PiecePlaces.rim(left)
		for c: Vector2i in ring:
			left.erase(c)
			out[c] = r
		r += 1
	for c: Vector2i in out:
		out[c] = float(out[c]) / (r - 1)
	return out


## The height each column has once it is rubbed even with those round it.
static func _even(start: Dictionary, region: Dictionary) -> Dictionary:
	var out := {}
	for c: Vector2i in region:
		var sum := 0.0
		var m := 0
		for x in range(-1, 2):
			for z in range(-1, 2):
				var d := c + Vector2i(x, z)
				if region.has(d):
					sum += float(start[d][1])
					m += 1
		out[c] = snappedf(sum / m, 0.004)
	return out


## The high spots a stone starts with: one at each place to be struck.
static func _raise(out: Dictionary, pts: Array, own: Dictionary) -> void:
	var v: float = out["v"]
	var start: Dictionary = out["start"]
	var gap := INF
	for k in range(1, pts.size()):
		gap = minf(gap, (pts[k] as Vector2).distance_to(pts[k - 1]))
	var bumps := {}
	for c: Vector2i in own:
		var k := int(own[c])
		var r := minf(gap, 0.12) * (0.4 + 0.12 * _rand(Vector2i(k, 5)))
		var d := _mid(c, v).distance_to(pts[k]) / r
		if d < 1.0 + 0.25 * _rand(c, 7):
			bumps[c] = float(start[c][1])
			var s: Array = (start[c] as Array).duplicate()
			s[1] = float(s[1]) + BUMP_M * (1.0 if d < 0.55 else 0.55)
			s[0] = (s[0] as Color).darkened(0.05 if d < 0.55 else 0.16)
			start[c] = s
	out["bumps"] = bumps


static func _top_at(field: Dictionary, p: Vector2, v: float) -> float:
	var c := Vector2i(floori(p.x / v), floori(p.y / v))
	var out := 0.012
	for x in range(-1, 2):
		for z in range(-1, 2):
			if field.has(c + Vector2i(x, z)):
				out = maxf(out, float(field[c + Vector2i(x, z)][1]))
	return out


# --- for HandMoveModels ---------------------------------------------------

static func spots(e: Dictionary, n: int) -> PackedVector3Array:
	return PackedVector3Array(_plan(e, int(e.get("stage", 0)), n)["pts"])


## Half its width and depth, and its height.
static func size(e: Dictionary) -> Vector3:
	var plan := _plan(e, int(e.get("stage", 0)), maxi(1, int(Crafting.current_stage(e).get("hits", 1))))
	if not plan.has("size"):
		var v: float = plan["v"]
		var out := Vector3(0.1, 0.05, 0.1)
		for c: Vector2i in plan["start"]:
			var m := _mid(c, v)
			out = out.max(Vector3(absf(m.x) + v, float(plan["start"][c][1]), absf(m.y) + v))
		for p: Vector3 in plan["pts"]:
			out = out.max(Vector3(absf(p.x) + 0.03, p.y, absf(p.z) + 0.03))
		plan["size"] = out
	return plan["size"]


static func build(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, e: Dictionary, did: Array, n: int) -> void:
	var now := int(e.get("stage", 0))
	var plan := _plan(e, now, n)
	var v: float = plan["v"]
	var field: Dictionary = (plan["start"] as Dictionary).duplicate()
	var loose := HandMoves.loose_of(did) if bool((plan["lk"] as Dictionary).get("order", false)) else []
	PieceWork.apply(field, plan, did, loose, e.get("thin", []), true)
	for c: Vector2i in field:
		var s: Array = field[c]
		if field.get(c + Vector2i.LEFT) == s:
			continue   # drawn with the one it goes on from
		var j := 1
		while field.get(c + Vector2i(j, 0)) == s:
			j += 1
		var up := float(s[3]) if s.size() > 3 else float(s[1])
		var y := 0.0
		while y < float(s[1]) - 0.001:   # one box, or one a course
			var top := minf(float(s[1]), y + up)
			var col := HideMoveModels._col(s[0])
			HandMoveModels._put(verts, norms, cols, c.x * v, (c.x + j) * v, y, top, c.y * v, (c.y + 1) * v, col if roundi(y / up) % 2 == 0 else col.darkened(0.2))
			y = top
	var ss := Crafting.stages(Crafting.recipe_of(e))
	for i in mini(now + 1, ss.size()):
		var pl := plan if i == now else _plan(e, i, int(ss[i]["hits"]))
		if str((pl["lk"] as Dictionary)["move"]) in ["strike", "cut"] and not MetalWork.OPS.has(pl["op"]):
			PieceWork.chips(verts, norms, cols, pl, did if i == now else range((pl["pts"] as Array).size()), size(e), i)
