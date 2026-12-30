class_name HandMoveModels
extends RefCounted
## How a piece worked by hand moves looks as it is worked, and where its work
## spots lie (HandMoves; asked for by Block, 2026-12-28, question 109101: the
## piece shows where it needs work and each place changes as it is worked).
## The piece is drawn as rods of small cubes in its own wood's colours
## (data/hand_moves.json "rods"): a done spot comes to a point, loses its
## bark, splits, or takes a turn of cord or a coat of pitch. The same model
## lies on the ground (EntityViews) and is held up in the hands
## (HandJoinView). Looks only: nothing here reads or changes game state.
##
## Local space: rods lie along x with the head end at +x, y up from the
## ground, the piece's middle at the origin.

const LOOKS := ["sever", "points", "point", "shave", "slit", "split", "notches", "strip", "roll",
	"wrap", "coat", "noose", "bow", "fit", "seat"]
const V := 0.02            # m: a slice of a rod
const ROD_GAP := 0.2       # m between rods lying side by side
const HEAD_FROM := 0.70    # the head end's zone, as shares of a rod's length
const HEAD_TO := 0.96
const JOINT := 0.81        # where a head set across its haft sits
const SEAT_M := 0.16       # how far off a head starts before it is seated
const NOOSE_R := 0.1
const BEND_M := 0.12       # how far a bow's middle bends
const HIDE_SNAP := 0.34     # a patch of a big hide reaches further than a notch, m
const CLAY_SNAP := 0.16
const MARK_M := 0.02       # half a mark's side
const GOLD := Color(1.0, 0.82, 0.3)


# --- where the work is ----------------------------------------------------

static func _hits(e: Dictionary) -> int:
	if e.has("n"):
		return int(e["n"])
	return int(Crafting.current_stage(e).get("hits", 0))


static func _did(e: Dictionary) -> Array:
	return HandMoves.done(e, int(e.get("hits", 0)), _hits(e))


## The turn (radians) the piece lies at, as its stock did on the ground.
static func place(e: Dictionary) -> Transform3D:
	if BuildSites.is_site(e):
		return BuildParts.place(e)
	return Transform3D(Basis(Vector3.UP, turn_of(e)), e.get("pos", Vector3.ZERO))


## How the piece is turned: along a pole lathe's axis when it lies there
## (PoleLathes), else as its stock did on the ground.
static func turn_of(e: Dictionary) -> float:
	return float(e["lathe_yaw"]) if e.has("lathe_yaw") else GroundLook.turn(int(e.get("id", 0)))


static func _spec(e: Dictionary) -> Dictionary:
	return HandMoves.craft(str(e.get("recipe", "")))


static func _rod_z(rods: Array, i: int) -> float:
	return (i - (rods.size() - 1) * 0.5) * ROD_GAP


## Each spot's place along its rod (shares of its length), for the looks that
## go along one.
static func _along(look: String, n: int, l: float) -> Array:
	var out := HaftMoveModels.along(look, n)
	if not out.is_empty():
		return out
	for k in n:
		var t := (k + 0.5) / n
		var u := 0.5 if n == 1 else float(k) / (n - 1)
		match look:
			"sever":
				out.append(0.5 + (k - (n - 1) * 0.5) * 0.11 / l)
			"points":
				var left := ceili(n / 2.0)
				if k < left:
					out.append(lerpf(0.12, 0.03, 0.5 if left == 1 else float(k) / (left - 1)))
				else:
					out.append(lerpf(0.88, 0.97, 0.5 if n - left == 1 else float(k - left) / (n - left - 1)))
			"point":
				out.append(lerpf(0.84, 0.97, u))
			"slit":
				out.append(lerpf(HEAD_TO, HEAD_FROM + 0.06, u))
			"split":
				out.append(1.0 - t)
			"strip":
				out.append(lerpf(0.3, 1.0, t))
			"wrap", "coat":
				out.append(lerpf(HEAD_FROM + 0.02, HEAD_TO - 0.02, u))
			_:
				out.append(t)
	return out


