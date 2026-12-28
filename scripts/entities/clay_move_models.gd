class_name ClayMoveModels
extends RefCounted
## Clay and what is mixed or built from it, worked place by place (HandMoves
## slice 3, Block, 2026-12-28: "Then begin the clay systems"; question 109101):
## how the lump, heap, block or wall looks as it is worked, and where its work
## spots lie. The piece is a field of columns on a square grid, each with its
## own colour and height. A stage turns the field it starts from into the one
## it ends in, patch by patch: the patch of each work spot changes when the
## spot is done. Bricks, stones and rings of clay add up instead, one on the
## other. The clay's colours are those of the items lying on the ground.
## HandMoveModels asks here for every craft that names a "clay" start in
## data/hand_moves/clay.json. Looks only: nothing here reads or changes game
## state.
##
## What never changes while a stage is worked is worked out once and kept
## (_plan).

const LOOKS := ["chop", "heap", "mix", "shape", "hollow", "pegs", "raise", "arch", "roll_tube", "bore",
	"set", "pack", "plaster", "smash"]
## What a craft can start as: a lump of its stock, a flat panel, a pot, a
## bowl, or a brick lying ready beside the work.
const STARTS := ["lump", "panel", "pot", "bowl", "brick"]
const META := "survival_clay_moves"
const PLANS_MAX := 48
const V := 0.02            # m: a column's side
const LUMP_R := 0.12       # m: the radius of one lump's worth of clay
const LUMP_MAX := 0.25
const LUMP_H := 0.085
const PANEL_M := 0.62      # how wide a panel is laid out
const COURSE := 0.055      # a course of bricks or stones, m
const FIBRE := ["cut_grass", "straw"]
const PORE := Color8(46, 38, 32)
const WOOD := Color8(138, 104, 66)


static func handles(e: Dictionary) -> bool:
	return HandMoves.craft(str(e.get("recipe", ""))).has("clay")


static func _rand(c: Vector2i, seed := 0) -> float:
	return float(absi(hash(Vector3i(c.x, c.y, seed))) % 1000) / 1000.0


static func _mid(c: Vector2i, v := V) -> Vector2:
	return Vector2(c.x + 0.5, c.y + 0.5) * v


## An item's colours as it lies on the ground, each as often as it shows.
static func _palette(item: String) -> Array:
	var out := []
	if VoxelItems.boxes(item).size() > 20:
		out = (HideMoveModels._top(item, Color.WHITE)["cells"] as Dictionary).values()
	if out.is_empty():
		var c := EntityViews.item_color({"item": item})
		out = [c, c.darkened(0.08), c.lightened(0.06)]
	return out


static func _pick(pal: Array, c: Vector2i, seed := 0) -> Color:
	return pal[absi(hash(Vector3i(c.x, c.y, seed + 5))) % pal.size()]


# --- the fields -----------------------------------------------------------
# A field is {Vector2i: [colour, top, bottom]}, metres above the ground; a
# column of several courses has those under its top one after that, each the
# same three.

## A round heap: uneven at its rim, highest in the middle.
static func _blob(r: float, tall: float, seed: int, rough := 0.2) -> Dictionary:
	var out := {}
	var m := ceili(r * 1.25 / V)
	for x in range(-m, m):
		for z in range(-m, m):
			var c := Vector2i(x, z)
			var p := _mid(c)
			var a := p.angle()
			var rim := r * (1.0 + 0.045 * sin(a * 3.0 + seed) + 0.025 * sin(a * 5.0 + seed * 2.0))
			var d := p.length() / rim
			if d >= 1.0:
				continue
			var h := tall * sqrt(1.0 - d * d) * (1.0 - rough * _rand(c, seed))
			out[c] = [Color.WHITE, maxf(0.012, snappedf(h, 0.006)), 0.0]
	return out


static func _tint(field: Dictionary, pal: Array, seed := 0) -> Dictionary:
	for c: Vector2i in field:
		field[c][0] = _pick(pal, c, seed)
	return field


## A pattern of letters as a field `h` high: {cell: [colour, h, 0]}.
static func _slab(name: String, h: float, pal: Array) -> Dictionary:
	var out := {}
	for c: Vector2i in _letters(name):
		out[c] = [_pick(pal, c, 3), h, 0.0]
	return out


