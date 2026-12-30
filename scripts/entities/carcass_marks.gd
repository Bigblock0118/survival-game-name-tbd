class_name CarcassMarks
extends RefCounted
## How a carcass looks as it is worked place by place, its marks, and which
## one a look line is on (ButcheryCuts, CarcassSpots; asked for by Block,
## 2026-12-29: "You follow lines on the carcass and the hide peels back").
## A done cut is a dark line, a loosened patch bares the flesh with the skin
## folded back at its edge, and a cut joint lets its part come away. Drawn from
## what the carcass keeps, so every player sees the same. Looks only.

const NODE := "Cuts"
const REACH_M := 4.6         # a place further off than this can't be cut from here
const SKIN_PALE := Color(0.74, 0.62, 0.54)
const BONE := Color(0.82, 0.76, 0.64)


## The open place a look line works: {"spot", "pos"}, {"spot": -1, "over",
## "pos"} on a patch that is loose already, or {} for none near enough. A
## place on the side turned away from the eye can't be reached.
static func aim(e: Dictionary, origin: Vector3, dir: Vector3) -> Dictionary:
	var xf := CarcassShape.place(e)
	var lay := CarcassSpots.layout(e)
	var pts: Array = lay["pts"]
	var lk := str(ButcheryCuts.look(e)["look"])
	var did := ButcheryCuts.done(e)
	var open := _seen(lay, xf, origin, ButcheryCuts.open_spots(lk, pts.size(), did))
	var reach := snap(e, lay) * xf.basis.x.length()
	var best := {}
	var best_d := INF
	for k: int in open:
		var p: Vector3 = xf * (pts[k] as Vector3)
		var d := _off(origin, dir, p)
		if d > reach * (1.15 if k == open[0] else 1.0):
			continue
		if k == open[0]:
			d *= 0.6
		if d < best_d:
			best_d = d
			best = {"spot": k, "pos": p}
	if not best.is_empty() or lk != "skin":
		return best
	for k: int in did:
		if k >= ButcheryCuts.line_of(pts.size()):
			var p2: Vector3 = xf * (pts[k] as Vector3)
			var d2 := _off(origin, dir, p2)
			if d2 < reach * 0.8 and d2 < best_d:
				best_d = d2
				best = {"spot": -1, "over": k, "pos": p2}
	return best


static func _off(origin: Vector3, dir: Vector3, p: Vector3) -> float:
	return (origin + dir * maxf(0.0, (p - origin).dot(dir))).distance_to(p)


## Those of `open` in reach and on the side turned to the eye. When only the far
## side is left they count too, so a carcass against a cliff can be finished.
static func _seen(lay: Dictionary, xf: Transform3D, eye: Vector3, open: Array) -> Array:
	var out := []
	var beyond := []
	for k: int in open:
		var to: Vector3 = eye - xf * (lay["pts"][k] as Vector3)
		var d := to.length()
		if d > REACH_M:
			continue
		if to.dot((xf.basis * (lay["norms"][k] as Vector3)).normalized()) > -0.1 * d:
			out.append(k)
		else:
			beyond.append(k)
	return beyond if out.is_empty() else out


## How near a look line must pass to a place to cut it, at full size: past the
## middle of the way to the next one, so a sweep never falls between two.
static func snap(e: Dictionary, lay: Dictionary) -> float:
	if not lay.has("snap"):
		var pts: Array = lay["pts"]
		var least := INF
		for g: Array in ButcheryCuts.groups(str(ButcheryCuts.look(e)["look"]), pts.size()):
			for i in range(int(g[0]) + 1, int(g[1])):
				least = minf(least, (pts[i] as Vector3).distance_to(pts[i - 1]))
		lay["snap"] = clampf(least * 0.65, 0.05, 0.3)
	return lay["snap"]


## Is a look line still about on the carcass? (HandMoveModels.near)
static func near(e: Dictionary, origin: Vector3, dir: Vector3) -> bool:
	return AimShapes.animal_hit(e, origin, dir, 0.2) != null


# --- the marks --------------------------------------------------------------

## The places that can be cut now, as HandMoveModels.draw_marks has them for a
## piece: the next one gold, the one aimed at larger and white.
static func draw_marks(im: ImmediateMesh, e: Dictionary, eye: Vector3, aimed: int) -> void:
	var xf := CarcassShape.place(e)
	var lay := CarcassSpots.layout(e)
	var pts: Array = lay["pts"]
	var lk := str(ButcheryCuts.look(e)["look"])
	var did := ButcheryCuts.done(e)
	var open := _seen(lay, xf, eye, ButcheryCuts.open_spots(lk, pts.size(), did))
	if open.is_empty():
		return
	var l := float(lay["shape"]["l"]) * xf.basis.x.length()
	var side := clampf(snap(e, lay) * 0.3, maxf(0.01, minf(0.04, l * 0.019)), maxf(0.014, minf(0.055, l * 0.045)))
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if lk in ["skin", "open", "strips"]:   # the way the cut goes on
		for g: Array in ButcheryCuts.groups(lk, pts.size()):
			if lk == "skin" and int(g[0]) > 0:
				continue
			for k in range(int(g[0]) + 1, int(g[1])):
				if not did.has(k) and _seen(lay, xf, eye, [k - 1, k]).size() == 2 and (pts[k] as Vector3).distance_to(pts[k - 1]) < float(lay["shape"]["l"]) * 0.4:
					_strip(im, xf * (pts[k - 1] as Vector3), xf * (pts[k] as Vector3), xf.basis * (lay["norms"][k] as Vector3), side * 0.16, Color(HandMoveModels.GOLD, 0.45))
	for k: int in open:
		var up := (xf.basis * (lay["norms"][k] as Vector3)).normalized()
		square(im, xf * (pts[k] as Vector3) + up * (0.008 + float(lay["shape"]["c"]) * 0.4), up, xf.basis.z.normalized(), side, k == open[0], k == aimed)
	im.surface_end()


