class_name ClayMoveModels
extends RefCounted
## Clay and what is mixed or built from it, formed as a coil pot is (ClayForm;
## Block, 2026-12-28: "The coil cost system worked well, can we do something
## similar with other clay forming"): where each piece of the work lies, how
## it looks laid and smoothed in, and the gold lines of the finished shape.
## The work is a field of columns on a square grid, each with its own colour
## and height; a stage has one piece for each of its hits: a strip, a ring, a
## brick, a scoop, a fold of the heap. The clay still to use lies beside the
## work and shrinks. The clay's colours are those of the items lying on the
## ground. HandMoveModels asks here for every craft that names a "clay" start
## in data/hand_moves/clay.json. Looks only: nothing here reads or changes
## game state.
##
## What never changes while a stage is worked is worked out once and kept
## (_plan).

const LOOKS := ["chop", "heap", "mix", "shape", "hollow", "pegs", "raise", "arch", "roll_tube", "bore",
	"set", "pack", "plaster", "smash", "melt", "roll_up", "scrape_tar", "grind"]
## What a craft can start as: a lump of its stock, a flat panel, a pot, a
## bowl, a brick lying ready beside the work, or a flat stone to work on
## (SlabMoveModels).
const STARTS := ["lump", "panel", "pot", "bowl", "brick", "slab"]
const FOLDS := ["heap", "mix"]
const META := "survival_clay_moves"
const PLANS_MAX := 48
const V := 0.02            # m: a column's side
const LUMP_R := 0.12       # m: the radius of one lump's worth of clay
const LUMP_MAX := 0.25
const LUMP_H := 0.085
const PANEL_M := 0.62      # how wide a panel is laid out
const COURSE := 0.055      # a course of bricks or stones, m
const ARCH_M := 0.14       # how high the hole at a wall's foot is
const SNAP := 1.6          # columns: this near the gold line is on it
const OFF_MAX := 4         # columns: laid this far off at most; further is beside it
const FIBRE := ["cut_grass", "straw"]
const PORE := Color8(46, 38, 32)
const WOOD := Color8(138, 104, 66)
const GOLD := Color(1.0, 0.82, 0.3)
const BLUE := Color(0.55, 0.8, 1.0)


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


## What is left of a column when everything under `from` is cut away.
static func _above(col: Array, from: float) -> Array:
	var out := [col[0], col[1], maxf(float(col[2]), from)]
	for k in range(3, col.size()):
		if float(col[k][1]) > from:
			out.append([col[k][0], col[k][1], maxf(float(col[k][2]), from)])
	return out


## What the craft starts from, where it isn't a lump lying beside the work.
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
		"brick", "slab":
			return {}
	return _tint(_blob(LUMP_R, LUMP_H, 1), pal)


# --- the plan of a stage --------------------------------------------------
# A piece is {"cells": {Vector2i: letter}, "bot", "top": metres, "along": 0 or
# 1 when it is laid out to its ends along x or z, "r" for a ring}.

## The field once stage `i` is through: what the next one is worked on.
static func _after(e: Dictionary, i: int) -> Dictionary:
	if i < 0:
		return _start(e)
	var n := int(Crafting.stages(Crafting.recipe_of(e))[i]["hits"])
	var plan := _plan(e, i, n)
	if FOLDS.has(plan["look"]):
		return _heap(plan, n, 0)
	if SlabMoveModels.LOOKS.has(plan["look"]):
		return {}   # the next step is worked from the stone up
	var out := _copy(plan["base"])
	if str(plan["look"]) == "chop":
		return _strew(out, _fibre(e, i), 0.3, 0.008)
	for k in n:
		_lay(out, plan, k, 0, false)
	return out


## Stage `i`: {"look", "base": what lies there all along, "pieces", "raw":
## {piece: field} shown until that piece is worked, "pal", "lump": the clay
## beside it {"x", "r", "pal"}, "whole": the lines of the finished shape}.
static func _plan(e: Dictionary, i: int, n: int) -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var plans: Dictionary = Engine.get_meta(META)
	var side := int(e.get("side", 0))
	var warm := int(e.get("warm", 0))   # the side the fire is on, in quarter turns
	var key := "%s:%d:%d:%s:%d:%d" % [e["recipe"], i, n, e["src"]["item"], side, warm]
	for j in i + 1:
		if not (Crafting.stages(Crafting.recipe_of(e))[j].get("alt", []) as Array).is_empty():
			key += ":" + str(HandMoveModels._used(e, j)["item"])
	if plans.has(key):
		return plans[key]
	var lk := HandMoves.look_of(str(e["recipe"]), i)
	var look := str(lk["look"])
	var out := {"look": look, "base": {}, "pieces": [], "raw": {}, "whole": [], "warm": warm,
		"pal": _palette(str(lk["as"])) if lk.has("as") else _palette(str(e["src"]["item"]))}
	if lk.has("tone"):
		out["pal"] = SlabMoveModels.tones(str(lk["tone"]))
	match look:
		"chop":
			_plan_chop(out, e, i, n)
		"heap", "mix":
			_plan_fold(out, e, i, n)
		"shape":
			_plan_shape(out, e, i, lk, n)
		"hollow", "pegs":
			_plan_hollow(out, e, i, lk, n)
		"raise":
			_plan_rings(out, e, i, lk, n)
		"arch":
			_plan_arch(out, e, i, n, side)
		"roll_tube", "bore":
			_plan_tube(out, look, n)
		"set":
			_plan_set(out, e, i, lk, n)
		"pack", "plaster":
			_plan_panel(out, e, i, n)
		"smash":
			_plan_smash(out, e, i, n)
		_:
			SlabMoveModels.plan(out, e, n, warm)
	_whole(out)
	_reach(out)
	if plans.size() >= PLANS_MAX:
		plans.clear()
	plans[key] = out
	return out


