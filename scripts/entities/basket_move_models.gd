class_name BasketMoveModels
extends RefCounted
## Baskets twined up round stakes, coiled ones stitched round to round, and the
## bark hive's tube (SoftMoveModels; plan approved by Block, 2026-12-29).
## A basket is {"r", "h"} in metres: its floor is woven from the middle out,
## then its wall up. The places go round it, round after round.

const STAKES := 16
const ROW := 0.028          # m: one turn of the weavers
const HOLE := Color8(52, 40, 26)
const WHITE := [Color8(226, 218, 200), Color8(214, 206, 188), Color8(232, 226, 212)]
const TAN := [Color8(178, 126, 80), Color8(166, 114, 70), Color8(186, 136, 90)]


static func size(s: Dictionary) -> Vector3:
	var r := float(s["r"])
	if str(s["form"]) == "tube":
		return Vector3(float(s["h"]) * 0.5 + 0.08, r * 2.0, r * 1.6)
	var out := r + float(s["h"]) if str(s["form"]) == "basket" else r + 0.03
	return Vector3(out, float(s["h"]) + (0.16 if bool(s.get("strap", false)) else 0.06), out)


static func spots(s: Dictionary, look: String, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var r := float(s["r"])
	var h := float(s["h"])
	for k in n:
		match look:
			"spokes":
				out.append(SoftMoveModels.around(k, n, r * 0.9, 0.03))
			"twine_up":
				var p := _per_round(n)
				var at := _profile(s, (k / p + 0.5) / ceilf(float(n) / p) * (r + h))
				out.append(SoftMoveModels.around(k % p, p, at.x, at.y + 0.012))
			"rim":
				out.append(SoftMoveModels.around(k, n, r, h + 0.02))
			"coil_lay", "coil_holes", "coil_sew":
				out.append(_coil_at(s, (k + 0.5) / n) + Vector3(0, float(s["t"]) + 0.004, 0))
			"tube_roll":
				out.append(Vector3(0.0, 0.03 if k == 0 else r * 1.9, (0.0 if n == 1 else lerpf(-0.8, 0.8, float(k) / (n - 1))) * r))
			"tube_holes", "tube_sew":
				out.append(Vector3(((k + 0.5) / n - 0.5) * h * 0.9, r * 2.0 + 0.01, 0.0))
			"tube_cap":   # the cap on one end, then the bees' door at the other
				out.append(Vector3(-h * 0.5 + 0.06, r * 1.7, 0.0) if k == n - 1 else Vector3(h * 0.5 + 0.02, r * (1.0 if n < 3 else lerpf(1.5, 0.6, float(k) / (n - 2))), 0.0))
	return out


## How many places one round of the weavers has.
static func _per_round(n: int) -> int:
	return 4 if n >= 8 else 3 if n == 6 else n


## The radius and height `d` metres out from the middle, along floor and wall.
static func _profile(s: Dictionary, d: float) -> Vector2:
	var r := float(s["r"])
	return Vector2(d, 0.01) if d < r else Vector2(r, d - r)


static func build(to: Array, s: Dictionary, up: Dictionary, e: Dictionary) -> void:
	match str(s["form"]):
		"coil":
			_coil(to, s, up)
		"tube":
			_tube(to, s, up)
		_:
			if up.has("twine_up"):
				_woven(to, s, up, int(e.get("id", 0)))
			else:
				_spokes(to, s, up["spokes"])


## The bundles laid out from the middle: loose stalks where they aren't twisted
## up yet.
static func _spokes(to: Array, s: Dictionary, st: Dictionary) -> void:
	var l := (float(s["r"]) + float(s["h"])) * 0.92
	for j in STAKES:
		var a := TAU * (j + 0.5) / STAKES
		var dir := Vector3(cos(a), 0, sin(a))
		if (st["did"] as Array).has(mini(int(st["n"]) - 1, j * int(st["n"]) / STAKES)):
			SoftMoveModels.cord(to, dir * 0.015 + Vector3(0, 0.014, 0), dir * l + Vector3(0, 0.014, 0), 0.012, st["pal"], j)
			continue
		for q in 3:
			var b := a + (SoftMoveModels.rnd(j, q) - 0.5) * 0.55
			var from := Vector3(cos(b), 0, sin(b)) * l * (0.15 + 0.3 * SoftMoveModels.rnd(j, q, 3))
			SoftMoveModels.cord(to, from + Vector3(0, 0.006, 0), from + Vector3(cos(a), 0, sin(a)) * l * 0.55 + Vector3(0, 0.006 + 0.008 * q, 0), 0.006, st["pal"], j * 3 + q)


## Floor and wall as far as they are woven, the stakes standing out of them.
static func _woven(to: Array, s: Dictionary, up: Dictionary, seed: int) -> void:
	var st: Dictionary = up["twine_up"]
	var grass: Array = up["spokes"]["pal"]
	var r := float(s["r"])
	var h := float(s["h"])
	var v := float(s.get("v", 0.02))
	var n := int(st["n"])
	var p := _per_round(n)
	var round_m := (r + h) / ceilf(float(n) / p)
	var m := ceili(r / v)
	for x in range(-m, m):
		for z in range(-m, m):
			var c := Vector2(x + 0.5, z + 0.5) * v
			var d := c.length()
			if d >= r:
				continue
			var sec := SoftMoveModels.sector(c.x, c.y, p)
			var ring := floori(d / v)
			var k := floori(d / round_m) * p + sec
			var turn := floori(fposmod(atan2(c.y, c.x), TAU) / TAU * STAKES)
			if (st["did"] as Array).has(mini(k, n - 1)):
				SoftMoveModels.box(to, Vector3(x * v, 0.0, z * v), Vector3((x + 1) * v, 0.016 + 0.004 * ((ring + turn) % 2), (z + 1) * v), _weave(grass, st["pal"], turn, ring))
			if d < r - v:
				continue
			for j in ceili(h / ROW):   # the wall on the floor's outer ring
				k = mini(floori((r + (j + 0.5) * ROW) / round_m) * p + sec, n - 1)
				if not (st["did"] as Array).has(k):
					break
				var o := Vector3(c.x, 0, c.y).normalized() * (0.012 if (st["loose"] as Array).has(k) else 0.003 * ((j + turn) % 2))
				SoftMoveModels.box(to, Vector3(x * v, j * ROW, z * v) + o, Vector3((x + 1) * v, minf(h, (j + 1) * ROW), (z + 1) * v) + o, _weave(grass, st["pal"], turn, j + 3))
	var rim: Dictionary = up.get("rim", {})
	for j in STAKES:
		var a := TAU * (j + 0.5) / STAKES
		var dir := Vector3(cos(a), 0, sin(a))
		var sec := SoftMoveModels.sector(dir.x, dir.z, p)
		var d := 0.0
		for q in ceili(float(n) / p):
			if (st["did"] as Array).has(mini(q * p + sec, n - 1)):
				d = (q + 1) * round_m
		var turned := not rim.is_empty() and (rim["did"] as Array).has(mini(int(rim["n"]) - 1, j * int(rim["n"]) / STAKES))
		while d < r + h + (0.0 if turned else 0.05):
			var at := _profile(s, d)
			SoftMoveModels.cube(to, dir * at.x + Vector3(0, at.y + 0.008, 0), 0.008, SoftMoveModels.tone(grass, floori(d / 0.02), j, seed))
			d += 0.017
	if rim.is_empty():
		return
	for j in STAKES * 2:
		var k := mini(int(rim["n"]) - 1, j * int(rim["n"]) / (STAKES * 2))
		if (rim["did"] as Array).has(k):
			SoftMoveModels.cube(to, SoftMoveModels.around(j, STAKES * 2, r + 0.002, h + (0.014 if (rim["loose"] as Array).has(k) else 0.002)), maxf(0.014, r * 0.11), SoftMoveModels.tone(grass, j, 7).darkened(0.12 * (j % 2)))
	if bool(s.get("strap", false)) and bool(rim["full"]):
		for j in 26:
			var a := PI * (j + 0.5) / 26.0
			SoftMoveModels.cube(to, Vector3(cos(a) * r, h + sin(a) * 0.14, 0), 0.01, SoftMoveModels.tone(st["pal"], j, 3).darkened(0.12 * (j % 2)))


## The grass over and under the stakes, the twine that holds it now and then.
static func _weave(grass: Array, twine: Array, turn: int, row: int) -> Color:
	if row % 3 == 1 and turn % 2 == 0:
		return SoftMoveModels.tone(twine, turn, row)
	var c := SoftMoveModels.tone(grass, turn, row)
	return c.darkened(0.2) if (turn + row) % 2 == 0 else c


# --- coiled ---------------------------------------------------------------

## Where the coil lies `u` (0 to 1) of the way along: flat rounds out from the
## middle, then up. "t" is how thick it is.
static func _coil_at(s: Dictionary, u: float) -> Vector3:
	var t := float(s["t"])
	var flat := roundi(float(s["r"]) / t)
	var q := u * (flat + roundi(float(s["h"]) / t))
	var a := TAU * fposmod(q, 1.0)
	var r := (minf(floorf(q), flat - 1) + 0.5) * t
	return Vector3(cos(a) * r, maxf(0.0, floorf(q) - flat + 1) * t, sin(a) * r)


static func _coil(to: Array, s: Dictionary, up: Dictionary) -> void:
	var t := float(s["t"])
	var flat := roundi(float(s["r"]) / t)
	var all := flat + roundi(float(s["h"]) / t)
	var lay: Dictionary = up["coil_lay"]
	if not bool(lay["full"]):   # the handfuls still to go in
		for i in 9:
			SoftMoveModels.cord(to, Vector3(-float(s["r"]) - 0.04 - 0.022 * (i % 4), 0.01 + 0.018 * floorf(i / 4.0), -0.17), Vector3(-float(s["r"]) - 0.04 - 0.022 * (i % 4), 0.01 + 0.018 * floorf(i / 4.0), 0.17), 0.01, lay["pal"], i)
	for q in all:
		var r := (mini(q, flat - 1) + 0.5) * t
		var m := maxi(5, roundi(TAU * r / 0.036))
		for i in m:
			var u := (q + (i + 0.5) / m) / all
			if not _on(lay, u):
				continue
			var p := _coil_at(s, u)
			var slack := up.size() == 1
			if slack:
				p.y += 0.006 * SoftMoveModels.rnd(q, i)
			if _slack(lay, u):
				p += Vector3(p.x, 0, p.z).normalized() * 0.014
			var c := SoftMoveModels.tone(lay["pal"], i, q)
			SoftMoveModels.box(to, p + Vector3(-0.02, 0.0, -0.02), p + Vector3(0.02, t * (0.94 if slack else 1.0), 0.02), c.darkened(0.16) if (i + q) % 3 == 0 else c)
			var sewn := up.has("coil_sew") and _on(up["coil_sew"], u)
			if sewn and i % 2 == 0:
				var g := 0.0235 + (0.008 if _slack(up["coil_sew"], u) else 0.0)
				var sc := SoftMoveModels.tone(up["coil_sew"]["pal"], i, q)
				SoftMoveModels.box(to, p + Vector3(-g, 0.004, -0.007), p + Vector3(g, t + 0.004, 0.007), sc)
				SoftMoveModels.box(to, p + Vector3(-0.007, 0.004, -g), p + Vector3(0.007, t + 0.004, g), sc)
			elif not sewn and i % 2 == 0 and up.has("coil_holes") and _on(up["coil_holes"], u):
				SoftMoveModels.box(to, p + Vector3(-0.006, t - 0.002, -0.006), p + Vector3(0.006, t + 0.003, 0.006), HOLE)


static func _on(st: Dictionary, u: float) -> bool:
	return (st["did"] as Array).has(mini(int(st["n"]) - 1, floori(u * int(st["n"]))))


static func _slack(st: Dictionary, u: float) -> bool:
	return (st["loose"] as Array).has(mini(int(st["n"]) - 1, floori(u * int(st["n"]))))


# --- the bark hive --------------------------------------------------------

## A tube of bark lying on its side, its seam on top: the sheet curls up round
## it, is pierced and sewn along the seam, then capped at one end.
static func _tube(to: Array, s: Dictionary, up: Dictionary) -> void:
	var r := float(s["r"])
	var h := float(s["h"])
	var roll: Dictionary = up["tube_roll"]
	var share := (roll["did"] as Array).size() / float(roll["n"])
	var m := 22
	for j in m:   # strips of bark from one edge to the other, flat to round
		var f := (j + 0.5) / m
		var a := (f - 0.5) * TAU * share
		var bend := r / maxf(share, 0.001)
		var at := Vector3(0, bend * (1.0 - cos(a)), bend * sin(a)) if share > 0.0 else Vector3(0, 0, (f - 0.5) * TAU * r)
		at.y = minf(at.y, r * 2.0) + 0.008
		for i in 8:
			var x := (i / 8.0 - 0.5) * h
			var c := SoftMoveModels.tone(WHITE, i, j)
			if SoftMoveModels.rnd(i, j) > 0.86:
				c = Color8(110, 102, 94)   # the bark's dark marks
			SoftMoveModels.box(to, at + Vector3(x, -0.008, -0.03), at + Vector3(x + h / 8.0, 0.006, 0.03), c)
			if share < 1.0:   # its brown inside, till the edges meet
				var to_mid := at + Vector3(x, 0.006 * cos(a), -0.006 * sin(a))
				SoftMoveModels.box(to, to_mid - Vector3(0, 0.006, 0.026), to_mid + Vector3(h / 8.0, 0.006, 0.026), SoftMoveModels.tone(TAN, i, j))
	for look in ["tube_holes", "tube_sew"]:
		if not up.has(look):
			continue
		var st: Dictionary = up[look]
		for j in 12:
			var u := (j + 0.5) / 12.0
			if not _on(st, u):
				continue
			var p := Vector3((u - 0.5) * h * 0.92, r * 2.0 + 0.017, 0)
			if look == "tube_sew":
				SoftMoveModels.box(to, p + Vector3(-0.009, -0.004, -0.045), p + Vector3(0.009, 0.01, 0.045), SoftMoveModels.tone(st["pal"], j, 2))
			elif not (up.has("tube_sew") and _on(up["tube_sew"], u)):
				for z in [-0.035, 0.035]:
					SoftMoveModels.box(to, p + Vector3(-0.007, -0.002, z - 0.007), p + Vector3(0.007, 0.002, z + 0.007), HOLE)
	if not up.has("tube_cap"):
		return
	var cap: Dictionary = up["tube_cap"]
	var n := int(cap["n"])
	for y in 10:   # the cap goes on from the top down
		var k := mini(n - 2, y * (n - 1) / 10)
		if not (cap["did"] as Array).has(k):
			continue
		var yy := r * 2.0 * (1.0 - (y + 0.5) / 10.0)
		var w := sqrt(maxf(0.0, r * r - (yy - r) * (yy - r))) + 0.014
		SoftMoveModels.box(to, Vector3(h * 0.5, maxf(0.0, yy - r * 0.1), -w), Vector3(h * 0.5 + 0.022, yy + r * 0.1 + 0.012, w), SoftMoveModels.tone(TAN, y, 1))
	if (cap["did"] as Array).has(n - 1):
		SoftMoveModels.box(to, Vector3(-h * 0.5 - 0.002, r * 1.55, -0.035), Vector3(-h * 0.5 + 0.09, r * 2.0 + 0.02, 0.035), HOLE)
