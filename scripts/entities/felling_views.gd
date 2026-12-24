class_name FellingViews
extends RefCounted
## The look of felling (asked for by Block, first draft): the cuts in a
## standing tree as it is chopped (a notch growing on each side cut, the back
## cut's kerf), wood chips on the ground, the tree going over on its hinge
## (crown and all, gathering speed like a real falling stem, a bounce and a
## burst of dust and leaves where it lands), and the stump and log it leaves.
## Meshes are built here from the entity alone; EntityViews owns the nodes.
## Visual only: nothing here reads or changes game state.

const CUT_Y := 0.4            # height of the cut (TreeLogic.fell's stump height)
const FRESH := Color(0.88, 0.76, 0.54)       # fresh-cut sapwood
const FRESH_SHADE := Color(0.56, 0.43, 0.27) # the notch's sloped roof, facing down
const KERF := Color(0.18, 0.13, 0.08)        # the back cut's dark line
const CHIP := Color(0.66, 0.55, 0.38)
const TRUNK_TOP := 0.9        # and tapers to 0.9 of its base radius
const FALL_START := 0.10      # radians it is already tipping when the hinge goes
const FALL_RATE := 1.4        # speeds the fall up (1 = a real stem's, slow for play)
const SETTLE_S := 0.45        # bounce after it lands
const CROWN_FADE_S := 1.6     # the crown's leaves sink away after landing