static func _piece(cells: Dictionary, bot: float, top: float, along := -1) -> Dictionary:
	return {"cells": cells, "bot": bot, "top": top, "along": along}


## Shares cells out into `n` groups of whole lines: across x (axis 0) or z.
static func _lines_of(cells: Dictionary, axis: int, n: int) -> Array:
	var at := {}
	for c: Vector2i in cells:
		at[c[axis]] = true
	var order := at.keys()
	order.sort()
	var out := []
	for k in n:
		out.append({})
	for c: Vector2i in cells:
		out[mini(n - 1, floori(order.find(c[axis]) * n / float(order.size())))][c] = cells[c]
	return out


static func _plan_chop(out: Dictionary, e: Dictionary, i: int, n: int) -> void:
	out["base"] = _after(e, i - 1)
	var cut := _lines_of(_bundle(e, i, true), 0, n)
	var raw := _lines_of(_bundle(e, i, false), 0, n)
	for k in n:
		var cells := {}
		for x in range(roundi(lerpf(-10, 10, k / float(n))), roundi(lerpf(-10, 10, (k + 1) / float(n)))):
			for z in range(9, 14):
				cells[Vector2i(x, z)] = "#"
		var p := _piece(cells, 0.0, 0.03)
		p["done"] = cut[k]
		out["pieces"].append(p)
		out["raw"][k] = raw[k]


## The heap: half of it is folded over at a time, from each side in turn.
static func _plan_fold(out: Dictionary, e: Dictionary, i: int, n: int) -> void:
	var u := _uses(e, i)
	var own := _palette(str(e["src"]["item"]))
	var r := _radius(_lumps(e, i))
	var lift := 0.0
	if SlabMoveModels.on_stone(e):
		r = minf(r, SlabMoveModels.HEAP_R)
		lift = SlabMoveModels.STONE_H
	out["r"] = r
	out["n"] = n
	out["lift"] = lift
	var seeds := [[Vector2.ZERO, own]]
	if str(out["look"]) == "heap":   # strewn over the lump, worked in with the folds
		out["pal"] = _palette(str(u.keys()[0]))
		out["most"] = 0.5
	else:
		out["most"] = 1.0
		var at := 0
		for it in u:
			if FIBRE.has(it):
				continue
			for j in int(u[it]) * 2:
				var a := 2.4 * at + 0.7
				seeds.append([Vector2(cos(a), sin(a)) * r * (0.45 + 0.35 * _rand(Vector2i(at, j), 51)), _palette(str(it))])
				at += 1
	out["seeds"] = seeds
	out["fibre"] = _palette(_fibre(e, i)) if _fibre(e, i) != "" else []
	out["heap"] = _blob(r, LUMP_H, 1, 0.12)
	for k in n:
		var d: Vector2i = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)][k % 4]
		var cells := {}
		for c: Vector2i in out["heap"]:
			if _mid(c).dot(Vector2(d)) > 0.0:
				cells[c] = "#"
		var p := _piece(cells, 0.0, 0.03 + lift)
		p["from"] = d
		out["pieces"].append(p)


## A block, a brick or a core: strips laid out to the gold line at both ends.
static func _plan_shape(out: Dictionary, e: Dictionary, i: int, lk: Dictionary, n: int) -> void:
	var axis := int(lk.get("across", 1))   # 1: strips one behind the other, 0: side by side
	for cells in _lines_of(_letters(str(lk["shape"])), axis, n):
		out["pieces"].append(_piece(cells, 0.0, float(lk.get("h", 0.06)), 1 - axis))
	_put_lump(out, e, i)


static func _plan_hollow(out: Dictionary, e: Dictionary, i: int, lk: Dictionary, n: int) -> void:
	out["base"] = _after(e, i - 1)
	var mark := "o" if str(out["look"]) == "hollow" else "p"
	var letters := _letters(str(lk["shape"]))
	var cells := {}
	for c: Vector2i in letters:
		if str(letters[c]) == mark:
			cells[c] = mark
	var top := 0.0
	for c: Vector2i in cells:
		top = maxf(top, float(out["base"][c][1]))
	var parts := _islands(cells)
	if parts.size() > n:   # two peg holes go with one push
		var joined := []
		for k in n:
			joined.append({})
		for q in parts.size():
			(joined[q * n / parts.size()] as Dictionary).merge(parts[q])
		parts = joined
	while parts.size() < n:   # the longest hollow is cut in one more scoop
		var most := 0
		for q in parts.size():
			if (parts[q] as Dictionary).size() > (parts[most] as Dictionary).size():
				most = q
		var halves := _lines_of(parts[most], 0, 2)
		parts.remove_at(most)
		parts.insert(most, halves[1])
		parts.insert(most, halves[0])
	for p in parts:
		out["pieces"].append(_piece(p, 0.0, top))


