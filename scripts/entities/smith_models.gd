class_name SmithModels
extends RefCounted
## How a piece being forged looks, where it is aimed at and its goal's gold
## outline (Smithing; Block, 2026-12-28: "watch the shape change"). The
## piece is built of small cubes like the voxel items, in its own metal's
## colours, each part as wide and thick as SmithShape has it; hot, it gives its
## own light at its heat (HeatLook, HotPiece), face by face, so its shape can
## still be read. One mesh per shape and metal, kept while in use
## (KEEP), and shared materials, so nothing here is made per entity.
##
## In its own space the piece lies along x, its first part at -x, its
## underside at y 0; `place` turns that as it is held (flat, on end, over the
## anvil's edge) and lies on the anvil.

const CUBE := 0.025       # one cube: a step of thickness, half a step of width
const KEEP := 48          # meshes kept
const AIM_PAD := 0.02     # how far beyond the metal a look still counts as aimed at it
const AIM_LEAST := 0.045  # least half width aimed at, so a thin rod can be hit

const IRON := [Color8(150, 150, 156), Color8(134, 134, 142), Color8(164, 164, 168)]
const COPPER := [Color8(206, 122, 74), Color8(190, 108, 64), Color8(218, 138, 88)]
const BRONZE := [Color8(196, 150, 82), Color8(180, 134, 70), Color8(210, 166, 98)]
const SLAG := [Color8(74, 66, 62), Color8(92, 80, 72)]

static var _meshes := {}
static var _order: Array[String] = []
static var _laid := {}   # pieces in a fire already drawn there (their ids)


static func _look() -> Dictionary:
	return Smithing.cfg()["look"]


static func part_m() -> float:
	return float(_look()["part_m"])


static func half_w(p: Array) -> float:
	return float(SmithShape.w(p)) * float(_look()["width_m"]) * 0.5


static func thick(p: Array) -> float:
	return float(SmithShape.t(p)) * float(_look()["thick_m"])


static func length(shape: Array) -> float:
	return float(shape.size()) * part_m()


static func metal_of(e: Dictionary) -> String:
	if Bloomery.is_iron(e["src"]):
		return "iron"
	return "bronze" if str(ColdWork.metal_part(e["src"]).get("material", "")) == "bronze" else "copper"


# --- the mesh -------------------------------------------------------------

static func _key(st: Dictionary, metal: String) -> String:
	var k := metal
	for p: Array in st["shape"]:
		k += ".%d%d%s" % [SmithShape.w(p), SmithShape.t(p), SmithShape.flag(p).left(1)]
	return "%s.%d%d" % [k, int(st["bend"][0]), int(st["bend"][1])]


static func mesh(st: Dictionary, metal: String) -> ArrayMesh:
	var k := _key(st, metal)
	if _meshes.has(k):
		return _meshes[k]
	var m := _build(st, metal)
	_meshes[k] = m
	_order.append(k)
	if _order.size() > KEEP:
		_meshes.erase(_order.pop_front())
	return m


static func _hash(x: int, y: int, z: int) -> int:
	return absi((x * 73856093) ^ (y * 19349663) ^ (z * 83492791))


## The cubes of a shape: Vector3i -> Color, x along it from its first part,
## y up, z across from its middle. A bent end's cubes hang below y 0.
static func cells(st: Dictionary, metal: String) -> Dictionary:
	var cols: Array = IRON if metal == "iron" else (BRONZE if metal == "bronze" else COPPER)
	var shape: Array = st["shape"]
	var per := roundi(part_m() / CUBE)
	var out := {}
	for i in shape.size():
		var p: Array = shape[i]
		var hw := roundi(half_w(p) / CUBE)
		var hh := roundi(thick(p) / CUBE)
		var mark := SmithShape.flag(p)
		var bent := (i == 0 and int(st["bend"][0]) == 1) or (i == shape.size() - 1 and int(st["bend"][1]) == 1)
		for x in per:
			for z in range(-hw, hw):
				if mark == "hole" and x >= 1 and x < per - 1 and (z == -1 or z == 0):
					continue
				for y in hh:
					var n := _hash(i * per + x, y, z)
					var c: Color = cols[(n >> 3) % cols.size()]
					if mark == "loose":
						if (n >> 5) % 9 == 0 and (y == hh - 1 or z == -hw or z == hw - 1):
							continue   # pits and gaps in the spongy bloom
						if (n >> 7) % 3 == 0:
							c = SLAG[(n >> 9) % SLAG.size()]
					var at := Vector3i(i * per + x, y, z)
					if bent:
						var out_x := per - 1 - x if i == 0 else x   # steps away from the bend
						at = Vector3i(per - 1 - y if i == 0 else i * per + y, hh - 1 - out_x, z)
					out[at] = c
	return out


