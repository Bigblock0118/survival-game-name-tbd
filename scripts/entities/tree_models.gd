class_name TreeModels
extends RefCounted
## The shapes of standing trees, by species, modelled on the real trees
## (EntityViews draws them with its shared MultiMeshes). Each tree is built
## upright at the origin as lists of parts:
##   trunks   - trunk and thick limb segments (cylinder, slight taper)
##   branches - thinner limb ends (cylinder, strong taper)
##   cones    - the narrow dark cores of spruce whorls
##   clusters - leaf and needle clumps; EntityViews turns each into a clump
##              of leaf cards round a small dark core
##   sprays   - spruce branch cards (one drooping branch each)
## Each part is [Transform3D, Color, texture data]. Every tree is in leaf or
## needle and grows differently (both decided by Block): the tree's id seeds
## its limbs, proportions and lopsided crown. Clumps are shaded by where they
## sit in the crown (darker low and inside, lighter on top and outside), the
## way a real crown is lit.

const UNTEXTURED := Color(-1.0, 0.0, 1.0, 0.0)

## Foliage colour when there is no texture art (flat colour fallback).
const GREEN := {"spruce": Color(0.17, 0.29, 0.19), "pine": Color(0.25, 0.36, 0.27),
	"oak": Color(0.30, 0.40, 0.20), "birch": Color(0.36, 0.45, 0.23), "elm": Color(0.29, 0.38, 0.19),
	"yew": Color(0.13, 0.22, 0.14), "beech": Color(0.22, 0.35, 0.17), "linden": Color(0.32, 0.42, 0.19),
	"ash": Color(0.26, 0.41, 0.18), "maple": Color(0.28, 0.44, 0.17), "hornbeam": Color(0.24, 0.39, 0.16),
	"crab_apple": Color(0.29, 0.42, 0.2), "wild_cherry": Color(0.23, 0.38, 0.16),
	"alder": Color(0.2, 0.31, 0.15), "larch": Color(0.36, 0.5, 0.22)}


static func build(e: Dictionary) -> Dictionary:
	var species := String(e["species"])
	var sp: Dictionary = TreeLogic.SPECIES.get(species, TreeLogic.SPECIES["birch"])
	var t := {
		"h": float(e["height"]), "r": float(e["radius"]), "species": species,
		"bark": sp["bark"] as Color,
		"bark_tex": EntityViews.tex_data("bark." + species),
		"branch_tex": EntityViews.tex_data("bark." + species, 0, 0.9),
		"crown_tex": EntityViews.tex_data("foliage." + species),
		"green": GREEN.get(species, Color(0.27, 0.38, 0.21)) as Color,
		"local": {"trunks": [], "branches": [], "cones": [], "clusters": [], "cards": [], "sprays": []},
		"wood": [],
	}
	# A crown carries minus its species code (season look, question 202): the
	# deciduous ones turn and fall, the evergreens show spring shoots (Kyle).
	var code := SeasonLook.crown_code(species)
	if code > 0 and (t["crown_tex"] as Color) != UNTEXTURED:
		var ct: Color = t["crown_tex"]
		ct.a = -float(code)
		t["crown_tex"] = ct
	var rng := RandomNumberGenerator.new()
	rng.seed = int(e["id"]) * 7919 + 13
	t["rng"] = rng
	t["spread"] = rng.randf_range(0.82, 1.2)              # crown width
	var side := rng.randf() * TAU                          # the crown's heavy side
	t["lop"] = Vector3(cos(side), 0, sin(side)) * float(t["h"]) * rng.randf_range(0.0, 0.05)
	match species:
		"spruce":
			_spruce(t)
		"pine":
			_pine(t)
		"oak":
			_oak(t)
		"elm":
			_elm(t)
		"yew":
			_yew(t)
		"beech":
			_beech(t)
		"linden":
			_linden(t)
		"ash", "maple", "hornbeam", "crab_apple", "wild_cherry":
			_broadleaf(t, BROADLEAF[t["species"]])
		"alder":
			_alder(t)
		"larch":
			_larch(t)
		_:
			_birch(t)
	(t["local"] as Dictionary)["core"] = [{"birch": 0.3, "yew": 0.6, "larch": 0.3}.get(species, 0.45)]
	return t["local"]


# --- Shared pieces -----------------------------------------------------------

## A straight segment from a to b. Trunk segments use the gently tapered
## trunk mesh (top 0.9 of the base), limb ends the strongly tapered branch
## mesh (top 0.3), so a limb drawn as a chain of trunk segments ending in a
## branch segment narrows naturally to a twig.
static func seg(t: Dictionary, a: Vector3, b: Vector3, thick: float, trunk: bool, tex = null) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.01 or thick < 0.004:
		return
	var y := d / length
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var basis := Basis(x * thick, y * length, z * thick)
	var local: Dictionary = t["local"]
	var bark: Color = t["bark"]
	var tx: Color = t["bark_tex"] if tex == null else tex
	# Where the wood is, so leaf masses can be joined to it (twig_to).
	if thick >= 0.02:
		(t["wood"] as Array).append(b)
	if trunk:
		local["trunks"].append([Transform3D(basis, (a + b) * 0.5), bark, tx])
	else:
		local["branches"].append([Transform3D(basis, (a + b) * 0.5), bark.darkened(0.05), tx])


## A trunk from the ground up through `pts` (at least two points), tapering
## from `r0` at the base to `r1` at the last point, with a root flare at the
## foot. Returns nothing; the points are the stem's line.
static func stem(t: Dictionary, pts: Array, r0: float, r1: float, tex = null, flare := 1.3) -> void:
	var a: Vector3 = pts[0]
	# Every segment of the stem carries its base radius, so the shader wraps
	# them all with the same bark tiles (entity_textured.gdshader).
	var tx: Color = t["bark_tex"] if tex == null else tex
	if tx.r >= 0.0:
		tx.a = r0
	tex = tx
	if flare > 1.0:
		# Root flare: a short, wide collar where the trunk meets the ground,
		# in stacked rings that each start where the last one's taper ended,
		# so even a thick trunk shows no ledge on it.
		var rings := 1
		while r0 * flare * pow(0.9, rings) > r0 * 1.06 and rings < 4:
			Crumb.n = 31
			rings += 1
		var ring_h := r0 * 2.2 / float(rings)
		for k in rings:
			var y0 := a + Vector3(0, ring_h * k, 0)
			seg(t, y0, y0 + Vector3(0, ring_h, 0), r0 * flare * pow(0.9, k), true, tex)
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector3).distance_to(pts[i - 1])
	var run := 0.0
	for i in range(1, pts.size()):
		var p0: Vector3 = pts[i - 1]
		var p1: Vector3 = pts[i]
		var span := p0.distance_to(p1)
		var th := lerpf(r0, r1, run / maxf(total, 0.01))
		var th_end := lerpf(r0, r1, (run + span) / maxf(total, 0.01))
		# A trunk segment narrows to 0.9 of its base, so a span that tapers
		# more is cut into pieces that each taper less: the next piece then
		# starts no thinner than the last one ended, and the trunk shows no
		# ledge part way up.
		var pieces := 1
		if th_end < th * 0.92 and th_end > 0.0:
			pieces = mini(8, ceili(log(th_end / th) / log(0.92)))
		for k in pieces:
			var a0 := p0.lerp(p1, float(k) / pieces)
			var a1 := p0.lerp(p1, float(k + 1) / pieces)
			var tk := lerpf(th, th_end, float(k) / pieces)
			# Each segment but the last runs a little into the next, so a
			# bend in a thick trunk shows no notch where the two meet.
			var over := Vector3.ZERO
			if i < pts.size() - 1 or k < pieces - 1:
				over = (a1 - a0).normalized() * tk * 0.6
			seg(t, a0, a1 + over, tk, true, tex)
		run += span


