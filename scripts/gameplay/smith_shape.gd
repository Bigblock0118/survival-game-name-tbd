class_name SmithShape
extends RefCounted
## The shape of a piece of hot metal and the smith's moves that change it
## (Block, 2026-12-28: "Real smithing moves"; docs/design/forge.md). Plain
## functions on plain data: nothing here knows the player or the world.
##
## A shape is a row of parts along the piece's length, each [width,
## thickness] in steps of 1, 2 or 4, and a third entry "hole" (a punched eye)
## or "loose" (a bloom's metal, still full of slag). `bend` says which ends
## are bent, `post` how the piece is held (FLAT to EDGE_B).
##
## The moves keep the metal: what gets longer gets thinner. Only a chisel
## along an edge takes metal away, and never more than the goal can spare, so
## no blow can spoil a piece for good (checked over every shape that can be
## reached, tests/smoke_smithing.gd walks random ones).

const FLAT := 0       # lying on the anvil
const END_A_UP := 1   # stood on its last part, its first part up
const END_B_UP := 2   # stood on its first part, its last part up
const EDGE_A := 3     # its first part hanging over the anvil's edge
const EDGE_B := 4     # its last part hanging over it
const POSTS := 5

const MIDDLE := 0     # zones of a part, as aimed at
const SIDE := 1
const TIP := 2

const HAMMER := "hammer"
const CHISEL := "chisel"
const THICKEST := 4
const WIDEST := 4


static func cell(part: int, zone: int) -> int:
	return part * 3 + zone


static func part_of(c: int) -> int:
	return c / 3


static func zone_of(c: int) -> int:
	return c % 3


static func w(p: Array) -> int:
	return int(p[0])


static func t(p: Array) -> int:
	return int(p[1])


static func flag(p: Array) -> String:
	return str(p[2]) if p.size() > 2 else ""


static func part(width: int, thick: int, mark := "") -> Array:
	return [width, thick] if mark == "" else [width, thick, mark]


## A copy of a shape from the data, its numbers whole.
static func copy(shape: Array) -> Array:
	var out := []
	for p: Array in shape:
		out.append(part(w(p), t(p), flag(p)))
	return out


static func mass(p: Array) -> int:
	return w(p) * t(p)


static func metal(shape: Array) -> int:
	var n := 0
	for p: Array in shape:
		n += mass(p)
	return n


static func same_part(a: Array, b: Array) -> bool:
	return w(a) == w(b) and t(a) == t(b) and flag(a) == flag(b)


static func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not same_part(a[i], b[i]):
			return false
	return true


static func mirrored(shape: Array) -> Array:
	var out := copy(shape)
	out.reverse()
	return out


## Whether the piece has the goal's shape, either way round, with the ends
## bent that the goal has bent.
static func done(st: Dictionary, goal: Array, bends: int) -> bool:
	var b := [int(st["bend"][0]), int(st["bend"][1])]
	return (_same(st["shape"], goal) and b == bent_ends(bends, false)) or (_same(st["shape"], mirrored(goal)) and b == bent_ends(bends, true))


## Which ends of a goal are bent: one bend is on its last part (its first
## when the goal lies turned round), two are on both.
static func bent_ends(bends: int, turned: bool) -> Array:
	if bends != 1:
		return [1, 1] if bends > 1 else [0, 0]
	return [1, 0] if turned else [0, 1]


## The goal turned the way round that fits the piece best as it is now.
static func goal_as_lying(st: Dictionary, goal: Array) -> Array:
	var other := mirrored(goal)
	return other if _alike(st["shape"], other) > _alike(st["shape"], goal) else copy(goal)


## The ends that goal has bent, as it lies (goal_as_lying).
static func bends_as_lying(st: Dictionary, goal: Array, bends: int) -> Array:
	if bends == 1 and _same(goal, mirrored(goal)):
		return bent_ends(bends, int(st["bend"][0]) == 1)
	return bent_ends(bends, not _same(goal_as_lying(st, goal), goal))


static func _alike(a: Array, b: Array) -> float:
	var n := 0.0
	for i in mini(a.size(), b.size()):
		if same_part(a[i], b[i]):
			n += 1.0
		elif mass(a[i]) == mass(b[i]):
			n += 0.5
	return n


## 0 to 1: how much of the piece is as the goal has it.
static func progress(st: Dictionary, goal: Array, bends: int) -> float:
	if done(st, goal, bends):
		return 1.0
	var n := float(maxi((st["shape"] as Array).size(), goal.size())) + (1.0 if bends > 0 else 0.0)
	return clampf(_alike(st["shape"], goal_as_lying(st, goal)) / maxf(n, 1.0), 0.0, 0.95)


