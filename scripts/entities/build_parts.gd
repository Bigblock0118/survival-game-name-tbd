class_name BuildParts
extends RefCounted
## Where the parts and work spots of a big thing put up piece by piece lie
## (BuildSites; Block, question 109104 and the plan of 2026-12-29). Read from
## data/hand_moves/big.json and machines.json, in the finished model's own space: metres, y up
## from the ground, the middle at the origin.
##
## A stage's "set" lists what is set into place in it, each {"item", "n", and
## "rods" [x, y, z, x, y, z, radius] or "boxes" [x, y, z, x, y, z]}. "ties" are
## lashings, pegs and weave that show as the marks nearest them are worked. "marks" are the
## places worked with the left mouse button: a point [x, y, z], or
## [n, x, y, z, x, y, z] for n of them along a line; as many as the stage has hits.
## No game state is changed here.

const LOOKS := ["stand", "lash", "peg", "fork_tops", "lay_across", "weave_in", "drive", "hang_on", "bend_in", "sew_over", "rub_in", "hew_true",
	"hew_round", "carve_in", "slice_off", "saw_round", "smooth_down", "pour", "beat_true", "chip_round", "strap", "rivet", "stitch_on", "stretch_over", "fit_in", "fit_lever", "paste_on"]
const GOLD := Color(1.0, 0.82, 0.3)
const MARK_M := 0.028
const SNAP_M := 0.2          # how near a mark the look line has to pass
const PAD_M := 0.05          # a pole is aimed at this much wider than it is
const LOOK_M := 8.0
const BURIED_M := 0.35
const JOINT_M := 0.26        # marks this close bind the same joint
const PALE := Color(1.0, 0.93, 0.72, 0.6)
const SHAPES := "survival_build_shapes"
const FIXED_BY := 1.6        # m: a mark further than this from every part waits for all of them
const FLIPPED := "|L"


## The layout of parts site `e` has: its recipe's name, or for a mill whose wheel
## hangs further out or lower down, "RECIPE|DOWN,OUT" (Mills.plan_at's hub), or
## for one put up the other way round, "RECIPE|L" (FLIPPED: mirrored across x;
## the overshot wheel's house on its left, Block on question 1311).
## Everything here takes one of these.
static func key(e: Dictionary) -> String:
	return str(e.get("layout", e["recipe"]))


## The parts and marks of layout `k`: as written, or with what hangs on the
## wheel's hub ("hub") moved to where this one's is. Kept once made.
static func craft(k: String) -> Dictionary:
	if not k.contains("|"):
		return HandMoves.craft(k)
	if not Engine.has_meta(SHAPES):
		Engine.set_meta(SHAPES, {})
	var kept: Dictionary = Engine.get_meta(SHAPES)
	if kept.has(k):
		return kept[k]
	var c: Dictionary = HandMoves.craft(k.get_slice("|", 0)).duplicate(true)
	c.erase("worked_box")   # the plain layout's, if it was asked for first
	if k.ends_with(FLIPPED):
		_flip(c)
		kept[k] = c
		return c
	var at := k.get_slice("|", 1).split_floats(",")
	var hub: Array = c["site"]["hub"]
	var by := [0.0, at[0] - float(hub[1]), at[1] - float(hub[2])]
	for sg: Dictionary in c["stages"]:
		for p: Dictionary in (sg.get("set", []) as Array) + (sg.get("ties", []) as Array):
			if bool(p.get("hub", false)):
				for s: Array in (p.get("rods", []) as Array) + (p.get("boxes", []) as Array):
					for w in 6:
						s[w] = float(s[w]) + by[w % 3]
		if bool(sg.get("hub", false)):
			for m: Array in sg["marks"]:
				for w in m.size() - m.size() % 3:
					m[w + m.size() % 3] = float(m[w + m.size() % 3]) + by[w % 3]
	var b: Array = c["site"]["size"]
	for w in 3:
		b[w] = minf(float(b[w]), float(b[w]) + by[w])
		b[w + 3] = maxf(float(b[w + 3]), float(b[w + 3]) + by[w])
	kept[k] = c
	return c


## Layout `c` mirrored across x, in place: every part, tie, prop and mark.
static func _flip(c: Dictionary) -> void:
	var b: Array = c["site"]["size"]
	var x0 := float(b[0])
	b[0] = -float(b[3])
	b[3] = -x0
	var shapes: Array = []
	for p: Dictionary in c["site"].get("props", []):
		shapes.append(p)
	for sg: Dictionary in c["stages"]:
		shapes.append_array((sg.get("set", []) as Array) + (sg.get("ties", []) as Array))
		for m: Array in sg.get("marks", []):
			for w in range(m.size() % 3, m.size(), 3):
				m[w] = -float(m[w])
	for p: Dictionary in shapes:
		for r: Array in p.get("rods", []):
			r[0] = -float(r[0])
			r[3] = -float(r[3])
		for bx: Array in p.get("boxes", []):
			var lo := float(bx[0])
			bx[0] = -float(bx[3])
			bx[3] = -lo