## The current stage's work spots in local space, in order.
static func spots(e: Dictionary) -> PackedVector3Array:
	if HideMoveModels.handles(e):
		return HideMoveModels.spots(e, _hits(e))
	if ClayMoveModels.handles(e):
		return ClayMoveModels.spots(e, _hits(e))
	if VesselMoveModels.handles(e):
		return VesselMoveModels.spots(e, _hits(e))
	if PieceMoveModels.handles(e):
		return PieceMoveModels.spots(e, _hits(e))
	if SoftMoveModels.handles(e):
		return SoftMoveModels.spots(e, _hits(e))
	var out := PackedVector3Array()
	var lk := HandMoves.stage_look(e)
	var rods: Array = _spec(e).get("rods", [])
	if lk.is_empty() or rods.is_empty():
		return out
	var n := _hits(e)
	var look := str(lk["look"])
	var ri := int(lk.get("rod", 0))
	var rod: Dictionary = rods[ri]
	var l := float(rod["len"])
	var top := float(rod["r"]) * 2.0
	var z := _rod_z(rods, ri)
	match look:
		"notches":
			for k in n:
				var at: Array = lk["at"][k]
				var nr: Dictionary = rods[int(at[0])]
				out.append(Vector3((float(at[1]) - 0.5) * float(nr["len"]), float(nr["r"]) * 2.0, _rod_z(rods, int(at[0]))))
		"noose":
			for k in n:
				var a := TAU * (k + 0.5) / n
				out.append(_noose_at(l, z) + Vector3(cos(a), 0.0, sin(a)) * NOOSE_R + Vector3(0, 0.02, 0))
		"seat":
			for k in n:
				out.append(Vector3(_head_x(e, l) + SEAT_M * (1.0 - float(k + 1) / (n + 1)), top, z))
		"fit":
			for k in n:
				out.append(Vector3(lerpf(-0.3, 0.3, (k + 0.5) / n) * l, top, 0.0))
		_:
			var fs := _along(look, n, l)
			var side := top * 0.5 + 0.012   # winding goes from one side of the joint to the other
			for k in n:
				var dz := HaftMoveModels.aside(look, k)
				if look == "wrap":
					dz = side if k % 2 == 0 else -side
				elif look == "bow":
					dz = -_bend(float(fs[k]), _did(e).size() / float(n))
				out.append(Vector3((float(fs[k]) - 0.5) * l, top, z + dz))
	return out


## How near a look line must pass to a spot to work it: past the middle of
## the way to the next one, so a sweep never falls between two.
static func snap(pts: PackedVector3Array, most := 0.12) -> float:
	var least := INF
	for i in range(1, pts.size()):
		least = minf(least, pts[i].distance_to(pts[i - 1]))
	return clampf(least * 0.65, 0.03, most)


## The furthest a spot reaches: a patch of a big hide more than a notch.
static func _most(e: Dictionary) -> float:
	return HIDE_SNAP if HideMoveModels.handles(e) else CLAY_SNAP if ClayMoveModels.handles(e) or VesselMoveModels.handles(e) or SoftMoveModels.handles(e) else 0.12


## The open spot a look line works: {"spot", "pos"}, or {} for none near
## enough; {"spot": -1, "over", "pos"} on a patch that is done and wears.
## The next spot in order wins over others about as near.
static func aim(e: Dictionary, xf: Transform3D, origin: Vector3, dir: Vector3) -> Dictionary:
	if BuildSites.is_site(e):
		return BuildParts.aim(e, origin, dir)
	var pts := spots(e)
	var did := _did(e)
	var nxt := HandMoves.next_spot(did, pts.size())
	var reach := snap(pts, _most(e)) * xf.basis.x.length()
	var best := {}
	var best_d := INF
	var over := -1   # a patch that is done and would wear thin
	var over_d := reach
	for k in pts.size():
		var p := xf * pts[k]
		var d := (origin + dir * maxf(0.0, (p - origin).dot(dir))).distance_to(p)
		if did.has(k):
			if d < over_d:
				over_d = d
				over = k
			continue
		if d > reach * (1.15 if k == nxt else 1.0):
			continue
		if k == nxt:
			d *= 0.6
		if d < best_d:
			best_d = d
			best = {"spot": k, "pos": p}
	if best.is_empty() and over >= 0 and bool(HandMoves.stage_look(e).get("wears", false)):
		return {"spot": -1, "over": over, "pos": xf * pts[over]}
	return best