## Blends the trunk segments from index `first` on into a second bark
## (`upper`, a tex_data colour) above the height `at` (tree-local metres),
## over a band `half` metres either side. The segments' instance colour
## carries it for entity_textured.gdshader: r the upper bark's layer + 2
## (above any colour, so the shader tells them apart), g the
## band's height above the segment's centre, b `half`, a its brightness.
## (A textured trunk segment's colour is otherwise unused.)
static func blend_bark(t: Dictionary, first: int, at: float, half: float, upper: Color) -> void:
	var trunks: Array = t["local"]["trunks"]
	for i in range(first, trunks.size()):
		var part: Array = trunks[i]
		var tx: Color = part[2]
		if tx.r < 0.0:
			continue
		part[1] = Color(upper.r + 2.0, at - (part[0] as Transform3D).origin.y, half, upper.b)


## A limb from `a` heading along `dir`: `n` segments of `length / n`, each
## turned a little at random (`wander`, radians) and bent toward the ground
## or the sky (`bend`, + up, - down, per segment). Thickness tapers from
## `thick` to about a third. Returns the points along it, base first.
static func bough(t: Dictionary, a: Vector3, dir: Vector3, length: float, thick: float, n: int,
		wander: float, bend: float, tex = null) -> Array:
	var rng: RandomNumberGenerator = t["rng"]
	var pts: Array = [a]
	var d := dir.normalized()
	var p := a
	var step := length / float(n)
	for i in n:
		var q := p + d * step
		var th := thick * (1.0 - 0.6 * float(i) / float(n))
		seg(t, p, q + d * step * 0.04, th, i < n - 1, t["branch_tex"] if tex == null else tex)
		p = q
		pts.append(p)
		d = (d + Vector3(rng.randf_range(-wander, wander), bend + rng.randf_range(-wander, wander) * 0.5,
			rng.randf_range(-wander, wander))).normalized()
	return pts


## One leaf or needle clump at `c`, `s` its radii, shaded by `shade`
## (0 deep inside and low in the crown, 1 high and on the outside).
static func clump(t: Dictionary, c: Vector3, s: Vector3, yaw: float, shade: float) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var tex: Color = t["crown_tex"]
	var bright := lerpf(0.72, 1.12, clampf(shade, 0.0, 1.0)) * rng.randf_range(0.95, 1.05) * float(t.get("lift", 1.0))
	if tex != UNTEXTURED:
		tex.b = bright
	var g: Color = t["green"]
	(t["local"]["clusters"] as Array).append([Transform3D(Basis(Vector3.UP, yaw).scaled(s), c),
		g.lightened(0.0) if shade > 0.5 else g.darkened(0.12 * (0.5 - shade)), tex])


## How lit a point in a crown is: higher and further out is lighter.
static func shade_at(c: Vector3, centre: Vector3, rx: float, y0: float, y1: float) -> float:
	var up := clampf((c.y - y0) / maxf(y1 - y0, 0.1), 0.0, 1.0)
	var out := clampf(Vector2(c.x - centre.x, c.z - centre.z).length() / maxf(rx, 0.1), 0.0, 1.0)
	return up * 0.65 + out * 0.35


## Leafy masses spread over the outside of a crown (an ellipsoid round
## `centre` with radii `rad`), so the crown reads as one full, lumpy mass
## the way a real one does from a distance, while the limbs and clumps
## inside give it depth. Points below `low` (-1 bottom to 1 top of the
## ellipsoid) are left out, and `holes` of them are skipped for gaps.
static func shell(t: Dictionary, centre: Vector3, rad: Vector3, count: int, size: float, flat: float,
		low: float, holes: float, taper := 0.0) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var golden := PI * (3.0 - sqrt(5.0))
	var off := rng.randf() * TAU
	for i in count:
		var y := 1.0 - 2.0 * (float(i) + 0.5) / float(count)
		if y < low or rng.randf() < holes:
			continue
		var ring := sqrt(1.0 - y * y) * (1.0 - taper * maxf(y, 0.0))   # taper: a rounded cone
		var a := off + float(i) * golden
		var depth := rng.randf_range(0.78, 1.0)
		var c := centre + Vector3(cos(a) * ring * rad.x, y * rad.y, sin(a) * ring * rad.z) * depth
		var sz := size * rng.randf_range(0.8, 1.2)
		var shade := clampf(0.5 + 0.5 * y, 0.0, 1.0) * 0.7 + depth * 0.3
		clump(t, c, Vector3(sz, sz * flat * rng.randf_range(0.85, 1.15), sz), rng.randf() * TAU, shade)
		twig_to(t, c, sz)


## A leaf mass is never left floating (asked for by Kyle): a twig runs to
## it from the nearest wood already drawn, ending inside it. Uses no random
## numbers, so every tree keeps the rest of its shape.
static func twig_to(t: Dictionary, c: Vector3, sz: float) -> void:
	var best := Vector3.INF
	var best_d := INF
	for w in t["wood"]:
		var d := (w as Vector3).distance_squared_to(c)
		if d < best_d:
			best_d = d
			best = w
	if best_d == INF or sqrt(best_d) < sz * 0.6:
		return
	var end := c.lerp(best, sz * 0.35 / sqrt(best_d))
	seg(t, best, end, clampf(float(t["r"]) * 0.12, 0.025, 0.06), false)


static func flat_dir(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0.0, sin(yaw))


## A direction `tilt` radians from straight up, toward `yaw`.
static func tilted(yaw: float, tilt: float) -> Vector3:
	return Vector3(cos(yaw) * sin(tilt), cos(tilt), sin(yaw) * sin(tilt))


## A gently wandering vertical line from the ground to `top`, in `n` pieces.
static func wavy_line(t: Dictionary, base: Vector3, top: Vector3, n: int, wobble: float) -> Array:
	var rng: RandomNumberGenerator = t["rng"]
	var pts: Array = [base]
	for i in range(1, n):
		var f := float(i) / float(n)
		pts.append(base.lerp(top, f) + Vector3(rng.randf_range(-wobble, wobble), 0, rng.randf_range(-wobble, wobble)))
	pts.append(top)
	return pts