## The radius of the trunk at height `y` (metres above the foot) by world
## angle, in `bins` steps round, from the trunk segments of the built tree:
## polygons whose corners are `corners_local` (the trunk mesh's base ring),
## so a patch on them hugs their flats. Empty when nothing is found.
static func trunk_profile(parts: Array, y: float, bins: int, corners_local: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(bins)
	var found := false
	for part in parts:
		var t: Transform3D = part[0]
		var ax := t.basis.y
		var h := ax.length()
		if h < 0.01:
			continue
		var y0 := t.origin.y - ax.y * 0.5
		var y1 := t.origin.y + ax.y * 0.5
		if y < y0 or y > y1 or Vector2(t.origin.x, t.origin.z).length() > 1.5:
			continue
		var r0 := t.basis.x.length()
		var rr := r0 * lerpf(1.0, TRUNK_TOP, (y - y0) / maxf(y1 - y0, 0.001))
		# The polygon's corners at this height, round the segment's own
		# axis (which can sit a little off the foot).
		var axis_at := t.origin + ax * ((y - t.origin.y) / maxf(ax.y, 0.001))
		var pts: Array = []
		for c in corners_local:
			var v := t.basis * c
			v.y = 0.0
			pts.append(Vector2(axis_at.x, axis_at.z) + Vector2(v.x, v.z).normalized() * rr)
		for b in bins:
			var phi := TAU * b / bins
			var d := Vector2(cos(phi), sin(phi))
			# Furthest crossing of the ray from the foot with the polygon's edges.
			for i in pts.size():
				var p0: Vector2 = pts[i]
				var p1: Vector2 = pts[(i + 1) % pts.size()]
				var e := p1 - p0
				var den := d.x * e.y - d.y * e.x
				if absf(den) < 1e-6:
					continue
				var tt := (p0.x * e.y - p0.y * e.x) / den
				var u := (p0.x * d.y - p0.y * d.x) / den
				if u >= -0.001 and u <= 1.001 and tt > out[b]:
					out[b] = tt
					found = true
	return out if found else PackedFloat32Array()


## The same profile from a model's points placed by `xf` (relative to the
## foot): its surfaces' vertices as drawn (TreeGirth.positions).
static func model_profile(surfaces: Array[PackedVector3Array], xf: Transform3D, y: float, bins: int, max_r: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(bins)
	var found := false
	if surfaces.is_empty():
		return PackedFloat32Array()
	# Per bin, the vertex nearest the height (a model's rings are sparse).
	var near := PackedFloat32Array()
	near.resize(bins)
	near.fill(INF)
	for vs in surfaces:
		for v in vs:
			var p := xf * v
			var dy := absf(p.y - y)
			if dy > 0.3:
				continue
			var d := Vector2(p.x, p.z).length()
			if d > max_r:
				continue
			var b := posmod(int(round(atan2(p.z, p.x) / TAU * bins)), bins)
			if dy < near[b] - 0.02 or (dy < near[b] + 0.02 and d > out[b]):
				near[b] = minf(dy, near[b])
				out[b] = d
				found = true
	if not found:
		return PackedFloat32Array()
	# Fill bins no vertex fell in from their neighbours.
	for pass_n in 2:
		for b in bins:
			if out[b] <= 0.0:
				out[b] = maxf(out[(b + 1) % bins], out[(b + bins - 1) % bins])
	return out


static func _profile_at(prof: PackedFloat32Array, phi: float, fallback: float) -> float:
	if prof.is_empty():
		return fallback
	var n := prof.size()
	var f := posmod(phi, TAU) / TAU * n
	var i := int(floor(f)) % n
	var r := lerpf(prof[i], prof[(i + 1) % n], f - floor(f))
	return r if r > 0.0 else fallback


## The cuts on a standing tree (`e` with its `cuts` per side), on a trunk of
## profile `prof` (from `trunk_profile`), in the tree's own frame (foot at
## the origin, upright). Each side cut shows as a notch mouth on the bark:
## the fresh floor and its shaded roof, deeper as cuts add up; once the
## notch is made, cuts from the far side open the back cut's kerf a little
## above it, wider round the trunk with every cut. Null when uncut.
static func cut_mesh(e: Dictionary, prof: PackedFloat32Array) -> ArrayMesh:
	if int(e.get("chops", 0)) <= 0:
		return null
	var r := float(e["radius"])
	if not prof.is_empty():
		# Size the cuts to the trunk as drawn (a model's can be thicker).
		var sum := 0.0
		for v in prof:
			sum += v
		r = maxf(r, sum / prof.size())
	var cuts: Array = e["cuts"]
	var notch := int(e.get("notch", -1))
	var need := float(TreeLogic.notch_needed(e))
	var back_need := maxf(1.0, float(int(e["required"])) - need)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 8:
		var n := int(cuts[s])
		if n <= 0:
			continue
		var phi := TreeLogic.side_angle(s)
		var is_back := notch >= 0 and TreeLogic.side_distance(s, notch) >= 3
		if is_back:
			continue
		var k := clampf(n / need, 0.0, 1.0)
		if s == notch:
			k = 1.0
		_notch_mouth(st, prof, phi, r, k)
	if notch >= 0:
		var k := clampf(TreeLogic.back_cut(e) / back_need, 0.0, 1.0)
		if k > 0.0:
			var back_phi := TreeLogic.side_angle(notch) + PI
			_kerf(st, prof, back_phi, r, k)
	st.generate_normals()
	return st.commit()


## A notch mouth seen on the bark, facing world angle `phi`, `k` of the way
## to a full notch (a third of the way into the trunk): the bottom edge is
## level at CUT_Y; the top edge rises to its height at the front, meeting the
## bottom where the cut runs out at the sides (a plane through a cylinder).
static func _notch_mouth(st: SurfaceTool, prof: PackedFloat32Array, phi: float, r: float, k: float) -> void:
	var depth := r * lerpf(0.15, 0.6, k)           # how far in the notch goes (a third of the trunk)
	var high := r * lerpf(0.3, 1.25, k)            # mouth height at the front (an open-face notch)
	var half := acos(clampf(1.0 - depth / r, -1.0, 1.0))   # half the mouth's width, as an angle
	var steps := 10
	var floor_h := high * 0.42   # the lit floor shows as the lower band from above
	for i in steps:
		var a0 := -half + 2.0 * half * i / steps
		var a1 := -half + 2.0 * half * (i + 1) / steps
		var t0 := (cos(a0) - cos(half)) / maxf(1.0 - cos(half), 0.001)
		var t1 := (cos(a1) - cos(half)) / maxf(1.0 - cos(half), 0.001)
		var p0 := _on_bark(prof, phi + a0, r, CUT_Y)
		var p1 := _on_bark(prof, phi + a1, r, CUT_Y)
		var m0 := _on_bark(prof, phi + a0, r, CUT_Y + floor_h * t0)
		var m1 := _on_bark(prof, phi + a1, r, CUT_Y + floor_h * t1)
		var q0 := _on_bark(prof, phi + a0, r, CUT_Y + high * t0)
		var q1 := _on_bark(prof, phi + a1, r, CUT_Y + high * t1)
		_quad(st, p0, p1, m1, m0, FRESH, FRESH, FRESH.darkened(0.08), FRESH.darkened(0.08))
		_quad(st, m0, m1, q1, q0, FRESH_SHADE.darkened(0.55), FRESH_SHADE.darkened(0.55), FRESH_SHADE.darkened(0.2), FRESH_SHADE.darkened(0.2))
		# A thin dark seam where the roof meets the floor deep inside.
		var s0 := _on_bark(prof, phi + a0, r, CUT_Y + floor_h * t0 + 0.012 * t0, 0.0015)
		var s1 := _on_bark(prof, phi + a1, r, CUT_Y + floor_h * t1 + 0.012 * t1, 0.0015)
		var u0 := _on_bark(prof, phi + a0, r, CUT_Y + floor_h * t0 - 0.006 * t0, 0.0015)
		var u1 := _on_bark(prof, phi + a1, r, CUT_Y + floor_h * t1 - 0.006 * t1, 0.0015)
		_quad(st, u0, u1, s1, s0, KERF, KERF, KERF, KERF)


## The back cut's kerf: a dark line a little above the notch's floor, from
## the back of the trunk round both ways, `k` of the way to the hinge, with
## a pale lip of fresh wood under it.
static func _kerf(st: SurfaceTool, prof: PackedFloat32Array, phi: float, r: float, k: float) -> void:
	var half := lerpf(0.25, 2.3, k)   # round toward the notch, stopping short of it
	var y := CUT_Y + r * 0.12
	var steps := 16
	for i in steps:
		var a0 := -half + 2.0 * half * i / steps
		var a1 := -half + 2.0 * half * (i + 1) / steps
		var w := 0.014
		_quad(st, _on_bark(prof, phi + a0, r, y - w * 0.5), _on_bark(prof, phi + a1, r, y - w * 0.5),
			_on_bark(prof, phi + a1, r, y + w * 0.5), _on_bark(prof, phi + a0, r, y + w * 0.5), KERF, KERF, KERF, KERF)
		_quad(st, _on_bark(prof, phi + a0, r, y - w * 0.5 - 0.01), _on_bark(prof, phi + a1, r, y - w * 0.5 - 0.01),
			_on_bark(prof, phi + a1, r, y - w * 0.5), _on_bark(prof, phi + a0, r, y - w * 0.5), FRESH.darkened(0.3), FRESH.darkened(0.3), FRESH.darkened(0.15), FRESH.darkened(0.15))


static func _on_bark(prof: PackedFloat32Array, phi: float, r: float, y: float, out := 0.006) -> Vector3:
	# A little proud of the bark (more on thick trunks), so no corner of the
	# drawn trunk pokes through.
	var rr := _profile_at(prof, phi, r) + out + r * 0.06
	return Vector3(cos(phi) * rr, y, sin(phi) * rr)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	for v in [[a, ca], [c, cc], [b, cb], [a, ca], [d, cd], [c, cc]]:
		st.set_color(v[1])
		st.add_vertex(v[0])


## Wood chips lying round a tree being cut or a stump: `count` small flat
## flakes, most of them out on the sides that were cut (`sides`: weights per
## side, any scale; empty for all round), placed from `seed_n`. In the frame
## of the tree's foot; `ground` gives each chip's height there (or 0).
static func chips_mesh(count: int, r: float, sides: Array, seed_n: int) -> ArrayMesh:
	if count <= 0:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var total := 0.0
	for w in sides:
		total += float(w)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var phi := rng.randf() * TAU
		if total > 0.0:
			var pick := rng.randf() * total
			for s in sides.size():
				pick -= float(sides[s])
				if pick <= 0.0:
					phi = TreeLogic.side_angle(s) + rng.randf_range(-0.7, 0.7)
					break
		var d := r * 1.2 + pow(rng.randf(), 1.6) * 1.4
		var c := Vector3(cos(phi) * d, 0.012 + rng.randf() * 0.006, sin(phi) * d)
		var size := rng.randf_range(0.018, 0.045)
		var turn := rng.randf() * TAU
		var u := Vector3(cos(turn), 0, sin(turn)) * size
		var v := Vector3(-sin(turn), 0, cos(turn)) * size * rng.randf_range(0.35, 0.6)
		var col := CHIP.darkened(rng.randf_range(0.0, 0.25))
		var tip := Vector3(0, rng.randf_range(0.0, 0.015), 0)
		_quad(st, c - u - v, c + u - v + tip, c + u + v + tip, c - u + v, col, col.lightened(0.05), col.lightened(0.05), col)
	st.generate_normals()
	return st.commit()


## Torn hinge splinters standing up from the stump's top along the hinge
## (across the fall, a little toward it) and root buttresses round its foot,
## in the stump node's frame (foot at the origin). `fall` is the fall
## direction (or zero), `h` the stump's height.
static func stump_extras(e: Dictionary) -> ArrayMesh:
	var r := float(e["radius"])
	var h := float(e["height"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(round(absf((e["pos"] as Vector3).x * 73.0 + (e["pos"] as Vector3).z * 131.0)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := Vector3.ZERO
	if e.has("fall"):
		f = e["fall"]
		f.y = 0.0
	if f.length() > 0.01:
		f = f.normalized()
		var s := Vector3(-f.z, 0.0, f.x)
		var centre := f * r * 0.1
		for i in 7:
			var o := rng.randf_range(-0.65, 0.65) * r
			var base := centre + s * o + Vector3(0, h, 0)
			var tall := rng.randf_range(0.03, 0.10) * (1.0 - absf(o) / r)
			var w := rng.randf_range(0.008, 0.02)
			var lean := f * rng.randf_range(0.0, 0.03)
			_sliver(st, base, base + Vector3(0, tall, 0) + lean, s, w, FRESH.darkened(rng.randf_range(0.0, 0.2)))
	# Root buttresses: low ridges of bark running out from the foot.
	var bark := (TreeLogic.SPECIES[e["species"]]["bark"] as Color).darkened(0.1)
	var start := rng.randf() * TAU
	for i in 4:
		var a := start + TAU * i / 4.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var reach := r * rng.randf_range(0.3, 0.5)
		var p0 := d * r * 1.1
		var p1 := d * (r * 1.1 + reach) - Vector3(0, 0.02, 0)
		var w := r * 0.35
		var top := Vector3(0, h * 0.3, 0)
		# A ridge: two sloping faces from the ground up to the stump's side.
		_quad(st, p0 - side * w, p1, p1, p0 + top, bark, bark, bark, bark.lightened(0.05))
		_quad(st, p0 + side * w, p0 + top, p1, p1, bark, bark.lightened(0.05), bark, bark)
	st.generate_normals()
	return st.commit()


static func _sliver(st: SurfaceTool, a: Vector3, b: Vector3, side: Vector3, w: float, col: Color) -> void:
	var tip := col.lightened(0.1)
	_quad(st, a - side * w, a + side * w, b + side * w * 0.3, b - side * w * 0.3, col, col, tip, tip)


## Branch stubs on a felled log (in its node's frame: axis along +y, butt at
## 0, top end at `length`): short broken-off limbs where the crown's boughs
## were, more toward the top, from the log's id.
static func log_stubs(e: Dictionary) -> ArrayMesh:
	var r := float(e["radius"])
	var length := float(e["length"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(e.get("id", 0)) * 977 + 5
	var bark := (TreeLogic.SPECIES[e["species"]]["bark"] as Color).darkened(0.05)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rng.randi_range(3, 6):
		var y := length * lerpf(0.35, 0.95, pow(rng.randf(), 0.6))
		var a := rng.randf() * TAU
		var rr := r * lerpf(1.0, 0.85, y / length)
		var d := Vector3(cos(a), 0, sin(a))
		var base := d * rr * 0.9 + Vector3(0, y, 0)
		var out := (d + Vector3(0, rng.randf_range(0.2, 0.6), 0)).normalized() * rng.randf_range(0.08, 0.22)
		var th := rr * rng.randf_range(0.12, 0.25)
		_stub(st, base, base + out, th, bark, FRESH.darkened(0.15))
	st.generate_normals()
	return st.commit()


static func _stub(st: SurfaceTool, a: Vector3, b: Vector3, th: float, bark: Color, end_col: Color) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	var n := 5
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var o0 := (u * cos(a0) + v * sin(a0)) * th
		var o1 := (u * cos(a1) + v * sin(a1)) * th
		_quad(st, a + o0, a + o1, b + o1 * 0.8, b + o0 * 0.8, bark, bark, bark, bark)
		for vv in [[b, end_col], [b + o1 * 0.8, end_col], [b + o0 * 0.8, end_col]]:
			st.set_color(vv[1])
			st.add_vertex(vv[0])


## The angle (radians from upright) of a falling stem `t` seconds after its
## hinge gave way, and whether it has landed: a rod pivoting at its foot,
## theta'' = 3 g sin(theta) / (2 L), from FALL_START, sped up by FALL_RATE,
## then a short damped bounce on the ground. `ground` is the angle it lands
## at (a little under a right angle, resting on its crown and the stump).
static func fall_angle(t: float, length: float, ground: float) -> Vector2:
	var k := 1.5 * 9.81 / maxf(length, 2.0) * FALL_RATE * FALL_RATE
	var th := FALL_START
	var w := 0.0
	var dt := 1.0 / 120.0
	var time := 0.0
	while time < t:
		Crumb.n = 17
		w += k * sin(th) * dt
		th += w * dt
		time += dt
		if th >= ground:
			var after := t - time
			var bounce := 0.07 * exp(-after * 7.0) * absf(sin(after * 14.0))
			return Vector2(ground - bounce, 1.0 if after >= SETTLE_S else 0.5)
	return Vector2(th, 0.0)


## Seconds a stem of `length` takes to land (for timing the swap to the log).
static func fall_time(length: float, ground: float) -> float:
	var t := 0.0
	while fall_angle(t, length, ground).y == 0.0 and t < 10.0:
		Crumb.n = 18
		t += 0.05
	return t


## How many chips lie round a stump (as many as the chops it took).
static func stump_chips(e: Dictionary) -> int:
	return mini(int(ceil(8.0 + float(e["radius"]) * 60.0)) * 3, 90)


## Chip weights per side for a stump: most on the notch side (the fall),
## some at the back cut, a few elsewhere.
static func stump_chip_sides(e: Dictionary) -> Array:
	var w := [1, 1, 1, 1, 1, 1, 1, 1]
	if e.has("fall"):
		var s := TreeLogic.side_of(Vector3.ZERO, e["fall"])
		w[s] = 6
		w[(s + 4) % 8] = 4
	return w


## The triangles of a model surface (`v` vertices, `idx` indices, or none
## for an unindexed surface) with any corner at or above `y_min`: a tree
## model without what lies below the cut (the stump's part and its roots),
## for drawing it going over. Packed arrays only (safe on a worker thread).
static func keep_above(v: PackedVector3Array, idx: PackedInt32Array, y_min: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := idx.size() if not idx.is_empty() else v.size()
	out.resize(n)
	var k := 0
	var i := 0
	while i + 2 < n:
		Crumb.n = 19
		var a := idx[i] if not idx.is_empty() else i
		var b := idx[i + 1] if not idx.is_empty() else i + 1
		var c := idx[i + 2] if not idx.is_empty() else i + 2
		if v[a].y >= y_min or v[b].y >= y_min or v[c].y >= y_min:
			out[k] = a
			out[k + 1] = b
			out[k + 2] = c
			k += 3
		i += 3
	out.resize(k)
	return out