## Is a look line still about on the piece? A sweep that slips off it for a
## moment goes on (Player); further off, the hold ends as usual.
static func near(e: Dictionary, origin: Vector3, dir: Vector3) -> bool:
	return aabb(e).grow(0.2).intersects_ray(origin, dir) != null


## What a look line can hit of the piece where it lies.
static func aabb(e: Dictionary) -> AABB:
	if BuildSites.is_site(e):
		return BuildParts.aabb(e)
	var size := half(e)
	var h := Vector2(size.x, size.z)
	var a := turn_of(e)
	var c := absf(cos(a))
	var s := absf(sin(a))
	var out := Vector2(c * h.x + s * h.y, s * h.x + c * h.y)
	return AABB((e["pos"] as Vector3) - Vector3(out.x, 0, out.y), Vector3(out.x * 2.0, size.y, out.y * 2.0))


## Half the piece's width and depth, and how tall it stands, before it is turned.
static func half(e: Dictionary) -> Vector3:
	var h := HideMoveModels.half(e) if HideMoveModels.handles(e) else Vector2(0.2, 0.1)
	var tall := 0.14
	if ClayMoveModels.handles(e) or VesselMoveModels.handles(e) or PieceMoveModels.handles(e) or SoftMoveModels.handles(e):
		var size := ClayMoveModels.size(e) if ClayMoveModels.handles(e) else VesselMoveModels.size(e) if VesselMoveModels.handles(e) \
			else SoftMoveModels.size(e) if SoftMoveModels.handles(e) else PieceMoveModels.size(e)
		h = Vector2(size.x, size.z)
		tall = maxf(tall, size.y)
	var rods: Array = _spec(e).get("rods", [])
	for i in rods.size():
		h.x = maxf(h.x, float(rods[i]["len"]) * 0.5 + 0.05)
		h.y = maxf(h.y, absf(_rod_z(rods, i)) + float(rods[i]["r"]) + 0.05)
	return Vector3(h.x, tall, h.y)


# --- the marks ------------------------------------------------------------

## The open spots drawn over the piece into `im` as a surface of their own:
## a gold square on the next one, paler ones on the rest and a line through
## them the way the work goes, the spot aimed at larger and white. In the
## hands (`hand`, before the camera) the cord being wound runs to the hand.
static func draw_marks(im: ImmediateMesh, e: Dictionary, xf: Transform3D, aimed: int, hand := Vector3.INF) -> void:
	if BuildSites.is_site(e):
		BuildParts.draw_marks(im, e, aimed)
		return
	var pts := spots(e)
	var did := _did(e)
	var nxt := HandMoves.next_spot(did, pts.size())
	if nxt < 0:
		return
	var big := clampf(snap(pts, HIDE_SNAP) / 0.09, 0.6 if PieceMoveModels.handles(e) else 1.0, 2.0)   # easy to see on a wide hide too
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if hand != Vector3.INF and not did.is_empty() and str(HandMoves.stage_look(e)["look"]) == "wrap":
		_bar(im, xf, pts[int(did[-1])], xf.affine_inverse() * hand, 0.004, EntityViews.item_color(_used(e, int(e["stage"]))))
	var last := -1
	for k in pts.size():
		if did.has(k):
			continue
		if last >= 0:
			_bar(im, xf, pts[last], pts[k], 0.003, Color(GOLD, 0.35))
		last = k
	for k in pts.size():
		if did.has(k):
			continue
		var c := Color(GOLD, 1.0) if k == nxt else Color(GOLD.lerp(Color.WHITE, 0.3), 0.55)
		var h := MARK_M * big
		if k == aimed:
			c = Color(1, 1, 1, 1)
			h *= 1.3
		var p := pts[k] + Vector3(0, 0.006, 0)
		if PieceMoveModels.handles(e):   # a dark line round it, or it is lost on bone and pale stone
			for q in [Vector3(-1, 0, 0), Vector3(1, 0, 0)]:
				_bar(im, xf, p + Vector3(q.x * h, -0.001, -h - 0.007), p + Vector3(q.x * h, -0.001, h + 0.007), 0.009, Color(0.1, 0.07, 0.04, c.a))
				_bar(im, xf, p + Vector3(-h - 0.007, -0.001, q.x * h), p + Vector3(h + 0.007, -0.001, q.x * h), 0.009, Color(0.1, 0.07, 0.04, c.a))
		for s in [[Vector3(-h, 0, -h), Vector3(h, 0, -h)], [Vector3(h, 0, -h), Vector3(h, 0, h)],
				[Vector3(h, 0, h), Vector3(-h, 0, h)], [Vector3(-h, 0, h), Vector3(-h, 0, -h)]]:
			_bar(im, xf, p + s[0], p + s[1], 0.005, c)
	im.surface_end()