## 0 in the middle of a piece up to 1 at its tips and thin edges, which lose
## their heat first.
static func _cooler(cs: Dictionary, k: Vector3i, longest: int) -> float:
	var to_end := float(mini(k.x, longest - 1 - k.x)) / maxf(1.0, float(longest) * 0.4)
	var out := 0.65 * clampf(1.0 - to_end, 0.0, 1.0)
	if not cs.has(k + Vector3i.BACK) or not cs.has(k + Vector3i.FORWARD):
		out += 0.2
	if not cs.has(k + Vector3i.UP) and not cs.has(k + Vector3i.DOWN):
		out += 0.15   # one cube thick
	return clampf(out, 0.0, 1.0)


static func _build(st: Dictionary, metal: String) -> ArrayMesh:
	var cs := cells(st, metal)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var off := Vector3(-length(st["shape"]) * 0.5, 0.0, 0.0)
	var longest := roundi(length(st["shape"]) / CUBE)
	for k: Vector3i in cs:
		var a := off + Vector3(k) * CUBE
		var b := a + Vector3.ONE * CUBE
		var c: Color = VoxelItems.seen(cs[k]).srgb_to_linear()
		var sc := c * 0.8
		c.a = _cooler(cs, k, longest)   # read by the shader: how much cooler than its middle
		sc.a = c.a
		if not cs.has(k + Vector3i.UP):
			WorkpieceModels._quad(verts, norms, cols, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.UP, c)
		if not cs.has(k + Vector3i.DOWN):
			WorkpieceModels._quad(verts, norms, cols, Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z), Vector3.DOWN, sc)
		if not cs.has(k + Vector3i.RIGHT):
			WorkpieceModels._quad(verts, norms, cols, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3.RIGHT, sc)
		if not cs.has(k + Vector3i.LEFT):
			WorkpieceModels._quad(verts, norms, cols, Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3.LEFT, sc)
		if not cs.has(k + Vector3i.BACK):
			WorkpieceModels._quad(verts, norms, cols, Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3.BACK, sc)
		if not cs.has(k + Vector3i.FORWARD):
			WorkpieceModels._quad(verts, norms, cols, Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3.FORWARD, sc)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, material())
	return m


const SHADER := "res://scripts/entities/hot_metal.gdshader"

static var _mat: ShaderMaterial


## The one material every piece shares; its heat is a parameter of the node (HotPiece).
static func material() -> Material:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(SHADER)
		_mat.set_shader_parameter("texel", CUBE * 0.5)
		_mat.set_shader_parameter("stops", HeatLook.shader_stops())
	return _mat


## The piece as a node, glowing as metal at `t` degrees C does.
static func node(e: Dictionary, t: float) -> HotPiece:
	var mi := HotPiece.new()
	mi.name = "forged"
	mi.mesh = mesh(Smithing.state_of(e), metal_of(e))
	if e.has("in_fire"):
		mi.set_instance_shader_parameter("in_coals", 1.0)
	mi.heat_to(t)
	return mi


const SINK_M := 0.16   # how far above the coals a piece just laid in them starts
const SINK_S := 0.45