## The point a fraction `f` (0 to 1) along a polyline.
static func along(pts: Array, f: float) -> Vector3:
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector3).distance_to(pts[i - 1])
	var want := total * clampf(f, 0.0, 1.0)
	for i in range(1, pts.size()):
		var p0: Vector3 = pts[i - 1]
		var p1: Vector3 = pts[i]
		var l := p0.distance_to(p1)
		if want <= l or i == pts.size() - 1:
			return p0.lerp(p1, clampf(want / maxf(l, 0.001), 0.0, 1.0))
		want -= l
	return pts[pts.size() - 1]


# --- Species -----------------------------------------------------------------

## Pedunculate oak (Quercus robur). A short, stout bole that soon divides into
## a few massive, crooked limbs, spreading wide and nearly level at the
## bottom of the crown and rising in the middle; a broad, irregular dome
## (often wider than tall) of separate leafy masses with gaps between them
## where the dark limbs show.
static func _oak(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var bole_h := h * rng.randf_range(0.15, 0.26)
	var bole_top := Vector3(rng.randf_range(-0.15, 0.15), bole_h, rng.randf_range(-0.15, 0.15)) * Vector3(r * 3.0, 1.0, r * 3.0)
	stem(t, wavy_line(t, Vector3.ZERO, bole_top, 3, r * 0.25), r, r * 0.82, null, 1.35)
	# A broad dome a little wider than it is tall, from low on the trunk.
	var y0 := bole_h * 0.9
	var y1 := h
	var crown_w := (y1 - y0) * 0.68 * spread                # crown radius
	var centre := Vector3(0, (y0 + y1) * 0.5, 0) + lop
	# The main limbs: one leader rising through the middle, the rest
	# spreading out and up from the top of the bole, crooked as oak is.
	var n := rng.randi_range(4, 6)
	var start := rng.randf() * TAU
	var tips: Array = []
	for k in n + 1:
		var leader := k == n
		var yaw := start + float(k) * TAU / float(n) + rng.randf_range(-0.35, 0.35)
		var tilt := rng.randf_range(0.05, 0.3) if leader else rng.randf_range(0.55, 1.0)
		var length := (h - bole_h) * (rng.randf_range(0.7, 0.8) if leader else rng.randf_range(0.55, 0.72)) * (1.0 if leader else spread)
		var base := bole_top - Vector3(0, rng.randf_range(0.0, bole_h * 0.12), 0)
		var dir := tilted(yaw, tilt) + lop.normalized() * 0.15 if lop.length() > 0.01 else tilted(yaw, tilt)
		var pts := bough(t, base, dir, length, r * (0.7 if leader else rng.randf_range(0.5, 0.65)), 4, 0.32, 0.06)
		tips.append(pts[pts.size() - 1])
		# Side branches from each limb, also crooked, each ending in leaves.
		for j in range(1, pts.size()):
			var p: Vector3 = pts[j]
			if j < pts.size() - 1:
				tips.append(p + Vector3(0, h * 0.04, 0))   # leaves along the limb too
			for s in 2:
				var syaw := yaw + rng.randf_range(0.6, 1.6) * (1.0 if (j + s) % 2 == 0 else -1.0)
				var sdir := tilted(syaw, rng.randf_range(0.6, 1.2))
				var sl := length * rng.randf_range(0.25, 0.4)
				var sp := bough(t, p, sdir, sl, r * 0.18, 2, 0.4, 0.1)
				tips.append(sp[sp.size() - 1])
	# Leafy masses round every branch end, big near the crown's edge.
	for tip in tips:
		var c: Vector3 = tip
		var s := h * rng.randf_range(0.08, 0.11) * spread
		var shade := shade_at(c, centre, crown_w, y0, y1)
		clump(t, c + Vector3(0, s * 0.3, 0), Vector3(s, s * rng.randf_range(0.6, 0.8), s * rng.randf_range(0.8, 1.0)), rng.randf() * TAU, shade)
	shell(t, centre + Vector3(0, (y1 - y0) * 0.02, 0), Vector3(crown_w, (y1 - y0) * 0.48, crown_w * rng.randf_range(0.85, 1.0)),
		16, h * 0.095 * spread, 0.75, -0.55, 0.15)


## Silver birch (Betula pendula). A slender, straight white stem (sometimes
## two or three from one root) running right up to the top; light, ascending
## branches whose fine twigs hang down at the ends; a narrow, airy, oval
## crown of small light-green leaves through which the sky shows. The foot
## of an older stem is dark and rugged.
static func _birch(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var stems := 1 if rng.randf() < 0.7 else rng.randi_range(2, 3)
	t["lift"] = 1.18   # a thin, sunlit crown of small light leaves
	var base_tex := EntityViews.tex_data("bark.birch_base")
	for st in stems:
		var sy := rng.randf() * TAU
		var tilt := 0.0 if stems == 1 else rng.randf_range(0.05, 0.14)
		var sh := h * (1.0 if st == 0 else rng.randf_range(0.72, 0.92))
		var sr := r * (1.0 if st == 0 else 0.72)
		var top := tilted(sy, tilt) * sh + lop * 0.4
		var line := wavy_line(t, Vector3.ZERO, top, 5, sr * 0.6)
		# Dark, fissured foot, then the white stem tapering to a thin leader.
		var foot_h := sh * rng.randf_range(0.1, 0.22)
		var foot := along(line, foot_h / sh)
		if base_tex != UNTEXTURED:
			stem(t, [Vector3.ZERO, foot], sr, sr * 0.92, base_tex, 1.25)
			stem(t, [foot] + line.slice(1), sr * 0.92, sr * 0.16, null, 1.0)
		else:
			stem(t, line, sr, sr * 0.16, null, 1.25)
		var y0 := sh * rng.randf_range(0.3, 0.42)
		var crown_w := sh * 0.2 * spread
		var centre := Vector3(top.x * 0.6, (y0 + sh) * 0.5, top.z * 0.6)
		var n := rng.randi_range(14, 18)
		var start := rng.randf() * TAU
		for k in n:
			var f := float(k) / float(n - 1)
			var at := along(line, lerpf(y0 / sh, 0.94, f))
			var yaw := start + float(k) * 2.4 + rng.randf_range(-0.3, 0.3)   # spiral, golden angle
			# Lower branches spread wider and nearer level; the top ones rise.
			var btilt := lerpf(1.15, 0.45, f) + rng.randf_range(-0.15, 0.15)
			var length := sh * 0.24 * spread * sin(lerpf(0.55, 2.9, f)) * rng.randf_range(0.8, 1.1)
			var pts := bough(t, at, tilted(yaw, btilt), maxf(length, sh * 0.04), sr * lerpf(0.32, 0.18, f), 3, 0.18, -0.12)
			# Hanging twigs: tall, narrow clumps hung below the outer half.
			var hang := 2 if length > sh * 0.1 else 1
			for j in hang:
				var c := along(pts, 1.0 - 0.3 * float(j)) - Vector3(0, sh * 0.03, 0)
				var s := sh * rng.randf_range(0.038, 0.05) * (1.0 - 0.3 * f)
				clump(t, c, Vector3(s, s * rng.randf_range(1.3, 1.7), s), yaw, shade_at(c, centre, crown_w, y0, sh))
		var cs := sh * 0.045
		clump(t, top + Vector3(0, -cs * 0.4, 0), Vector3(cs, cs * 1.5, cs), sy, 1.0)
		# A light, see-through oval outline of hanging twigs.
		shell(t, centre + Vector3(0, sh * 0.03, 0), Vector3(crown_w * 1.05, (sh - y0) * 0.5, crown_w),
			20, sh * 0.045, 1.6, -0.8, 0.3)


## Scots pine (Pinus sylvestris). Two forms, as in the reference photos.
## Grown in a stand (most of them): a tall, straight, clean trunk and a
## dense, oval crown on the top half, many short limbs turned up at the tips.
## Grown in the open: the trunk soon divides into a few big, twisting limbs
## that climb and spread into a broad, irregular, many-topped crown that
## starts low. Either way the bark is grey-brown and plated low down and
## fox-orange and flaky higher up, and the blue-green needles sit in dense,
## flattish pads. Dead stubs of lost lower limbs stay on a stand-grown trunk.
static func _pine(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var lop: Vector3 = t["lop"]
	var open := rng.randf() < 0.3
	var side := lop.normalized() if lop.length() > 0.01 else Vector3.RIGHT
	var bend := side * h * rng.randf_range(0.0, 0.04)
	var top := Vector3(0, h * (0.8 if open else 0.94), 0) + bend
	var line: Array = [Vector3.ZERO, Vector3(0, h * 0.35, 0) + bend * 0.1, Vector3(0, h * 0.65, 0) + bend * 0.45, top]
	# The thick, plated lower bark gives way to thin, fox-orange flakes, not
	# at a line but over a band a metre or two high where grey plates reach
	# up in tongues into the orange (asked for by Kyle): one stem in the
	# lower bark, each segment told where the band is (blend_bark).
	var upper_tex := EntityViews.tex_data("bark.pine_upper")
	var split := rng.randf_range(0.18, 0.3) if open else rng.randf_range(0.3, 0.45)
	var first: int = (t["local"]["trunks"] as Array).size()
	stem(t, line, r, r * 0.3, EntityViews.tex_data("bark.pine", 0, 0.8), 1.3)
	if upper_tex != UNTEXTURED:
		# The band's height from `split`, not a new random number, so every
		# pine keeps the shape it had.
		blend_bark(t, first, along(line, split).y, h * (0.05 + 0.03 * fposmod(split * 37.0, 1.0)), upper_tex)
		t["branch_tex"] = upper_tex
	if open:
		_pine_open(t, line, top)
	else:
		_pine_stand(t, line, top)


## A stand-grown Scots pine's crown: an oval of many limbs on the top half.
static func _pine_stand(t: Dictionary, line: Array, top: Vector3) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var crown_frac := rng.randf_range(0.45, 0.6)
	var y0 := h * (1.0 - crown_frac)
	var crown_h := h - y0
	var crown_w := h * 0.15 * spread
	var centre := Vector3(top.x, y0 + crown_h * 0.45, top.z)
	# Dead stubs below the crown.
	for k in rng.randi_range(3, 6):
		var at := along(line, rng.randf_range(0.25, 1.0 - crown_frac - 0.03))
		var yaw := rng.randf() * TAU
		seg(t, at, at + tilted(yaw, rng.randf_range(1.2, 1.6)) * h * rng.randf_range(0.02, 0.05), r * 0.12, false)
	var n := rng.randi_range(12, 16)
	var start := rng.randf() * TAU
	for k in n:
		var f := float(k) / float(n - 1)
		var at := along(line, lerpf(1.0 - crown_frac, 0.95, f))
		var yaw := start + float(k) * 2.4 + rng.randf_range(-0.4, 0.4)
		var tilt := lerpf(1.3, 0.55, f) + rng.randf_range(-0.15, 0.15)
		# Longest a third of the way up the crown: an oval, not a cone.
		var length := h * 0.17 * spread * sin(lerpf(0.5, 2.8, f)) * rng.randf_range(0.8, 1.15) + h * 0.02
		var pts := bough(t, at, tilted(yaw, tilt), length, r * lerpf(0.32, 0.18, f), 2, 0.3, 0.18)
		for j in 2:
			var c := along(pts, 1.0 - 0.45 * float(j))
			var sz := h * rng.randf_range(0.06, 0.075) * (1.0 - 0.15 * float(j))
			clump(t, c + Vector3(0, sz * 0.15, 0), Vector3(sz, sz * rng.randf_range(0.45, 0.6), sz * rng.randf_range(0.8, 1.0)),
				rng.randf() * TAU, shade_at(c, centre, crown_w, y0, h))
	# Fill the oval so it reads as one dense crown with a few holes.
	shell(t, centre, Vector3(crown_w, crown_h * 0.52, crown_w * rng.randf_range(0.85, 1.0)),
		22, h * 0.065, 0.55, -0.85, 0.15, 0.3)
	var cap := h * 0.05
	clump(t, top + Vector3(0, cap * 0.3, 0), Vector3(cap, cap * 0.7, cap), rng.randf() * TAU, 1.0)


## An open-grown Scots pine's crown: a few big, twisting limbs that climb
## and spread from low on the trunk into a broad, irregular crown.
static func _pine_open(t: Dictionary, line: Array, top: Vector3) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var y0 := h * rng.randf_range(0.18, 0.28)
	var crown_w := h * 0.3 * spread
	var centre := Vector3(top.x * 0.5, (y0 + h) * 0.52, top.z * 0.5)
	var tips: Array = [top]
	var n := rng.randi_range(4, 6)
	var start := rng.randf() * TAU
	for k in n:
		var at := along(line, rng.randf_range(0.28, 0.6))
		var yaw := start + float(k) * TAU / float(n) + rng.randf_range(-0.4, 0.4)
		var pts := bough(t, at, tilted(yaw, rng.randf_range(0.35, 0.65)), h * rng.randf_range(0.4, 0.52) * spread,
			r * rng.randf_range(0.45, 0.6), 4, 0.35, 0.08)
		for j in range(1, pts.size()):
			var p: Vector3 = pts[j]
			tips.append(p)
			var sp := bough(t, p, tilted(yaw + rng.randf_range(-1.3, 1.3), rng.randf_range(0.7, 1.3)), h * rng.randf_range(0.07, 0.12),
				r * 0.15, 2, 0.35, 0.15)
			tips.append(sp[sp.size() - 1])
	for tip in tips:
		var c: Vector3 = tip
		var sz := h * rng.randf_range(0.07, 0.095) * spread
		clump(t, c + Vector3(0, sz * 0.2, 0), Vector3(sz, sz * rng.randf_range(0.45, 0.6), sz * rng.randf_range(0.8, 1.0)),
			rng.randf() * TAU, shade_at(c, centre, crown_w, y0, h))
	shell(t, centre, Vector3(crown_w, (h - y0) * 0.5, crown_w * rng.randf_range(0.8, 1.0)),
		30, h * 0.08 * spread, 0.6, -0.75, 0.1, 0.25)


## Norway spruce (Picea abies). A straight trunk to a narrow, pointed spire;
## whorls of branches every half metre or so, the lower ones long and
## sweeping down then turning up at the tips with curtains of hanging
## branchlets, the upper ones short and rising. Dark green, densely needled,
## a near-perfect narrow cone with a ragged edge.
static func _spruce(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var green: Color = t["green"]
	var crown_tex: Color = t["crown_tex"]
	var local: Dictionary = t["local"]
	stem(t, [Vector3.ZERO, Vector3(0, h * 0.5, 0), Vector3(0, h * 0.9, 0)], r, r * 0.3, null, 1.3)
	seg(t, Vector3(0, h * 0.88, 0), Vector3(0, h * 1.01, 0), r * 0.12, false)   # leader
	var spray_tex := EntityViews.tex_data("card.spruce", 1)
	var y0 := h * rng.randf_range(0.02, 0.08)
	var narrow := rng.randf_range(0.25, 0.31) * spread
	var n := int(clampf((h * 0.97 - y0) / 0.75, 10.0, 22.0))
	var start := rng.randf() * TAU
	for i in n:
		var f := float(i) / float(n - 1)
		var y := lerpf(y0, h * 0.95, f)
		# A narrow cone, slightly fuller in the middle (concave near the top).
		var w := h * narrow * pow(1.0 - f, 0.9) * rng.randf_range(0.88, 1.1) + h * 0.015
		var off := lop * (1.0 - f)
		var shade := lerpf(0.15, 1.0, f)
		var th := w * 0.9
		if spray_tex == UNTEXTURED:
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, th, w))
			var ct := crown_tex
			if ct != UNTEXTURED:
				ct.b = lerpf(0.75, 1.05, shade)
			local["cones"].append([Transform3D(basis, off + Vector3(0, y - th * 0.55, 0)), green, ct])
			continue
		# A narrow dark core hides the gaps between the branch cards.
		var core_w := w * 0.68
		var cb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(core_w, th * 0.85, core_w))
		var ct2 := crown_tex
		if ct2 != UNTEXTURED:
			ct2.b = lerpf(0.4, 0.62, shade)
		local["cones"].append([Transform3D(cb, off * 0.6 + Vector3(0, y - th * 0.5, 0)), green.darkened(0.3), ct2])
		# The whorl, then a ring of shorter in-between branches half a step
		# lower (spruce grows them between the whorls), so the cone is dense.
		var spacing := (h * 0.95 - y0) / float(n - 1)
		for ring in 2:
			var count := int(lerpf(15.0, 8.0, f)) + rng.randi_range(0, 2)
			if ring == 1:
				count = int(float(count) * 0.65)
			var wstart := start + float(i) * 0.7 + float(ring) * 0.4
			var ry := y - spacing * 0.5 * float(ring)
			for k in count:
				var yaw := wstart + float(k) * TAU / float(count) + rng.randf_range(-0.22, 0.22)
				# Lower branches droop more; the top ones point up.
				var droop := lerpf(0.42, -0.2, f) + rng.randf_range(-0.12, 0.12)
				var roll := rng.randf_range(-0.6, 0.6)
				var length := w * rng.randf_range(1.0, 1.25) * (0.85 if ring == 1 else 1.0)
				var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -droop) * Basis(Vector3.RIGHT, roll)
				b = b.scaled(Vector3(length, length * 0.75, length))
				var tint := spray_tex
				tint.b = lerpf(0.72, 1.08, shade) * rng.randf_range(0.92, 1.06) * (0.92 if ring == 1 else 1.0)
				tint.a = minf(crown_tex.a, 0.0)   # spring shoots (season look)
				local["sprays"].append([Transform3D(b, off * 0.5 + Vector3(0, ry, 0)), green, tint])
	# Spire: a few small upturned sprays round the leader.
	if spray_tex != UNTEXTURED:
		for k in 4:
			var yaw := start + float(k) * TAU * 0.25
			var length := h * 0.05
			var b := (Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -1.0)).scaled(Vector3(length, length * 0.7, length))
			var tint := spray_tex
			tint.b = 1.05
			tint.a = minf(crown_tex.a, 0.0)
			local["sprays"].append([Transform3D(b, Vector3(0, h * 0.94, 0)), green, tint])