## The part a blow on this end's tip draws out: the first one from the end
## still thick enough to stretch, or -1.
static func _draws(shape: Array, last: bool) -> int:
	for k in shape.size():
		var i := shape.size() - 1 - k if last else k
		if t(shape[i]) >= 2 and flag(shape[i]) == "":
			return i
	return -1


## The pair a blow on this end drives together with the piece stood up: the
## first two alike from the end (the outer one's index, or the inner's when
## from the last part), or -1.
static func _upsets(shape: Array, last: bool) -> int:
	for k in shape.size() - 1:
		var i := shape.size() - 2 - k if last else k
		if same_part(shape[i], shape[i + 1]) and t(shape[i]) <= THICKEST / 2 and flag(shape[i]) == "":
			return i
	return -1


## What a blow with `tool` on cell `c` does: {"why": reason it can't}, or the
## piece after it {"shape", "bend", "move", "part"}. `spare`: how much metal
## may still be cut away; `most`: the most parts.
static func strike(st: Dictionary, c: int, tool: String, spare: int, most: int) -> Dictionary:
	var shape := copy(st["shape"])
	var bend: Array = [int(st["bend"][0]), int(st["bend"][1])]
	var post := int(st.get("post", FLAT))
	var i := part_of(c)
	var zone := zone_of(c)
	if c < 0 or i >= shape.size():
		return {"why": "Aim at the piece itself."}
	var last := i == shape.size() - 1 and (i > 0 or post == END_B_UP)
	var tip := zone == TIP
	var over := post == EDGE_A or post == EDGE_B
	if post != FLAT:
		last = post == END_B_UP or post == EDGE_B
		if i != (shape.size() - 1 if last else 0):
			tip = false
	if post != FLAT:
		if tool != HAMMER:
			return {"why": "Lay it flat first to use the chisel (R)."}
		if not tip:
			return {"why": "Strike the end that is up." if not over else "Strike the end hanging over the edge."}
		if over:
			var e := 1 if last else 0
			bend[e] = 1 - bend[e]
			return {"shape": shape, "bend": bend, "move": "bend" if bend[e] == 1 else "straighten", "part": i}
		if bend[0] + bend[1] > 0:
			return {"why": "Straighten the bent end first (R, over the edge)."}
		var u := _upsets(shape, last)
		if u < 0:
			return {"why": "Its end won't drive up any thicker as it is: make the two parts there alike first."}
		shape[u] = part(w(shape[u]), t(shape[u]) * 2)
		shape.remove_at(u + 1)
		return {"shape": shape, "bend": bend, "move": "upset", "part": u}
	var p: Array = shape[i]
	if tool == CHISEL:
		return _chisel(shape, bend, i, zone, spare)
	if flag(p) == "loose":
		shape[i] = part(w(p), t(p))
		return {"shape": shape, "bend": bend, "move": "squeeze", "part": i}
	if tip:
		if bend[1 if last else 0] == 1:
			return {"why": "Straighten that end first (R, over the edge)."}
		if shape.size() >= most:
			return {"why": "It is drawn out as long as the anvil lets you work it."}
		var d := _draws(shape, last)
		if d < 0:
			return {"why": "It is too thin to draw out further: thicken it first, on its side."}
		var q := part(w(shape[d]), t(shape[d]) / 2)
		shape[d] = q
		shape.insert(d, q.duplicate())
		return {"shape": shape, "bend": bend, "move": "draw", "part": d}
	if flag(p) == "hole":
		if zone == SIDE:
			return {"why": "That would crush the hole shut: close it from the middle first."}
		shape[i] = part(w(p), t(p))
		return {"shape": shape, "bend": bend, "move": "close", "part": i}
	if zone == SIDE:
		if w(p) < 2:
			return {"why": "It is as narrow as it gets there."}
		if t(p) > THICKEST / 2:
			return {"why": "It is as thick as it gets there."}
		shape[i] = part(w(p) / 2, t(p) * 2)
		return {"shape": shape, "bend": bend, "move": "thicken", "part": i}
	if t(p) < 2:
		return {"why": "It is as thin as it gets there."}
	if w(p) > WIDEST / 2:
		return {"why": "It is as wide as it gets there."}
	shape[i] = part(w(p) * 2, t(p) / 2)
	return {"shape": shape, "bend": bend, "move": "spread", "part": i}


