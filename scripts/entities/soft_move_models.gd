class_name SoftMoveModels
extends RefCounted
## Baskets, nets, cords and bundles worked place by place (HandMoves; last
## small crafts, plan approved by Block, 2026-12-29): the thing grows under
## the hands, round by round, knot by knot or handful by handful.
## HandMoveModels asks here for every craft that names a "soft" in
## data/hand_moves/soft.json; its "form" says which of the four files draws
## it. Here is what they share. Looks only: nothing here reads or changes game
## state.
##
## Local space: the piece's middle at the origin, y up from the ground.

const META := "survival_soft_palettes"
const LOOKS := ["spokes", "twine_up", "rim", "coil_lay", "coil_holes", "coil_sew",
	"mesh", "floats", "sinkers", "staves", "rungs", "knot_rungs", "lattice", "litter",
	"hook_on", "gorge_ends", "gorge_tie", "shred", "twist_up", "peel", "split_root", "thread", "close_loop",
	"splice", "cheeks", "cut_pouch", "braid",
	"gather", "band", "bed", "nest", "crust", "pound", "blow_up", "neck",
	"tube_roll", "tube_holes", "tube_sew", "tube_cap"]


static func handles(e: Dictionary) -> bool:
	return HandMoves.craft(str(e.get("recipe", ""))).has("soft")


static func spec(e: Dictionary) -> Dictionary:
	return HandMoves.craft(str(e["recipe"]))["soft"]


## Every form there is, and what draws it.
static func form(name: String) -> GDScript:
	match name:
		"basket", "coil", "tube":
			return BasketMoveModels
		"net", "ladder", "cover":
			return NetMoveModels
		"line", "string", "root", "beads", "halter", "sling", "gorge":
			return LineMoveModels
		"bundle", "bed", "nest", "fungus", "flask":
			return BundleMoveModels
	return null


static func _by(e: Dictionary) -> GDScript:
	return form(str(spec(e)["form"]))


## The current stage's `n` places, in order.
static func spots(e: Dictionary, n: int) -> PackedVector3Array:
	var look := str(HandMoves.stage_look(e).get("look", ""))
	var out: PackedVector3Array = _by(e).call("spots", spec(e), look, n)
	return out


## Half its size on the ground, and how tall it stands.
static func size(e: Dictionary) -> Vector3:
	var out: Vector3 = _by(e).call("size", spec(e))
	return out + Vector3(0.05, 0.0, 0.05)


## The boxes of the piece as it is now, into the arrays of HandMoveModels.mesh.
static func build(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, e: Dictionary, did: Array, n: int) -> void:
	_by(e).call("build", [verts, norms, cols], spec(e), progress(e, did, n), e)


## The stages worked so far, by look: {"did", "n", "loose", "pal": the colours
## of what the stage uses}. A stage still to come isn't in it.
static func progress(e: Dictionary, did: Array, n: int) -> Dictionary:
	var now := int(e.get("stage", 0))
	var ss := Crafting.stages(Crafting.recipe_of(e))
	var up := {}
	for i in now + 1:
		var lk := HandMoves.look_of(str(e["recipe"]), i)
		var all := n if i == now else int(ss[i]["hits"])
		var here: Array = did if i == now else range(all)
		up[str(lk["look"])] = {"did": here, "n": all, "full": here.size() >= all, "pal": palette(str(HandMoveModels._used(e, i)["item"])),
			"loose": HandMoves.loose_of(here) if i == now and bool(lk.get("order", false)) else []}
	return up


# --- drawing --------------------------------------------------------------

## An item's own colours, from its ground model.
static func palette(item: String) -> Array:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	var kept: Dictionary = Engine.get_meta(META)
	if not kept.has(item):
		kept[item] = ClayMoveModels._palette(item)
	return kept[item]


static func rnd(a: int, b: int, seed := 0) -> float:
	return float(absi(hash(Vector3i(a, b, seed))) % 1000) / 1000.0


static func tone(pal: Array, a: int, b: int, seed := 0) -> Color:
	return pal[absi(hash(Vector3i(a, b, seed + 11))) % pal.size()]


static func box(to: Array, a: Vector3, b: Vector3, c: Color) -> void:
	HandMoveModels._put(to[0], to[1], to[2], a.x, b.x, a.y, b.y, a.z, b.z, HideMoveModels._col(c))