## Cells that hang together, in groups from the far side to the near one.
static func _islands(cells: Dictionary) -> Array:
	var out := []
	var left := cells.duplicate()
	var order := cells.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for first: Vector2i in order:
		if not left.has(first):
			continue
		var got := {}
		var todo := [first]
		left.erase(first)
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			got[c] = cells[c]
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if left.has(c + d):
					left.erase(c + d)
					todo.append(c + d)
		out.append(got)
	return out


## The cells of a ring of radius `r`, as thick as a furnace wall.
static func _ring(r: float) -> Dictionary:
	var out := {}
	var m := ceili(r / V)
	for x in range(-m, m):
		for z in range(-m, m):
			var d := _mid(Vector2i(x, z)).length()
			if d < r and d > r - V * 2.6:
				out[Vector2i(x, z)] = "#"
	return out


static func _plan_rings(out: Dictionary, e: Dictionary, i: int, lk: Dictionary, n: int) -> void:
	var r := float(lk.get("r", 0.15))
	var h := float(lk.get("tall", 0.18)) / n
	for c: Vector2i in _blob(r - V, 0.02, 1, 0.0):
		out["base"][c] = [_pick(out["pal"], c).darkened(0.25), 0.02, 0.0]
	for k in n:
		var p := _piece(_ring(r), h * k, h * (k + 1))
		p["r"] = r
		out["pieces"].append(p)
	_put_lump(out, e, i)


## The hole at the foot of the wall, on the side the player stands (`side`,
## in quarter turns).
static func _plan_arch(out: Dictionary, e: Dictionary, i: int, n: int, side: int) -> void:
	out["base"] = _after(e, i - 1)
	var cells := {}
	for c: Vector2i in out["base"]:
		var t := _turned(c, -side)
		if t.y >= 0 and absf(t.x + 0.5) < 4.0 and not (out["base"] as Dictionary).has(_turned(t + Vector2i(0, 4), side)):
			cells[t] = "#"
	out["side"] = side
	for part in _lines_of(cells, 0, n):
		var here := {}
		for t: Vector2i in part:
			here[_turned(t, side)] = "#"
		out["pieces"].append(_piece(here, 0.0, ARCH_M))


## A cell turned by quarter turns about the middle.
static func _turned(c: Vector2i, quarters: int) -> Vector2i:
	for q in posmod(quarters, 4):
		c = Vector2i(-c.y - 1, c.x)
	return c


static func _plan_tube(out: Dictionary, look: String, n: int) -> void:
	var stick := {}
	var tube := {}
	for x in range(-14, 14):
		for z in range(-3, 3):
			var c := Vector2i(x, z)
			if absf(x + 0.5) < 10.0:
				tube[c] = "#"
			if absf(z + 0.5) < 1.0:
				stick[c] = [WOOD if x % 2 == 0 else WOOD.darkened(0.1), 0.07, 0.035]
	if look == "roll_tube":
		out["base"] = stick
		for cells in _lines_of(tube, 0, n):
			out["pieces"].append(_piece(cells, 0.0, 0.115))
		return
	for c: Vector2i in tube:
		out["base"][c] = _tube_at(out["pal"], c, 1.0)
	for k in n:   # the stick comes out, and each end is smoothed
		var cells := {}
		var end := {}
		var x0 := -14 if k == 0 else 10
		for c: Vector2i in stick:
			if c.x >= x0 and c.x < x0 + 4:
				end[c] = stick[c]
		for x in range(-10, -8) if k == 0 else range(8, 10):
			for z in range(-3, 3):
				cells[Vector2i(x, z)] = "#"
		out["pieces"].append(_piece(cells, 0.0, 0.115))
		out["raw"][k] = end


static func _tube_at(pal: Array, c: Vector2i, fat: float) -> Array:
	var d := absf(c.y + 0.5) / 3.0
	return [_pick(pal, c, 7), snappedf(0.115 * fat * sqrt(1.0 - d * d * 0.8), 0.005), 0.0]


static func _plan_set(out: Dictionary, e: Dictionary, i: int, lk: Dictionary, n: int) -> void:
	var stuff := _uses(e, i).keys()
	out["pal"] = _palette(str(stuff[0]) if not stuff.is_empty() else str(e["src"]["item"]))
	if lk.has("bed"):
		out["bed"] = _palette(str(lk["bed"]))[0]
	var at: Array = HandMoves.cfg()["sets"][str(lk["set"])]
	var far := 0
	for k in n:
		var b: Array = at[k]   # x, z, width and depth in columns, and its course
		var cells := {}
		for x in int(b[2]):
			for z in int(b[3]):
				var rim := x == 0 or z == 0 or x == int(b[2]) - 1 or z == int(b[3]) - 1
				cells[Vector2i(int(b[0]) + x, int(b[1]) + z)] = "r" if rim else "#"
		out["pieces"].append(_piece(cells, COURSE * int(b[4]), COURSE * (int(b[4]) + 1)))
		far = mini(far, int(b[0]))
	for k in n:   # those still to lay wait in a pile beside it, the next on top
		var b: Array = at[k]
		var slot := n - 1 - k
		var long := maxi(int(b[2]), int(b[3]))
		var pile := {}
		for x in mini(int(b[2]), int(b[3])):
			for z in long:
				var c := Vector2i(far - 12 - 7 * (slot % 2) + x, z - floori(long / 2.0))
				pile[c] = [_pick(out["pal"], c, k).darkened(0.05 * (k % 3)), COURSE * (floori(slot / 2.0) + 1) - 0.004, COURSE * floori(slot / 2.0)]
		out["raw"][k] = pile
	if str(HandMoves.craft(str(e["recipe"]))["clay"]) == "lump":
		_put_lump(out, e, i, _palette(str(e["src"]["item"])))