static func _chisel(shape: Array, bend: Array, i: int, zone: int, spare: int) -> Dictionary:
	var p: Array = shape[i]
	if flag(p) == "loose":
		return {"why": "Hammer the slag out of it first."}
	if zone == SIDE:
		if flag(p) == "hole":
			return {"why": "There is a hole there: cutting its edge away would open it."}
		if w(p) < WIDEST:
			return {"why": "It is too narrow there to cut a strip off."}
		if mass(p) / 2 > spare:
			return {"why": "This needs all its metal: don't cut any of it away."}
		shape[i] = part(w(p) / 2, t(p))
		return {"shape": shape, "bend": bend, "move": "trim", "part": i}
	if flag(p) == "hole":
		return {"why": "There is a hole through it already."}
	if w(p) < 2:
		return {"why": "It is too narrow there for a hole: spread it first."}
	shape[i] = part(w(p), t(p), "hole")
	return {"shape": shape, "bend": bend, "move": "punch", "part": i}


## A next move toward the goal: {"tool", "cell", "post"}, or {} when the
## piece is done or none is plain (the gold outline still shows the goal).
static func next_move(st: Dictionary, goal: Array, bends: int) -> Dictionary:
	if done(st, goal, bends):
		return {}
	var shape: Array = st["shape"]
	var b: Array = st["bend"]
	for i in shape.size():
		if flag(shape[i]) == "loose":
			return _mv(HAMMER, i, MIDDLE)
	var spare := metal(shape) - metal(goal)
	if spare > 0:
		return _next_trim(shape, goal, spare)
	var best := {}
	for turned: bool in [false, true]:
		var g: Array = mirrored(goal) if turned else copy(goal)
		if _same(shape, g):
			# Only its ends are left: a wrong one to put straight, then one to bend.
			var want := bent_ends(bends, turned)
			var e := 1 if int(b[1]) > int(want[1]) or (int(b[0]) == int(want[0]) and int(b[1]) != int(want[1])) else 0
			return _mv(HAMMER, shape.size() - 1 if e == 1 else 0, TIP, EDGE_B if e == 1 else EDGE_A)
		if int(b[0]) + int(b[1]) > 0:
			return _mv(HAMMER, 0 if int(b[0]) == 1 else shape.size() - 1, TIP, EDGE_A if int(b[0]) == 1 else EDGE_B)
		var r := _plan(shape, g)
		if not r.is_empty() and (best.is_empty() or float(r["cost"]) < float(best["cost"])):
			best = r
	return best


static func _mv(tool: String, i: int, zone: int, post := FLAT, cost := 0.0) -> Dictionary:
	return {"tool": tool, "cell": cell(i, zone), "post": post, "cost": cost}


static func _next_trim(shape: Array, goal: Array, spare: int) -> Dictionary:
	var any := -1
	for i in shape.size():
		if w(shape[i]) < WIDEST or flag(shape[i]) != "" or mass(shape[i]) / 2 > spare:
			continue
		if i >= goal.size() or mass(shape[i]) > mass(goal[i]):
			return _mv(CHISEL, i, SIDE)
		any = i
	if any >= 0:
		return _mv(CHISEL, any, SIDE)
	for i in shape.size():
		if flag(shape[i]) != "" or (w(shape[i]) < WIDEST and t(shape[i]) >= 2):
			return _mv(HAMMER, i, MIDDLE)
	return {}


## Toward the width and thickness of `to` for a part of the same metal.
static func _reshape(p: Array, i: int, to: Array, cost := 0.0) -> Dictionary:
	return _mv(HAMMER, i, MIDDLE if flag(p) != "" or w(p) < w(to) else SIDE, FLAT, cost)


static func _plan(shape: Array, goal: Array) -> Dictionary:
	var n := shape.size()
	var k := goal.size()
	var from_a := 0
	while from_a < mini(n, k) and mass(shape[from_a]) == mass(goal[from_a]):
		from_a += 1
	if from_a == n and n == k:
		return _plan_parts(shape, goal)
	var from_b := 0
	while from_b < mini(n, k) and mass(shape[n - 1 - from_b]) == mass(goal[k - 1 - from_b]):
		from_b += 1
	var a := _plan_end(shape, goal, false, from_a)
	var z := _plan_end(shape, goal, true, from_b)
	var cost := float(absi(n - k) * 3 + n - from_a - from_b)
	var best := a if z.is_empty() or (not a.is_empty() and float(a["cost"]) <= float(z["cost"])) else z
	if not best.is_empty():
		best["cost"] = float(best["cost"]) + cost
	return best