static func _letters(name: String) -> Dictionary:
	var rows: Array = HandMoves.cfg()["shapes"][name]
	var w := 0
	for r in rows:
		w = maxi(w, str(r).length())
	var out := {}
	for z in rows.size():
		var row := str(rows[z])
		for x in row.length():
			if row[x] != ".":
				out[Vector2i(x - floori(w / 2.0), z - floori(rows.size() / 2.0))] = row[x]
	return out


static func _copy(field: Dictionary) -> Dictionary:
	return field.duplicate(true)


## The items stage `i` takes in, {item: count}, by the ones really used where
## a stage has a choice.
static func _uses(e: Dictionary, i: int) -> Dictionary:
	var sg: Dictionary = Crafting.stages(Crafting.recipe_of(e))[i]
	var u: Dictionary = sg.get("uses", {})
	if u.is_empty() or (sg.get("alt", []) as Array).is_empty():
		return u
	return {str(HandMoveModels._used(e, i)["item"]): u.values()[0]}


## How many lumps are in the heap once stage `i` is done (fibre takes no room).
static func _lumps(e: Dictionary, i: int) -> int:
	var n := 1
	for j in i + 1:
		var u := _uses(e, j)
		for it in u:
			if not FIBRE.has(it):
				n += int(u[it])
	return n


static func _radius(lumps: int) -> float:
	return minf(LUMP_MAX, LUMP_R * sqrt(float(lumps)))


## The fibre chopped into the heap before stage `i`, or "".
static func _fibre(e: Dictionary, i: int) -> String:
	for j in i + 1:
		for it in _uses(e, j):
			if FIBRE.has(it):
				return str(it)
	return ""


## Bits of chopped fibre lying in or on a heap.
static func _strew(field: Dictionary, item: String, share: float, up: float) -> Dictionary:
	if item == "":
		return field
	var pal := _palette(item)
	for c: Vector2i in field:
		if _rand(Vector2i(floori(c.x / 2.0), c.y), 17) < share:
			field[c][0] = _pick(pal, c)
			field[c][1] = float(field[c][1]) + up
	return field


## What the piece is before its first stage.
static func _start(e: Dictionary) -> Dictionary:
	var item := str(e["src"]["item"])
	var pal := _palette(item)
	match str(HandMoves.craft(str(e["recipe"]))["clay"]):
		"panel":
			return _panel(item)
		"pot":
			return _vessel(0.12, 0.2, pal)
		"bowl":
			return _vessel(0.14, 0.09, pal)
		"brick":
			var out := {}
			for x in range(-6, 6):
				for z in range(11, 17):
					out[Vector2i(x, z)] = [_pick(pal, Vector2i(x, z)), COURSE, 0.0]
			return out
	return _tint(_blob(LUMP_R, LUMP_H, 1), pal)


## A flat panel seen from above, from the item's own model.
static func _panel(item: String) -> Dictionary:
	var top := HideMoveModels._top(item, WOOD)
	var ext := HideMoveModels._extent(top["cells"], float(top["v"]))
	var k := maxf(ext.x, ext.y) / PANEL_M
	var m := roundi(PANEL_M * 0.5 / V)
	var out := {}
	for x in range(-m, m):
		for z in range(-m, m):
			var c := Vector2i(x, z)
			var p := _mid(c) * k / float(top["v"])
			var at := Vector2i(floori(p.x), floori(p.y))
			if (top["cells"] as Dictionary).has(at):
				out[c] = [top["cells"][at], 0.03 if (x + z) % 3 != 0 else 0.036, 0.0]
	return out


## A round vessel standing up: its wall, and its floor inside.
static func _vessel(r: float, tall: float, pal: Array) -> Dictionary:
	var out := {}
	var m := ceili(r / V)
	for x in range(-m, m):
		for z in range(-m, m):
			var c := Vector2i(x, z)
			var d := _mid(c).length()
			if d < r:
				var wall := d > r - V * 1.6
				out[c] = [_pick(pal, c) if wall else _pick(pal, c).darkened(0.3), tall if wall else 0.02, 0.0]
	return out


## The ring a wall of radius `r` is built up on.
static func _ring(r: float) -> Dictionary:
	var out := {}
	var m := ceili(r / V)
	for x in range(-m, m):
		for z in range(-m, m):
			var d := _mid(Vector2i(x, z)).length()
			if d < r and d > r - V * 2.6:
				out[Vector2i(x, z)] = true
	return out