## The gold lines over clay being formed (ClayMoveModels.marks), as a surface
## of their own.
static func draw_clay(im: ImmediateMesh, e: Dictionary, cell: int, eye: Vector3) -> void:
	var xf := place(e)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for m: Array in ClayMoveModels.marks(e, cell, eye):
		for l: Array in m[0]:
			var a: Vector3 = l[0]
			var b: Vector3 = l[1]
			_bar(im, xf, a, b, m[2], m[1])
			if absf(b.y - a.y) > 0.01:   # an upright one, seen from the other two sides too
				_bar(im, xf, a, b, m[2], m[1], Vector3.BACK)
	im.surface_end()


## A flat bar from a to b, seen from both sides.
static func _bar(im: ImmediateMesh, xf: Transform3D, a: Vector3, b: Vector3, w: float, c: Color, across := Vector3.RIGHT) -> void:
	var o := (b - a).normalized().cross(Vector3.UP).normalized() * w
	if o == Vector3.ZERO:
		o = across * w   # an upright bar
	var q := [xf * (a - o), xf * (a + o), xf * (b + o), xf * (b - o)]
	for i in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
		im.surface_set_color(c)
		im.surface_add_vertex(q[i])


# --- the piece ------------------------------------------------------------

static func _head_x(e: Dictionary, l: float) -> float:
	var h: Dictionary = _spec(e).get("head", {})
	if bool(h.get("across", false)):
		return (JOINT - 0.5) * l
	return l * 0.5 + float(h.get("size", 0.1)) * 0.22   # its tang down in the split


static func _noose_at(l: float, z: float) -> Vector3:
	return Vector3(-l * 0.5 + 0.03, 0.02, z + NOOSE_R + 0.03)


static func _bend(f: float, share: float) -> float:
	return BEND_M * share * (1.0 - pow(2.0 * f - 1.0, 2.0))


## Was stage `i` worked on this piece (an optional one can have been left out)?
static func _worked(e: Dictionary, i: int) -> bool:
	return i < int(e.get("stage", 0)) and (not e.has("worked") or (e["worked"] as Array).has(i))


## The stack of an item that went (or is going) into the piece.
static func _stack_of(e: Dictionary, item: String) -> Dictionary:
	if str(e["src"]["item"]) == item:
		return e["src"]
	var got: Array = (e.get("taken", {}) as Dictionary).get(item, [])
	return got[0] if not got.is_empty() else {"item": item}


## The item stage `i` uses: the alternative taken when one was, else as written.
static func _used(e: Dictionary, i: int) -> Dictionary:
	var ss := Crafting.stages(Crafting.recipe_of(e))
	var sg: Dictionary = ss[i]
	var keys: Array = (sg.get("uses", {}) as Dictionary).keys()
	for alt in sg.get("alt", []):
		keys.append_array((alt.get("uses", {}) as Dictionary).keys())
	for k in keys:
		if (e.get("taken", {}) as Dictionary).has(k):
			return _stack_of(e, str(k))
	return {"item": str(keys[0])} if not keys.is_empty() else e["src"]


