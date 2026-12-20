class_name TrapVoxels
extends RefCounted
## Set traps in the blocky voxel style (Block, 2026-12-20, question 961;
## first group of the round placed pieces): the same layout the trap had
## when it was drawn with cylinders, spheres and a torus, now filled into
## cubes (VoxelShapes) in the colours of the trap items' voxel ground
## models. Each look (kind, set or sprung, bait, catch, stone) is built once
## and shared; a felled log on a deadfall is its own coarser mesh. The
## catch still lies beside the trap as its carcass model (PieceMeshes).
## Look only.

# Colours as in the trap items' voxel models (assets/models/voxel_items.json).
const STICK := [Color8(176, 136, 92), Color8(160, 122, 82), Color8(144, 108, 72)]
const STICK_D := [Color8(144, 108, 72), Color8(122, 92, 66)]
const CORD := [Color8(196, 164, 112), Color8(196, 164, 112), Color8(164, 132, 86)]
const WITHY_L := Color8(204, 172, 128)
const WITHY := Color8(196, 164, 112)
const WITHY_D := Color8(144, 108, 72)
const DARK := Color8(46, 38, 30)
const STONE := [Color8(164, 162, 156), Color8(140, 138, 132), Color8(114, 112, 108)]
const SANDSTONE := [Color8(190, 158, 108), Color8(214, 184, 134), Color8(204, 172, 120)]
const BIRCH := [Color8(226, 218, 200), Color8(226, 218, 200), Color8(110, 102, 94)]
const BONE := Color8(230, 220, 192)
const PLANK := Color8(176, 136, 92)
const PLANK_D := Color8(144, 108, 72)
const PLANK_L := Color8(204, 172, 128)
const LITTER := [Color8(144, 108, 72), Color8(122, 92, 66), Color8(176, 136, 92), Color8(150, 118, 80)]
const LEAVES := [Color8(128, 142, 72), Color8(176, 168, 96), Color8(150, 156, 84), Color8(176, 136, 92)]
const BAIT_MEAT := Color8(158, 56, 46)
const BAIT_GREEN := Color8(107, 143, 56)
## Bark colours for a deadfall's log, by tree species (pine for the rest).
const LOG_BARK := {
	"birch": [Color8(226, 218, 200), Color8(226, 218, 200), Color8(110, 102, 94)],
	"pine": [Color8(122, 92, 66), Color8(96, 72, 52), Color8(144, 108, 72)],
	"spruce": [Color8(110, 86, 64), Color8(88, 68, 50), Color8(124, 98, 72)],
	"oak": [Color8(112, 100, 84), Color8(90, 80, 66), Color8(128, 116, 98)],
}


## The look key of trap e: what tells one look from another.
static func key(e: Dictionary) -> String:
	var kind := str(e.get("kind", "snare"))
	var k := "trap." + kind
	var caught := str(e.get("catch", "")) != ""
	match kind:
		"box_trap":
			k += ".shut" if caught else ".open"
		"deadfall":
			var kept: Array = e.get("kept", [])
			var slab := not kept.is_empty() and str((kept[0] as Dictionary).get("item", "")) == "sandstone_slab"
			k += ".slab" if slab else ".rubble"
			if e.has("log"):
				k += ".log"
			if Traps.is_sprung(e):
				k += ".caught" if caught else ".sprung"
			elif str(e.get("bait", "")) != "":
				k += ".bait_" + Traps.bait_group(kind, str(e["bait"]))
	return k


## The shared mesh of trap e's look.
static func mesh(e: Dictionary) -> Mesh:
	var kind := str(e.get("kind", "snare"))
	var caught := str(e.get("catch", "")) != ""
	var k := key(e)
	match kind:
		"fish_trap":
			return VoxelShapes.cached(k, _fish_trap)
		"fishing_net":
			return VoxelShapes.cached(k, _fishing_net)
		"pit_cover":
			return VoxelShapes.cached(k, _pit_cover)
		"box_trap":
			return VoxelShapes.cached(k, _box_trap.bind(caught))
		"deadfall":
			return VoxelShapes.cached(k, _deadfall.bind(k))
		"gorge_line":
			return VoxelShapes.cached(k, _gorge_line)
	return VoxelShapes.cached(k, _snare)


