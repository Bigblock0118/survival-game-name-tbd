class_name LineMoveModels
extends RefCounted
## Cords and what is tied from them: fish lines, bowstrings, split roots,
## strings of beads, the rope halter and the sling (SoftMoveModels; plan
## approved by Block, 2026-12-29). Small ones are drawn larger than life, as
## the other small pieces are. Looks only.

const LEN := 0.6            # m: a line or string laid out straight
const HOOK_X := 0.17        # where the hook hangs on its line
const RING := 0.13          # m: a halter's loops
const BEAD_R := 0.15
const PALE_ROOT := [Color8(206, 172, 124), Color8(194, 158, 110), Color8(214, 184, 138)]


static func size(s: Dictionary) -> Vector3:
	match str(s["form"]):
		"halter":
			return Vector3(RING * 2.4 + 0.06, 0.08, RING * 1.6 + 0.1)
		"beads":
			return Vector3(BEAD_R + 0.05, 0.08, BEAD_R + 0.05)
		"sling":
			return Vector3(LEN * 0.6, 0.08, 0.16)
	return Vector3(LEN * 0.5, 0.08, 0.12)


static func spots(s: Dictionary, look: String, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in n:
		var u := (k + 0.5) / n
		match look:
			"hook_on":
				out.append(Vector3(HOOK_X - 0.03 + 0.05 * k, 0.03, 0))
			"gorge_ends":
				out.append(Vector3(0.0, 0.03, 0.1 if k % 2 == 0 else -0.1))
			"gorge_tie":
				out.append(Vector3(0.0, 0.05, 0.025 if k % 2 == 0 else -0.025))
			"thread":
				out.append(_ring_at(lerpf(0.18, 0.82, u)) + Vector3(0, 0.03, 0))
			"close_loop":
				out.append(_ring_at(0.0) + Vector3(0, 0.03, 0))
			"splice":   # round the one loop, then round the other
				var m := ceili(n / 2.0)
				out.append(_loop(k * 2 >= n, (k + 0.5) / m if k < m else (k - m + 0.5) / (n - m)) + Vector3(0, 0.03, 0))
			"cheeks":
				out.append([Vector3(0, 0.05, -RING * 0.55), Vector3(0, 0.05, RING * 0.55), Vector3(-RING * 2.0, 0.05, RING * 0.2), Vector3(-RING * 1.7, 0.05, RING * 1.1)][k % 4])
			"cut_pouch":
				out.append(SoftMoveModels.around(k, n, 0.1, 0.02))
			"braid":   # out from the pouch to one side, then the other
				var m := ceili(n / 2.0)
				out.append(Vector3(lerpf(0.1, 0.32, (k + 0.5) / m), 0.03, 0) if k < m else Vector3(-lerpf(0.1, 0.32, (k - m + 0.5) / (n - m)), 0.03, 0))
			_:
				out.append(Vector3((u - 0.5) * LEN * 0.92, 0.035, 0))
	return out


static func build(to: Array, s: Dictionary, up: Dictionary, e: Dictionary) -> void:
	match str(s["form"]):
		"line":
			_line(to, up["hook_on"], str(s["hook"]), bool(s.get("flip", false)), SoftMoveModels.palette(str(e["src"]["item"])))
		"gorge":
			_gorge(to, up, SoftMoveModels.palette(str(e["src"]["item"])))
		"string":
			_string(to, up)
		"root":
			_root(to, up)
		"beads":
			_beads(to, up, s, SoftMoveModels.palette(str(e["src"]["item"])))
		"halter":
			_halter(to, up, SoftMoveModels.palette(str(e["src"]["item"])))
		"sling":
			_sling(to, up)


## A line lying in gentle waves from x0 to x1.
static func _wavy(to: Array, x0: float, x1: float, pal: Array, r := 0.008) -> void:
	var m := maxi(1, roundi((x1 - x0) / 0.016))
	for i in m:
		var x := lerpf(x0, x1, (i + 0.5) / m)
		var fade := clampf((x1 - x) / 0.12, 0.0, 1.0)
		SoftMoveModels.cube(to, Vector3(x, r, sin(x * 22.0) * 0.035 * fade), r, SoftMoveModels.tone(pal, i, 1).darkened(0.16 * (i % 2)))


static func _wraps(to: Array, x: float, st: Dictionary, k: int, r: float, pal: Array) -> void:
	for q in 3:
		SoftMoveModels.turn(to, x + (q - 1) * 0.013, r, 0.0, r + (0.012 if (st["loose"] as Array).has(k) else 0.006), 0.006, SoftMoveModels.tone(pal, q, k).darkened(0.14 * (q % 2)))


static func _line(to: Array, st: Dictionary, hook: String, flip: bool, pal: Array) -> void:
	_wavy(to, -LEN * 0.46, HOOK_X - 0.02, pal)
	var near := (st["did"] as Array).size() / float(st["n"])
	SoftMoveModels.item(to, hook, Vector3(HOOK_X + 0.06 + 0.05 * (1.0 - near), 0.0, 0.0), 0.13, flip)
	for k in st["did"]:
		_wraps(to, HOOK_X - 0.03 + 0.05 * int(k), st, int(k), 0.014, pal)


static func _gorge(to: Array, up: Dictionary, pal: Array) -> void:
	var cut: Dictionary = up["gorge_ends"]
	var wood: Array = cut["pal"]
	for i in 14:
		var z := (i + 0.5 - 7.0) * 0.02
		var done := (cut["did"] as Array).has(0 if z > 0.0 else 1)
		var tip := (0.14 - absf(z)) / 0.14
		var r := 0.017 if not done else lerpf(0.004, 0.017, clampf(tip * 1.6, 0.0, 1.0))
		var c: Color = SoftMoveModels.tone(wood, i, 0) if not done or tip > 0.75 else WorkpieceModels.FRESH_WOOD[i % 3]
		SoftMoveModels.box(to, Vector3(-r, 0.017 - r, z - 0.01), Vector3(r, 0.017 + r, z + 0.01), c)
	if not up.has("gorge_tie"):
		_wavy(to, -LEN * 0.46, -0.1, pal)
		return
	var tie: Dictionary = up["gorge_tie"]
	_wavy(to, -LEN * 0.46, -0.015, pal)
	for k in tie["did"]:
		var z := 0.012 if int(k) == 0 else -0.012
		var r := 0.03 if (tie["loose"] as Array).has(k) else 0.023
		for q in 2:
			SoftMoveModels.box(to, Vector3(-r, 0.0, z - 0.011 + q * 0.012), Vector3(r, 0.017 + r, z - 0.001 + q * 0.012), SoftMoveModels.tone(pal, q, int(k)).darkened(0.16 * q))


## Strands lying apart, twisted into one from the left; sinew is shredded into
## fibres first.
static func _string(to: Array, up: Dictionary) -> void:
	var tw: Dictionary = up.get("twist_up", {})
	var sh: Dictionary = up.get("shred", {})
	var pal: Array = (sh if not sh.is_empty() else tw)["pal"]
	var m := 40
	for i in m:
		var u := (i + 0.5) / m
		var x := (u - 0.5) * LEN
		var k := mini(int(tw["n"]) - 1, floori(u * int(tw["n"]))) if not tw.is_empty() else -1
		if k >= 0 and (tw["did"] as Array).has(k):
			var r := 0.015 if (tw["loose"] as Array).has(k) else 0.0105
			var c := SoftMoveModels.tone(pal, i, 3)
			SoftMoveModels.box(to, Vector3(x - 0.0075, 0.0, -r), Vector3(x + 0.0075, r * 2.0, r * (0.2 if i % 2 == 0 else 1.0)), c)
			SoftMoveModels.box(to, Vector3(x - 0.0075, 0.002, -r * (1.0 if i % 2 == 0 else 0.2)), Vector3(x + 0.0075, r * 1.7, r), c.darkened(0.22))
			continue
		if not sh.is_empty() and not (sh["did"] as Array).has(mini(int(sh["n"]) - 1, floori(u * int(sh["n"])))):
			var w := 0.028 + 0.008 * SoftMoveModels.rnd(i, 1)   # still a dry flat sinew
			SoftMoveModels.box(to, Vector3(x - 0.0075, 0.0, -w), Vector3(x + 0.0075, 0.014, w), SoftMoveModels.tone(pal, floori(i / 3.0), 1).darkened(0.12))
			continue
		var strands := 7 if not sh.is_empty() else 3
		for q in strands:
			var z := (q - (strands - 1) * 0.5) * (0.016 if strands > 3 else 0.032) + 0.004 * sin(i * 0.7 + q * 2.0)
			SoftMoveModels.cube(to, Vector3(x, 0.008, z), 0.004 if strands > 3 else 0.0075, SoftMoveModels.tone(pal, i, q).darkened(0.14 * (i % 2)))
	if not tw.is_empty() and bool(tw["full"]):
		for side in [-1.0, 1.0]:   # a loop at each end
			for q in 10:
				var a := TAU * q / 10.0
				SoftMoveModels.cube(to, Vector3(side * (LEN * 0.5 + 0.016) + cos(a) * 0.02, 0.009, sin(a) * 0.024), 0.007, SoftMoveModels.tone(pal, q, 4))


static func _root(to: Array, up: Dictionary) -> void:
	var peel: Dictionary = up["peel"]
	var sp: Dictionary = up.get("split_root", {})
	var m := 34
	for i in m:
		var u := (i + 0.5) / m
		var x := (u - 0.5) * LEN
		var z := sin(u * 9.0) * 0.02
		var bare := (peel["did"] as Array).has(mini(int(peel["n"]) - 1, floori(u * int(peel["n"]))))
		var c := SoftMoveModels.tone(PALE_ROOT, i, 1) if bare else SoftMoveModels.tone(peel["pal"], i, 1).darkened(0.15)
		var r := 0.013 if bare else 0.017
		if not sp.is_empty() and (sp["did"] as Array).has(mini(int(sp["n"]) - 1, floori(u * int(sp["n"])))):
			for q in [-1.0, 1.0]:
				SoftMoveModels.box(to, Vector3(x - 0.009, 0.0, z + q * 0.024 - 0.008), Vector3(x + 0.009, 0.013, z + q * 0.024 + 0.008), c)
				SoftMoveModels.box(to, Vector3(x - 0.009, 0.013, z + q * 0.024 - 0.005), Vector3(x + 0.009, 0.0145, z + q * 0.024 + 0.005), c.lightened(0.18))
			continue
		SoftMoveModels.box(to, Vector3(x - 0.009, 0.0, z - r), Vector3(x + 0.009, r * 2.0, z + r), c)
		if bare and i % 4 == 0:
			SoftMoveModels.box(to, Vector3(x - 0.02, 0.0, z + 0.05), Vector3(x + 0.02, 0.006, z + 0.062), SoftMoveModels.tone(peel["pal"], i, 2))   # the peel beside it


# --- beads ----------------------------------------------------------------

static func _ring_at(u: float) -> Vector3:
	var a := TAU * u + PI * 0.5
	return Vector3(cos(a), 0, sin(a)) * BEAD_R


static func _beads(to: Array, up: Dictionary, s: Dictionary, pal: Array) -> void:
	var th: Dictionary = up["thread"]
	var n := int(th["n"])
	var closed := bool(up.get("close_loop", th)["full"])
	for i in 60:
		var u := (i + 0.5) / 60.0
		if not closed and (u < 0.035 or u > 0.965):
			continue   # the ends lie open
		SoftMoveModels.cube(to, _ring_at(u) + Vector3(0, 0.008, 0), 0.0075, SoftMoveModels.tone(pal, i, 1).darkened(0.16 * (i % 2)))
	if closed:
		SoftMoveModels.cube(to, _ring_at(0.0) + Vector3(0, 0.012, 0), 0.016, SoftMoveModels.tone(pal, 1, 2).darkened(0.1))
	var each := int(s.get("each", 1))
	for k in n:
		for q in each:
			var u := lerpf(0.18, 0.82, (k + (q + 0.5) / each) / n)
			var on := (th["did"] as Array).has(k)
			var p := _ring_at(u) if on else Vector3((k - (n - 1) * 0.5) * 0.05 + (q - (each - 1) * 0.5) * 0.016, 0, (q % 2) * 0.02 - 0.01)
			var c := SoftMoveModels.tone(th["pal"], k, q)
			var r := 0.017 if each == 1 else 0.012
			SoftMoveModels.box(to, p + Vector3(-r, 0.0, -r * 0.7), p + Vector3(r, r * 1.5, r * 0.7), c)
			SoftMoveModels.box(to, p + Vector3(-r * 0.7, 0.001, -r), p + Vector3(r * 0.7, r * 1.7, r), c.lightened(0.08))


# --- halter and sling -----------------------------------------------------

static func _loop(second: bool, f: float) -> Vector3:
	var a := TAU * f + (PI if second else 0.0)
	return Vector3((RING * 1.12 if second else -RING * 1.12) + cos(a) * RING, 0, sin(a) * RING * (1.25 if second else 1.0))


static func _halter(to: Array, up: Dictionary, pal: Array) -> void:
	var sp: Dictionary = up["splice"]
	var n := int(sp["n"])
	var m := ceili(n / 2.0)
	for side in 2:
		for i in 44:
			var f := (i + 0.5) / 44.0
			var k := mini(m - 1, floori(f * m)) if side == 0 else m + mini(n - m - 1, floori(f * (n - m)))
			var p := _loop(side == 1, f) + Vector3(0, 0.012, 0)
			if not (sp["did"] as Array).has(k):
				if (k == 0 or (sp["did"] as Array).has(k - 1)) and i % 2 == 0:
					SoftMoveModels.cube(to, p + Vector3(0.0, -0.004, 0.06), 0.008, SoftMoveModels.tone(pal, i, side).darkened(0.2))   # the end to be led round
				continue
			if (sp["loose"] as Array).has(k):
				p *= Vector3(1.0, 1.0, 1.14)
			SoftMoveModels.cube(to, p, 0.0125, SoftMoveModels.tone(pal, i, side).darkened(0.18 * (i % 2)))
	if not bool(sp["full"]):   # the rest of the rope, coiled up
		for i in 40:
			var a := TAU * i / 20.0
			SoftMoveModels.cube(to, Vector3(cos(a) * 0.05, 0.012 + 0.022 * floorf(i / 20.0), RING * 1.35 + sin(a) * 0.05), 0.011, SoftMoveModels.tone(pal, i, 5).darkened(0.18 * (i % 2)))
	if not up.has("cheeks"):
		return
	var ch: Dictionary = up["cheeks"]
	var at := spots({}, "cheeks", 4)
	for k in ch["did"]:
		if int(k) == 3:   # the lead rope
			for i in 26:
				SoftMoveModels.cube(to, Vector3(-RING * 2.05 + i * 0.013, 0.012, RING * 0.3 + minf(i, 10) * 0.012 + 0.02 * sin(i * 0.5)), 0.011, SoftMoveModels.tone(pal, i, 7).darkened(0.18 * (i % 2)))
			continue
		var p: Vector3 = at[int(k)]
		var r := 0.03 if (ch["loose"] as Array).has(k) else 0.024
		for q in 3:
			SoftMoveModels.box(to, Vector3(p.x - r, 0.0, p.z - 0.022 + q * 0.015), Vector3(p.x + r, 0.036, p.z - 0.01 + q * 0.015), SoftMoveModels.tone(pal, q, int(k)).darkened(0.18 * (q % 2)))
		SoftMoveModels.box(to, Vector3(p.x - 0.07 if int(k) < 2 else p.x, 0.004, p.z - 0.009), Vector3(p.x + 0.07, 0.022, p.z + 0.009), SoftMoveModels.tone(pal, 5, int(k)))


static func _sling(to: Array, up: Dictionary) -> void:
	var cut: Dictionary = up["cut_pouch"]
	var pal: Array = cut["pal"]
	for x in range(-8, 8):
		for z in range(-7, 7):
			var p := Vector2(x + 0.5, z + 0.5) * 0.02
			var inside := Vector2(p.x / 0.11, p.y / 0.066).length() < 1.0
			if not inside and (cut["did"] as Array).has(SoftMoveModels.sector(p.x, p.y, int(cut["n"]))):
				continue
			var edge := not inside and Vector2(p.x / 0.132, p.y / 0.088).length() < 1.0
			var c := SoftMoveModels.tone(pal, floori(x / 2.0), floori(z / 2.0))
			SoftMoveModels.box(to, Vector3(x * 0.02, 0.0, z * 0.02), Vector3((x + 1) * 0.02, 0.014, (z + 1) * 0.02), c.darkened(0.5) if edge else c if inside else c.darkened(0.12))
	if not up.has("braid"):
		return
	var br: Dictionary = up["braid"]
	var n := int(br["n"])
	var m := ceili(n / 2.0)
	for side in 2:
		var dir := 1.0 if side == 0 else -1.0
		for i in 26:
			var f := (i + 0.5) / 26.0
			var k := mini(m - 1, floori(f * m)) if side == 0 else m + mini(n - m - 1, floori(f * (n - m)))
			var x := dir * lerpf(0.08, 0.34, f)
			if (br["did"] as Array).has(k):
				var r := 0.0145 if (br["loose"] as Array).has(k) else 0.011
				SoftMoveModels.cube(to, Vector3(x, 0.012, 0.005 if i % 2 == 0 else -0.005), r, SoftMoveModels.tone(br["pal"], i, side).darkened(0.18 * (i % 2)))
			else:
				for q in 3:
					SoftMoveModels.cube(to, Vector3(x, 0.006, (q - 1) * 0.026 * (0.4 + f)), 0.006, SoftMoveModels.tone(br["pal"], i, q).darkened(0.12 * (i % 2)))
