class_name NetMoveModels
extends RefCounted
## Nets knotted row by row, the rope ladder and the pit cover (SoftMoveModels;
## plan approved by Block, 2026-12-29). A net is {"w", "d", "eye"} in metres,
## its top line along the far edge. Looks only.

const WHITE := [Color8(226, 218, 200), Color8(214, 206, 188), Color8(232, 226, 212)]


static func size(s: Dictionary) -> Vector3:
	return Vector3(float(s["w"]) * 0.5 + 0.05, 0.1, float(s["d"]) * 0.5 + 0.05)


static func spots(s: Dictionary, look: String, n: int) -> PackedVector3Array:
	var w := float(s["w"])
	var d := float(s["d"])
	if look in ["mesh", "litter"]:
		return SoftMoveModels.rows(n, w, d, 0.035)
	var out := PackedVector3Array()
	for k in n:
		var x := ((k + 0.5) / n - 0.5) * w
		match look:
			"floats":
				out.append(Vector3(x, 0.06, -d * 0.5))
			"sinkers":
				out.append(Vector3(x, 0.06, d * 0.5))
			"staves":
				out.append(Vector3(w * (-0.5 if k * 2 < n else 0.5), 0.06, d * (-0.3 if k % 2 == 0 else 0.3)))
			"rungs":
				out.append(Vector3(x, 0.04, d * (0.44 if k % 2 == 0 else -0.44)))
			"knot_rungs":
				out.append(Vector3(x, 0.05, d * (0.36 if k % 2 == 0 else -0.36)))
			"lattice":   # one way first, then across
				var m := ceili(n / 2.0)
				out.append(Vector3(0.0, 0.03, ((k + 0.5) / m - 0.5) * d) if k < m else Vector3(((k - m + 0.5) / maxi(1, n - m) - 0.5) * w, 0.04, d * 0.1))
	return out


static func build(to: Array, s: Dictionary, up: Dictionary, e: Dictionary) -> void:
	match str(s["form"]):
		"net":
			_net(to, s, up)
		"ladder":
			_ladder(to, s, up)
		_:
			_cover(to, s, up, int(e.get("id", 0)))