## A block round `p`, `r` to each side.
static func cube(to: Array, p: Vector3, r: float, c: Color) -> void:
	box(to, p - Vector3(r, r, r), p + Vector3(r, r, r), c)


## A cord, stalk or stick from `a` to `b`, in blocks whose shade changes like
## the turns of a twist. One lying along x or z is drawn in longer pieces.
static func cord(to: Array, a: Vector3, b: Vector3, r: float, pal: Array, seed := 0) -> void:
	var l := a.distance_to(b)
	var d := (b - a).abs()
	var straight := maxf(d.x, d.z) > l * 0.999
	var m := maxi(1, roundi(l / (0.03 if straight else maxf(r * 1.7, 0.012))))
	for i in m:
		var c := tone(pal, i, seed)
		if i % 2 == 0:
			c = c.darkened(0.14)
		var p := a.lerp(b, float(i) / m)
		var q := a.lerp(b, float(i + 1) / m)
		if straight:
			box(to, p.min(q) - Vector3(0.0 if d.x > d.z else r, r, r if d.x > d.z else 0.0),
				p.max(q) + Vector3(0.0 if d.x > d.z else r, r, r if d.x > d.z else 0.0), c)
		else:
			cube(to, (p + q) * 0.5, r, c)


## A cord round the piece's x axis at `x`: a square ring of side `r`.
static func turn(to: Array, x: float, y: float, z: float, r: float, w: float, c: Color) -> void:
	box(to, Vector3(x - w, maxf(0.0, y - r), z - r * 0.7), Vector3(x + w, y + r, z + r * 0.7), c)
	box(to, Vector3(x - w, maxf(0.0, y - r * 0.7), z - r), Vector3(x + w, y + r * 0.7, z + r), c)


## An item's own ground model, its longest side `span` metres, its middle at `at`
## (`flip` turns it end for end).
static func item(to: Array, id: String, at: Vector3, span: float, flip := false) -> void:
	var boxes: Array = VoxelItems.boxes(id)
	if boxes.is_empty():
		cube(to, at + Vector3(0, span * 0.3, 0), span * 0.3, EntityViews.item_color({"item": id}))
		return
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for b in boxes:
		lo = lo.min(Vector3(b[0], b[1], b[2]))
		hi = hi.max(Vector3(b[3], b[4], b[5]))
	var k := span / maxf(0.001, maxf(hi.x - lo.x, hi.z - lo.z))
	var mid := Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
	var swap := (hi.x - lo.x) < (hi.z - lo.z)
	for b in boxes:
		var p := (Vector3(b[0], b[1], b[2]) - mid) * k
		var q := (Vector3(b[3], b[4], b[5]) - mid) * k
		if swap:
			p = Vector3(p.z, p.y, p.x)
			q = Vector3(q.z, q.y, q.x)
		if flip:
			var x := p.x
			p.x = -q.x
			q.x = -x
		box(to, at + p, at + q, Color8(int(b[6]), int(b[7]), int(b[8])))


## `n` places in rows back and forth over a field `w` by `d`.
static func rows(n: int, w: float, d: float, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in n:
		var c := row_of(k, n, w, d)
		out.append(Vector3((c.x + c.z * 0.5 - 0.5) * w, y, (c.y + c.w * 0.5 - 0.5) * d))
	return out


## The share of such a field place `k` takes: x, y, width, depth (0 to 1).
static func row_of(k: int, n: int, w: float, d: float) -> Vector4:
	var r := clampi(roundi(sqrt(n * d / maxf(0.01, w))), 1, n)
	var from := 0
	for j in r:
		var to := roundi(float(n) * (j + 1) / r)
		if k < to:
			var m := to - from
			var i := k - from if j % 2 == 0 else m - 1 - (k - from)
			return Vector4(float(i) / m, float(j) / r, 1.0 / m, 1.0 / r)
		from = to
	return Vector4(0, 0, 1, 1)


## Which of `n` places round the middle an angle belongs to.
static func sector(x: float, z: float, n: int) -> int:
	return mini(n - 1, floori(fposmod(atan2(z, x), TAU) / TAU * n))


static func around(k: int, n: int, r: float, y: float) -> Vector3:
	var a := TAU * (k + 0.5) / n
	return Vector3(cos(a) * r, y, sin(a) * r)
