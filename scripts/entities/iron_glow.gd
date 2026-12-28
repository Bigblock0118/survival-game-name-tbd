class_name IronGlow
extends RefCounted
## A hot iron workpiece drawn glowing (IronHeat; Block, question 99804 (a):
## its heat is shown by its glow). An added light over its meshes, from dull
## red to yellow-white, in a few steps; one shared material a step, so every
## glowing piece shares them (rendering rules: share materials).

const STEPS := 5
const COLS := [Color(0.55, 0.08, 0.02), Color(0.8, 0.2, 0.03), Color(0.95, 0.42, 0.08), Color(1.0, 0.66, 0.2), Color(1.0, 0.86, 0.5)]

static var _mats := {}


## The step 1..STEPS for a glow of 0-1 (0: not glowing).
static func step_of(g: float) -> int:
	return 0 if g <= 0.0 else clampi(ceili(g * STEPS), 1, STEPS)


static func material(step: int) -> Material:
	if _mats.has(step):
		return _mats[step]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var c: Color = COLS[step - 1]
	m.albedo_color = Color(c.r, c.g, c.b, 0.55 + 0.08 * float(step))
	_mats[step] = m
	return m


## Lays the glow over every mesh under `root` for this workpiece.
static func apply(root: Node, wp: Dictionary) -> void:
	if not IronHeat.is_iron(wp):
		return
	var s := step_of(IronHeat.glow(wp))
	if s <= 0:
		return
	var m := material(s)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_overlay = m