static func _plan_panel(out: Dictionary, e: Dictionary, i: int, n: int) -> void:
	out["base"] = _after(e, i - 1)
	var lo := Vector2i(999, 999)
	var hi := Vector2i(-999, -999)
	for c: Vector2i in out["base"]:
		lo = lo.min(c)
		hi = hi.max(c)
	var cells := {}
	for x in range(lo.x, hi.x + 1):   # the gaps between the rods are filled too
		for z in range(lo.y, hi.y + 1):
			cells[Vector2i(x, z)] = "#"
	for part in _lines_of(cells, 1, n):
		out["pieces"].append(_piece(part, 0.0, 0.06 if str(out["look"]) == "pack" else 0.066, 0))


## A vessel broken up: a crack at a time, struck (HandMoves).
static func _plan_smash(out: Dictionary, e: Dictionary, i: int, n: int) -> void:
	var was := _after(e, i - 1)
	for k in n:
		var a := TAU * (k + 0.5) / n
		var p := _piece({}, 0.0, 0.0)
		var raw := {}
		var sherds := {}
		for c: Vector2i in was:
			if mini(n - 1, floori(fposmod(_mid(c).angle(), TAU) / TAU * n)) != k:
				continue
			raw[c] = was[c]
			p["top"] = maxf(p["top"], was[c][1])
			var at := Vector2i(roundi(c.x * 1.3), roundi(c.y * 1.3))
			var lot := Vector2i(floori(at.x / 3.0), floori(at.y / 2.0))
			if _rand(lot, 41) < 0.55:
				sherds[at] = [was[c][0], 0.012 + 0.016 * _rand(lot, 43), 0.0]
		p["cells"] = raw
		p["done"] = sherds
		p["at"] = Vector3(cos(a) * 0.1, p["top"], sin(a) * 0.1)
		out["pieces"].append(p)
		out["raw"][k] = raw


## The clay still to use, beside the work.
static func _put_lump(out: Dictionary, e: Dictionary, i: int, pal := []) -> void:
	var far := 0.0
	for p: Dictionary in out["pieces"]:
		for c: Vector2i in p["cells"]:
			far = maxf(far, (c.x + 1.0) * V)
	var r := minf(0.17, _radius(_lumps(e, i)))
	out["lump"] = {"x": roundi((far + r + 0.09) / V), "r": r, "pal": out["pal"] if pal.is_empty() else pal}


# --- the look -------------------------------------------------------------

## The cells of piece `k` laid `off` columns wide of the gold line (or short
## of it; a brick is laid to one side, a scoop nicks the edge).
static func _cells(plan: Dictionary, k: int, off: int) -> Dictionary:
	var p: Dictionary = plan["pieces"][k]
	if off == 0:
		return p["cells"]
	if p.has("r"):
		return _ring(float(p["r"]) + off * V)
	var out := {}
	var look := str(plan["look"])
	if look == "set":
		for c: Vector2i in p["cells"]:
			out[c + Vector2i(off, 0)] = p["cells"][c]
		return out
	var ax := int(p["along"])
	if ax < 0:
		out = (p["cells"] as Dictionary).duplicate()
		if look == "hollow" and off > 0:
			for c: Vector2i in p["cells"]:
				var n := c + Vector2i(0, 1)
				if not out.has(n) and (plan["base"] as Dictionary).has(n) and _rand(n, 71) < 0.7:
					out[n] = "o"
		return out
	var ends := {}
	for c: Vector2i in p["cells"]:
		var at := c[1 - ax]
		var was: Vector2i = ends.get(at, Vector2i(c[ax], c[ax]))
		ends[at] = Vector2i(mini(was.x, c[ax]), maxi(was.y, c[ax]))
	for at in ends:
		for q in range(ends[at].x - off, ends[at].y + off + 1):
			out[Vector2i(q, at) if ax == 0 else Vector2i(at, q)] = "#"
	return out