## The rods as they are now, each {"l", "r", "z", "shape", "pal", "slices"}.
static func _build(e: Dictionary) -> Array:
	var spec := _spec(e)
	var rods: Array = spec.get("rods", [])
	var out := []
	for i in rods.size():
		var d: Dictionary = rods[i]
		var l := float(d["len"])
		var r := float(d["r"])
		var shape := str(d.get("shape", "round"))
		var src := _stack_of(e, str(d["item"])) if d.has("item") else e["src"] as Dictionary
		var slices := []
		var m := maxi(2, roundi(l / V))
		for k in m:
			slices.append({"f": (k + 0.5) / m, "r": r, "pale": false, "cut": 0.0, "gap": false, "slit": false,
				"open": false, "coat": Color(0, 0, 0, 0), "cr": 0.0, "dz": 0.0, "dx": 0.0, "roll": 0.0, "leaf": false})
		out.append({"l": l, "r": r, "z": _rod_z(rods, i), "shape": shape,
			"pal": WorkpieceModels.palette({"src": src}), "slices": slices, "col": EntityViews.item_color(src), "half": false,
			"hide": d.has("until") and int(e.get("stage", 0)) > int(d["until"])})
	var n_stages: int = (spec.get("stages", []) as Array).size()
	var now := int(e.get("stage", 0))
	for i in n_stages:
		var lk := HandMoves.look_of(str(e["recipe"]), i)
		if i == now:
			_apply(e, out, lk, i, _did(e), _hits(e))
		elif _worked(e, i):
			var all := int(Crafting.stages(Crafting.recipe_of(e))[i]["hits"])
			_apply(e, out, lk, i, range(all), all)
		elif i > now and str(lk["look"]) == "strip":
			_apply(e, out, lk, i, [], 1)
	return out


## What a stage's done spots change on the rods.
static func _apply(e: Dictionary, rods: Array, lk: Dictionary, stage: int, did: Array, n: int) -> void:
	var look := str(lk["look"])
	var rod: Dictionary = rods[int(lk.get("rod", 0))]
	var l: float = rod["l"]
	var full := did.size() >= n
	if look == "notches":
		for k in did:
			var at: Array = lk["at"][k]
			var nr: Dictionary = rods[int(at[0])]
			for s in nr["slices"]:
				if absf(float(s["f"]) - float(at[1])) * float(nr["l"]) < 0.022:
					s["cut"] = 0.45
					s["pale"] = true
		return
	if look == "fit":
		for r in rods:
			r["z"] = float(r["z"]) * (1.0 - 0.75 * did.size() / float(n))
		return
	if look == "bow":
		for s in rod["slices"]:
			s["dz"] = -_bend(float(s["f"]), did.size() / float(n))
		return
	if look in ["noose", "seat"]:
		return   # drawn on their own (_extras, head)
	var fs := _along(look, n, l)
	var loose := HandMoves.loose_of(did) if bool(lk.get("order", false)) else []
	if HaftMoveModels.LOOKS.has(look):
		HaftMoveModels.apply(rod, look, did, n, loose, ClayMoveModels._palette(str(_used(e, stage)["item"]))[0])
		return
	var col := EntityViews.item_color(_used(e, stage)) if look in ["wrap", "coat"] else Color.WHITE
	for s in rod["slices"]:
		var f := float(s["f"])
		var k := 0
		for j in n:
			if absf(float(fs[j]) - f) < absf(float(fs[k]) - f):
				k = j
		var on := did.has(k)
		match look:
			"sever":
				var d := absf(f - 0.5) * l
				if full:
					s["gap"] = d < V
					s["dx"] = 0.03 if f > 0.5 else -0.03
				elif on and absf(f - float(fs[k])) * l < 0.035:
					s["cut"] = 0.6
				if on and d < 0.09:
					s["pale"] = true
			"points", "point":
				var tip := minf(f, 1.0 - f) if look == "points" else 1.0 - f
				if on and tip * l < 0.16:
					s["pale"] = true
					s["r"] = float(rod["r"]) * clampf(0.2 + tip * l / 0.17, 0.2, 1.0)
			"shave":
				if on:
					s["pale"] = true
					s["r"] = float(rod["r"]) * 0.8
			"slit":
				if on and f > HEAD_FROM:
					s["slit"] = true
			"split":
				s["open"] = on
				if full:
					rod["half"] = true
			"strip":
				if f > 0.2:
					s["leaf"] = not on
			"roll":
				s["roll"] = (0.75 if loose.has(k) else 1.0) if on else 0.0
			"wrap", "coat":
				if on and f >= HEAD_FROM - 0.01 and f <= HEAD_TO + 0.01:
					var was := maxf(float(s["cr"]), float(s["r"]))
					s["cr"] = was + (0.008 if look == "wrap" else 0.005) + (0.009 if loose.has(k) else 0.0)
					s["coat"] = col