static func stage(rid: String, i: int) -> Dictionary:
	var ss: Array = craft(rid).get("stages", [])
	return ss[i] if i >= 0 and i < ss.size() else {}


static func sets(rid: String, i: int) -> Array:
	return stage(rid, i).get("set", [])


## The work spots of stage `i`, in order.
static func marks(rid: String, i: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for m: Array in stage(rid, i).get("marks", []):
		if m.size() == 3:
			out.append(Vector3(m[0], m[1], m[2]))
			continue
		var n := int(m[0])
		var a := Vector3(m[1], m[2], m[3])
		var b := Vector3(m[4], m[5], m[6])
		for k in n:
			out.append(a.lerp(b, 0.5 if n == 1 else float(k) / (n - 1)))
	return out


## Which joint each mark of stage `i` belongs to: marks close together bind one.
static func joints(rid: String, i: int) -> Array:
	var pts := marks(rid, i)
	var out := []
	var n := 0
	for k in pts.size():
		var of := -1
		for j in k:
			if pts[j].distance_to(pts[k]) < JOINT_M:
				of = out[j]
				break
		if of < 0:
			of = n
			n += 1
		out.append(of)
	return out


## How far `p` lies from a part or tie: negative inside it.
static func distance(part: Dictionary, p: Vector3) -> float:
	var best := INF
	for r: Array in part.get("rods", []):
		var q := Geometry3D.get_closest_point_to_segment(p, Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]))
		best = minf(best, p.distance_to(q) - float(r[6]))
	for b: Array in part.get("boxes", []):
		var lo := Vector3(b[0], b[1], b[2])
		var hi := Vector3(b[3], b[4], b[5])
		var d := (lo - p).max(p - hi)
		var o := d.max(Vector3.ZERO).length()
		best = minf(best, o if o > 0.0 else maxf(d.x, maxf(d.y, d.z)))
	return best


## The box round a part's shapes.
static func part_box(p: Dictionary) -> AABB:
	var out := AABB()
	var first := true
	for s: Array in (p.get("rods", []) as Array) + (p.get("boxes", []) as Array):
		var a := AABB(Vector3(s[0], s[1], s[2]), Vector3.ZERO).expand(Vector3(s[3], s[4], s[5])).grow(float(s[6]) if s.size() > 6 else 0.0)
		out = a if first else out.merge(a)
		first = false
	return out


## The parts of stage `i` that hold its mark `k`: it can be worked once they
## are set. A lashing where two poles cross waits for both.
static func holds(rid: String, i: int, k: int) -> Array:
	var ps := sets(rid, i)
	var pts := marks(rid, i)
	var out := []
	if ps.is_empty() or k < 0 or k >= pts.size():
		return out
	if k == pts.size() - 1:
		return range(ps.size())   # the stage can't end with a part still out
	for j in ps.size():
		if distance(ps[j], pts[k]) < 0.09:
			out.append(j)
	if out.is_empty():
		var near := 0
		for j in ps.size():
			if distance(ps[j], pts[k]) < distance(ps[near], pts[k]):
				near = j
		return [near] if distance(ps[near], pts[k]) < FIXED_BY else range(ps.size())
	return out


## The box round the whole finished thing.
static func bounds(rid: String) -> AABB:
	var s: Dictionary = craft(rid).get("site", {})
	var b: Array = s.get("size", [-0.5, 0, -0.5, 0.5, 1, 0.5])
	return AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2]))


static func place(e: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), e.get("pos", Vector3.ZERO))


static func aabb(e: Dictionary) -> AABB:
	return place(e) * worked_box(key(e))


## The box round it, every place it is worked at (a sledge's cord trails out in
## front) and every part set by hand (a windmill's sails reach past its body), so
## all of them can be aimed at. Kept once made: each look asks for it.
static func worked_box(rid: String) -> AABB:
	var c := craft(rid)
	if c.has("worked_box"):
		return c["worked_box"]
	var out := bounds(rid)
	for i in (c["stages"] as Array).size():
		for p in marks(rid, i):
			out = out.expand(p)
		for p: Dictionary in sets(rid, i):
			out = out.merge(part_box(p))
	c["worked_box"] = out
	return out


## The open spot of site `e` a look line works: {"spot", "pos"} or {}.
static func aim(e: Dictionary, origin: Vector3, dir: Vector3) -> Dictionary:
	var pts := marks(key(e), int(e.get("stage", 0)))
	var xf := place(e)
	var best := {}
	var best_d := SNAP_M
	for k in BuildSites.open_marks(e):
		var p := xf * pts[k]
		var along := (p - origin).dot(dir)
		if along <= 0.0:
			continue
		var d := (origin + dir * along).distance_to(p) + along * 0.01   # of two in one line, the nearer
		if d < best_d:
			best_d = d
			best = {"spot": k, "pos": p}
	return best