static func _net(to: Array, s: Dictionary, up: Dictionary) -> void:
	var w := float(s["w"])
	var d := float(s["d"])
	var st: Dictionary = up["mesh"]
	var pal: Array = st["pal"]
	var n := int(st["n"])
	SoftMoveModels.cord(to, Vector3(-w * 0.5, 0.012, -d * 0.5), Vector3(w * 0.5, 0.012, -d * 0.5), 0.011, pal, 1)
	var nx := maxi(1, roundi(w / float(s["eye"])))
	var nz := maxi(1, roundi(d / float(s["eye"])))
	var ex := w / nx
	var ez := d / nz
	for k in n:
		if not (st["did"] as Array).has(k):
			continue
		var f := SoftMoveModels.row_of(k, n, w, d)
		var slack := (st["loose"] as Array).has(k)
		for i in range(roundi(f.x * nx), roundi((f.x + f.z) * nx)):
			for j in range(roundi(f.y * nz), roundi((f.y + f.w) * nz)):
				var p := Vector3((float(i + 1) / nx - 0.5) * w, 0.008, (float(j + 1) / nz - 0.5) * d)
				var c := SoftMoveModels.tone(pal, i, j)
				var r := 0.005 if not slack else 0.009
				SoftMoveModels.box(to, p + Vector3(-ex, -0.005, -r), p + Vector3(0, 0.003, r), c)
				SoftMoveModels.box(to, p + Vector3(-r, -0.005, -ez), p + Vector3(r, 0.003, 0), c.darkened(0.12))
				SoftMoveModels.cube(to, p + Vector3(0, 0.006, 0) + (Vector3(0.012, 0, 0.008) if slack else Vector3.ZERO), 0.0095, c.darkened(0.22))
	if not bool(st["full"]):   # the ball of cord it comes off
		var at := Vector3(w * 0.5 - 0.06, 0.0, d * 0.5 - 0.05)
		for q in 9:
			SoftMoveModels.cube(to, at + Vector3((SoftMoveModels.rnd(q, 1) - 0.5) * 0.06, 0.02 + 0.03 * SoftMoveModels.rnd(q, 2), (SoftMoveModels.rnd(q, 3) - 0.5) * 0.06), 0.018, SoftMoveModels.tone(pal, q, 9).darkened(0.08 * (q % 3)))
	else:
		SoftMoveModels.cord(to, Vector3(-w * 0.5, 0.012, d * 0.5), Vector3(w * 0.5, 0.012, d * 0.5), 0.011, pal, 2)
	for look in ["floats", "sinkers"]:
		if not up.has(look):
			continue
		var fl: Dictionary = up[look]
		for k in fl["did"]:
			var x := ((int(k) + 0.5) / int(fl["n"]) - 0.5) * w
			if look == "floats":   # a strip of bark folded over the line
				SoftMoveModels.box(to, Vector3(x - 0.05, 0.0, -d * 0.5 - 0.028), Vector3(x + 0.05, 0.034, -d * 0.5 + 0.028), WHITE[int(k) % 3])
				SoftMoveModels.box(to, Vector3(x - 0.05, 0.034, -d * 0.5 - 0.018), Vector3(x + 0.05, 0.044, -d * 0.5 + 0.018), WHITE[(int(k) + 1) % 3])
				SoftMoveModels.box(to, Vector3(x - 0.012, 0.03, -d * 0.5 - 0.029), Vector3(x - 0.002, 0.045, -d * 0.5 + 0.029), Color8(110, 102, 94))
			else:
				SoftMoveModels.box(to, Vector3(x - 0.034, 0.0, d * 0.5 - 0.024), Vector3(x + 0.034, 0.03, d * 0.5 + 0.026), SoftMoveModels.tone(fl["pal"], int(k), 1))
				SoftMoveModels.box(to, Vector3(x - 0.022, 0.03, d * 0.5 - 0.015), Vector3(x + 0.02, 0.042, d * 0.5 + 0.016), SoftMoveModels.tone(fl["pal"], int(k), 2))
				SoftMoveModels.turn(to, x, 0.02, d * 0.5, 0.029, 0.006, SoftMoveModels.tone(pal, int(k), 3))
	if up.has("staves"):
		var sv: Dictionary = up["staves"]
		for m in [-1.0, 1.0]:
			SoftMoveModels.cord(to, Vector3(m * w * 0.5, 0.02, -d * 0.62), Vector3(m * w * 0.5, 0.02, d * 0.62), 0.018, sv["pal"], 5)
		for k in sv["did"]:
			var p := spots(s, "staves", int(sv["n"]))[int(k)]
			for q in 4:
				SoftMoveModels.box(to, Vector3(p.x - 0.024, 0.0, p.z - 0.03 + q * 0.016), Vector3(p.x + 0.024, 0.044, p.z - 0.018 + q * 0.016), SoftMoveModels.tone(pal, q, 4).darkened(0.12 * (q % 2)))