## Puts piece `k` into the field, rough as it was laid or smoothed in.
static func _lay(field: Dictionary, plan: Dictionary, k: int, off: int, rough: bool) -> void:
	var p: Dictionary = plan["pieces"][k]
	if SlabMoveModels.LOOKS.has(plan["look"]):
		SlabMoveModels.lay(field, plan, k, off)
		return
	if p.has("done"):
		field.merge(p["done"], true)
		return
	var look := str(plan["look"])
	var pal: Array = plan["pal"]
	var cells := _cells(plan, k, off)
	var top := float(p["top"])
	var bot := float(p["bot"])
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c: Vector2i in cells:
		lo = lo.min(Vector2(c))
		hi = hi.max(Vector2(c) + Vector2.ONE)
	var across := 1 - maxi(0, int(p["along"]))
	for c: Vector2i in cells:
		var col := _pick(pal, c, 3 + k)
		match look:
			"shape", "pack", "plaster":
				var h := top
				if look == "pack":
					h = top - 0.01 * _rand(Vector2i(floori(c.x / 2.0), floori(c.y / 2.0)), 37)
				elif look == "plaster":
					col = col.lightened(0.05)
				if rough:   # a roll of clay, not yet one with the rest
					var t := (c[across] + 0.5 - lo[across]) / (hi[across] - lo[across])
					h = top * (0.55 + 0.75 * sin(PI * t)) + 0.008 * _rand(c, 5)
					col = col.darkened(0.3 if t * (hi[across] - lo[across]) < 1.0 else 0.12)
				field[c] = [col, h, 0.0]
			"hollow", "pegs":
				var wet := col.darkened(0.3) if look == "hollow" else PORE
				var h := float(plan["base"][c][1]) if (plan["base"] as Dictionary).has(c) else top
				h *= 0.45 if look == "hollow" else 0.3
				field[c] = [wet.darkened(0.15) if rough else wet, h + (0.02 * _rand(c, 5) if rough else 0.0), 0.0]
			"raise":
				var lip := 0.006 * _rand(c, k) + 0.008 if rough else 0.0
				_on_top(field, c, [col.darkened(0.22 if rough else 0.05 * (k % 2)), top + lip, bot])
			"arch":
				var from := ARCH_M - 0.02 * absf(_turned(c, -int(plan["side"])).x + 0.5)
				if rough:
					from -= 0.03 * _rand(c, 5)
				field[c] = _above(plan["base"][c], from)
			"roll_tube":
				field[c] = _tube_at(pal, c, 1.0 + (0.25 * _rand(c, 5) if rough else 0.0))
				if rough:
					field[c][0] = (field[c][0] as Color).darkened(0.15)
			"bore":
				if absf(c.y + 0.5) < 1.6:
					field[c] = [PORE if not rough else WOOD, 0.075, 0.0]
			"set":
				var rim := str(cells[c]) == "r"
				if rim and plan.has("bed"):
					col = plan["bed"]
				else:
					col = col.darkened(0.05 * (k % 3))
				_on_top(field, c, [col, top - (0.012 if rim else 0.0) + (0.018 if rough else 0.0), bot])


## One more course on a column, over what is there.
static func _on_top(field: Dictionary, c: Vector2i, part: Array) -> void:
	var out := part.duplicate()
	if field.has(c) and float(field[c][1]) <= float(part[1]):
		var was: Array = field[c]
		out.append([was[0], minf(float(was[1]), float(part[2])), was[2]])
		out.append_array(was.slice(3))
	field[c] = out


## The heap after `done` folds, and with the next one lying over it (`over`).
static func _heap(plan: Dictionary, done: int, over: int) -> Dictionary:
	var out := {}
	var n := int(plan["n"])
	var r := float(plan["r"])
	var share := float(plan["most"]) * (done + over * 0.5) / n
	var from := Vector2.ZERO
	if over > 0:
		from = Vector2(plan["pieces"][mini(done, n - 1)]["from"])
	var seeds: Array = plan["seeds"]
	var fibre: Array = plan["fibre"]
	for c: Vector2i in plan["heap"]:
		var p := _mid(c)
		var h := float(plan["heap"][c][1])
		if over > 0:   # the near half lies on the far one
			var d := p.dot(from)
			if d > r * 0.25:
				continue
			h *= 1.75 if d < 0.0 else 1.75 * (1.0 - d / (r * 0.3))
			h = maxf(h, 0.012)
		else:
			h *= lerpf(1.0, 0.85, done / float(n))
		var col: Color
		if _rand(c, 23) < share:
			col = _pick(plan["pal"], c, 2)
			if str(plan["look"]) == "mix":
				col = col.darkened(0.06)
		else:   # what isn't blended yet lies in bands, thinner with each fold
			var q := p * (1.0 + 0.7 * done)
			q = Vector2(pingpong(q.x + r, 2.0 * r) - r, pingpong(q.y + r, 2.0 * r) - r)
			var best := 0
			for s in seeds.size():
				if q.distance_squared_to(seeds[s][0]) < q.distance_squared_to(seeds[best][0]):
					best = s
			col = _pick(seeds[best][1], c)
		if not fibre.is_empty() and _rand(Vector2i(floori(c.x / 2.0), c.y), 17) < lerpf(0.22, 0.07, share):
			col = _pick(fibre, c)
		out[c] = [col, h, 0.0]
	return out


## The field as the work stands now.
static func _field(e: Dictionary, plan: Dictionary, n: int) -> Dictionary:
	var done := mini(int(e.get("hits", 0)), n)
	var wait := clampi(int(e.get("lay", 0)), 0, n - done)
	if FOLDS.has(plan["look"]):
		var heap := _heap(plan, done, mini(wait, 1))
		return SlabMoveModels.under(heap, int(plan["warm"])) if SlabMoveModels.on_stone(e) else heap
	var out := _copy(plan["base"])
	var seams: Array = e.get("seams", [])
	var struck := HandMoves.done(e, done, n) if str(plan["look"]) == "smash" else range(done + wait)
	for k in n:
		if struck.has(k):
			_lay(out, plan, k, ClayForm.off_at(e, k), k >= done or seams.has(k))
		elif (plan["raw"] as Dictionary).has(k) and str(plan["look"]) != "set":
			out.merge(plan["raw"][k], true)
	SlabMoveModels.scorch(out, plan, e.get("thin", []))
	if str(plan["look"]) == "set":
		for k in range(n - 1, done + wait - 1, -1):   # the pile, from its foot up
			for c: Vector2i in plan["raw"][k]:
				_on_top(out, c, plan["raw"][k][c])
	if plan.has("lump") and done + wait < n:
		var l: Dictionary = plan["lump"]
		var s := sqrt(1.0 - (done + wait) / float(n))
		var heap := _tint(_blob(maxf(0.05, float(l["r"]) * s), LUMP_H * lerpf(0.6, 1.0, s), 1), l["pal"])
		for c: Vector2i in heap:
			out[c + Vector2i(int(l["x"]), 0)] = heap[c]
	return out