## Adds trap e's voxel model to root (and its log, for a deadfall weighted
## by one); returns the material its mesh draws with, for mi.
static func build(e: Dictionary, root: Node3D, mi: MeshInstance3D) -> Material:
	mi.mesh = mesh(e)
	mi.position = Vector3.ZERO
	mi.rotation = Vector3.ZERO
	if str(e.get("kind", "")) == "deadfall" and e.has("log"):
		var lm := _log_mesh(e)
		if lm != null:
			var ln := MeshInstance3D.new()
			ln.name = "Log"
			ln.mesh = lm
			root.add_child(ln)
	return mi.mesh.surface_get_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null


## Every look a trap can have without a log, built ahead behind the loading
## screen (EntityViews.prewarm_models).
static func prewarm() -> void:
	for kind in ["snare", "gorge_line", "fish_trap", "fishing_net", "pit_cover"]:
		mesh({"kind": kind})
	for caught in ["", "hare"]:
		mesh({"kind": "box_trap", "catch": caught})
	for stone in ["rubble", "sandstone_slab"]:
		var kept := [{"item": stone, "count": 1}]
		mesh({"kind": "deadfall", "kept": kept})
		mesh({"kind": "deadfall", "kept": kept, "sprung": true})
		mesh({"kind": "deadfall", "kept": kept, "sprung": true, "catch": "hare"})


# --- the looks ------------------------------------------------------------------

static func _snare() -> Mesh:
	var g := VoxelShapes.new(0.015)
	# A stake with a cord noose held open beside it.
	g.rod(Vector3(0, 0, 0), Vector3(0, 0.35, 0), 0.02, STICK, 0.75)
	g.rod(Vector3(0, 0.3, 0), Vector3(0.1, 0.18, 0), 0.004, CORD)
	g.ring(Vector3(0.1, 0.1, 0), Vector3.RIGHT, 0.074, 0.004, CORD)
	return g.mesh()


static func _gorge_line() -> Mesh:
	var g := VoxelShapes.new(0.015)
	# A leaning stake, its line running down into the water to a bone gorge.
	var up := Vector3(sin(0.35), cos(0.35), 0.0)
	var mid := Vector3(0, 0.25, 0)
	g.rod(mid - up * 0.25, mid + up * 0.25, 0.02, STICK, 0.75)
	g.rod(Vector3(0.18, 0.46, 0), Vector3(0.55, -0.3, 0.0), 0.003, CORD)
	g.rod(Vector3(0.52, -0.3, 0), Vector3(0.58, -0.3, 0), 0.004, BONE)
	return g.mesh()


static func _fish_trap() -> Mesh:
	var g := VoxelShapes.new(0.02)
	# A woven withy cone lying along x, narrow end shut at -x, the wide mouth
	# at +x with a dark funnel inside; a stake holds it in the current.
	var weave := func(k: Vector3i) -> Color:
		var t := (k.x + k.y + k.z) % 4
		return WITHY_D if t == 0 else (WITHY_L if t == 2 else WITHY)
	g.tube(Vector3(-0.4, 0, 0), Vector3(0.4, 0, 0), 0.12, 0.22, weave, 0.03, false, true)
	# Withy hoops round the body.
	for x in [-0.3, -0.05, 0.2, 0.39]:
		var r := lerpf(0.12, 0.22, (x + 0.4) / 0.8)
		g.ring(Vector3(x, 0, 0), Vector3.RIGHT, r + 0.005, 0.012, WITHY_D)
	# The funnel mouth: a dark throat inside the rim.
	g.tube(Vector3(0.39, 0, 0), Vector3(0.2, 0, 0), 0.17, 0.05, DARK)
	g.rod(Vector3(-0.44, -0.25, 0), Vector3(-0.44, 0.35, 0), 0.02, STICK)
	return g.mesh()