## Wych elm (Ulmus glabra), the Mesolithic bow elm, by lowland water. A
## fairly short trunk that forks into several big limbs climbing steeply and
## then arching outward; a broad, high, billowing dome of large leafy masses,
## the outer twigs drooping a little.
static func _elm(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var fork_h := h * rng.randf_range(0.3, 0.45)
	var fork := Vector3(rng.randf_range(-0.2, 0.2), fork_h, rng.randf_range(-0.2, 0.2))
	stem(t, wavy_line(t, Vector3.ZERO, fork, 3, r * 0.2), r, r * 0.85, null, 1.3)
	var crown_w := h * 0.45 * spread
	var y0 := fork_h
	var centre := Vector3(0, (y0 + h) * 0.5, 0) + lop
	var n := rng.randi_range(3, 5)
	var start := rng.randf() * TAU
	var tips: Array = []
	for k in n:
		var yaw := start + float(k) * TAU / float(n) + rng.randf_range(-0.3, 0.3)
		# Climb steeply, then arch out: the bend pulls each limb outward and down.
		var pts := bough(t, fork, tilted(yaw, rng.randf_range(0.3, 0.5)) + lop.normalized() * 0.1 if lop.length() > 0.01 else tilted(yaw, 0.4),
			(h - fork_h) * rng.randf_range(0.75, 0.95), r * rng.randf_range(0.55, 0.68), 4, 0.15, -0.05)
		for j in range(1, pts.size()):
			var p: Vector3 = pts[j]
			if j >= 2:
				tips.append(p)
			for s in 2:
				var sdir := tilted(yaw + rng.randf_range(0.5, 1.4) * (1.0 if s == 0 else -1.0), rng.randf_range(0.7, 1.3))
				var sp := bough(t, p, sdir, (h - fork_h) * rng.randf_range(0.2, 0.32) * spread, r * 0.2, 2, 0.25, -0.1)
				tips.append(sp[sp.size() - 1])
		tips.append(pts[pts.size() - 1])
	for tip in tips:
		var c: Vector3 = tip
		var s := h * rng.randf_range(0.085, 0.11) * spread
		clump(t, c, Vector3(s, s * rng.randf_range(0.65, 0.85), s), rng.randf() * TAU, shade_at(c, centre, crown_w, y0, h))
	# A broad, billowing dome over the arching limbs, its bottom edge
	# hanging a little below where the limbs spread.
	shell(t, centre + Vector3(0, h * 0.04, 0), Vector3(crown_w, (h - y0) * 0.5, crown_w * rng.randf_range(0.85, 1.0)),
		16, h * 0.105 * spread, 0.7, -0.45, 0.15)


## English yew (Taxus baccata). A short, thick, fluted trunk (often several
## stems grown together) of reddish, flaking bark, dividing low into many
## ascending limbs; a dense, dark, broad dome or rounded cone of flat needle
## sprays that starts close to the ground and lets almost no light through.
static func _yew(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var split := h * rng.randf_range(0.15, 0.3)
	# Fluting: two or three stems fused side by side make a ribbed trunk.
	var flutes := rng.randi_range(2, 3)
	var fy := rng.randf() * TAU
	for k in flutes:
		var o := flat_dir(fy + float(k) * TAU / float(flutes)) * r * 0.35
		var top := o * 1.6 + Vector3(0, split * rng.randf_range(0.95, 1.1), 0)
		stem(t, [o, top], r * 0.78, r * 0.6, null, 1.25 if k == 0 else 1.0)
	# As in the photos: a solid, dark, rounded cone a little taller than it
	# is wide, its skirt of sprays hanging to a man's height off the ground,
	# with almost no sky showing through.
	t["lift"] = 1.08
	var crown_w := h * 0.36 * spread
	var y0 := h * 0.1
	var centre := Vector3(0, h * 0.55, 0) + lop
	var rad := Vector3(crown_w, h * 0.45, crown_w * rng.randf_range(0.88, 1.0))
	var n := rng.randi_range(5, 7)
	var start := rng.randf() * TAU
	for k in n:
		var yaw := start + float(k) * TAU / float(n) + rng.randf_range(-0.3, 0.3)
		var base := Vector3(0, split * rng.randf_range(0.8, 1.0), 0) + flat_dir(yaw) * r * 0.3
		var pts := bough(t, base, tilted(yaw, rng.randf_range(0.15, 0.4)), (h - split) * rng.randf_range(0.5, 0.65), r * 0.42, 3, 0.2, 0.0)
		for j in range(1, pts.size()):
			var p: Vector3 = pts[j]
			var sp := bough(t, p, tilted(yaw + rng.randf_range(-1.0, 1.0), rng.randf_range(0.9, 1.4)), h * rng.randf_range(0.08, 0.13) * spread, r * 0.14, 2, 0.25, -0.1)
			var c: Vector3 = sp[sp.size() - 1]
			var sz := h * rng.randf_range(0.09, 0.11) * spread
			clump(t, c, Vector3(sz, sz * 0.8, sz), rng.randf() * TAU, shade_at(c, centre, crown_w, y0, h) * 0.7)
	# An inner layer so no light shows through, then the dense outer skin.
	shell(t, centre, rad * 0.6, 16, h * 0.12 * spread, 0.85, -0.9, 0.0, 0.45)
	shell(t, centre, rad, 54, h * 0.095 * spread, 0.85, -0.95, 0.0, 0.5)
	var cap := h * 0.07
	clump(t, centre + Vector3(0, rad.y * 0.95, 0), Vector3(cap * 0.8, cap * 1.1, cap * 0.8), rng.randf() * TAU, 1.0)


## Black alder (Alnus glutinosa), the tree of the floodplain's wet carr. A
## straight stem with dark, fissured bark that runs on up to the top, short
## branches leaving it all the way up, regularly and at about 45 degrees; a
## narrow, conical to oval crown of dark, glossy, round leaves, open enough
## to see the stem through. Many grow from an old stool as two or three
## stems leaning a little apart (coppiced by beavers or floods).
static func _alder(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var stems := 1
	var roll := rng.randf()
	if roll < 0.3:
		stems = 2
	elif roll < 0.45:
		stems = 3
	var start := rng.randf() * TAU
	for si in stems:
		var sh := h * (1.0 if si == 0 else rng.randf_range(0.75, 0.92))
		var sr := r * (1.0 if stems == 1 else (0.75 if si == 0 else 0.6))
		var foot := Vector3.ZERO
		var lean := Vector3.ZERO
		if stems > 1:
			var a := start + float(si) * TAU / float(stems)
			foot = flat_dir(a) * r * 0.55
			lean = flat_dir(a) * sh * rng.randf_range(0.05, 0.1)
		var top := foot + lean + Vector3(rng.randf_range(-0.2, 0.2), sh, rng.randf_range(-0.2, 0.2)) + lop * 0.4
		var line := wavy_line(t, foot, top, 5, sr * 0.2)
		stem(t, line, sr, sr * 0.18, null, 1.25)
		var y0 := sh * rng.randf_range(0.25, 0.35)
		var crown_w := sh * 0.17 * spread
		var centre := Vector3(top.x, (y0 + sh) * 0.52, top.z)
		# Tiers of short branches up the stem, longest low down (a cone).
		var n := rng.randi_range(9, 12)
		var tips: Array = []
		for k in n:
			var f := float(k) / float(n)
			var at := along(line, lerpf(y0 / sh, 0.93, f))
			var yaw := start + float(k) * 2.4 + float(si) * 1.1 + rng.randf_range(-0.3, 0.3)
			var length := crown_w * lerpf(1.35, 0.45, f) * rng.randf_range(0.85, 1.1)
			var pts := bough(t, at, tilted(yaw, rng.randf_range(0.7, 0.95)), length, sr * lerpf(0.3, 0.14, f), 2, 0.15, -0.06)
			tips.append(pts[pts.size() - 1])
			if f < 0.6:
				tips.append(pts[1])
		tips.append(top)
		for tip in tips:
			var c: Vector3 = tip
			var s := sh * rng.randf_range(0.06, 0.08) * spread
			clump(t, c, Vector3(s, s * rng.randf_range(0.7, 0.9), s), rng.randf() * TAU, shade_at(c, centre, crown_w, y0, sh))
		# A narrow cone to oval of foliage, gaps left so the stem shows.
		shell(t, centre, Vector3(crown_w * 1.05, (sh - y0) * 0.52, crown_w), 22, sh * 0.07 * spread, 0.85, -0.75, 0.2, 0.45)


## Siberian larch (Larix sibirica), the taiga's deciduous conifer. A tall,
## straight trunk with reddish, scaly bark; a narrow, open cone of level
## branches that sweep up at their ends, hung with short drooping
## branchlets carrying soft tufts of light green needles. Its crown is thin
## enough to see through: unlike the spruce's, the light comes through it.
## The needles turn gold in autumn and fall, so in winter it stands bare.
static func _larch(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var top := Vector3(rng.randf_range(-0.15, 0.15), h, rng.randf_range(-0.15, 0.15)) + lop * 0.3
	var line := wavy_line(t, Vector3.ZERO, top, 5, r * 0.15)
	stem(t, line, r, r * 0.15, null, 1.25)
	var y0 := h * rng.randf_range(0.22, 0.32)
	var crown_w := h * 0.16 * spread
	var centre := Vector3(top.x, (y0 + h) * 0.5, top.z)
	var n := int(clampf((h - y0) / 0.7, 10.0, 22.0))
	var start := rng.randf() * TAU
	for k in n:
		var f := float(k) / float(n - 1)
		var at := along(line, lerpf(y0 / h, 0.96, f))
		# Two or three branches at each level, turned round the trunk.
		var per := 2 + int(rng.randf() < 0.45)
		for j in per:
			var yaw := start + float(k) * 2.4 + float(j) * TAU / float(per) + rng.randf_range(-0.4, 0.4)
			# A cone, widest low down; the top branches short and steep.
			var length := crown_w * lerpf(1.25, 0.25, pow(f, 0.85)) * rng.randf_range(0.8, 1.15)
			var tilt := lerpf(1.45, 0.8, f) + rng.randf_range(-0.1, 0.1)   # level low down, rising near the top
			var pts := bough(t, at, tilted(yaw, tilt), length, r * lerpf(0.22, 0.08, f), 3, 0.12, 0.09)
			# Tufts along the outer two thirds of the branch, on short
			# drooping branchlets: small, flat and loosely spaced.
			for q in range(1, pts.size()):
				var c: Vector3 = pts[q] + Vector3(0, -0.12 * length / 3.0, 0)
				var s := h * rng.randf_range(0.03, 0.045) * lerpf(1.0, 0.7, f)
				clump(t, c, Vector3(s * 1.25, s * 0.55, s * 1.25), rng.randf() * TAU, shade_at(c, centre, crown_w, y0, h))
	# A light, see-through veil over the cone, with plenty of gaps.
	shell(t, centre, Vector3(crown_w * 0.95, (h - y0) * 0.52, crown_w * 0.95), 26, h * 0.05 * spread, 0.6, -0.8, 0.4, 0.75)
	clump(t, top + Vector3(0, -h * 0.02, 0), Vector3(h * 0.025, h * 0.04, h * 0.025), 0.0, 1.0)


## European beech (Fagus sylvatica), grown in a closed wood. A tall, clean,
## smooth grey bole with a buttressed foot, bare of branches for about half
## the tree's height; then limbs that leave steeply and arch out, their ends
## carrying flat, layered sprays. The crown is a tall, dense dome that lets
## very little light through.
static func _beech(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var bole_h := h * rng.randf_range(0.4, 0.52)
	var lead_top := Vector3(rng.randf_range(-0.3, 0.3), h * 0.92, rng.randf_range(-0.3, 0.3)) + lop * 0.6
	var line := wavy_line(t, Vector3.ZERO, lead_top, 5, r * 0.25)
	stem(t, line, r, r * 0.3, null, 1.5)
	var y0 := bole_h * 0.85
	var crown_w := h * 0.3 * spread
	var centre := Vector3(0, (y0 + h) * 0.5, 0) + lop
	var n := rng.randi_range(6, 8)
	var start := rng.randf() * TAU
	var tips: Array = []
	for k in n:
		# Limbs leave the stem all the way up the crown, the lowest longest.
		var f := float(k) / float(n - 1)
		var at := along(line, lerpf(bole_h / (h * 0.92), 0.88, f))
		var yaw := start + float(k) * 2.4 + rng.randf_range(-0.3, 0.3)
		var length := (h - bole_h) * lerpf(0.62, 0.3, f) * rng.randf_range(0.9, 1.1) * spread
		# Steeply up at first, bending out toward level along its length.
		var pts := bough(t, at, tilted(yaw, rng.randf_range(0.45, 0.7)), length, r * lerpf(0.5, 0.25, f), 4, 0.12, -0.14)
		for j in range(2, pts.size()):
			var p: Vector3 = pts[j]
			tips.append(p)
			for s in 2:
				var syaw := yaw + rng.randf_range(0.7, 1.5) * (1.0 if s == 0 else -1.0)
				var sp := bough(t, p, tilted(syaw, rng.randf_range(1.2, 1.5)), length * rng.randf_range(0.3, 0.42), r * 0.14, 2, 0.2, -0.04)
				tips.append(sp[sp.size() - 1])
	tips.append(lead_top)
	# Flat sprays in layers at every branch end.
	for tip in tips:
		var c: Vector3 = tip
		var s := h * rng.randf_range(0.075, 0.095) * spread
		clump(t, c, Vector3(s, s * rng.randf_range(0.42, 0.55), s), rng.randf() * TAU, shade_at(c, centre, crown_w, y0, h))
	shell(t, centre + Vector3(0, h * 0.02, 0), Vector3(crown_w, (h - y0) * 0.52, crown_w * rng.randf_range(0.88, 1.0)),
		26, h * 0.085 * spread, 0.6, -0.6, 0.06, 0.25)


## Small-leaved lime or linden (Tilia cordata; `linden` in the data, so it
## is not taken for burnt lime). A tall trunk, often with a ring of
## leafy shoots round its foot, dividing into many limbs that arch out and
## down, their ends turning up again; a tall, dense, rounded dome, narrower
## than an oak's, of small heart-shaped leaves.
static func _linden(t: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var fork_h := h * rng.randf_range(0.28, 0.38)
	var lead_top := Vector3(rng.randf_range(-0.4, 0.4), h * 0.9, rng.randf_range(-0.4, 0.4)) + lop * 0.6
	var line := wavy_line(t, Vector3.ZERO, lead_top, 4, r * 0.3)
	stem(t, line, r, r * 0.32, null, 1.35)
	var y0 := fork_h * 0.8
	var crown_w := h * 0.24 * spread
	var centre := Vector3(0, (y0 + h) * 0.5, 0) + lop
	var n := rng.randi_range(6, 9)
	var start := rng.randf() * TAU
	var tips: Array = []
	for k in n:
		var f := float(k) / float(n - 1)
		var at := along(line, lerpf(fork_h / (h * 0.9), 0.86, f))
		var yaw := start + float(k) * 2.4 + rng.randf_range(-0.35, 0.35)
		var length := (h - fork_h) * lerpf(0.5, 0.26, f) * rng.randf_range(0.9, 1.1) * spread
		# Out and arching down...
		var pts := bough(t, at, tilted(yaw, rng.randf_range(0.85, 1.1)), length * 0.65, r * lerpf(0.42, 0.22, f), 3, 0.14, -0.2)
		# ...then the end sweeps up again.
		var end: Vector3 = pts[pts.size() - 1]
		var up := bough(t, end, tilted(yaw, 0.75), length * 0.4, r * lerpf(0.42, 0.22, f) * 0.45, 2, 0.15, 0.3)
		for j in range(1, pts.size()):
			tips.append((pts[j] as Vector3) + Vector3(0, h * 0.02, 0))
			for s in 2:
				var syaw := yaw + rng.randf_range(0.7, 1.5) * (1.0 if s == 0 else -1.0)
				var sp := bough(t, pts[j], tilted(syaw, rng.randf_range(0.9, 1.3)), length * rng.randf_range(0.25, 0.38), r * 0.13, 2, 0.25, 0.05)
				if (j + s) % 2 == 0:
					tips.append(sp[sp.size() - 1])
		tips.append(up[up.size() - 1])
	tips.append(lead_top)
	for tip in tips:
		var c: Vector3 = tip
		var s := h * rng.randf_range(0.075, 0.1) * spread
		clump(t, c, Vector3(s, s * rng.randf_range(0.7, 0.9), s), rng.randf() * TAU, shade_at(c, centre, crown_w, y0, h))
	shell(t, centre + Vector3(0, h * 0.03, 0), Vector3(crown_w, (h - y0) * 0.53, crown_w * rng.randf_range(0.88, 1.0)),
		20, h * 0.085 * spread, 0.8, -0.6, 0.08, 0.2)
	# The shoots round the foot that mark a lime from a distance: many thin,
	# straight stems packed close round the trunk, leafy all the way up
	# (asked for by Kyle, 2026-12-23: they were a leafy ball on a leaning stalk).
	var shoots := rng.randi_range(10, 16)
	var turn := rng.randf() * TAU
	for k in shoots:
		var a := turn + TAU * float(k) / float(shoots) + rng.randf_range(-0.25, 0.25)
		var foot := flat_dir(a) * r * rng.randf_range(1.3, 1.75)
		var tall := rng.randf_range(0.7, 1.9)
		var top := foot + flat_dir(a) * tall * rng.randf_range(0.02, 0.14) + Vector3(0, tall, 0)
		seg(t, foot, top, 0.022, false)
		# Leaves along the stem: narrow tufts from a hand above the ground to its tip.
		var tufts := 2 if tall < 1.2 else 3
		for m in tufts:
			var f := lerpf(0.42, 1.0, float(m) / float(tufts - 1))
			var s := rng.randf_range(0.15, 0.21)
			clump(t, foot.lerp(top, f), Vector3(s, s * 1.5, s), rng.randf() * TAU, 0.35)


## The shapes of the wildwood's other broadleaves (asked for by Kyle,
## 2026-12-23), built by `_broadleaf` from these numbers:
## `bole` where the first limbs leave the trunk (share of the height),
## `wide` the crown's half-width (share of the height), `limbs` how many,
## `tilt` how far a limb leans out from straight up (radians), `reach` a low
## and a top limb's length (share of the crown's height), `droop` how the
## limb bends along its length (below 0 it sags, above 0 it turns up),
## `leaf` a leaf clump's size (share of the height), `flat` its height against
## its width, `fill` how many clumps fill the crown's outside, `wave` how far
## the trunk wanders, `flare` the foot's flare.
## - Ash: a tall clean trunk and steep limbs to an open, airy, high crown.
## - Maple: a short trunk under a broad, dense, round dome.
## - Hornbeam: a fluted trunk, many steep limbs, a dense egg-shaped crown.
## - Crab apple: small, forking low, a wide, twiggy, tangled crown.
## - Wild cherry: a straight trunk, limbs in tiers, a narrow, pointed crown.
const BROADLEAF := {
	"ash": {"bole": [0.42, 0.55], "wide": 0.25, "limbs": [5, 6], "tilt": [0.35, 0.6], "reach": [0.62, 0.34],
		"droop": 0.1, "leaf": [0.075, 0.095], "flat": [0.6, 0.8], "fill": 15, "wave": 0.2, "flare": 1.35, "top": 0.94},
	"maple": {"bole": [0.24, 0.33], "wide": 0.31, "limbs": [6, 8], "tilt": [0.7, 1.0], "reach": [0.6, 0.3],
		"droop": -0.06, "leaf": [0.085, 0.105], "flat": [0.75, 0.95], "fill": 24, "wave": 0.3, "flare": 1.4, "top": 0.88},
	"hornbeam": {"bole": [0.26, 0.36], "wide": 0.24, "limbs": [8, 10], "tilt": [0.4, 0.65], "reach": [0.55, 0.3],
		"droop": 0.04, "leaf": [0.07, 0.085], "flat": [0.5, 0.65], "fill": 26, "wave": 0.35, "flare": 1.6, "top": 0.92},
	"crab_apple": {"bole": [0.2, 0.3], "wide": 0.42, "limbs": [5, 7], "tilt": [0.8, 1.15], "reach": [0.85, 0.5],
		"droop": -0.12, "leaf": [0.12, 0.15], "flat": [0.7, 0.9], "fill": 16, "wave": 0.6, "flare": 1.3, "top": 0.84},
	"wild_cherry": {"bole": [0.36, 0.46], "wide": 0.25, "limbs": [6, 8], "tilt": [0.75, 0.95], "reach": [0.6, 0.24],
		"droop": 0.16, "leaf": [0.08, 0.1], "flat": [0.65, 0.85], "fill": 16, "wave": 0.15, "flare": 1.3, "top": 0.95},
}


static func _broadleaf(t: Dictionary, k: Dictionary) -> void:
	var rng: RandomNumberGenerator = t["rng"]
	var h: float = t["h"]
	var r: float = t["r"]
	var spread: float = t["spread"]
	var lop: Vector3 = t["lop"]
	var bole: Array = k["bole"]
	var tilt: Array = k["tilt"]
	var reach: Array = k["reach"]
	var leaf: Array = k["leaf"]
	var flat: Array = k["flat"]
	var limbs: Array = k["limbs"]
	var top_f: float = k["top"]
	var droop: float = k["droop"]
	var bole_h := h * rng.randf_range(float(bole[0]), float(bole[1]))
	var lead_top := Vector3(rng.randf_range(-0.3, 0.3), h * top_f, rng.randf_range(-0.3, 0.3)) + lop * 0.6
	var line := wavy_line(t, Vector3.ZERO, lead_top, 5, r * float(k["wave"]))
	stem(t, line, r, r * 0.3, null, float(k["flare"]))
	var y0 := bole_h * 0.85
	var crown_w := h * float(k["wide"]) * spread
	var centre := Vector3(0, (y0 + h) * 0.5, 0) + lop
	var n := rng.randi_range(int(limbs[0]), int(limbs[1]))
	var start := rng.randf() * TAU
	var tips: Array = []
	for i in n:
		var f := float(i) / float(n - 1)
		var at := along(line, lerpf(bole_h / (h * top_f), 0.86, f))
		var yaw := start + float(i) * 2.4 + rng.randf_range(-0.3, 0.3)
		var length := (h - bole_h) * lerpf(float(reach[0]), float(reach[1]), f) * rng.randf_range(0.9, 1.1) * spread
		var pts := bough(t, at, tilted(yaw, rng.randf_range(float(tilt[0]), float(tilt[1]))), length, r * lerpf(0.46, 0.22, f), 4, 0.14, droop)
		for j in range(2, pts.size()):
			var p: Vector3 = pts[j]
			tips.append(p)
			for s in 2:
				var syaw := yaw + rng.randf_range(0.7, 1.5) * (1.0 if s == 0 else -1.0)
				var sp := bough(t, p, tilted(syaw, rng.randf_range(0.9, 1.35)), length * rng.randf_range(0.28, 0.4), r * 0.13, 2, 0.22, droop * 0.5)
				tips.append(sp[sp.size() - 1])
	tips.append(lead_top)
	for tip in tips:
		var c: Vector3 = tip
		var s := h * rng.randf_range(float(leaf[0]), float(leaf[1])) * spread
		clump(t, c, Vector3(s, s * rng.randf_range(float(flat[0]), float(flat[1])), s), rng.randf() * TAU, shade_at(c, centre, crown_w, y0, h))
	shell(t, centre + Vector3(0, h * 0.02, 0), Vector3(crown_w, (h - y0) * 0.52, crown_w * rng.randf_range(0.88, 1.0)),
		int(k["fill"]), h * (float(leaf[0]) + float(leaf[1])) * 0.5 * spread, (float(flat[0]) + float(flat[1])) * 0.5, -0.6, 0.06, 0.25)
