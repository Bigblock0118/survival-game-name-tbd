class_name OvenModels
extends RefCounted
## The clay bread oven's look (Oven; Block, question 2213, 2026-12-22), in
## the blocky voxel style of the placed pieces (VoxelShapes, question 961):
## a beehive dome of cob, warm brown with straw flecks, over the fire pit,
## with a low arched door at the front (+z). It rises with the cob laid: the
## thick floor rim, the walls round the door, then the dome closed over.
## Damp walls are darker until they dry; once it has baked, soot streaks
## up from the door. One cached mesh per look (stage, damp, sooted: at most
## 3 x 2 x 2), so every oven shares them, and one per loaf look.
## Origin at the pit's centre on the ground. Cell 5 cm.

const CELL := 0.05
const R := 0.6        # outer half width of the dome at its foot
const T := 0.13       # wall thickness
const RIM_H := 0.15   # the floor rim's top
const WALL_H := 0.45  # where the walls end and the dome closes in
const TOP_H := 0.85   # the dome's crown
const DOOR_W := 0.18  # half width of the door
const DOOR_H := 0.32  # the door's height

const COB := [Color8(170, 128, 86), Color8(160, 120, 80), Color8(178, 136, 92), Color8(166, 126, 84), Color8(174, 132, 90), Color8(198, 172, 112)]
const COB_DAMP := [Color8(118, 86, 58), Color8(110, 80, 54), Color8(124, 92, 62), Color8(114, 84, 56), Color8(140, 118, 76)]
const SOOT := [Color8(58, 50, 44), Color8(72, 62, 52), Color8(48, 42, 38)]
const DOUGH := [Color8(226, 208, 170), Color8(218, 200, 162), Color8(232, 214, 178)]
const CRUST := [Color8(168, 108, 56), Color8(156, 98, 50), Color8(178, 118, 62), Color8(196, 150, 96)]
const BURNT := [Color8(52, 42, 36), Color8(64, 50, 40), Color8(44, 38, 34)]
const RAW_MEAT := [Color8(176, 86, 76), Color8(186, 96, 84), Color8(166, 78, 70)]
const ROASTED := [Color8(140, 86, 46), Color8(150, 94, 52), Color8(128, 76, 40)]
const FLAT := [Color8(222, 206, 172), Color8(214, 198, 164), Color8(228, 212, 180)]
const FLAT_DONE := [Color8(206, 160, 96), Color8(196, 150, 88), Color8(214, 168, 104)]


## The oven's look for this fire, or null when no cob is laid.
static func node(e: Dictionary) -> MeshInstance3D:
	var st := Oven.stage(e)
	if st <= 0:
		return null
	var damp := not Oven.is_dry(e)
	var soot := bool(Oven.of(e).get("sooted", false))
	var key := "oven.%d.%d.%d" % [st, int(damp), int(soot)]
	return VoxelShapes.cached_node(key, build.bind(st, damp, soot))


## Adds the oven and the loaves on its floor to a fire's view root.
static func add_to(root: Node3D, e: Dictionary) -> void:
	var on := node(e)
	if on == null:
		return
	root.add_child(on)
	var list := Oven.loaves(e)
	for i in list.size():
		var l: Dictionary = list[i]
		var look := _look_of(l)
		var lm := VoxelShapes.cached_node("oven.loaf." + look, loaf.bind(look))
		lm.position = slot(i)
		lm.rotation.y = 0.7 * float(i)
		root.add_child(lm)


## Is cell centre p inside the dome's shell (an ellipsoid R wide, TOP_H high)?
static func _in_shell(p: Vector3) -> bool:
	if p.y < 0.0:
		return false
	var o := Vector3(p.x / R, p.y / TOP_H, p.z / R).length_squared()
	var ir := R - T
	var ih := TOP_H - T
	var i := Vector3(p.x / ir, p.y / ih, p.z / ir).length_squared()
	return o <= 1.0 and i > 1.0