# --- the gold lines -------------------------------------------------------

## The outline of cells at height y, as [from, to] lines.
static func _edge(cells: Dictionary, y: float) -> Array:
	var out := []
	for side in [[Vector2i.UP, Vector2i.LEFT, Vector2i.ZERO], [Vector2i.DOWN, Vector2i.LEFT, Vector2i(0, 1)],
			[Vector2i.LEFT, Vector2i.UP, Vector2i.ZERO], [Vector2i.RIGHT, Vector2i.UP, Vector2i(1, 0)]]:
		var step: Vector2i = -side[1]
		for c: Vector2i in cells:
			if cells.has(c + side[0]) or (cells.has(c + side[1]) and not cells.has(c + side[1] + side[0])):
				continue
			var j := c
			while cells.has(j + step) and not cells.has(j + step + side[0]):
				j += step
			var a := Vector2(c + side[2]) * V
			var b := Vector2(j + step + side[2]) * V
			out.append([Vector3(a.x, y, a.y), Vector3(b.x, y, b.y)])
	return out


## A ring's outside at height y.
static func _circle(r: float, y: float) -> Array:
	var out := []
	for j in 28:
		var a := TAU * j / 28.0
		var b := TAU * (j + 1) / 28.0
		out.append([Vector3(cos(a) * r, y, sin(a) * r), Vector3(cos(b) * r, y, sin(b) * r)])
	return out


## A piece's outline: at its top, and at its foot too while it is still to be
## laid (`laid`: it lies there, and the clay itself shows its foot).
static func _frame(plan: Dictionary, k: int, off: int, laid := false) -> Array:
	var p: Dictionary = plan["pieces"][k]
	var cells := _cells(plan, k, off)
	if str(plan["look"]) == "arch":
		return _door(plan, cells)
	if p.has("r"):
		var r := float(p["r"]) + off * V + 0.003
		var ring := _circle(r, float(p["top"]) + (0.018 if laid else 0.004))   # over the lip of one not smoothed yet
		if not laid:
			ring.append_array(_circle(r, float(p["bot"]) + 0.004))
		return ring
	if laid and FOLDS.has(plan["look"]):   # the half it was folded onto is what gets pressed
		var on := {}
		for c: Vector2i in plan["heap"]:
			if not cells.has(c):
				on[c] = "#"
		return _edge(on, 0.02 + float(plan["lift"]))
	var out := _edge(cells, float(p["top"]) + 0.004)
	if not laid and str(plan["look"]) in ["shape", "set"]:
		out.append_array(_edge(cells, float(p["bot"]) + 0.004))
	return out


## The hole at a wall's foot, drawn on its outside.
static func _door(plan: Dictionary, cells: Dictionary) -> Array:
	var from := INF
	var to := -INF
	var out_z := -INF
	for c: Vector2i in cells:
		var t := _turned(c, -int(plan["side"]))
		from = minf(from, t.x * V)
		to = maxf(to, (t.x + 1) * V)
		out_z = maxf(out_z, (t.y + 1) * V + 0.006)
	var q := [Vector3(from, 0.004, out_z), Vector3(from, ARCH_M - 0.02, out_z), Vector3(to, ARCH_M - 0.02, out_z), Vector3(to, 0.004, out_z)]
	var turn := Basis(Vector3.UP, -PI * 0.5 * int(plan["side"]))
	var out := []
	for j in 4:
		out.append([turn * (q[j] as Vector3), turn * (q[(j + 1) % 4] as Vector3)])
	return out


## The finished shape.
static func _whole(plan: Dictionary) -> void:
	var look := str(plan["look"])
	var all := {}
	var top := 0.0
	for p: Dictionary in plan["pieces"]:
		all.merge(p["cells"])
		top = maxf(top, float(p["top"]))
	var out := []
	match look:
		"smash", "arch", "bore":
			pass
		"melt":   # where the lumps are pushed to
			var to := {}
			for p: Dictionary in plan["pieces"]:
				to.merge(p["to"])
			out = _edge(to, SlabMoveModels.STONE_H + 0.018)
		"set":
			for k in (plan["pieces"] as Array).size():
				out.append_array(_edge(plan["pieces"][k]["cells"], float(plan["pieces"][k]["top"])))
		"raise":
			var r := float(plan["pieces"][0]["r"]) + 0.003
			out = _circle(r, top + 0.002)
			for d in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				out.append([d * r, d * r + Vector3(0, top, 0)])
		_:
			out = _edge(all, top + 0.002)
	plan["whole"] = out