## Bits of the bundle being chopped, beside the heap: whole or in short bits.
static func _bundle(e: Dictionary, i: int, cut: bool) -> Dictionary:
	var out := {}
	var pal := _palette(str((_uses(e, i).keys() + ["cut_grass"])[0]))
	var z0 := ceili(LUMP_R / V) + 3
	for x in range(-10, 10):
		for z in range(z0, z0 + 5):
			var c := Vector2i(x, z)
			if cut and posmod(x + z * 2, 3) == 0:
				continue   # a gap between two bits
			if not cut and _rand(Vector2i(0, z), 4) * 3.0 > 10.0 - absf(x + 0.5):
				continue   # the strands end unevenly
			out[c] = [_pick(pal, Vector2i(x if cut else floori(x / 7.0), z)), 0.014 + 0.014 * _rand(Vector2i(0, z), 9), 0.0]
	return out


## Stage `i`'s own look for a stage that is through: what the next starts from.
static func _after(e: Dictionary, i: int) -> Dictionary:
	if i < 0:
		return _start(e)
	var lk := HandMoves.look_of(str(e["recipe"]), i)
	var was := _after(e, i - 1)
	match str(lk["look"]):
		"chop":
			return _strew(was, _fibre(e, i), 0.3, 0.008)
		"set":
			return was
		"raise":
			return _built(e, i)
	return _to(e, i, lk, was)


## What a stage makes of the field `was`.
static func _to(e: Dictionary, i: int, lk: Dictionary, was: Dictionary) -> Dictionary:
	var pal := _palette(str(lk["as"])) if lk.has("as") else _palette(str(e["src"]["item"]))
	var wet := []
	for c: Color in pal:
		wet.append(c.darkened(0.12))
	var out := {}
	match str(lk["look"]):
		"chop":
			out = _copy(was)
			out.merge(_bundle(e, i, true))
		"heap":   # poured on in a loose layer
			out = _copy(was)
			var add := _palette(str(_uses(e, i).keys()[0]))
			for c: Vector2i in out:
				if _rand(c, 23) < 0.85:
					out[c] = [_pick(add, c), float(out[c][1]) + 0.012 + 0.012 * _rand(c, 29), 0.0]
		"mix":
			out = _tint(_blob(_radius(_lumps(e, i)) * 1.05, LUMP_H * 0.8, 1, 0.06), pal, 2)
			_strew(out, _fibre(e, i), 0.07, 0.0)
		"shape":
			out = _slab(str(lk["shape"]), float(lk.get("h", 0.06)), pal)
			_strew(out, _fibre(e, i), 0.05, 0.0)
		"hollow", "pegs":
			out = _copy(was)
			var letters := _letters(str(lk["shape"]))
			var mark := "o" if str(lk["look"]) == "hollow" else "p"
			for c: Vector2i in letters:
				if str(letters[c]) == mark and out.has(c):
					out[c] = [_pick(wet, c).darkened(0.18) if mark == "o" else PORE, float(out[c][1]) * (0.45 if mark == "o" else 0.3), 0.0]
		"arch":
			out = _copy(was)
			for c: Vector2i in out:
				if _in_arch(c, was):
					out[c] = _above(was[c], minf(float(was[c][1]) - 0.02, 0.14 - 0.02 * absf(c.x + 0.5)))
		"roll_tube":
			out = _tube(pal, true)
		"bore":
			out = _tube(wet, false)
		"pack":
			for c: Vector2i in was:
				if _rand(c, 31) < 0.9:
					out[c] = [_pick(pal, c), 0.05 + 0.02 * _rand(Vector2i(floori(c.x / 2.0), floori(c.y / 2.0)), 37), 0.0]
				else:
					out[c] = was[c]
		"plaster":
			for c: Vector2i in was:
				out[c] = [_pick(pal, c).lightened(0.05), 0.066, 0.0]
		"smash":   # sherds lying about where the vessel stood
			for c: Vector2i in was:
				var at := Vector2i(roundi(c.x * 1.3), roundi(c.y * 1.3))
				if _rand(Vector2i(floori(at.x / 3.0), floori(at.y / 2.0)), 41) < 0.55:
					out[at] = [was[c][0], 0.012 + 0.016 * _rand(Vector2i(floori(at.x / 3.0), floori(at.y / 2.0)), 43), 0.0]
	return out