static func _tone(c: Color) -> Color:
	return (WorkpieceModels._toned([c]) as Array)[0]


## The piece as one mesh: its rods, the noose or bow string, and on the
## ground the shavings cut off it.
static func mesh(e: Dictionary) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var seed := int(e.get("id", 0))
	var sheet := HideMoveModels.handles(e) or ClayMoveModels.handles(e) or VesselMoveModels.handles(e) or PieceMoveModels.handles(e) or SoftMoveModels.handles(e)
	if HideMoveModels.handles(e):
		HideMoveModels.build(verts, norms, cols, e, _did(e), _hits(e))
	elif ClayMoveModels.handles(e):
		ClayMoveModels.build(verts, norms, cols, e, _did(e), _hits(e))
	elif VesselMoveModels.handles(e):
		VesselMoveModels.build(verts, norms, cols, e, _did(e), _hits(e))
	elif PieceMoveModels.handles(e):
		PieceMoveModels.build(verts, norms, cols, e, _did(e), _hits(e))
	elif SoftMoveModels.handles(e):
		SoftMoveModels.build(verts, norms, cols, e, _did(e), _hits(e))
	else:
		var rods := _build(e)
		for i in rods.size():
			if not bool(rods[i]["hide"]):
				_rod(verts, norms, cols, rods[i], seed + i * 31)
		_extras(verts, norms, cols, e, rods)
	if not sheet and not e.has("n"):
		_shavings(verts, norms, cols, e, seed)
	var m := ArrayMesh.new()
	if verts.is_empty():
		return m
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, WorkpieceModels.material(V))
	return m