## The metal lies where it should: each part's width and thickness, then holes.
static func _plan_parts(shape: Array, goal: Array) -> Dictionary:
	var wrong := 0
	var first := -1
	for i in shape.size():
		if w(shape[i]) != w(goal[i]) or t(shape[i]) != t(goal[i]):
			wrong += 1
			first = i if first < 0 else first
	if first >= 0:
		return _reshape(shape[first], first, goal[first], float(wrong))
	for i in shape.size():
		if flag(shape[i]) != flag(goal[i]):
			return _mv(CHISEL if flag(goal[i]) == "hole" else HAMMER, i, MIDDLE)
	return {}


## From one end, `right` parts there already right: draw the next one out, or
## drive it up into its neighbour.
static func _plan_end(shape: Array, goal: Array, last: bool, right: int) -> Dictionary:
	var n := shape.size()
	if right >= n or right >= goal.size():
		return {}
	var at := func(j: int) -> int: return n - 1 - j if last else j
	var i: int = at.call(right)
	var want: Array = goal[goal.size() - 1 - right] if last else goal[right]
	if mass(shape[i]) > mass(want):
		var thick := 0
		var fix := {}
		for j in right:
			var o: int = at.call(j)
			if t(shape[o]) >= 2 and flag(shape[o]) == "":
				thick += 1
				if w(shape[o]) > WIDEST / 2:
					return {}
				if fix.is_empty():
					fix = _mv(HAMMER, o, MIDDLE)   # spread flat, so the blow on the tip reaches past it
		if fix.is_empty():
			if flag(shape[i]) != "":
				fix = _mv(HAMMER, i, MIDDLE)
			elif t(shape[i]) < 2:
				fix = _mv(HAMMER, i, SIDE)
			else:
				fix = _mv(HAMMER, n - 1 if last else 0, TIP)
		fix["cost"] = float(thick) * 0.5
		return fix
	if right + 1 >= n:
		return {}
	var pair := right
	if mass(shape[i]) < mass(shape[at.call(right + 1)]):
		return {}
	if mass(shape[i]) > mass(shape[at.call(right + 1)]):
		pair = right + 1
		while pair + 1 < n and mass(shape[at.call(pair)]) != mass(shape[at.call(pair + 1)]):
			pair += 1
		if pair + 1 >= n:
			return {}
	var pi: int = at.call(pair)
	var qi: int = at.call(pair + 1)
	var p: Array = shape[pi]
	var q: Array = shape[qi]
	if flag(p) != "":
		return _mv(HAMMER, pi, MIDDLE, FLAT, 1.0)
	if flag(q) != "":
		return _mv(HAMMER, qi, MIDDLE, FLAT, 1.0)
	if t(p) > THICKEST / 2:
		return _mv(HAMMER, pi, MIDDLE, FLAT, 1.0)
	if not same_part(p, q):
		return _reshape(q, qi, p, 1.0)
	for j in pair:
		var o: int = at.call(j)
		if same_part(shape[o], shape[at.call(j + 1)]) and t(shape[o]) <= THICKEST / 2 and flag(shape[o]) == "":
			return _mv(HAMMER, o, SIDE if w(shape[o]) >= 2 else MIDDLE, FLAT, 1.0)   # or the blow would drive these two together
	return _mv(HAMMER, n - 1 if last else 0, TIP, END_B_UP if last else END_A_UP, 1.0)


## A sentence for a next move ("" for none).
static func say(mv: Dictionary, st: Dictionary) -> String:
	if mv.is_empty():
		return ""
	var c := int(mv["cell"])
	var i := part_of(c)
	if int(mv["post"]) >= EDGE_A:
		return "bend the end down over the anvil's edge"
	if int(mv["post"]) != FLAT:
		return "stand it on end and strike the top, to make it shorter and thicker"
	if str(mv["tool"]) == CHISEL:
		return "cut a strip off along its side with a chisel" if zone_of(c) == SIDE else "punch a hole with a chisel"
	match zone_of(c):
		TIP:
			return "strike its tip, to draw it out longer"
		SIDE:
			return "strike its side, to make it narrower and thicker"
	match flag(st["shape"][i]):
		"loose":
			return "strike it all over, to squeeze the slag out"
		"hole":
			return "strike the hole, to close it"
	return "strike its middle, to spread it wider and thinner"