## What is left of a column when everything under `from` is cut away.
static func _above(col: Array, from: float) -> Array:
	var out := [col[0], col[1], maxf(float(col[2]), from)]
	for k in range(3, col.size()):
		if float(col[k][1]) > from:
			out.append([col[k][0], col[k][1], maxf(float(col[k][2]), from)])
	return out


## The columns at the foot of a wall that its arch is cut from: the near side.
static func _in_arch(c: Vector2i, field: Dictionary) -> bool:
	if c.y < 0 or absf(c.x + 0.5) > 4.0:
		return false
	return not field.has(c + Vector2i(0, 4))


## A thick tube lying along x, on its stick or slid off it.
static func _tube(pal: Array, stick: bool) -> Dictionary:
	var out := {}
	for x in range(-13, 13):
		for z in range(-3, 3):
			var c := Vector2i(x, z)
			var d := absf(z + 0.5) / 3.0
			if absf(x + 0.5) < 10.0:
				out[c] = [_pick(pal, c, 7), snappedf(0.115 * sqrt(1.0 - d * d * 0.8), 0.005), 0.0]
				if not stick and absf(x + 0.5) > 9.0 and absf(z + 0.5) < 1.6:
					out[c] = [PORE, 0.075, 0.0]
			elif stick and absf(z + 0.5) < 1.0:
				out[c] = [WOOD if x % 2 == 0 else WOOD.darkened(0.1), 0.07, 0.035]
	return out


# --- the plan of a stage --------------------------------------------------

## What stage `i` is worked on: {"look", "was", "busy", "to", "pts": the spots,
## "own": {cell: spot}}, and for what is put up piece by piece "add":
## {cell: [[spot, height, colour]...]}. "busy" is the field once the stage's
## stuff is in, which is with its first stroke.
static func _plan(e: Dictionary, i: int, n: int) -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var plans: Dictionary = Engine.get_meta(META)
	var key := "%s:%d:%d:%s" % [e["recipe"], i, n, e["src"]["item"]]
	for j in i + 1:
		if not (Crafting.stages(Crafting.recipe_of(e))[j].get("alt", []) as Array).is_empty():
			key += ":" + str(HandMoveModels._used(e, j)["item"])
	if plans.has(key):
		return plans[key]
	if plans.size() >= PLANS_MAX:
		plans.clear()
	var lk := HandMoves.look_of(str(e["recipe"]), i)
	var look := str(lk["look"])
	var out := {"look": look, "was": _after(e, i - 1)}
	out["busy"] = out["was"]
	if look in ["set", "raise"]:
		_pile_up(out, e, i, lk, n)
	else:
		out["to"] = _to(e, i, lk, out["was"])
		match look:
			"chop":
				out["was"] = _copy(out["was"])
				(out["was"] as Dictionary).merge(_bundle(e, i, false))
				out["busy"] = out["was"]
			"mix":
				out["busy"] = _unmixed(e, i, out["was"])
		var at := _places(out, look, n)
		out["pts"] = at[0]
		out["own"] = at[1]
	plans[key] = out
	return out


## The heap with everything in it but nothing blended: patches of each stuff.
static func _unmixed(e: Dictionary, i: int, was: Dictionary) -> Dictionary:
	var u := _uses(e, i)
	if u.is_empty():
		return was
	var seeds := [[Vector2.ZERO, _palette(str(e["src"]["item"]))]]
	var r := _radius(_lumps(e, i))
	var k := 0
	for it in u:
		if FIBRE.has(it):
			continue
		for j in int(u[it]) * 2:
			var a := 2.4 * k + 0.7
			seeds.append([Vector2(cos(a), sin(a)) * r * (0.45 + 0.35 * _rand(Vector2i(k, j), 51)), _palette(str(it))])
			k += 1
	var out := _blob(r, LUMP_H, 1, 0.35)
	for c: Vector2i in out:
		var best := 0
		for s in seeds.size():
			if _mid(c).distance_squared_to(seeds[s][0]) < _mid(c).distance_squared_to(seeds[best][0]):
				best = s
		out[c][0] = _pick(seeds[best][1], c)
	return _strew(out, _fibre(e, i), 0.2, 0.006)


