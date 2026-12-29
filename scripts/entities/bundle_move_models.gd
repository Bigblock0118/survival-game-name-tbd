class_name BundleMoveModels
extends RefCounted
## Sheaves, beds, tinder nests and other handfuls pulled into shape
## (SoftMoveModels; plan approved by Block, 2026-12-29): stalks lie scattered
## and each stroke draws some in. Looks only.

const STALKS := 42
const CRUST := [Color8(92, 84, 78), Color8(110, 102, 92), Color8(78, 70, 64)]


static func size(s: Dictionary) -> Vector3:
	var l := float(s["len"]) * 0.5
	match str(s["form"]):
		"bundle":
			return Vector3(l + 0.08, 0.14, maxf(0.24, float(s["r"]) * 3.0))
		"flask":
			return Vector3(l + 0.06, 0.2, 0.14)
	return Vector3(l + 0.03, 0.16, float(s.get("d", s["len"])) * 0.5 + 0.03)


static func spots(s: Dictionary, look: String, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var l := float(s["len"])
	var r := float(s.get("r", 0.05))
	var d := float(s.get("d", l))
	for k in n:
		var u := (k + 0.5) / n
		match look:
			"gather":   # from the one side, then the other
				out.append(Vector3((0.1 if k % 2 == 0 else -0.1) * l, 0.03, (0.14 + r) * (1.0 if k % 2 == 0 else -1.0)))
			"band":
				out.append(Vector3(_band_x(s), r * 2.0 + 0.012, (0.5 - u) * r * 1.6))
			"bed":
				out.append(Vector3((u - 0.5) * l, 0.07, 0.0))
			"nest", "crust", "pound":
				out.append(SoftMoveModels.around(k, n, l * 0.28, 0.06))
			"blow_up":
				out.append(Vector3((u - 0.62) * l * 0.8, 0.09, 0.0))
			"neck":
				out.append(Vector3(l * 0.36, 0.06, (0.5 - u) * 0.09))
	return out


static func _band_x(s: Dictionary) -> float:
	return float(s["len"]) * float(s.get("band", -0.22))


static func build(to: Array, s: Dictionary, up: Dictionary, e: Dictionary) -> void:
	var own: Array = SoftMoveModels.palette(str(s.get("of", e["src"]["item"])))
	var seed := int(e.get("id", 0))
	match str(s["form"]):
		"bundle":
			_bundle(to, s, up, own, seed)
		"bed":
			_bed(to, s, up["bed"], own, seed)
		"nest":
			_nest(to, s, up["nest"], own, seed)
		"fungus":
			_fungus(to, s, up, own)
		"flask":
			_flask(to, s, up, own)


## Stalks lying about, drawn in to one sheaf and tied. A short thick one (moss)
## is a pad.
static func _loose_stalk(to: Array, mid: Vector3, l: float, lean: float, r: float, pal: Array, seed: int) -> void:
	for i in 5:   # in a few steps, so that it lies askew
		var x := (i / 5.0 - 0.5) * l
		var c := SoftMoveModels.tone(pal, i, seed)
		SoftMoveModels.box(to, mid + Vector3(x, -r, (i - 2) * lean - r), mid + Vector3(x + l / 5.0, r, (i - 2) * lean + r), c.darkened(0.12) if (i + seed) % 2 == 0 else c)


## A handful of moss: soft lumps heaped on a pad.
static func _moss(to: Array, s: Dictionary, st: Dictionary, pal: Array, tied: bool, seed: int) -> void:
	var l := float(s["len"])
	var r := float(s["r"])
	for j in 110:
		var k := j % int(st["n"])
		var a := TAU * SoftMoveModels.rnd(j, 1, seed)
		var q := sqrt(SoftMoveModels.rnd(j, 2, seed))
		var fat := 0.011 + 0.007 * SoftMoveModels.rnd(j, 3, seed)
		var p := Vector3(cos(a) * q * l * 0.5, 0, sin(a) * q * r * 1.5)
		if (st["did"] as Array).has(k):
			var low := 0.72 if tied and absf(p.x) < 0.03 else 1.0
			p.y = fat + r * 1.7 * low * (1.0 - q * q) * SoftMoveModels.rnd(j, 4, seed)
			p.z *= low
		else:
			p = Vector3(p.x * 0.8, fat, p.z * 0.9 + (0.14 + r) * (1.0 if k % 2 == 0 else -1.0))
		SoftMoveModels.cube(to, p, fat, SoftMoveModels.tone(pal, j, 5).darkened(0.1 * (j % 3)))


static func _bundle(to: Array, s: Dictionary, up: Dictionary, pal: Array, seed: int) -> void:
	var st: Dictionary = up["gather"]
	var l := float(s["len"])
	var r := float(s["r"])
	var tied := up.has("band") and bool(up["band"]["full"])
	if bool(s.get("moss", false)):
		_moss(to, s, st, pal, tied, seed)
	for j in (0 if bool(s.get("moss", false)) else STALKS):
		var k := j % int(st["n"])
		var fat := r * 0.24
		if (st["did"] as Array).has(k):
			var a := TAU * SoftMoveModels.rnd(j, 1, seed)
			var q := sqrt(SoftMoveModels.rnd(j, 2, seed)) * r * 0.86
			var x := (SoftMoveModels.rnd(j, 3, seed) - 0.5) * l * (0.02 if tied else 0.1)
			var y := r + sin(a) * q
			# spread a little away from the band, pinched where it is tied
			for part in 6:
				var x0 := -l * 0.5 + x + part * l / 6.0
				var away := absf(x0 + l / 12.0 - _band_x(s)) / l
				var w := lerpf(0.78, 1.15, clampf(away * 1.6, 0.0, 1.0)) if up.has("band") and not (up["band"]["did"] as Array).is_empty() else 1.1
				SoftMoveModels.box(to, Vector3(x0, maxf(0.0, r + (y - r) * w - fat), cos(a) * q * w - fat), Vector3(x0 + l / 6.0, r + (y - r) * w + fat, cos(a) * q * w + fat), SoftMoveModels.tone(pal, j, part).darkened(0.12 * (j % 3)))
			continue
		var z := (0.05 + r + 0.2 * SoftMoveModels.rnd(j, 4, seed)) * (1.0 if k % 2 == 0 else -1.0)
		var x := (SoftMoveModels.rnd(j, 5, seed) - 0.5) * l * 0.5
		var lean := (SoftMoveModels.rnd(j, 6, seed) - 0.5) * 0.1
		_loose_stalk(to, Vector3(x, fat + 0.01 * (j % 3), z), l * 0.8, lean * 0.3, fat * 0.8, pal, j)
	if not up.has("band"):
		return
	var band: Dictionary = up["band"]
	var bx := _band_x(s)
	for k in band["did"]:
		var w := r * 0.86 + (0.014 if (band["loose"] as Array).has(k) else 0.007)
		for q in 2:
			SoftMoveModels.turn(to, bx + (int(k) * 2 + q - (int(band["n"]) - 0.5)) * 0.012, r, 0.0, w, 0.006, SoftMoveModels.tone(band["pal"], q, int(k)).darkened(0.16 * q))
	if tied:   # the knot, and its ends
		SoftMoveModels.cube(to, Vector3(bx, r * 1.95, 0.0), 0.014, SoftMoveModels.tone(band["pal"], 1, 1).darkened(0.1))
		SoftMoveModels.box(to, Vector3(bx - 0.006, r * 1.9, 0.0), Vector3(bx + 0.006, r * 1.9 + 0.01, 0.05), SoftMoveModels.tone(band["pal"], 2, 1))


## Flattened stalks shaken up into a deep bed, one part after the other.
static func _bed(to: Array, s: Dictionary, st: Dictionary, pal: Array, seed: int) -> void:
	var l := float(s["len"])
	var d := float(s["d"])
	_pile(to, l, d, func(u: float, q: float) -> float:
		if not (st["did"] as Array).has(mini(int(st["n"]) - 1, floori(u * int(st["n"])))):
			return 0.0
		var edge := maxf(absf(u - 0.5), absf(q - 0.5)) * 2.0
		return 0.07 * (1.0 - edge * edge * edge), pal, seed)
	for j in 170:
		var u := SoftMoveModels.rnd(j, 1, seed)
		var x := (u - 0.5) * l
		var z := (SoftMoveModels.rnd(j, 2, seed) - 0.5) * d
		var on := (st["did"] as Array).has(mini(int(st["n"]) - 1, floori(u * int(st["n"]))))
		var edge := 1.0 - pow(maxf(absf(x) / (l * 0.5), absf(z) / (d * 0.5)), 3.0)
		var y := 0.01 + (0.09 * edge * (0.6 + 0.4 * SoftMoveModels.rnd(j, 3, seed)) if on else 0.012 * SoftMoveModels.rnd(j, 3, seed))
		var half := 0.055 + 0.03 * SoftMoveModels.rnd(j, 4, seed)
		var w := 0.007 if on else 0.012
		var c := SoftMoveModels.tone(pal, j, 5, seed).lightened(0.06 if on else 0.0).darkened(0.1 * (j % 3))
		if SoftMoveModels.rnd(j, 6, seed) < 0.6 or not on:
			SoftMoveModels.box(to, Vector3(x - half, y - w * 0.8, z - w), Vector3(x + half, y + w * 0.8, z + w), c)
		else:
			SoftMoveModels.box(to, Vector3(x - w, y - w * 0.8, z - half), Vector3(x + w, y + w * 0.8, z + half), c)


## A heap in squares of 3 cm over a field, as high as `high` says at each place
## (0 to 1 across and along).
static func _pile(to: Array, w: float, d: float, high: Callable, pal: Array, seed: int) -> void:
	var nx := roundi(w / 0.03)
	var nz := roundi(d / 0.03)
	for x in nx:
		for z in nz:
			var y: float = high.call((x + 0.5) / nx, (z + 0.5) / nz)
			if y > 0.004:
				SoftMoveModels.box(to, Vector3((float(x) / nx - 0.5) * w, 0.0, (float(z) / nz - 0.5) * d),
					Vector3((float(x + 1) / nx - 0.5) * w, y * (0.7 + 0.3 * SoftMoveModels.rnd(x, z, seed)), (float(z + 1) / nz - 0.5) * d), SoftMoveModels.tone(pal, floori(x / 2.0), z, seed).darkened(0.18 + 0.08 * (x % 2)))


## Coarse pieces rubbed to a fine nest with a hollow in its middle.
static func _nest(to: Array, s: Dictionary, st: Dictionary, pal: Array, seed: int) -> void:
	var r := float(s["len"]) * 0.5
	_pile(to, r * 2.0, r * 2.0, func(u: float, q: float) -> float:
		var p := Vector2(u - 0.5, q - 0.5) * 2.0
		var far := p.length()
		if far > 0.94 or not (st["did"] as Array).has(SoftMoveModels.sector(p.x, p.y, int(st["n"]))):
			return 0.0
		return 0.02 + 0.045 * sin(clampf(far * 1.05, 0.0, 1.0) * PI * 0.85), pal, seed)
	for j in 190:
		var a := TAU * SoftMoveModels.rnd(j, 1, seed)
		var q := sqrt(SoftMoveModels.rnd(j, 2, seed))
		var p := Vector3(cos(a), 0, sin(a)) * q * r * 0.92
		if (st["did"] as Array).has(SoftMoveModels.sector(p.x, p.z, int(st["n"]))):
			var y := 0.02 + 0.05 * sin(clampf(q * 1.05, 0.0, 1.0) * PI * 0.85) * (0.7 + 0.4 * SoftMoveModels.rnd(j, 3, seed))
			var c := SoftMoveModels.tone(pal, j, 4, seed).lightened(0.12 * SoftMoveModels.rnd(j, 5, seed))
			if j % 2 == 0:
				SoftMoveModels.box(to, p + Vector3(-0.022, y - 0.003, -0.003), p + Vector3(0.022, y + 0.003, 0.003), c)
			else:
				SoftMoveModels.box(to, p + Vector3(-0.003, y - 0.003, -0.022), p + Vector3(0.003, y + 0.003, 0.022), c.darkened(0.15))
		elif j % 4 == 0:
			SoftMoveModels.box(to, p + Vector3(-0.045, 0.004 * (j % 3), -0.014), p + Vector3(0.045, 0.012 + 0.004 * (j % 3), 0.014), SoftMoveModels.tone(pal, j, 6, seed).darkened(0.1 * (j % 3)))


## A hoof fungus: the grey crust cut off, the soft inside beaten out thin.
static func _fungus(to: Array, s: Dictionary, up: Dictionary, _pal: Array) -> void:
	var r := float(s["len"]) * 0.5
	var felt := SoftMoveModels.palette("amadou")
	var crust: Dictionary = up["crust"]
	var beat: Dictionary = up.get("pound", {})
	var m := ceili(r / 0.02)
	for x in range(-m, m):
		for z in range(-m, m):
			var p := Vector2(x + 0.5, z + 0.5) * 0.02
			var q := p.length() / r
			var thin := not beat.is_empty() and (beat["did"] as Array).has(SoftMoveModels.sector(p.x, p.y, int(beat["n"])))
			if q > (1.0 if thin else 0.72):
				continue
			var bare := (crust["did"] as Array).has(SoftMoveModels.sector(p.x, p.y, int(crust["n"])))
			var y := 0.022 + 0.006 * SoftMoveModels.rnd(x, z) if thin else snappedf(0.05 + 0.06 * sqrt(maxf(0.0, 1.0 - q * q * 1.8)), 0.01) - (0.018 if bare else 0.0)
			var c := SoftMoveModels.tone(felt, x, z) if bare else SoftMoveModels.tone(CRUST, floori(p.length() / 0.03), 1)
			SoftMoveModels.box(to, Vector3(x * 0.02, 0.0, z * 0.02), Vector3((x + 1) * 0.02, y, (z + 1) * 0.02), c.lightened(0.1) if thin else c)


## A bladder lying on its side: limp, then blown up breath by breath, its neck
## tied round a stopper.
static func _flask(to: Array, s: Dictionary, up: Dictionary, pal: Array) -> void:
	var l := float(s["len"])
	var air: Dictionary = up["blow_up"]
	var full := (air["did"] as Array).size() / float(air["n"])
	var v := 0.02
	var m := roundi(l * 0.8 / v)
	for i in m:
		var x := -l * 0.5 + (i + 0.5) * v
		var u := (i + 0.5) / m
		var body := pow(maxf(0.0, sin(clampf(u * 1.12 + 0.06, 0.0, 1.0) * PI)), 0.5) if u < 0.8 else 0.3
		var r := maxf(0.026, 0.1 * body * lerpf(0.75, 1.0, full))
		var tall := maxf(0.022, 0.1 * body * lerpf(0.24, 1.0, full))
		for z in range(-ceili(r / v), ceili(r / v)):
			var zz := (z + 0.5) * v
			var h := sqrt(maxf(0.0, 1.0 - zz * zz / (r * r))) * tall
			if h <= 0.004:
				continue
			var c := SoftMoveModels.tone(pal, i, z)
			var up_y := h + tall - (0.008 * SoftMoveModels.rnd(i, z) if full < 1.0 else 0.0)
			SoftMoveModels.box(to, Vector3(x - v * 0.5, maxf(0.0, tall - h), z * v), Vector3(x + v * 0.5, up_y, (z + 1) * v), c.lightened(0.1 * full))
	if not up.has("neck"):
		return
	var tie: Dictionary = up["neck"]
	SoftMoveModels.cord(to, Vector3(l * 0.3, 0.026, 0), Vector3(l * 0.45, 0.026, 0), 0.016, WorkpieceModels.FRESH_WOOD, 1)   # the stopper
	for k in tie["did"]:
		var w := 0.044 if (tie["loose"] as Array).has(k) else 0.036
		SoftMoveModels.turn(to, l * 0.26 + int(k) * 0.013, 0.026, 0.0, w, 0.006, SoftMoveModels.tone(tie["pal"], int(k), 1).darkened(0.16 * (int(k) % 2)))