## Builds the look for stage st (1 rim, 2 walls, 3 dome).
static func build(st: int, damp: bool, soot: bool) -> Mesh:
	var g := VoxelShapes.new(CELL)
	var col: Array = COB_DAMP if damp else COB
	var top: float = [RIM_H, RIM_H, WALL_H, TOP_H][st]
	var n := ceili(R / CELL) + 1
	for x in range(-n, n):
		for z in range(-n, n):
			for y in range(0, ceili(TOP_H / CELL) + 1):
				var k := Vector3i(x, y, z)
				var p := g.centre(k)
				if p.y > top:
					continue
				if _in_shell(p) or (p.y < RIM_H and Vector2(p.x, p.z).length() <= R and Vector2(p.x, p.z).length() > R - T - 0.05):
					g.put(k, col)
	# The door at the front.
	g.clear_box(Vector3(-DOOR_W, 0.0, 0.0), Vector3(DOOR_W, DOOR_H, R + 0.1))
	if soot:   # the inside blackened, and streaks up the face from the door
		for k: Vector3i in g.cells.keys():
			var p := g.centre(k)
			var hsh := float(absi((k.x * 73856093) ^ (k.z * 83492791)) % 1000) / 1000.0
			if Vector3(p.x / (R - T + 0.06), p.y / (TOP_H - T + 0.06), p.z / (R - T + 0.06)).length_squared() <= 1.0:
				g.put(k, SOOT)
			elif p.z > 0.3 and absf(p.x) < DOOR_W and p.y > DOOR_H:
				if p.y - DOOR_H < 0.1 + 0.18 * hsh * (1.0 - absf(p.x) / DOOR_W):
					g.put(k, SOOT)
	if st >= 3:   # a lip of cob over the door, standing proud of the dome
		var lip := []
		for k: Vector3i in g.cells.keys():
			var p := g.centre(k)
			if p.z > R - T - 0.1 and absf(p.x) < DOOR_W + 0.07 and p.y > DOOR_H and p.y < DOOR_H + 0.1:
				lip.append(k)
		for k: Vector3i in lip:
			var q := Vector3i(k.x, k.y, k.z + 1)
			if not g.cells.has(q):
				g.put(q, col)
	return g.mesh()


## The floor look for a portion in the oven: a loaf (pale dough, brown crust
## or burned black), a roast (raw meat, roasted brown) or a flatbread (a
## pale pat, puffed and golden), by the portion's kind (Block, question 2255).
static func _look_of(l: Dictionary) -> String:
	if bool(l.get("charred", false)):
		return "burnt"
	var baked := bool(l.get("baked", false))
	match str(l.get("kind", "loaf")):
		"roast":
			return "roasted" if baked else "raw_meat"
		"flatbread":
			return "flat_done" if baked else "flat_raw"
	return "baked" if baked else "dough"


## A round loaf: pale dough, a brown crust, or burned black. A roast is an
## elongated joint, raw red or roasted brown; a flatbread a thin disc.
static func loaf(look: String) -> Mesh:
	var g := VoxelShapes.new(0.02)
	var col: Array = DOUGH
	var h := 0.055
	var r := 0.08
	var stretch := Vector3(1.0, h / 0.16, 1.0)
	match look:
		"baked":
			col = CRUST
			h = 0.075
		"burnt":
			col = BURNT
			h = 0.07
		"raw_meat":
			col = RAW_MEAT
			h = 0.06
			stretch = Vector3(1.4, h / 0.16, 0.85)
		"roasted":
			col = ROASTED
			h = 0.055
			stretch = Vector3(1.4, h / 0.16, 0.85)
		"flat_raw":
			col = FLAT
			h = 0.02
			r = 0.11
		"flat_done":
			col = FLAT_DONE
			h = 0.03
			r = 0.11
	stretch.y = h / 0.16
	g.ball(Vector3(0, h * 0.5, 0), r, col, stretch)
	if look == "baked":   # the score across the top
		g.clear_box(Vector3(-0.05, h * 0.9, -0.01), Vector3(0.05, h + 0.05, 0.01))
	return g.mesh()


## Where the n-th loaf sits on the oven's floor: in a ring round the
## embers, the front ones last so they show through the door.
static func slot(i: int) -> Vector3:
	var ang := -PI * 0.5 + float(i) * TAU / 6.0 + PI
	return Vector3(cos(ang) * 0.27, 0.02, sin(ang) * 0.27)