## [the n spots (Vector3) in working order, which spot each column changes
## with].
static func _places(plan: Dictionary, look: String, n: int) -> Array:
	var busy: Dictionary = plan["busy"]
	var to: Dictionary = plan["to"]
	var cells := {}   # only what the stage changes
	for f: Dictionary in [busy, to]:
		for c: Vector2i in f:
			if not busy.has(c) or not to.has(c) or busy[c] != to[c]:
				cells[c] = true
	var pts := []
	var own := {}
	if look == "smash":
		for k in n:
			var a := TAU * (k + 0.5) / n
			pts.append(Vector2(cos(a), sin(a)) * 0.1)
		for c: Vector2i in cells:
			own[c] = mini(n - 1, floori(fposmod(_mid(c).angle(), TAU) / TAU * n))
	elif look == "arch":   # from one side of the hole to the other
		var from := INF
		var to_x := -INF
		var out_z := -INF
		for c: Vector2i in cells:
			from = minf(from, c.x)
			to_x = maxf(to_x, c.x + 1.0)
			out_z = maxf(out_z, c.y + 1.0)
		for c: Vector2i in cells:
			own[c] = clampi(floori((c.x + 0.5 - from) / (to_x - from) * n), 0, n - 1)
		for k in n:
			pts.append(Vector2(lerpf(from, to_x, (k + 0.5) / n), out_z) * V)
	else:
		var at := HideMoveModels._face(cells, V, n)
		own = at[1]
		for k in n:   # the middle of a bent patch can lie off it
			var best := Vector2.INF
			for c: Vector2i in own:
				if int(own[c]) == k and _mid(c).distance_squared_to(at[0][k]) < best.distance_squared_to(at[0][k]):
					best = _mid(c)
			pts.append(best if best != Vector2.INF else at[0][k])
	var out := []
	for p: Vector2 in pts:
		var y := 0.0
		for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var c: Vector2i = Vector2i(floori(p.x / V), floori(p.y / V)) + d
			for f: Dictionary in [busy, to]:
				if f.has(c):
					y = maxf(y, float(f[c][1]))
		if look == "arch":   # on the wall's outside, low down
			out.append(Vector3(p.x, 0.05, p.y + V * 0.5))
		else:
			out.append(Vector3(p.x, y, p.y))
	return [out, own]


## Rings of clay, or bricks and stones, each lying on what is under it.
static func _pile_up(plan: Dictionary, e: Dictionary, i: int, lk: Dictionary, n: int) -> void:
	var add := {}
	var pts := []
	if str(lk["look"]) == "raise":
		var pal := _palette(str(e["src"]["item"]))
		var r := float(lk.get("r", 0.15))
		var sides := int(lk.get("sides", 3))
		var courses := ceili(float(n) / sides)
		var h := float(lk.get("tall", 0.18)) / courses
		for k in n:
			var a := TAU * (k % sides + 0.5) / sides
			pts.append(Vector3(cos(a) * (r - V), h * (floori(float(k) / sides) + 1), sin(a) * (r - V)))
		for c: Vector2i in _ring(r):
			var side := mini(sides - 1, floori(fposmod(_mid(c).angle(), TAU) / TAU * sides))
			add[c] = []
			var clay: Color = pal[pal.size() / 2]
			for q in courses:
				var k := q * sides + side
				if k < n:
					add[c].append([k, h, clay.darkened(0.1 * (q % 2) + 0.05 * _rand(c, q))])
		var floor_ := {}
		for c: Vector2i in _blob(r - V, 0.02, 1, 0.0):
			floor_[c] = [_pick(pal, c).darkened(0.25), 0.02, 0.0]
		plan["busy"] = floor_
	else:
		var used := _used_stuff(e, i)
		var pal := _palette(used)
		var bed: Color = _palette(str(lk["bed"]))[0] if lk.has("bed") else Color.TRANSPARENT
		var at: Array = HandMoves.cfg()["sets"][str(lk["set"])]
		for k in n:
			var b: Array = at[k]   # x, z, width and depth in columns, and its course
			pts.append(Vector3((b[0] + b[2] * 0.5) * V, COURSE * (int(b[4]) + 1), (b[1] + b[3] * 0.5) * V))
			for x in int(b[2]):
				for z in int(b[3]):
					var c := Vector2i(int(b[0]) + x, int(b[1]) + z)
					var rim := x == 0 or z == 0 or x == int(b[2]) - 1 or z == int(b[3]) - 1
					var col := bed if rim and bed.a > 0.0 else _pick(pal, c, k).darkened(0.05 * (k % 3))
					if not add.has(c):
						add[c] = []
					add[c].append([k, COURSE - (0.012 if rim else 0.0), col])
		plan["busy"] = {}
	plan["to"] = {}
	plan["own"] = {}
	plan["add"] = add
	plan["pts"] = pts