static func _fishing_net() -> Mesh:
	var g := VoxelShapes.new(0.012)
	# A float line with birch-bark floats, a knotted cord mesh hanging below
	# it in diamonds, and a foot line weighted with stone sinkers.
	var drop := 0.5
	g.box(Vector3(-0.8, 0, -0.006), Vector3(0.8, 0.012, 0.006), CORD)
	g.box(Vector3(-0.8, -drop, -0.006), Vector3(0.8, -drop + 0.012, 0.006), CORD)
	var cols := 16
	var w := 1.6 / cols
	for i in cols:
		var x0 := -0.8 + w * i
		for k in 4:
			var y0 := -drop * k / 4.0
			var y1 := -drop * (k + 1) / 4.0
			var xa := x0 if k % 2 == 0 else x0 + w
			var xb := x0 + w if k % 2 == 0 else x0
			g.rod(Vector3(xa, y0, 0), Vector3(xb, y1, 0), 0.003, CORD)
			g.rod(Vector3(xb, y0, 0), Vector3(xa, y1, 0), 0.003, CORD)
	for i in 5:
		var x := -0.7 + 0.35 * i
		g.box(Vector3(x - 0.045, -0.012, -0.024), Vector3(x + 0.045, 0.036, 0.024), BIRCH)
	for i in 4:
		g.ball(Vector3(-0.6 + 0.4 * i, -drop - 0.024, 0), 0.03, STONE, Vector3(1.2, 0.8, 1.0))
	return g.mesh()