static func _ladder(to: Array, s: Dictionary, up: Dictionary) -> void:
	var w := float(s["w"])
	var d := float(s["d"])
	var cut: Dictionary = up["rungs"]
	var wood: Array = cut["pal"]
	var knots: Dictionary = up.get("knot_rungs", {})
	for i in 10:
		var x := ((i + 0.5) / 10.0 - 0.5) * w
		var done := (cut["did"] as Array).has(mini(int(cut["n"]) - 1, i * int(cut["n"]) / 10))
		if not done:   # as they were picked up: long, crooked, with their bark
			SoftMoveModels.cord(to, Vector3(x - 0.012, 0.012, -d * 0.62), Vector3(x + 0.012, 0.012, d * 0.62), 0.012, wood, i)
			continue
		SoftMoveModels.cord(to, Vector3(x, 0.014, -d * 0.46), Vector3(x, 0.014, d * 0.46), 0.012, wood, i)
		for m in [-1.0, 1.0]:
			SoftMoveModels.box(to, Vector3(x - 0.013, 0.0, m * d * 0.46 - 0.012), Vector3(x + 0.013, 0.028, m * d * 0.46 + 0.012), WorkpieceModels.FRESH_WOOD[i % 3])
			SoftMoveModels.box(to, Vector3(x - 0.013, 0.024, m * d * 0.36 - 0.01), Vector3(x + 0.013, 0.0275, m * d * 0.36 + 0.01), WorkpieceModels.FRESH_WOOD[(i + 1) % 3])
	if knots.is_empty():
		return
	var n := int(knots["n"])
	for m in 2:
		var z := d * (0.36 if m == 0 else -0.36)
		SoftMoveModels.cord(to, Vector3(-w * 0.54, 0.034, z), Vector3(w * 0.54, 0.034, z), 0.011, knots["pal"], m)
		for i in 10:
			var x := ((i + 0.5) / 10.0 - 0.5) * w
			var k := mini(n - 1, i * n / 10 / 2 * 2 + m)   # each place ties the rungs beside it
			if (knots["did"] as Array).has(k):
				var r := 0.024 if not (knots["loose"] as Array).has(k) else 0.034
				SoftMoveModels.box(to, Vector3(x - r, 0.0, z - 0.017), Vector3(x + r, 0.05, z + 0.017), SoftMoveModels.tone(knots["pal"], i, m).darkened(0.1))
				SoftMoveModels.box(to, Vector3(x - 0.017, 0.0, z - r), Vector3(x + 0.017, 0.05, z + r), SoftMoveModels.tone(knots["pal"], i, m + 2).darkened(0.24))


static func _cover(to: Array, s: Dictionary, up: Dictionary, seed: int) -> void:
	var w := float(s["w"])
	var d := float(s["d"])
	var st: Dictionary = up["lattice"]
	var n := int(st["n"])
	var m := ceili(n / 2.0)
	for k in n:
		var one := k < m
		for q in 2:
			var f := (((k if one else k - m) + (q + 0.5) * 0.5) / (m if one else maxi(1, n - m))) - 0.5
			if (st["did"] as Array).has(k):
				var lean := (SoftMoveModels.rnd(k, q) - 0.5) * 0.05
				if one:
					SoftMoveModels.cord(to, Vector3(-w * 0.52, 0.012, f * d + lean), Vector3(w * 0.52, 0.012, f * d - lean), 0.01, st["pal"], k * 2 + q)
				else:
					SoftMoveModels.cord(to, Vector3(f * w + lean, 0.03, -d * 0.52), Vector3(f * w - lean, 0.03, d * 0.52), 0.01, st["pal"], k * 2 + q)
			else:   # still in the heap beside it
				var z := d * 0.6 + (k * 2 + q) * 0.022
				var x := (SoftMoveModels.rnd(k, q, 5) - 0.5) * 0.16
				SoftMoveModels.cord(to, Vector3(x - w * 0.36, 0.01, z), Vector3(x + w * 0.36, 0.01, z + 0.025 * (q * 2 - 1)), 0.01, st["pal"], k * 2 + q)
	if not up.has("litter"):
		return
	var li: Dictionary = up["litter"]
	for q in 150:
		var x := SoftMoveModels.rnd(q, 1, seed) - 0.5
		var z := SoftMoveModels.rnd(q, 2, seed) - 0.5
		var k := 0
		for j in int(li["n"]):
			var f := SoftMoveModels.row_of(j, int(li["n"]), w, d)
			if x + 0.5 >= f.x and x + 0.5 < f.x + f.z and z + 0.5 >= f.y and z + 0.5 < f.y + f.w:
				k = j
		if (li["did"] as Array).has(k):
			var r := 0.018 + 0.016 * SoftMoveModels.rnd(q, 3)
			var y := 0.036 + 0.014 * SoftMoveModels.rnd(q, 4)
			SoftMoveModels.box(to, Vector3(x * w - r, y, z * d - r * 0.7), Vector3(x * w + r, y + 0.006, z * d + r * 0.7), SoftMoveModels.tone(li["pal"], q, 5))