static func _used_stuff(e: Dictionary, i: int) -> String:
	for it in _uses(e, i):
		return str(it)
	return str(e["src"]["item"])


## The field of a wall with every course in place.
static func _built(e: Dictionary, i: int) -> Dictionary:
	var n := int(Crafting.stages(Crafting.recipe_of(e))[i]["hits"])
	return _stacked(_plan(e, i, n), range(n), [])


## A wall or pile with the spots `did` in place.
static func _stacked(plan: Dictionary, did: Array, loose: Array) -> Dictionary:
	var out := _copy(plan["busy"])
	for c: Vector2i in plan["add"]:
		var y := 0.0
		var got := []
		for a: Array in plan["add"][c]:
			if not did.has(int(a[0])):
				continue
			var top := y + float(a[1]) + (0.014 if loose.has(int(a[0])) and (c.x + c.y) % 3 == 0 else 0.0)
			got.append([a[2], top, y])
			y = top
		if not got.is_empty():
			out[c] = got.pop_back()
			(out[c] as Array).append_array(got)
	return out


# --- what HandMoveModels asks for -----------------------------------------

static func spots(e: Dictionary, n: int) -> PackedVector3Array:
	return PackedVector3Array(_plan(e, int(e.get("stage", 0)), n)["pts"])


static func _now(e: Dictionary) -> Dictionary:
	return _plan(e, int(e.get("stage", 0)), maxi(1, int(Crafting.current_stage(e).get("hits", 1))))


## Half the piece's size on the ground and how tall it stands.
static func size(e: Dictionary) -> Vector3:
	var plan := _now(e)
	if not plan.has("size"):
		var out := Vector3(0.1, 0.1, 0.1)
		for f: Dictionary in [plan["was"], plan["busy"], plan["to"], plan.get("add", {})]:
			for c: Vector2i in f:
				var p := _mid(c)
				out = Vector3(maxf(out.x, absf(p.x)), out.y, maxf(out.z, absf(p.y)))
		for p: Vector3 in plan["pts"]:
			out.y = maxf(out.y, p.y)
		plan["size"] = out + Vector3(0.04, 0.03, 0.04)
	return plan["size"]


## The boxes of the piece as it is now, into the arrays of HandMoveModels.mesh.
static func build(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, e: Dictionary, did: Array, n: int) -> void:
	var plan := _plan(e, int(e.get("stage", 0)), n)
	var field: Dictionary = plan["was"]
	if plan.has("add"):
		if not did.is_empty():
			field = _stacked(plan, did, HandMoves.loose_of(did))
	elif not did.is_empty():
		field = {}
		var own: Dictionary = plan["own"]
		for c: Vector2i in plan["busy"]:
			if not did.has(int(own.get(c, -1))):
				field[c] = plan["busy"][c]
		for c: Vector2i in plan["to"]:
			if did.has(int(own.get(c, -1))):
				field[c] = plan["to"][c]
	_columns(verts, norms, cols, field)


## Columns of one colour and height beside each other are drawn as one box.
static func _columns(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, field: Dictionary) -> void:
	for c: Vector2i in field:
		var s: Array = field[c]
		if field.get(c + Vector2i.LEFT) == s:
			continue   # drawn with the one it goes on from
		var j := 1
		while field.get(c + Vector2i(j, 0)) == s:
			j += 1
		for k in range(2, s.size()):
			var part: Array = s if k == 2 else s[k]
			HandMoveModels._put(verts, norms, cols, c.x * V, (c.x + j) * V, float(part[2]), float(part[1]), c.y * V, (c.y + 1) * V, HideMoveModels._col(part[0]))