## One place's mark at p: gold when it is the next one, white under the aim.
static func square(im: ImmediateMesh, p: Vector3, up: Vector3, fwd: Vector3, side: float, next: bool, aimed: bool) -> void:
	var c := Color(HandMoveModels.GOLD, 1.0) if next else Color(HandMoveModels.GOLD.lerp(Color.WHITE, 0.3), 0.65)
	var s := side * (1.15 if next else 1.0)
	if aimed:
		c = Color.WHITE
		s *= 1.3
	var right := up.cross(fwd).normalized() * s
	fwd = right.cross(up).normalized() * s
	for layer in 2:   # a dark line round it, or it is lost on pale fur and bone
		var q := p + up * 0.002 * layer
		var w := s * (0.36 if layer == 0 else 0.2)
		var tone := Color(0.1, 0.07, 0.04, c.a) if layer == 0 else c
		for b: Array in [[-right - fwd, right - fwd], [right - fwd, right + fwd], [right + fwd, -right + fwd], [-right + fwd, -right - fwd]]:
			_strip(im, q + b[0], q + b[1], up, w, tone)


## A flat strip from a to b facing `up`, seen from both sides.
static func _strip(im: ImmediateMesh, a: Vector3, b: Vector3, up: Vector3, w: float, c: Color) -> void:
	var o := (b - a).cross(up).normalized() * w
	var along := (b - a).normalized() * w * 0.5
	var lift := up.normalized() * 0.004
	var q := [a - along - o + lift, a - along + o + lift, b + along + o + lift, b + along - o + lift]
	for i in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
		im.surface_set_color(c)
		im.surface_add_vertex(q[i])


# --- the carcass ------------------------------------------------------------

## Dress the model of carcass `e` (AnimalModels.build) with the work done on it.
static func dress(model: Node3D, e: Dictionary) -> void:
	if WhaleCuts.has(e["species"]):
		WhaleCuts.dress(model, e)
		return
	if not ButcheryCuts.applies(e):
		return
	var did := ButcheryCuts.done(e)
	var opened := _opened(e)
	if did.is_empty() and opened == 0:
		return
	var c := CarcassCuts.new()
	if opened > 0:
		c.begin(CarcassSpots.layout_as(e, "open", opened), e, {"under": "2a0807"})
		c.line(range(opened), [], 1.6)
	if not did.is_empty():
		var lk := ButcheryCuts.look(e)
		var lay := CarcassSpots.layout(e)
		c.begin(lay, e, lk)
		_draw(c, e, str(lk["look"]), did)
		if str(lk["look"]) == "joint":
			_come_away(model, c, lay, did)
	var mi := MeshInstance3D.new()
	mi.name = NODE
	mi.mesh = c.mesh()
	model.add_child(mi)


## How many places the belly was opened with, when that is done already.
static func _opened(e: Dictionary) -> int:
	var ss := Butchery.steps(e)
	for i in mini(int(e.get("step", 0)), ss.size()):
		if str(ButcheryCuts.look_of(str(ss[i]["verb"])).get("look", "")) == "open":
			return int(ss[i]["swings"])
	return 0


static func _draw(c: CarcassCuts, e: Dictionary, lk: String, did: Array) -> void:
	var n := ButcheryCuts.total(e)
	match lk:
		"skin":
			var line := ButcheryCuts.line_of(n)
			c.line(did.filter(func(k: int) -> bool: return k < line), ButcheryCuts.ragged(e), 1.0)
			c.patches(did.filter(func(k: int) -> bool: return k >= line), ButcheryCuts.ragged(e), true)
		"pluck":
			c.patches(did, [], false)
		"strips":
			c.patches(did, [], true)
		"open":
			c.line(did, [], 1.6)
		_:
			for g: Array in ButcheryCuts.groups(lk, n):
				c.line(did.filter(func(k: int) -> bool: return k >= int(g[0]) and k < int(g[1])), [], 1.3)


## Each joint cut right through: its part lies beside the body.
static func _come_away(model: Node3D, c: CarcassCuts, lay: Dictionary, did: Array) -> void:
	var m: Dictionary = lay["shape"]
	var body: Node3D = model.get_node("Body")
	var gs := ButcheryCuts.groups("joint", (lay["pts"] as Array).size())
	for i in gs.size():
		var part := str(lay["joints"][i])
		if part == "back" or not range(int(gs[i][0]), int(gs[i][1])).all(func(k: int) -> bool: return did.has(k)):
			continue
		var stumped := false
		for l: Dictionary in m["limbs"]:
			var at: Vector3 = l["at"]
			var kind := part
			if l["kind"] == "leg":
				kind = "leg" if (part == "fore") == (at.z > CarcassSpots.mid_z(m)) and part in ["fore", "hind"] else ""
			if l["kind"] != kind:
				continue
			var node := body.get_child(int(l["child"])) as Node3D
			var out := Vector3(0, 0, signf(at.z - CarcassSpots.mid_z(m))) if kind != "leg" else Vector3(1, 0, 0.35 * signf(at.z - CarcassSpots.mid_z(m)))
			var by := out * float(m["l"]) * 0.2 + Vector3(0, 0.01 - (l["box"] as AABB).position.y, 0)
			node.position += body.basis.inverse() * by
			var size := (l["box"] as AABB).size
			if kind != "head" or not stumped:   # the neck's, not the head's as well
				c.stump(at, out.normalized(), minf(size.x, minf(size.y, size.z)))
			stumped = true