## The lines to draw over the work: [[lines, colour, half width in m]...]. The
## finished shape thin, the next piece as it would be laid thick (gold where
## to aim, white when a click lays it there, amber when it comes out uneven),
## and what waits to be smoothed in blue.
static func marks(e0: Dictionary, cell: int, eye: Vector3) -> Array:
	var e := _faced(e0, eye)
	var n := ClayForm.total(e)
	var plan := _plan(e, int(e.get("stage", 0)), n)
	var out := [[plan["whole"], Color(GOLD, 0.6), 0.0015]]
	var done := ClayForm.smoothed(e)
	for k in range(done, done + ClayForm.waiting(e)):
		out.append([_frame(plan, k, ClayForm.off_at(e, k), true), BLUE, 0.004])
	var k := ClayForm.next(e)
	if k < n and ClayForm.waiting(e) == 0:
		var on := ClayForm.refuse(e, cell, true) == "" and ClayForm.piece_of(cell) == k if cell >= 0 else false
		var off := ClayForm.off_of(cell) if on else 0
		var c := GOLD if not on else Color.WHITE if off == 0 else OutlineColours.risk(false)
		out.append([_frame(plan, k, off), c, 0.004])
		var p: Dictionary = plan["pieces"][k]
		if off == 0 and int(p["along"]) >= 0:   # the ends to aim at
			out.append([_ends(p), c, 0.009])
	return out


## The two ends of a strip: where to aim.
static func _ends(p: Dictionary) -> Array:
	var ax := int(p["along"])
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c: Vector2i in p["cells"]:
		lo = lo.min(Vector2(c))
		hi = hi.max(Vector2(c) + Vector2.ONE)
	lo *= V
	hi *= V
	var y := float(p["top"]) + 0.006
	if ax == 0:
		return [[Vector3(lo.x, y, lo.y), Vector3(lo.x, y, hi.y)], [Vector3(hi.x, y, lo.y), Vector3(hi.x, y, hi.y)]]
	return [[Vector3(lo.x, y, lo.y), Vector3(hi.x, y, lo.y)], [Vector3(lo.x, y, hi.y), Vector3(hi.x, y, hi.y)]]


# --- the aim --------------------------------------------------------------

## The side of a wall that faces someone at `from`, in quarter turns.
static func side_to(e: Dictionary, from: Vector3) -> int:
	var d := HandMoveModels.place(e).basis.inverse() * (from - (e["pos"] as Vector3))
	return posmod(roundi((atan2(d.z, d.x) - PI * 0.5) / (PI * 0.5)), 4)


## The piece as someone at `eye` would cut it: the hole in a wall comes on
## their side until its first cut settles it (ClayForm).
static func _faced(e: Dictionary, eye: Vector3) -> Dictionary:
	if e.has("side") or str(HandMoves.stage_look(e).get("look", "")) != "arch":
		return e
	return e.merged({"side": side_to(e, eye)})


## The cell (ClayForm.cell) under a look line: the piece to be laid next, and
## how many columns off the gold line it is aimed.
static func cell_at(e0: Dictionary, origin: Vector3, dir: Vector3) -> int:
	var e := _faced(e0, origin)
	var n := ClayForm.total(e)
	var k := mini(ClayForm.next(e), n - 1)
	var plan := _plan(e, int(e.get("stage", 0)), n)
	var p: Dictionary = plan["pieces"][k]
	var inv := HandMoveModels.place(e).affine_inverse()
	var o := inv * origin
	var d := inv.basis * dir
	if p.has("r"):
		return ClayForm.cell(k, _off_ring(p, o, d))
	if str(plan["look"]) == "arch":
		var turn := Basis(Vector3.UP, PI * 0.5 * int(plan["side"]))
		return ClayForm.cell(k, _off_door(_door(plan, p["cells"]), turn, turn * o, turn * d))
	if d.y > -0.05:
		return ClayForm.cell(k, ClayForm.MISS)
	var y := float(p["top"])
	var hit := o + d * ((y - o.y) / d.y)
	if str(plan["look"]) == "melt":
		var flat := o + d * ((SlabMoveModels.STONE_H + 0.014 - o.y) / d.y)
		var shining := SlabMoveModels.shining_at(plan, ClayForm.smoothed(e), Vector2(flat.x, flat.z) / V)
		if shining >= 0:
			return ClayForm.cell(shining, 0)   # one that shines already: working it scorches it
	return ClayForm.cell(k, _off_flat(plan, p, Vector2(hit.x, hit.z) / V))


## Where someone at `eye` looks to lay the next piece on the gold: a strip's
## end, a ring's side, the door of a wall, the middle of the rest.
static func aim_point(e0: Dictionary, eye: Vector3) -> Vector3:
	var e := _faced(e0, eye)
	var n := ClayForm.total(e)
	var k := mini(ClayForm.next(e), n - 1)
	var plan := _plan(e, int(e.get("stage", 0)), n)
	var p: Dictionary = plan["pieces"][k]
	var xf := HandMoveModels.place(e)
	if p.has("r"):
		var to := xf.affine_inverse() * eye
		var side := Vector3(-to.z, 0.0, to.x).normalized() * float(p["r"])
		return xf * (side + Vector3(0.0, (float(p["bot"]) + float(p["top"])) * 0.5, 0.0))
	if str(plan["look"]) == "arch":
		var q := _door(plan, p["cells"])
		return xf * (((q[0][0] as Vector3) + (q[1][1] as Vector3)) * 0.5)
	return xf * spots(e, n)[k]


static func _near(raw: float) -> int:
	if absf(raw) <= SNAP:
		return 0
	return roundi(raw) if absf(raw) <= OFF_MAX + 0.5 else ClayForm.MISS