static func _pit_cover() -> Mesh:
	var g := VoxelShapes.new(0.03)
	# A lattice of sticks over the pit mouth, hidden under leaf litter that
	# lies in a few heaped clumps.
	for i in 3:
		var o := -0.32 + 0.32 * i
		g.rod(Vector3(-0.56, -0.015, o + 0.03 * (i - 1)), Vector3(0.56, -0.015, o - 0.04 * (i - 1)), 0.014, STICK)
		g.rod(Vector3(o - 0.03, -0.015, -0.56), Vector3(o + 0.05, -0.015, 0.56), 0.014, STICK)
	g.box(Vector3(-0.48, 0.0, -0.48), Vector3(0.48, 0.03, 0.48), LITTER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 961
	for i in 14:
		var c := Vector3(rng.randf_range(-0.4, 0.4), 0.045, rng.randf_range(-0.4, 0.4))
		g.box(c - Vector3(0.06, 0.015, 0.045), c + Vector3(0.06, 0.015, 0.045), LEAVES)
		g.put(g.at(c + Vector3(0.0, -0.03, 0.06)), LEAVES)
	return g.mesh()


static func _box_trap(shut: bool) -> Mesh:
	var g := VoxelShapes.new(0.03)
	# A long box of planks open at +x, its drop door raised on a figure-4
	# trigger above the opening, or down and shut once it has caught.
	var planks := func(k: Vector3i) -> Color:
		if posmod(k.y, 3) == 2 or posmod(k.z, 4) == 3:
			return PLANK_D
		return PLANK_L if posmod(k.x * 7 + k.y * 3, 11) == 0 else PLANK
	g.box(Vector3(-0.39, 0, -0.18), Vector3(0.36, 0.33, 0.18), planks)
	g.clear_box(Vector3(-0.33, 0.03, -0.12), Vector3(0.4, 0.27, 0.12))
	# The dark inside seen through the open end.
	if not shut:
		g.box(Vector3(-0.33, 0.03, -0.12), Vector3(-0.3, 0.27, 0.12), DARK)
		g.box(Vector3(-0.33, 0.03, -0.12), Vector3(0.36, 0.06, 0.12), DARK)
	var door_y := 0.0 if shut else 0.3
	g.box(Vector3(0.36, door_y, -0.18), Vector3(0.42, door_y + 0.33, 0.18), PLANK_D if shut else PLANK)
	# Guides for the door at each side.
	g.box(Vector3(0.42, 0, -0.21), Vector3(0.45, 0.66, -0.18), STICK_D)
	g.box(Vector3(0.42, 0, 0.18), Vector3(0.45, 0.66, 0.21), STICK_D)
	g.rod(Vector3(0.39, door_y + 0.33, 0.0), Vector3(0.39, 0.66, 0.0), 0.006, CORD)
	g.rod(Vector3(0.0, 0.33, 0.0), Vector3(0.0, 0.54, 0.0), 0.012, STICK)
	g.rod(Vector3(-0.12, 0.34, 0.0), Vector3(0.39, 0.66, 0.0), 0.01, STICK)
	return g.mesh()


static func _deadfall(k: String) -> Mesh:
	var g := VoxelShapes.new(0.02)
	var slab := k.contains(".slab")
	var sprung := k.contains(".sprung") or k.contains(".caught")
	var caught := k.contains(".caught")
	var has_log := k.contains(".log")
	var half := Vector3(0.3, 0.05, 0.225) if slab else Vector3(0.2, 0.04, 0.15)
	var col: Array = SANDSTONE if slab else STONE
	if sprung:
		# Fallen: the stone flat (tipped up over a catch under its far edge),
		# the trigger sticks scattered.
		if not has_log:
			g.obox(Vector3(0, 0.1 if caught else 0.05, 0.08), Basis(Vector3.RIGHT, -0.18 if caught else 0.0), half, col)
		g.rod(Vector3(-0.3, 0.01, -0.2), Vector3(-0.1, 0.01, -0.28), 0.01, STICK)
		g.rod(Vector3(0.18, 0.01, -0.22), Vector3(0.36, 0.01, -0.12), 0.009, STICK)
		g.rod(Vector3(0.3, 0.01, 0.02), Vector3(0.34, 0.01, 0.3), 0.008, STICK)
	else:
		if not has_log:
			g.obox(Vector3(0, 0.12, -0.04), Basis(Vector3.RIGHT, 0.55), half, col)
		# The figure-4 under the raised edge: upright, diagonal, bait bar.
		g.rod(Vector3(0.0, 0.0, 0.1), Vector3(0.0, 0.2, 0.1), 0.01, STICK)
		g.rod(Vector3(-0.12, 0.02, 0.02), Vector3(0.02, 0.24, 0.12), 0.009, STICK_D)
		g.rod(Vector3(-0.16, 0.06, 0.06), Vector3(0.14, 0.06, 0.06), 0.008, STICK)
		if k.contains(".bait_"):
			var bc := BAIT_MEAT if k.contains(".bait_meat") else BAIT_GREEN
			g.box(Vector3(0.12, 0.06, 0.04), Vector3(0.18, 0.1, 0.08), bc)
	return g.mesh()


## A felled log weighting a deadfall (question 801): its far end on the
## ground, the near end propped over the trigger, or fallen flat. Built for
## its own size, in cells of a quarter of its radius (3 to 6 cm).
static func _log_mesh(e: Dictionary) -> Mesh:
	var lg: Dictionary = e["log"]
	var lr := clampf(float(lg.get("radius", 0.15)), 0.06, 0.35)
	var ld: Vector3 = lg.get("dir", Vector3(1, 0, 0))
	ld.y = 0.0
	ld = ld.normalized() if ld.length() > 0.01 else Vector3(1, 0, 0)
	var fallen := Traps.is_sprung(e)
	var caught := str(e.get("catch", "")) != ""
	var near := Vector3(0, lr + (0.1 if caught else 0.0) if fallen else lr + 0.2, 0) - ld * 0.15
	var length := float(lg.get("length", 2.0))
	var far := near + ld * length
	far.y = lr
	var sp := str(lg.get("species", "pine"))
	var k := "trap.log.%s.%.2f.%.1f.%.2f.%.2f.%s" % [sp, lr, length, ld.x, ld.z, "f" if fallen else ("c" if caught else "s")]
	var bark: Array = LOG_BARK.get(sp, LOG_BARK["pine"])
	var build := func() -> Mesh:
		var g := VoxelShapes.new(clampf(lr * 0.25, 0.03, 0.06))
		g.rod(near, far, lr, bark)
		return g.mesh()
	return VoxelShapes.cached(k, build)