static func _rod(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, rod: Dictionary, seed: int) -> void:
	var l: float = rod["l"]
	var r0: float = rod["r"]
	var z: float = rod["z"]
	var shape: String = rod["shape"]
	var rind: Array = WorkpieceModels._toned(rod["pal"]["rind"])
	var pale: Array = WorkpieceModels._toned(WorkpieceModels.FRESH_WOOD)
	var own := _tone(rod["col"])
	var slices: Array = rod["slices"]
	var w := l / slices.size()
	for k in slices.size():
		var s: Dictionary = slices[k]
		if bool(s["gap"]):
			continue
		var h := absi((k * 73856093) ^ (seed * 19349663))
		var c: Color = pale[h % pale.size()] if bool(s["pale"]) else rind[h % rind.size()]
		var x0 := -l * 0.5 + k * w + float(s["dx"])
		var x1 := x0 + w
		var zc := z + float(s["dz"])
		var r := float(s["r"])
		if shape == "sheet":
			# Bark lying flat, rolled up from its edges into a cone.
			var t := float(s["roll"])
			var hw := lerpf(0.12, lerpf(0.022, 0.05, float(s["f"])), t)
			var tall := lerpf(0.012, hw * 2.0, t)
			var bc := own if h % 3 != 0 else own.darkened(0.15)
			_put(verts, norms, cols, x0, x1, 0.0, tall, zc - hw * (1.0 if t < 0.5 else 0.7), zc + hw * (1.0 if t < 0.5 else 0.7), bc)
			if t >= 0.5:
				_put(verts, norms, cols, x0, x1, tall * 0.2, tall * 0.8, zc - hw, zc + hw, bc)
			continue
		if shape == "board":
			var top := 0.032 if bool(rod["half"]) else r0 * 2.0
			var bw := 0.06
			if bool(s["open"]) and not bool(rod["half"]):
				_put(verts, norms, cols, x0, x1, 0.0, 0.032, zc - bw, zc + bw, pale[h % pale.size()])
				_put(verts, norms, cols, x0, x1, 0.052, top + 0.02, zc - bw, zc + bw, rind[h % rind.size()])
			elif float(s["cut"]) > 0.0:
				_put(verts, norms, cols, x0, x1, 0.0, top * 0.5, zc - bw, zc + bw, (pale[1] as Color).darkened(0.35))
				_put(verts, norms, cols, x0, x1, 0.0, top, zc - bw, zc - bw * 0.35, pale[h % pale.size()])
			else:
				_put(verts, norms, cols, x0, x1, 0.0, top, zc - bw, zc + bw, (pale if bool(rod["half"]) else rind)[h % 3])
			continue
		if shape == "bundle":
			c = own if h % 2 == 0 else own.darkened(0.18)
		if bool(s["leaf"]):
			var lc := own.lerp(_tone(Color(0.42, 0.45, 0.26)), 0.6)
			var lr := r * (1.5 + 0.5 * float(h % 3))
			_put(verts, norms, cols, x0, x1, r0 - r, r0 + r * 1.4, zc - lr, zc + lr, lc if h % 2 == 0 else lc.darkened(0.2))
			continue
		if bool(s["slit"]):
			var pc: Color = pale[h % pale.size()]
			_put(verts, norms, cols, x0, x1, r0 - r, r0 + r, zc - r - 0.008, zc - 0.006, c)
			_put(verts, norms, cols, x0, x1, r0 - r, r0 + r, zc + 0.006, zc + r + 0.008, c)
			_put(verts, norms, cols, x0, x1, 0.0, 0.006, zc - 0.006, zc + 0.006, pc)
			_put(verts, norms, cols, x0, x1, r0 + r, r0 + r + 0.003, zc - r * 0.7, zc - 0.006, pc)
			_put(verts, norms, cols, x0, x1, r0 + r, r0 + r + 0.003, zc + 0.006, zc + r * 0.7, pc)
		elif float(s["cut"]) > 0.0:
			_put(verts, norms, cols, x0, x1, r0 - r, r0 + r - 2.0 * r * float(s["cut"]), zc - r, zc + r, pale[h % pale.size()])
		else:
			_put(verts, norms, cols, x0, x1, r0 - r, r0 + r, zc - r * 0.62, zc + r * 0.62, c)
			_put(verts, norms, cols, x0, x1, r0 - r * 0.62, r0 + r * 0.62, zc - r, zc + r, c)
		if (s["coat"] as Color).a > 0.0:
			var cr := float(s["cr"])
			var cc := _tone(s["coat"])
			if k % 2 == 0:
				cc = cc.darkened(0.16)
				cr += 0.003   # turn by turn
			_put(verts, norms, cols, x0, x1, r0 - minf(cr, r0), r0 + cr, zc - cr * 0.68, zc + cr * 0.68, cc)
			_put(verts, norms, cols, x0, x1, r0 - minf(cr, r0) * 0.68, r0 + cr * 0.68, zc - cr, zc + cr, cc)
		HaftMoveModels.draw(verts, norms, cols, s, x0, x1, r0, zc, k)


static func _put(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray,
		x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, c: Color) -> void:
	WorkpieceModels._box(verts, norms, cols, Vector3(x0, y0, z0), Vector3(x1, y1, z1), c)


## The snare's noose laid round so far, and the bow's string.
static func _extras(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, e: Dictionary, rods: Array) -> void:
	var lk := HandMoves.stage_look(e)
	var look := str(lk.get("look", ""))
	if look == "noose":
		var rod: Dictionary = rods[int(lk.get("rod", 0))]
		var at := _noose_at(rod["l"], rod["z"])
		var n := _hits(e)
		var did := _did(e)
		var loose := HandMoves.loose_of(did)
		var col := _tone(EntityViews.item_color(e["src"]))
		for i in 24:
			var k := mini(n - 1, i * n / 24)
			if not did.has(k):
				continue
			var a := TAU * (i + 0.5) / 24.0
			var p := at + Vector3(cos(a), 0.0, sin(a)) * NOOSE_R * (1.22 if loose.has(k) else 1.0)
			_put(verts, norms, cols, p.x - 0.014, p.x + 0.014, 0.0, 0.018, p.z - 0.014, p.z + 0.014, col if i % 2 == 0 else col.darkened(0.2))
	for i in (_spec(e)["stages"] as Array).size():
		var bl := HandMoves.look_of(str(e["recipe"]), i)
		if str(bl["look"]) != "bow":
			continue
		var share := _did(e).size() / float(maxi(1, _hits(e))) if i == int(e.get("stage", 0)) else (1.0 if _worked(e, i) else 0.0)
		var b: Dictionary = rods[int(bl.get("rod", 0))]
		var half: float = b["l"] * 0.5
		if share > 0.0:
			var cord := _tone(EntityViews.item_color({"item": "cordage"}))
			_put(verts, norms, cols, -half, -half + 2.0 * half * share, 0.014, 0.024, float(b["z"]) - 0.005, float(b["z"]) + 0.005, cord)