## Where a look line meets site `e`: one of its open marks, or a pole or board
## of it, set or still to come. The space between them can be looked through.
static func ray_hit(e: Dictionary, origin: Vector3, dir: Vector3) -> Variant:
	var xf := place(e)
	var inv := xf.affine_inverse()
	var o := inv * origin
	var d := (inv.basis * dir).normalized()
	var box := worked_box(key(e)).grow(SNAP_M)
	if not box.has_point(o) and box.intersects_ray(o, d) == null:
		return null
	var got := aim(e, origin, dir)
	if not got.is_empty():
		return (got["pos"] as Vector3) - dir.normalized() * BURIED_M   # before a tuft or a bump of ground it is sunk in
	var far := o + d * LOOK_M
	var best := INF
	for i in (craft(key(e))["stages"] as Array).size():
		for p: Dictionary in sets(key(e), i):
			for r: Array in p.get("rods", []):
				var q := Geometry3D.get_closest_points_between_segments(o, far, Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]))
				if q[0].distance_to(q[1]) < float(r[6]) + PAD_M:
					best = minf(best, o.distance_to(q[0]))
			for b: Array in p.get("boxes", []):
				var a := AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2])).grow(PAD_M)
				var hit = null if a.has_point(o) else a.intersects_ray(o, d)
				if hit != null:
					best = minf(best, o.distance_to(hit))
	return null if best == INF else origin + dir.normalized() * best


## The spots that can be worked now, each a gold diamond seen from any side,
## the one aimed at white, and pale where a stroke would leave another place loose.
static func draw_marks(im: ImmediateMesh, e: Dictionary, aimed: int) -> void:
	var open := BuildSites.open_marks(e)
	if open.is_empty():
		return
	var pts := marks(key(e), int(e.get("stage", 0)))
	var xf := place(e)
	var tidy := BuildSites.tidy_marks(e, open, HandMoves.done(e, int(e.get("hits", 0)), pts.size()))
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in open:
		var on := k == aimed
		_diamond(im, xf * pts[k], MARK_M * (1.45 if on else 1.0), Color.WHITE if on else (GOLD if tidy.has(k) else PALE))
	im.surface_end()


static func _diamond(im: ImmediateMesh, p: Vector3, r: float, c: Color) -> void:
	var ring := [Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r)]
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		for up in [1.0, -1.0]:
			im.surface_set_color(c.darkened((0.0 if up > 0.0 else 0.3) + 0.12 * (i % 2)))
			for v: Vector3 in ([a, Vector3(0, r * 1.3, 0), b] if up > 0.0 else [b, Vector3(0, -r * 1.3, 0), a]):
				im.surface_add_vertex(p + v)


## data/hand_moves/big.json and machines.json: a mark for each hit, known items in the right
## amounts, and every part with a shape.
static func validate(rid: String, c: Dictionary, r: Dictionary, looks: Dictionary, errors: Array[String]) -> void:
	var ss := Crafting.stages(r)
	if ((c["site"] as Dictionary).get("size", []) as Array).size() != 6:
		errors.append("build site: %s needs a site size of six numbers" % rid)
	var first := 0
	for i in ss.size():
		var sg: Dictionary = c["stages"][i]
		if not looks.has(str(sg.get("look", ""))) or not LOOKS.has(str(sg.get("look", ""))):
			errors.append("build site: %s stage %d has unknown look '%s'" % [rid, i, sg.get("look", "")])
		var n := 0
		for m: Array in sg.get("marks", []):
			n += 1 if m.size() == 3 else int(m[0])
		if n != int(ss[i]["hits"]):
			errors.append("build site: %s stage %d has %d marks for %d hits" % [rid, i, n, int(ss[i]["hits"])])
		var uses: Dictionary = ss[i].get("uses", {})
		var got := {}
		for p: Dictionary in sg.get("set", []):
			if not (p.get("rods", []) as Array).all(func(q: Array) -> bool: return q.size() == 7) or not (p.get("boxes", []) as Array).all(func(q: Array) -> bool: return q.size() == 6):
				errors.append("build site: %s stage %d has a rod without 7 numbers or a box without 6" % [rid, i])
			if (p.get("rods", []) as Array).is_empty() and (p.get("boxes", []) as Array).is_empty():
				errors.append("build site: %s stage %d has a part with no shape" % [rid, i])
			if bool(p.get("first", false)):
				first += 1
			else:
				got[str(p["item"])] = int(got.get(str(p["item"]), 0)) + int(p.get("n", 1))
		for k in got:
			if int(got[k]) != int(uses.get(k, 0)):
				errors.append("build site: %s stage %d sets %d %s, its recipe uses %d" % [rid, i, got[k], k, int(uses.get(k, 0))])
	if first != 1:
		errors.append("build site: %s needs one part marked first, the one it is started with" % rid)