## EntityViews' look for a piece lying in the world. One just laid in a fire
## comes down into the coals (`animate`: the world is running, not loading).
static func draw(e: Dictionary, root: Node3D, animate: bool, clock: GameClock = null) -> void:
	var fresh := animate and e.has("in_fire") and not _laid.has(int(e["id"]))
	if e.has("in_fire"):
		if _laid.size() > KEEP:
			_laid.clear()
		_laid[int(e["id"])] = true
	var mi := node(e, IronHeat.at_hours(e, clock.hours if clock != null and not e.has("in_fire") else NAN))
	mi.piece = e   # it goes on cooling, or heating, as it lies there
	mi.clock = clock
	mi.transform = Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), Vector3.ZERO) * posture(Smithing.state_of(e))
	root.add_child(mi)
	if fresh:
		var to := mi.position
		mi.position = to + Vector3(0.0, SINK_M, 0.12)
		mi.tree_entered.connect(func() -> void:
			var tw := mi.create_tween()
			tw.tween_property(mi, "position", to, SINK_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN), CONNECT_ONE_SHOT)


## Where each tongs' jaws close, in the held model's space (HeldModels).
const JAWS := {"tongs": Vector3(0.0, 0.265, -0.18), "copper_tongs": Vector3(0.0, 0.322, -0.222), "smith_tongs": Vector3(0.0, 0.332, -0.228)}
const IN_HAND := Vector3(0.0, 0.0, -0.12)   # and where a cold piece is held with bare hands
const HELD_SIZE := 0.7
const HELD_NAME := "forge_work"
const HELD_TILT := 0.3    # how far up out of level it points away from the holder


## Puts the carried piece `st` (Smithing.PIECE; {} for none) in the hand
## under `hand`, gripped by one end in the jaws of `grip` and pointing ahead.
## The same piece only takes its heat now, `t` degrees C.
static func hold(hand: Node3D, st: Dictionary, grip: String, t: float) -> void:
	var old := hand.get_node_or_null(HELD_NAME)
	var key := ""
	if not st.is_empty():
		var wp: Dictionary = st["smith"]["wp"]
		key = "%s|%s" % [_key(Smithing.state_of(wp), metal_of(wp)), grip]
	if (str(old.get_meta("key")) if old != null else "") == key:
		if old != null:
			(old.get_node("forged") as HotPiece).heat_to(t)
		return
	if old != null:
		hand.remove_child(old)
		old.queue_free()
	if key == "":
		return
	var e: Dictionary = st["smith"]["wp"]
	var root := Node3D.new()
	root.name = HELD_NAME
	root.set_meta("key", key)
	root.position = JAWS.get(grip, IN_HAND)
	root.rotation = Vector3(HELD_TILT, 0.0, 0.0)
	root.scale = Vector3.ONE * HELD_SIZE
	var mi := node(e, t)
	mi.rotation.y = PI * 0.5   # its length runs ahead (-z), its first part last
	mi.position = Vector3(0.0, -thick(Smithing.state_of(e)["shape"][0]) * 0.5, -length(Smithing.state_of(e)["shape"]) * 0.5 + 0.05)
	root.add_child(mi)
	hand.add_child(root)


# --- where it is ----------------------------------------------------------

## From the piece's own space to how it is held on the anvil.
static func posture(st: Dictionary) -> Transform3D:
	var shape: Array = st["shape"]
	var half := length(shape) * 0.5
	match int(st.get("post", 0)):
		SmithShape.END_A_UP:
			return Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-thick(shape[0]) * 0.5, half, 0.0))
		SmithShape.END_B_UP:
			return Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(thick(shape[shape.size() - 1]) * 0.5, half, 0.0))
		SmithShape.EDGE_A:
			return Transform3D(Basis.IDENTITY, Vector3(half - part_m() - float(_look()["anvil_half_m"]), 0.0, 0.0))
		SmithShape.EDGE_B:
			return Transform3D(Basis.IDENTITY, Vector3(float(_look()["anvil_half_m"]) - half + part_m(), 0.0, 0.0))
	return Transform3D.IDENTITY


static func place(e: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), e["pos"]) * posture(Smithing.state_of(e))