## Pale curls lying round the places that were cut.
static func _shavings(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, e: Dictionary, seed: int) -> void:
	var now := int(e.get("stage", 0))
	var ss := Crafting.stages(Crafting.recipe_of(e))
	for i in mini(now + 1, ss.size()):
		var lk := HandMoves.look_of(str(e["recipe"]), i)
		if str(lk.get("move", "")) != "cut":
			continue
		var at := e.duplicate()
		at["stage"] = i
		at["n"] = int(ss[i]["hits"])
		var pts := spots(at)
		var did: Array = _did(e) if i == now else range(pts.size())
		for k in did:
			for j in 3:
				var q := seed * 13 + i * 101 + int(k) * 17 + j * 7
				var side := 1.0 if j % 2 == 0 else -1.0
				var p := pts[k] + Vector3((WorkpieceModels._hash(q) - 0.5) * 0.12, 0.0, side * (0.06 + 0.06 * WorkpieceModels._hash(q + 3)))
				var sx := 0.012 + 0.014 * WorkpieceModels._hash(q + 5)
				var c := _tone(WorkpieceModels.FRESH_WOOD[q % 3])
				_put(verts, norms, cols, p.x - sx, p.x + sx, 0.0, 0.008, p.z - 0.006, p.z + 0.006, c)


## The part set on the end (an axe head, a flake, a point): {"mesh", "xf"},
## sliding home as it is seated, or {} when there is none to show yet.
static func head(e: Dictionary) -> Dictionary:
	var spec := _spec(e)
	var h: Dictionary = spec.get("head", {})
	if h.is_empty():
		return {}
	var at := int(h["seat"])
	var now := int(e.get("stage", 0))
	var item := str(h["from"])
	if item != "input" and now < at:
		return {}
	var st: Dictionary = e["src"] if item == "input" else _used(e, at)
	var m := VoxelItems.mesh(ItemDefs.look_id(st)) if VoxelItems.has_model(ItemDefs.look_id(st)) else null
	if m == null:
		m = _slip(st)
	var b := m.get_aabb()
	var rod: Dictionary = spec["rods"][0]
	var share := 1.0 if _worked(e, at) else (_did(e).size() / float(maxi(1, _hits(e))) if now == at else 0.0)
	var k := float(h["size"]) / maxf(0.01, b.get_longest_axis_size())
	var basis := _laid(b.size, bool(h.get("across", false))).scaled(Vector3(k, k, k))
	var to := Vector3(_head_x(e, float(rod["len"])) + SEAT_M * (1.0 - share), float(rod["r"]), 0.0)
	return {"mesh": m, "xf": Transform3D(basis, to - basis * b.get_center())}


## The turn that lays a model of this size flat, its longest side along the
## haft (x) or across it (z) and its thinnest up.
static func _laid(size: Vector3, across: bool) -> Basis:
	var order := [0, 1, 2]
	order.sort_custom(func(i: int, j: int) -> bool: return size[i] > size[j])
	var cols := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	cols[order[0]] = Vector3.BACK if across else Vector3.RIGHT
	cols[order[1]] = Vector3.RIGHT if across else Vector3.BACK
	cols[order[2]] = Vector3.UP
	var b := Basis(cols[0], cols[1], cols[2])
	if b.determinant() < 0.0:
		cols[order[2]] = Vector3.DOWN   # turned over rather than mirrored
		b = Basis(cols[0], cols[1], cols[2])
	return b


## A thin slip of stone for a part with no model of its own.
static func _slip(st: Dictionary) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var c := _tone(EntityViews.item_color(st))
	for i in 6:
		var w := 0.02 * (1.0 - absf(i - 2.0) / 5.0)
		_put(verts, norms, cols, -0.06 + i * V, -0.04 + i * V, 0.0, 0.01, -w, w, c if i % 2 == 0 else c.lightened(0.12))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, WorkpieceModels.material(V))
	return m