## A ring: how far out the look line crosses the upright plane through the
## middle, as for a coil pot, or the flat one at its top, whichever is nearer
## the gold: from close by a player looks down on it.
static func _off_ring(p: Dictionary, o: Vector3, d: Vector3) -> int:
	var r := float(p["r"])
	var best := INF
	var n := Vector3(d.x, 0.0, d.z)
	if n.length() > 0.05:
		n = n.normalized()
		var hit := o + d * (-o.dot(n) / d.dot(n))
		var h := maxf(float(p["top"]) - float(p["bot"]), 0.05)
		if hit.y > float(p["bot"]) - h and hit.y < float(p["top"]) + h:
			best = (absf(hit.dot(Vector3(-n.z, 0.0, n.x))) - r) / V
	if d.y < -0.05:
		var flat := o + d * ((float(p["top"]) - o.y) / d.y)
		var off := (Vector2(flat.x, flat.z).length() - r) / V
		if absf(off) < absf(best):
			best = off
	return _near(best)


static func _off_door(q: Array, turn: Basis, o: Vector3, d: Vector3) -> int:
	var a: Vector3 = turn * (q[0][0] as Vector3)
	var b: Vector3 = turn * (q[1][1] as Vector3)
	if absf(d.z) < 0.05:
		return ClayForm.MISS
	var hit := o + d * ((a.z - o.z) / d.z)
	var out := maxf(maxf(a.x - hit.x, hit.x - b.x), maxf(-0.04 - hit.y, hit.y - b.y))
	return 0 if out <= V * SNAP else ClayForm.MISS


static func _off_flat(plan: Dictionary, p: Dictionary, at: Vector2) -> int:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c: Vector2i in p["cells"]:
		lo = lo.min(Vector2(c))
		hi = hi.max(Vector2(c) + Vector2.ONE)
	var mid := (lo + hi) * 0.5
	var half := (hi - lo) * 0.5
	var d := (at - mid).abs()
	var ax := int(p["along"])
	if ax >= 0:   # laid out to an end
		if d[1 - ax] > half[1 - ax] + 2.0:
			return ClayForm.MISS
		return _near(d[ax] - half[ax])
	if str(plan["look"]) == "set":
		if d.y > half.y + 1.0:
			return ClayForm.MISS
		var side := at.x - mid.x
		return 0 if absf(side) <= 3.0 else signi(roundi(side)) * (ceili(absf(side)) - 2) if absf(side) <= 6.0 else ClayForm.MISS
	var near := INF
	for c: Vector2i in p["cells"]:
		near = minf(near, (at - Vector2(c) - Vector2(0.5, 0.5)).length() - 0.7)
	if near <= SNAP:
		return 0
	if str(plan["look"]) == "hollow" and near <= OFF_MAX:   # a nick beside the hollow, but not in the next scoop
		for q: Dictionary in plan["pieces"]:
			if (q["cells"] as Dictionary).has(Vector2i(at.floor())):
				return ClayForm.MISS
		return ceili(near)
	return ClayForm.MISS


# --- what HandMoveModels asks for -----------------------------------------

## Where each piece is aimed at: a strip's end, a ring's side, the middle of
## the rest.
static func spots(e: Dictionary, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Dictionary in _plan(e, int(e.get("stage", 0)), n)["pieces"]:
		if p.has("at"):
			out.append(p["at"])
			continue
		if p.has("r"):
			out.append(Vector3(float(p["r"]), (float(p["top"]) + float(p["bot"])) * 0.5, 0.0))
			continue
		var mid := Vector2.ZERO
		for c: Vector2i in p["cells"]:
			mid += _mid(c)
		mid /= maxf(1.0, (p["cells"] as Dictionary).size())
		if int(p["along"]) >= 0:
			var end: Array = _ends(p)[1]
			mid = Vector2((end[0].x + end[1].x) * 0.5, (end[0].z + end[1].z) * 0.5)
		elif not (p["cells"] as Dictionary).is_empty():   # the middle of a bent one can lie off it
			var best := Vector2.INF
			for c: Vector2i in p["cells"]:
				if _mid(c).distance_squared_to(mid) < best.distance_squared_to(mid):
					best = _mid(c)
			mid = best
		out.append(Vector3(mid.x, float(p["top"]), mid.y))
	return out


static func _reach(plan: Dictionary) -> void:
	var out := Vector3(0.1, 0.1, 0.1)
	var fields := [plan["base"], plan.get("heap", {})]
	for p: Dictionary in plan["pieces"]:
		fields.append(p["cells"])
		out.y = maxf(out.y, p["top"])
	for f: Dictionary in fields:
		for c: Vector2i in f:
			var p := _mid(c)
			out = Vector3(maxf(out.x, absf(p.x)), out.y, maxf(out.z, absf(p.y)))
			if f[c] is Array:
				out.y = maxf(out.y, float(f[c][1]))
	plan["size"] = out + Vector3(OFF_MAX * V, 0.05, OFF_MAX * V)


## Half the work's size on the ground and how tall it stands.
static func size(e: Dictionary) -> Vector3:
	return _plan(e, int(e.get("stage", 0)), ClayForm.total(e))["size"]


## The boxes of the piece as it is now, into the arrays of HandMoveModels.mesh.
static func build(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, e: Dictionary, _did: Array, n: int) -> void:
	_columns(verts, norms, cols, _field(e, _plan(e, int(e.get("stage", 0)), n), n))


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