## A part's box in the piece's own space.
static func part_box(st: Dictionary, i: int) -> AABB:
	var shape: Array = st["shape"]
	var p: Array = shape[i]
	var x := -length(shape) * 0.5 + float(i) * part_m()
	var hw := half_w(p)
	if (i == 0 and int(st["bend"][0]) == 1) or (i == shape.size() - 1 and int(st["bend"][1]) == 1):
		var th := thick(p)
		return AABB(Vector3(x + part_m() - th if i == 0 else x, th - part_m(), -hw), Vector3(th, part_m(), hw * 2.0))
	return AABB(Vector3(x, 0.0, -hw), Vector3(part_m(), thick(p), hw * 2.0))


static func aabb(e: Dictionary) -> AABB:
	var st := Smithing.state_of(e)
	var b := part_box(st, 0)
	for i in range(1, (st["shape"] as Array).size()):
		b = b.merge(part_box(st, i))
	return place(e) * b


## The cell of the piece under a look ray (SmithShape.cell), or -1. Stood on
## end or over the edge only the end to strike counts, wherever it is aimed at.
static func cell_at(e: Dictionary, origin: Vector3, dir: Vector3) -> int:
	var st := Smithing.state_of(e)
	var shape: Array = st["shape"]
	var inv := place(e).affine_inverse()
	var o := inv * origin
	var d := (inv.basis * dir).normalized()
	var best := -1
	var best_d := INF
	var hit := Vector3.ZERO
	for i in shape.size():
		var b := part_box(st, i)
		var grow := maxf(0.0, AIM_LEAST - b.size.z * 0.5)
		b.position.z -= grow
		b.size.z += grow * 2.0
		var ends := AIM_PAD if i == 0 or i == shape.size() - 1 else 0.0
		b = AABB(b.position - Vector3(ends, 0.0, AIM_PAD), b.size + Vector3(ends * 2.0, 0.0, AIM_PAD * 2.0))   # not upward: a slanting look would land nearer than it points
		if int(st["post"]) in [SmithShape.END_A_UP, SmithShape.END_B_UP]:
			b = AABB(b.position - Vector3(0.0, AIM_PAD, 0.0), b.size + Vector3(0.0, AIM_PAD * 2.0, 0.0))   # stood on end only its top is struck, so its broad faces count too
		var h = b.intersects_ray(o, d)
		if h == null:
			continue
		var at: Vector3 = h
		if at.distance_to(o) < best_d:
			best_d = at.distance_to(o)
			best = i
			hit = at
	if best < 0:
		return -1
	match int(st["post"]):
		SmithShape.END_A_UP, SmithShape.EDGE_A:
			return SmithShape.cell(0, SmithShape.TIP)
		SmithShape.END_B_UP, SmithShape.EDGE_B:
			return SmithShape.cell(shape.size() - 1, SmithShape.TIP)
	var half := length(shape) * 0.5
	if (best == 0 and hit.x < -half + part_m() * 0.4) or (best == shape.size() - 1 and hit.x > half - part_m() * 0.4):
		return SmithShape.cell(best if shape.size() > 1 else 0, SmithShape.TIP)
	var side := absf(hit.z) > maxf(half_w(shape[best]), AIM_LEAST) * 0.55
	return SmithShape.cell(best, SmithShape.SIDE if side else SmithShape.MIDDLE)


## Line pairs round the part of the piece a cell stands for, in the world:
## the tip's end, the two sides, or the middle of its top.
static func cell_lines(e: Dictionary, c: int) -> PackedVector3Array:
	var st := Smithing.state_of(e)
	var i := SmithShape.part_of(c)
	var out := PackedVector3Array()
	if i < 0 or i >= (st["shape"] as Array).size():
		return out
	var b := part_box(st, i)
	var last := i > 0 or int(st["post"]) == SmithShape.END_B_UP
	match SmithShape.zone_of(c):
		SmithShape.TIP:
			if int(st["post"]) < SmithShape.EDGE_A:
				if last:
					b.position.x += b.size.x * 0.6
				b.size.x *= 0.4
		SmithShape.MIDDLE:
			b.position.z += b.size.z * 0.22
			b.size.z *= 0.56
		SmithShape.SIDE:
			for s: float in [0.0, 0.78]:
				var q := AABB(b.position + Vector3(0.0, 0.0, b.size.z * s), Vector3(b.size.x, b.size.y, b.size.z * 0.22))
				_box_lines(out, place(e), q.grow(0.003))
			return out
	_box_lines(out, place(e), b.grow(0.003))
	return out


## Where a cell's blow lands, in the world.
static func cell_center(e: Dictionary, c: int) -> Vector3:
	var st := Smithing.state_of(e)
	var i := clampi(SmithShape.part_of(c), 0, (st["shape"] as Array).size() - 1)
	var b := part_box(st, i)
	var on_end := int(st["post"]) in [SmithShape.END_A_UP, SmithShape.END_B_UP]
	var at := b.get_center() + (Vector3.ZERO if on_end else Vector3(0.0, b.size.y * 0.5, 0.0))
	if SmithShape.zone_of(c) == SmithShape.TIP:
		at.x += part_m() * (0.5 if on_end else 0.4) * (1.0 if i > 0 or int(st["post"]) == SmithShape.END_B_UP else -1.0)
	return place(e) * at


static func _box_lines(out: PackedVector3Array, xf: Transform3D, b: AABB) -> void:
	var c: Array[Vector3] = []
	for i in 8:
		c.append(xf * (b.position + b.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)))
	for pr: Array in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
		out.append(c[pr[0]])
		out.append(c[pr[1]])


## The goal's outline over the piece as it lies, in the world, as line pairs:
## "want" where the piece isn't right yet, "right" where it is. `grow`: how far
## off the metal, so a few drawn side by side make a line thick enough to see.
static func goal_lines(e: Dictionary, grow := 0.002) -> Dictionary:
	var st := Smithing.state_of(e)
	var want := PackedVector3Array()
	var right := PackedVector3Array()
	if not Smithing.handles(e):
		return {"want": want, "right": right}
	var goal := SmithShape.goal_as_lying(st, Smithing.goal_of(e))
	var shape: Array = st["shape"]
	var bend := SmithShape.bends_as_lying(st, Smithing.goal_of(e), Smithing.bends_of(e))
	var gs := {"shape": goal, "bend": bend, "post": st["post"]}
	var xf := place(e)
	for i in goal.size():
		var ok: bool = goal.size() == shape.size() and SmithShape.same_part(goal[i], shape[i])
		var b := part_box(gs, i).grow(grow)
		_outline_part(right if ok else want, xf, b, i == 0 or not _alike(goal[i - 1], goal[i]), i == goal.size() - 1 or not _alike(goal[i], goal[i + 1]))
		if SmithShape.flag(goal[i]) == "hole":
			var m := b.get_center()
			var r := CUBE
			var y := b.end.y + 0.001
			var sq := [Vector3(m.x - r, y, m.z - r), Vector3(m.x + r, y, m.z - r), Vector3(m.x + r, y, m.z + r), Vector3(m.x - r, y, m.z + r)]
			for k in 4:
				(right if ok else want).append(xf * (sq[k] as Vector3))
				(right if ok else want).append(xf * (sq[(k + 1) % 4] as Vector3))
	return {"want": want, "right": right}


static func _alike(a: Array, b: Array) -> bool:
	return SmithShape.w(a) == SmithShape.w(b) and SmithShape.t(a) == SmithShape.t(b)


## The long edges of one part, and its cross-section where the size changes.
static func _outline_part(out: PackedVector3Array, xf: Transform3D, b: AABB, near: bool, far: bool) -> void:
	var a := b.position
	var z := b.end
	for y: float in [a.y, z.y]:
		for s: float in [a.z, z.z]:
			out.append(xf * Vector3(a.x, y, s))
			out.append(xf * Vector3(z.x, y, s))
	for x: float in ([a.x] if near else []) + ([z.x] if far else []):
		var r := [Vector3(x, a.y, a.z), Vector3(x, z.y, a.z), Vector3(x, z.y, z.z), Vector3(x, a.y, z.z)]
		for k in 4:
			out.append(xf * (r[k] as Vector3))
			out.append(xf * (r[(k + 1) % 4] as Vector3))
