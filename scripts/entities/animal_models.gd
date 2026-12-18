class_name AnimalModels
extends RefCounted

## Wildlife models (M4.1 batch 1: hare, grouse, brown trout, wolf), built from
## boxes in real metres (chunky, readable shapes). A model faces +Z with
## its feet at y 0 (a fish is centred on y 0, its swimming depth). Fur,
## feathers and skin come from the texture array (surface.fur_hare,
## surface.fur_wolf, surface.feathers_grouse, surface.skin_trout and
## surface.flesh) through surface_textured.gdshader; small parts such as
## eyes and noses are flat colours.
##
## build(e) takes an "animal" entity (live model with an AnimalRig that moves
## the legs, head and tail from how fast EntityViews moves it) or a
## "carcass" entity (lying on its side; skinned or plucked once its first
## butchery step is done, smaller once gutted, darker as it goes off).

const SURFACE_SHADER := "res://scripts/entities/surface_textured.gdshader"
const META := "survival_animal_model_materials"
const SPECIES := ["hare", "grouse", "trout", "wolf", "pike", "perch", "eel", "duck", "goose", "beaver",
	"red_deer", "roe_deer", "boar", "fox", "goat", "sheep"]

## Per species: texture layer, tiles per metre, and tints for the roles
## fur (main coat), pale (belly, muzzle, throat) and dark (tips, wings, fins).
const LOOK := {
	"hare": {"layer": "surface.fur_hare", "tiles": 7.0, "flat": Color(0.55, 0.47, 0.36),
		"fur": Color(1, 1, 1), "pale": Color(1.5, 1.42, 1.32), "dark": Color(0.55, 0.5, 0.45)},
	"grouse": {"layer": "surface.feathers_grouse", "tiles": 8.0, "flat": Color(0.4, 0.32, 0.24),
		"fur": Color(1, 1, 1), "pale": Color(1.25, 1.18, 1.08), "dark": Color(0.62, 0.58, 0.55)},
	"trout": {"layer": "surface.skin_trout", "tiles": 7.0, "flat": Color(0.48, 0.5, 0.42),
		"fur": Color(0.74, 0.68, 0.52), "pale": Color(1.0, 0.95, 0.78), "dark": Color(0.6, 0.54, 0.42)},
	"wolf": {"layer": "surface.fur_wolf", "tiles": 3.5, "flat": Color(0.42, 0.4, 0.37),
		"fur": Color(0.72, 0.7, 0.68), "pale": Color(1.0, 0.95, 0.85), "dark": Color(0.4, 0.38, 0.36)},
	# M4.1 batch 5: the same fur, feather and skin layers, tinted per species
	# (first draft; their own layers can follow from the texture generator).
	"pike": {"layer": "surface.skin_trout", "tiles": 6.0, "flat": Color(0.42, 0.46, 0.32),
		"fur": Color(0.62, 0.72, 0.46), "pale": Color(1.05, 1.02, 0.82), "dark": Color(0.5, 0.48, 0.34)},
	"perch": {"layer": "surface.skin_trout", "tiles": 9.0, "flat": Color(0.5, 0.52, 0.32),
		"fur": Color(0.8, 0.86, 0.5), "pale": Color(1.1, 1.05, 0.85), "dark": Color(0.95, 0.45, 0.25)},
	"eel": {"layer": "surface.skin_trout", "tiles": 9.0, "flat": Color(0.3, 0.3, 0.22),
		"fur": Color(0.42, 0.4, 0.3), "pale": Color(0.85, 0.8, 0.6), "dark": Color(0.3, 0.28, 0.22)},
	"duck": {"layer": "surface.feathers_grouse", "tiles": 9.0, "flat": Color(0.45, 0.38, 0.3),
		"fur": Color(1.0, 0.92, 0.82), "pale": Color(1.2, 1.12, 1.0), "dark": Color(0.55, 0.52, 0.5)},
	"goose": {"layer": "surface.feathers_grouse", "tiles": 7.0, "flat": Color(0.55, 0.52, 0.46),
		"fur": Color(1.25, 1.22, 1.15), "pale": Color(1.55, 1.52, 1.45), "dark": Color(0.85, 0.82, 0.78)},
	"beaver": {"layer": "surface.fur_hare", "tiles": 6.0, "flat": Color(0.36, 0.26, 0.18),
		"fur": Color(0.62, 0.46, 0.36), "pale": Color(0.78, 0.6, 0.48), "dark": Color(0.3, 0.26, 0.24)},
	"red_deer": {"layer": "surface.fur_hare", "tiles": 3.0, "flat": Color(0.52, 0.36, 0.24),
		"fur": Color(1.0, 0.74, 0.58), "pale": Color(1.45, 1.3, 1.1), "dark": Color(0.55, 0.42, 0.34)},
	"roe_deer": {"layer": "surface.fur_hare", "tiles": 4.0, "flat": Color(0.55, 0.4, 0.28),
		"fur": Color(1.08, 0.8, 0.6), "pale": Color(1.6, 1.55, 1.45), "dark": Color(0.5, 0.4, 0.34)},
	"boar": {"layer": "surface.fur_wolf", "tiles": 3.0, "flat": Color(0.3, 0.26, 0.22),
		"fur": Color(0.55, 0.48, 0.42), "pale": Color(0.7, 0.62, 0.55), "dark": Color(0.3, 0.27, 0.25)},
	"fox": {"layer": "surface.fur_hare", "tiles": 5.0, "flat": Color(0.62, 0.36, 0.18),
		"fur": Color(1.35, 0.78, 0.45), "pale": Color(1.6, 1.55, 1.48), "dark": Color(0.35, 0.28, 0.24)},
	# Q333 (Block, 2026-12-18): wild goat (grey-brown, dark stripe, beard,
	# swept-back horns) and wild sheep (a mouflon: red-brown, pale saddle and
	# belly, a thick fleece and curled horns).
	"goat": {"layer": "surface.fur_wolf", "tiles": 4.0, "flat": Color(0.5, 0.42, 0.32),
		"fur": Color(0.95, 0.82, 0.66), "pale": Color(1.25, 1.15, 1.0), "dark": Color(0.38, 0.32, 0.28)},
	"sheep": {"layer": "surface.fur_wolf", "tiles": 5.0, "flat": Color(0.56, 0.42, 0.3),
		"fur": Color(1.1, 0.78, 0.55), "pale": Color(1.55, 1.48, 1.35), "dark": Color(0.45, 0.36, 0.3)},
}
const EYE := Color(0.05, 0.04, 0.03)
const NOSE := Color(0.1, 0.09, 0.08)
const WHITE := Color(0.78, 0.76, 0.72)
const COMB := Color(0.72, 0.16, 0.1)
const BEAK := Color(0.2, 0.18, 0.16)
const LEGS := Color(0.45, 0.4, 0.36)
const PLUCKED := Color(0.44, 0.33, 0.27)
const HORN := Color(0.42, 0.37, 0.3)


static func has_model(species: String) -> bool:
	return species in SPECIES


## The model for an "animal" or "carcass" entity, or null for a species
## without one. steps_total: the carcass's number of butchery steps (from
## Butchery.steps(e).size()), so its look follows the work done.
static func build(e: Dictionary, steps_total := 0) -> Node3D:
	var sp := String(e.get("species", ""))
	if not has_model(sp):
		return null
	var dead := String(e.get("type", "animal")) == "carcass"
	var step := int(e.get("step", 0)) if dead else 0
	var ctx := {
		"sp": sp,
		"skinned": dead and step >= 1,
		"gutted": dead and (step >= 2 or (steps_total > 0 and step >= steps_total)),
		"mul": Color.WHITE,
	}
	if dead:
		# Going off: duller and greyer-green, darker still once rotten.
		var spoil := clampf(float(e.get("spoil", 0.0)) - 0.6, 0.0, 1.4) / 1.4
		ctx["mul"] = Color.WHITE.lerp(Color(0.55, 0.58, 0.42), spoil)
	var root: Node3D
	if dead:
		root = Node3D.new()
	else:
		root = AnimalRig.new()
		(root as AnimalRig).jitter = float(int(e.get("id", 0)) % 97) * 0.37
	root.name = "Animal_" + sp
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var rig: AnimalRig = root as AnimalRig
	match sp:
		"hare":
			_hare(body, ctx, rig)
		"grouse":
			_grouse(body, ctx, rig)
		"trout":
			_trout(body, ctx, rig)
		"wolf":
			_wolf(body, ctx, rig)
		"pike", "perch", "eel":
			_fish(body, ctx, rig, sp)
		"duck", "goose":
			_bird(body, ctx, rig, sp)
		"beaver":
			_beaver(body, ctx, rig)
		"red_deer", "roe_deer", "boar", "fox", "goat", "sheep":
			_quad(body, ctx, rig, sp)
	if dead:
		_lay_down(body, sp, ctx)
	return root


## Lay a carcass on its right side, resting on the ground.
static func _lay_down(body: Node3D, sp: String, ctx: Dictionary) -> void:
	var size: Vector3 = {"hare": Vector3(0.22, 0.3, 0.5), "grouse": Vector3(0.2, 0.3, 0.4),
		"trout": Vector3(0.08, 0.1, 0.35), "wolf": Vector3(0.35, 0.8, 1.1),
		"pike": Vector3(0.1, 0.12, 0.8), "perch": Vector3(0.05, 0.09, 0.25), "eel": Vector3(0.05, 0.05, 0.7),
		"duck": Vector3(0.25, 0.35, 0.5), "goose": Vector3(0.35, 0.65, 0.8), "beaver": Vector3(0.35, 0.35, 0.9),
		"red_deer": Vector3(0.5, 1.3, 1.9), "roe_deer": Vector3(0.3, 0.8, 1.1), "boar": Vector3(0.5, 0.9, 1.4),
		"fox": Vector3(0.2, 0.4, 0.7), "goat": Vector3(0.3, 0.75, 1.0), "sheep": Vector3(0.35, 0.75, 1.1)}[sp]
	var sc := Vector3(0.85, 0.85, 1.0) if bool(ctx["gutted"]) else Vector3.ONE
	var centre_y := 0.0 if sp in ["trout", "pike", "perch", "eel"] else size.y * 0.5
	var b := Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(sc)
	# Rotating about Z puts the old +Y along -X: shift the body's middle back
	# over the entity position and rest its side on the ground.
	body.transform = Transform3D(b, Vector3(centre_y, size.x * 0.5 * sc.x, 0.0))
	for c in body.get_children():
		if c.name.begins_with("LegF"):
			(c as Node3D).rotation.x = -0.45
		elif c.name.begins_with("LegH"):
			(c as Node3D).rotation.x = 0.45


# --- materials ---------------------------------------------------------------

static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)


## The material for a body role: fur, pale or dark (textured), or a flat
## colour for small parts.
static func _m(ctx: Dictionary, role: String) -> Material:
	var sp: String = ctx["sp"]
	var look: Dictionary = LOOK[sp]
	var mul: Color = ctx["mul"]
	var key: String = look["layer"]
	var tint: Color = look.get(role, Color.WHITE)
	var tiles: float = look["tiles"]
	if bool(ctx["skinned"]) and role in ["fur", "pale", "dark"]:
		if sp in ["grouse", "duck", "goose"]:
			return _flat(PLUCKED * mul)
		key = "surface.flesh"
		tint = Color(0.6, 0.53, 0.5) if role != "dark" else Color(0.48, 0.42, 0.4)
		tiles = 6.0
	return _tex(key, look["flat"], tint * mul, tiles)


static func _tex(key: String, flat: Color, tint: Color, tiles: float) -> Material:
	var cache := _cache()
	var ck := "t|%s|%s|%s" % [key, tint.to_html(), tiles]
	if cache.has(ck):
		return cache[ck]
	var layer := BlockTextures.entity_layer(key)
	var m: Material
	if layer < 0:
		m = _flat(flat * Color(tint.r, tint.g, tint.b).clamp())
	else:
		var w := ShaderMaterial.new()
		w.shader = load(SURFACE_SHADER)
		w.set_shader_parameter("textures", BlockTextures.texture_array())
		w.set_shader_parameter("layer", float(layer))
		w.set_shader_parameter("tint", tint)
		w.set_shader_parameter("flat_colour", flat)
		w.set_shader_parameter("tiles", tiles)
		m = w
	cache[ck] = m
	return m


static func _flat(c: Color, gloss := false) -> Material:
	var cache := _cache()
	var ck := "f|%s|%s" % [c.to_html(), gloss]
	if cache.has(ck):
		return cache[ck]
	var sm := StandardMaterial3D.new()
	sm.albedo_color = c
	sm.roughness = 0.3 if gloss else 1.0
	cache[ck] = sm
	return sm


# --- parts -------------------------------------------------------------------

## An ellipsoid with semi-axes r centred at c, turned by rot (Euler, radians).
## The mesh is built at real size (only Z is scaled) so the fur texture keeps
## its density.
static func blob(parent: Node3D, c: Vector3, r: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radial_segments = 14
	sm.rings = 8
	var shape := Basis.from_scale(Vector3(1, 1, r.z / r.x))
	sm.radius = r.x
	sm.height = r.y * 2.0
	if r.z > r.y * 1.5:
		# Long along Z: build the length into the mesh (its Y turned onto Z)
		# so the fur isn't stretched, and squash only the cross-section.
		sm.radius = r.y
		sm.height = r.z * 2.0
		shape = Basis.from_scale(Vector3(r.x / r.y, 1, 1)) * Basis(Vector3.RIGHT, PI * 0.5)
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = m
	mi.transform = Transform3D(Basis.from_euler(rot) * shape, c)
	parent.add_child(mi)
	return mi


static func _pivot(parent: Node3D, at: Vector3, pname: String) -> Node3D:
	var n := Node3D.new()
	n.name = pname
	n.position = at
	parent.add_child(n)
	return n


static func _eyes(head: Node3D, x: float, y: float, z: float, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		blob(head, Vector3(x * s, y, z), Vector3(r, r, r), _flat(EYE, true))


static func _legs(rig: AnimalRig, pivots: Array[Node3D], phases: Array[float], stride: float, gait: String) -> void:
	if rig == null:
		return
	rig.gait = gait
	rig.stride_m = stride
	rig.legs = pivots
	rig.leg_phase = PackedFloat32Array(phases)


## A box part (the models are built from boxes, chunky and readable at a
## distance) of size sz centred at c, turned by rot. Built at real size so
## the fur keeps its density.
static func box(parent: Node3D, c: Vector3, sz: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.transform = Transform3D(Basis.from_euler(rot), c)
	parent.add_child(mi)
	return mi


## A pair of square eyes on the sides of a head box.
static func _box_eyes(head: Node3D, x: float, y: float, z: float, e: float) -> void:
	for s: float in [-1.0, 1.0]:
		box(head, Vector3(x * s, y, z), Vector3(e * 0.4, e, e), _flat(EYE, true))


# --- species -----------------------------------------------------------------

## Brown hare: compact body, haunches higher than the shoulders, long ears
## with black tips, long hind feet, white scut.
static func _hare(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var nose := _flat(NOSE * ctx["mul"])
	box(b, Vector3(0, 0.175, -0.04), Vector3(0.16, 0.16, 0.3), fur, Vector3(0.12, 0, 0))
	box(b, Vector3(0, 0.155, 0.11), Vector3(0.13, 0.14, 0.1), fur)
	box(b, Vector3(0, 0.1, 0.02), Vector3(0.12, 0.03, 0.24), pale)
	var head := _pivot(b, Vector3(0, 0.215, 0.15), "Head")
	box(head, Vector3(0, 0.035, 0.04), Vector3(0.1, 0.095, 0.11), fur)
	box(head, Vector3(0, 0.012, 0.105), Vector3(0.07, 0.06, 0.04), pale)
	box(head, Vector3(0, 0.03, 0.127), Vector3(0.03, 0.02, 0.008), nose)
	_box_eyes(head, 0.05, 0.05, 0.06, 0.02)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.025 * s, 0.08, 0.02), "Ear")
		ear.rotation = Vector3(-0.4, 0, -0.25 * s)
		box(ear, Vector3(0, 0.06, 0), Vector3(0.035, 0.12, 0.015), fur)
		box(ear, Vector3(0, 0.13, 0), Vector3(0.035, 0.022, 0.016), nose)
		ears.append(ear)
	var tail := _pivot(b, Vector3(0, 0.2, -0.19), "Tail")
	box(tail, Vector3(0, 0, -0.02), Vector3(0.05, 0.05, 0.04), _flat(WHITE * ctx["mul"]) if not bool(ctx["skinned"]) else pale)
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var fl := _pivot(b, Vector3(0.04 * s, 0.11, 0.12), "LegF")
		box(fl, Vector3(0, -0.05, 0), Vector3(0.035, 0.11, 0.04), fur)
		box(fl, Vector3(0, -0.105, 0.012), Vector3(0.035, 0.015, 0.05), pale)
		legs.append(fl)
	for s: float in [-1.0, 1.0]:
		var hl := _pivot(b, Vector3(0.065 * s, 0.15, -0.1), "LegH")
		box(hl, Vector3(0, -0.03, 0.0), Vector3(0.05, 0.11, 0.14), fur)
		box(hl, Vector3(0, -0.135, 0.01), Vector3(0.04, 0.03, 0.15), fur)
		legs.append(hl)
	_legs(rig, legs, [0.0, 0.25, PI, PI + 0.25], 0.35, "bound")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## Grouse: plump mottled body, pale barred breast, small head with a red brow,
## short dark beak, fanned tail, short feathered legs.
static func _grouse(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.155, -0.01), Vector3(0.15, 0.14, 0.24), fur, Vector3(-0.15, 0, 0))
	box(b, Vector3(0, 0.15, 0.1), Vector3(0.13, 0.13, 0.08), pale)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.08 * s, 0.17, -0.02), Vector3(0.02, 0.09, 0.19), dark, Vector3(-0.15, 0, 0))
	box(b, Vector3(0, 0.215, 0.11), Vector3(0.065, 0.07, 0.06), fur)
	var head := _pivot(b, Vector3(0, 0.25, 0.125), "Head")
	box(head, Vector3(0, 0.015, 0.012), Vector3(0.06, 0.055, 0.07), fur)
	box(head, Vector3(0, 0.008, 0.055), Vector3(0.022, 0.018, 0.025), _flat(BEAK))
	_box_eyes(head, 0.031, 0.022, 0.02, 0.012)
	if not bool(ctx["skinned"]):
		for s: float in [-1.0, 1.0]:
			box(head, Vector3(0.03 * s, 0.033, 0.015), Vector3(0.005, 0.01, 0.025), _flat(COMB * ctx["mul"]))
	var tail := _pivot(b, Vector3(0, 0.17, -0.12), "Tail")
	if not bool(ctx["skinned"]):
		box(tail, Vector3(0, 0.015, -0.05), Vector3(0.13, 0.02, 0.12), dark, Vector3(-0.35, 0, 0))
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.03 * s, 0.09, 0.02), "Leg")
		box(leg, Vector3(0, -0.04, 0), Vector3(0.022, 0.085, 0.022), pale if not bool(ctx["skinned"]) else _flat(LEGS))
		box(leg, Vector3(0, -0.085, 0.012), Vector3(0.04, 0.008, 0.05), _flat(LEGS))
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.12, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Brown trout: deep, narrow body tapering to the tail, olive back with dark
## and red spots, pale belly, fins, and a tail that beats.
static func _trout(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var fin := _m(ctx, "dark")
	box(b, Vector3(0, 0.005, 0.02), Vector3(0.055, 0.075, 0.17), fur)
	box(b, Vector3(0, -0.035, 0.02), Vector3(0.05, 0.02, 0.16), pale)
	box(b, Vector3(0, 0.0, 0.125), Vector3(0.048, 0.065, 0.05), fur)
	box(b, Vector3(0, -0.012, 0.155), Vector3(0.04, 0.04, 0.02), fur)
	_box_eyes(b, 0.025, 0.012, 0.13, 0.012)
	box(b, Vector3(0, 0.05, 0.02), Vector3(0.008, 0.03, 0.05), fin, Vector3(0.3, 0, 0))
	box(b, Vector3(0, -0.05, -0.04), Vector3(0.008, 0.022, 0.03), fin)
	for s: float in [-1.0, 1.0]:
		box(b, Vector3(0.033 * s, -0.025, 0.09), Vector3(0.025, 0.006, 0.035), fin, Vector3(0, 0, 0.35 * s))
	var tail := _pivot(b, Vector3(0, 0, -0.065), "Tail")
	box(tail, Vector3(0, 0.0, -0.035), Vector3(0.035, 0.05, 0.07), fur)
	box(tail, Vector3(0, 0.0, -0.09), Vector3(0.008, 0.085, 0.045), fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Grey wolf: deep chest and shoulders, leaner hindquarters, thick neck ruff,
## square head with a pale muzzle and upright ears, sturdy legs, bushy tail.
static func _wolf(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	box(b, Vector3(0, 0.56, 0.14), Vector3(0.3, 0.32, 0.42), fur)
	box(b, Vector3(0, 0.57, -0.24), Vector3(0.26, 0.26, 0.4), fur)
	box(b, Vector3(0, 0.66, 0.31), Vector3(0.26, 0.26, 0.2), fur, Vector3(-0.5, 0, 0))
	box(b, Vector3(0, 0.5, 0.31), Vector3(0.2, 0.18, 0.1), pale)
	var head := _pivot(b, Vector3(0, 0.74, 0.44), "Head")
	box(head, Vector3(0, 0.0, 0.04), Vector3(0.2, 0.18, 0.18), fur)
	box(head, Vector3(0, -0.035, 0.18), Vector3(0.1, 0.09, 0.14), pale)
	box(head, Vector3(0, -0.005, 0.25), Vector3(0.05, 0.04, 0.02), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, 0.1, 0.03, 0.1, 0.022)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(0.06 * s, 0.09, 0.02), "Ear")
		ear.rotation = Vector3(-0.15, 0, -0.12 * s)
		box(ear, Vector3(0, 0.045, 0), Vector3(0.06, 0.09, 0.025), fur)
		ears.append(ear)
	var tail := _pivot(b, Vector3(0, 0.64, -0.43), "Tail")
	var hang := _pivot(tail, Vector3.ZERO, "Hang")
	hang.rotation.x = -0.8
	box(hang, Vector3(0, 0, -0.14), Vector3(0.09, 0.09, 0.28), fur)
	box(hang, Vector3(0, 0, -0.32), Vector3(0.085, 0.085, 0.09), dark)
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var fl := _pivot(b, Vector3(0.095 * s, 0.46, 0.24), "LegF")
		box(fl, Vector3(0, -0.1, 0), Vector3(0.09, 0.22, 0.1), fur)
		box(fl, Vector3(0, -0.33, 0), Vector3(0.07, 0.24, 0.07), fur)
		box(fl, Vector3(0, -0.445, 0.015), Vector3(0.08, 0.03, 0.1), pale)
		legs.append(fl)
	for s: float in [-1.0, 1.0]:
		var hl := _pivot(b, Vector3(0.09 * s, 0.5, -0.33), "LegH")
		box(hl, Vector3(0, -0.1, 0.02), Vector3(0.09, 0.24, 0.15), fur)
		box(hl, Vector3(0, -0.36, -0.02), Vector3(0.065, 0.26, 0.07), fur)
		box(hl, Vector3(0, -0.485, 0.0), Vector3(0.08, 0.03, 0.1), pale)
		legs.append(hl)
	_legs(rig, legs, [0.0, PI, PI, 0.0], 0.9, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


# --- M4.1 batch 5 species (first draft) --------------------------------------

const BILL_DUCK := Color(0.72, 0.66, 0.22)
const BILL_GOOSE := Color(0.88, 0.5, 0.2)
const DUCK_HEAD := Color(0.12, 0.32, 0.18)
const HOOF := Color(0.16, 0.14, 0.12)
const TUSK := Color(0.86, 0.82, 0.72)
const ANTLER := Color(0.66, 0.58, 0.46)


## Pike (long, low, a flat duck-bill snout, fins set far back), perch (deep
## body, striped, a spiny red-edged dorsal fin) and eel (long and thin, a
## fringe of fin, sinuous tail). Built like the trout, centred on y 0.
static func _fish(b: Node3D, ctx: Dictionary, rig: AnimalRig, sp: String) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var fin := _m(ctx, "dark")
	var tail: Node3D
	match sp:
		"pike":
			box(b, Vector3(0, 0.0, 0.05), Vector3(0.08, 0.1, 0.5), fur)
			box(b, Vector3(0, -0.04, 0.05), Vector3(0.07, 0.025, 0.46), pale)
			box(b, Vector3(0, -0.005, 0.34), Vector3(0.07, 0.07, 0.1), fur)
			box(b, Vector3(0, -0.015, 0.43), Vector3(0.06, 0.03, 0.09), fur)
			_box_eyes(b, 0.035, 0.015, 0.34, 0.016)
			box(b, Vector3(0, 0.06, -0.14), Vector3(0.01, 0.05, 0.08), fin)
			box(b, Vector3(0, -0.06, -0.14), Vector3(0.01, 0.04, 0.07), fin)
			tail = _pivot(b, Vector3(0, 0, -0.2), "Tail")
			box(tail, Vector3(0, 0, -0.06), Vector3(0.05, 0.06, 0.12), fur)
			box(tail, Vector3(0, 0, -0.15), Vector3(0.01, 0.12, 0.06), fin)
		"perch":
			box(b, Vector3(0, 0.0, 0.0), Vector3(0.045, 0.085, 0.14), fur)
			box(b, Vector3(0, -0.035, 0.0), Vector3(0.04, 0.02, 0.13), pale)
			for i in 4:
				box(b, Vector3(0, 0.005, -0.045 + i * 0.03), Vector3(0.047, 0.07, 0.008), _flat(Color(0.16, 0.18, 0.1) * ctx["mul"]))
			box(b, Vector3(0, -0.005, 0.085), Vector3(0.04, 0.06, 0.04), fur)
			_box_eyes(b, 0.022, 0.012, 0.09, 0.012)
			box(b, Vector3(0, 0.06, 0.01), Vector3(0.006, 0.04, 0.08), fin)
			for sgn: float in [-1.0, 1.0]:
				box(b, Vector3(0.026 * sgn, -0.035, 0.05), Vector3(0.02, 0.005, 0.025), fin, Vector3(0, 0, 0.35 * sgn))
			tail = _pivot(b, Vector3(0, 0, -0.07), "Tail")
			box(tail, Vector3(0, 0, -0.025), Vector3(0.025, 0.04, 0.05), fur)
			box(tail, Vector3(0, 0, -0.06), Vector3(0.006, 0.06, 0.03), fin)
		_:
			box(b, Vector3(0, 0.0, 0.15), Vector3(0.04, 0.045, 0.3), fur)
			box(b, Vector3(0, -0.02, 0.15), Vector3(0.036, 0.01, 0.28), pale)
			box(b, Vector3(0, 0.0, 0.33), Vector3(0.032, 0.035, 0.06), fur)
			_box_eyes(b, 0.017, 0.01, 0.34, 0.008)
			box(b, Vector3(0, 0.028, 0.05), Vector3(0.006, 0.012, 0.3), fin)
			box(b, Vector3(0, -0.028, 0.05), Vector3(0.006, 0.01, 0.3), fin)
			tail = _pivot(b, Vector3(0, 0, 0.0), "Tail")
			box(tail, Vector3(0, 0, -0.17), Vector3(0.034, 0.04, 0.34), fur)
			box(tail, Vector3(0, 0, -0.17), Vector3(0.006, 0.07, 0.34), fin)
	if rig != null:
		rig.gait = "fish"
		rig.tail = tail


## Mallard (green head on the drake look, yellow bill, white neck ring) and
## greylag goose (bigger, longer neck, orange bill and feet). Built like the
## grouse, stood higher.
static func _bird(b: Node3D, ctx: Dictionary, rig: AnimalRig, sp: String) -> void:
	var k := 1.0 if sp == "duck" else 1.6
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	var legc := Color(0.86, 0.48, 0.2)
	box(b, Vector3(0, 0.16 * k, -0.01 * k), Vector3(0.18 * k, 0.13 * k, 0.32 * k), fur)
	box(b, Vector3(0, 0.12 * k, 0.0), Vector3(0.16 * k, 0.04 * k, 0.28 * k), pale)
	for sgn: float in [-1.0, 1.0]:
		box(b, Vector3(0.09 * sgn * k, 0.18 * k, -0.04 * k), Vector3(0.02 * k, 0.09 * k, 0.24 * k), dark)
	var neck_h := 0.1 * k if sp == "duck" else 0.24
	box(b, Vector3(0, 0.22 * k + neck_h * 0.5, 0.14 * k), Vector3(0.06 * k, neck_h + 0.04, 0.06 * k), fur)
	var head := _pivot(b, Vector3(0, 0.22 * k + neck_h, 0.15 * k), "Head")
	var hm := _flat(DUCK_HEAD * ctx["mul"]) if sp == "duck" and not bool(ctx["skinned"]) else fur
	box(head, Vector3(0, 0.02 * k, 0.01 * k), Vector3(0.07 * k, 0.065 * k, 0.08 * k), hm)
	if sp == "duck" and not bool(ctx["skinned"]):
		box(b, Vector3(0, 0.22 * k + neck_h * 0.2, 0.14 * k), Vector3(0.065, 0.012, 0.065), _flat(WHITE * ctx["mul"]))
	box(head, Vector3(0, 0.005 * k, 0.075 * k), Vector3(0.045 * k, 0.018 * k, 0.07 * k), _flat(BILL_DUCK if sp == "duck" else BILL_GOOSE))
	_box_eyes(head, 0.036 * k, 0.03 * k, 0.02 * k, 0.012 * k)
	var tail := _pivot(b, Vector3(0, 0.18 * k, -0.17 * k), "Tail")
	box(tail, Vector3(0, 0.01, -0.04 * k), Vector3(0.1 * k, 0.03 * k, 0.08 * k), dark, Vector3(-0.3, 0, 0))
	var legs: Array[Node3D] = []
	for sgn: float in [-1.0, 1.0]:
		var leg := _pivot(b, Vector3(0.04 * sgn * k, 0.1 * k, 0.0), "Leg")
		box(leg, Vector3(0, -0.045 * k, 0), Vector3(0.018 * k, 0.09 * k, 0.018 * k), _flat(legc))
		box(leg, Vector3(0, -0.095 * k, 0.02 * k), Vector3(0.05 * k, 0.008, 0.06 * k), _flat(legc))
		legs.append(leg)
	_legs(rig, legs, [0.0, PI], 0.12 * k, "bird")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Beaver: low, heavy body, small round head with tiny ears and orange
## incisors, short legs, a broad flat scaly tail.
static func _beaver(b: Node3D, ctx: Dictionary, rig: AnimalRig) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	box(b, Vector3(0, 0.17, -0.02), Vector3(0.3, 0.24, 0.48), fur)
	box(b, Vector3(0, 0.07, -0.02), Vector3(0.26, 0.04, 0.42), pale)
	var head := _pivot(b, Vector3(0, 0.2, 0.24), "Head")
	box(head, Vector3(0, 0.0, 0.05), Vector3(0.16, 0.14, 0.14), fur)
	box(head, Vector3(0, -0.03, 0.13), Vector3(0.1, 0.07, 0.06), pale)
	box(head, Vector3(0, -0.075, 0.15), Vector3(0.04, 0.03, 0.012), _flat(Color(0.82, 0.46, 0.14)))
	box(head, Vector3(0, -0.005, 0.165), Vector3(0.04, 0.025, 0.01), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, 0.08, 0.03, 0.08, 0.016)
	for sgn: float in [-1.0, 1.0]:
		box(head, Vector3(0.065 * sgn, 0.075, 0.02), Vector3(0.03, 0.025, 0.015), fur)
	var tail := _pivot(b, Vector3(0, 0.08, -0.26), "Tail")
	box(tail, Vector3(0, 0, -0.14), Vector3(0.14, 0.025, 0.28), _flat(Color(0.2, 0.18, 0.16) * ctx["mul"]))
	var legs: Array[Node3D] = []
	for z: float in [0.13, -0.17]:
		for sgn: float in [-1.0, 1.0]:
			var leg := _pivot(b, Vector3(0.12 * sgn, 0.08, z), "LegF" if z > 0.0 else "LegH")
			box(leg, Vector3(0, -0.04, 0), Vector3(0.06, 0.08, 0.07), fur)
			box(leg, Vector3(0, -0.075, 0.02), Vector3(0.07 if z < 0.0 else 0.05, 0.012, 0.09 if z < 0.0 else 0.05), _flat(Color(0.18, 0.16, 0.14) * ctx["mul"]))
			legs.append(leg)
	_legs(rig, legs, [0.0, PI, PI, 0.0], 0.25, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail


## Four-legged game built from one plan, scaled per species: red deer (tall,
## long-legged, branched antlers, pale rump), roe deer (small, short head, no
## tail to speak of, white rump), boar (deep wedge-shaped body high at the
## shoulders, short legs, long snout, tusks, a bristle crest) and red fox
## (low and slim, white-tipped bushy tail, black legs and ear backs).
static func _quad(b: Node3D, ctx: Dictionary, rig: AnimalRig, sp: String) -> void:
	var fur := _m(ctx, "fur")
	var pale := _m(ctx, "pale")
	var dark := _m(ctx, "dark")
	# length, body height, width, leg length, leg width, head length, snout
	var p: Array = {
		"red_deer": [1.15, 0.5, 0.42, 0.85, 0.09, 0.34, 0.16],
		"roe_deer": [0.72, 0.32, 0.26, 0.52, 0.06, 0.2, 0.08],
		"boar": [0.95, 0.5, 0.42, 0.36, 0.1, 0.3, 0.2],
		"fox": [0.48, 0.18, 0.15, 0.24, 0.045, 0.14, 0.09],
		"goat": [0.66, 0.3, 0.26, 0.45, 0.05, 0.18, 0.08],
		"sheep": [0.7, 0.34, 0.32, 0.4, 0.05, 0.17, 0.07],
	}[sp]
	var L := float(p[0])
	var H := float(p[1])
	var W := float(p[2])
	var leg_l := float(p[3])
	var leg_w := float(p[4])
	var hl := float(p[5])
	var sn := float(p[6])
	var mid := leg_l + H * 0.5
	if sp == "boar":
		box(b, Vector3(0, mid + 0.03, L * 0.18), Vector3(W, H + 0.06, L * 0.55), fur)
		box(b, Vector3(0, mid - 0.02, -L * 0.25), Vector3(W * 0.9, H * 0.85, L * 0.45), fur)
		box(b, Vector3(0, mid + H * 0.5 + 0.06, L * 0.1), Vector3(0.05, 0.08, L * 0.6), dark)
	else:
		box(b, Vector3(0, mid, 0), Vector3(W, H, L), fur)
		box(b, Vector3(0, mid - H * 0.45, 0), Vector3(W * 0.9, 0.04, L * 0.85), pale)
		if sp in ["red_deer", "roe_deer"]:
			box(b, Vector3(0, mid + 0.02, -L * 0.5), Vector3(W * 0.8, H * 0.7, 0.04), _flat(WHITE * ctx["mul"]) if not bool(ctx["skinned"]) else pale)
		if sp == "goat" and not bool(ctx["skinned"]):
			box(b, Vector3(0, mid + H * 0.5 + 0.01, 0), Vector3(0.05, 0.03, L * 0.9), dark)   # dark stripe down the back
		if sp == "sheep" and not bool(ctx["skinned"]):
			box(b, Vector3(0, mid + 0.02, 0), Vector3(W + 0.08, H + 0.08, L * 0.92), fur)   # the fleece
			box(b, Vector3(W * 0.5 + 0.045, mid + 0.04, -L * 0.05), Vector3(0.012, H * 0.45, L * 0.4), pale)   # pale saddle patch
			box(b, Vector3(-W * 0.5 - 0.045, mid + 0.04, -L * 0.05), Vector3(0.012, H * 0.45, L * 0.4), pale)
	var neck_up := 0.0 if sp == "boar" else (0.35 if sp == "red_deer" else (0.22 if sp in ["roe_deer", "goat"] else (0.14 if sp == "sheep" else 0.05)))
	if neck_up > 0.0:
		box(b, Vector3(0, mid + H * 0.4 + neck_up * 0.4, L * 0.48), Vector3(W * 0.55, neck_up + 0.1, W * 0.6), fur, Vector3(-0.5, 0, 0))
	var head := _pivot(b, Vector3(0, mid + H * 0.35 + neck_up, L * 0.5 + 0.04), "Head")
	box(head, Vector3(0, 0.0, hl * 0.3), Vector3(W * 0.55, hl * 0.6, hl * 0.6), fur)
	box(head, Vector3(0, -0.03 if sp != "boar" else -0.06, hl * 0.6 + sn * 0.5), Vector3(W * 0.32, hl * 0.35, sn), pale if sp != "boar" else fur)
	box(head, Vector3(0, -0.02 if sp != "boar" else -0.06, hl * 0.6 + sn + 0.005), Vector3(W * 0.22, hl * 0.22, 0.012), _flat(NOSE * ctx["mul"], true))
	_box_eyes(head, W * 0.28, hl * 0.12, hl * 0.4, maxf(0.012, hl * 0.08))
	var ears: Array[Node3D] = []
	for sgn: float in [-1.0, 1.0]:
		var ear := _pivot(head, Vector3(W * 0.2 * sgn, hl * 0.3, hl * 0.15), "Ear")
		ear.rotation = Vector3(-0.2, 0, -0.5 * sgn if sp in ["red_deer", "roe_deer"] else -0.12 * sgn)
		box(ear, Vector3(0, hl * 0.22, 0), Vector3(hl * 0.22, hl * 0.44, 0.02), dark if sp == "fox" else fur)
		ears.append(ear)
	if sp == "red_deer" and not bool(ctx["skinned"]):
		var am := _flat(ANTLER * ctx["mul"])
		for sgn: float in [-1.0, 1.0]:
			box(head, Vector3(0.08 * sgn, hl * 0.55, hl * 0.2), Vector3(0.03, 0.35, 0.03), am, Vector3(-0.3, 0, -0.35 * sgn))
			box(head, Vector3(0.16 * sgn, hl * 0.75 + 0.08, hl * 0.05), Vector3(0.025, 0.28, 0.025), am, Vector3(-0.6, 0, -0.5 * sgn))
			box(head, Vector3(0.1 * sgn, hl * 0.5, hl * 0.4), Vector3(0.02, 0.16, 0.02), am, Vector3(0.9, 0, 0))
	if sp == "roe_deer" and not bool(ctx["skinned"]):
		for sgn: float in [-1.0, 1.0]:
			box(head, Vector3(0.04 * sgn, hl * 0.5 + 0.06, hl * 0.2), Vector3(0.018, 0.14, 0.018), _flat(ANTLER * ctx["mul"]), Vector3(-0.15, 0, -0.1 * sgn))
	if sp == "boar":
		for sgn: float in [-1.0, 1.0]:
			box(head, Vector3(0.06 * sgn, -0.06, hl * 0.6 + sn * 0.6), Vector3(0.018, 0.06, 0.018), _flat(TUSK), Vector3(-0.4, 0, 0.3 * sgn))
	if sp == "goat" and not bool(ctx["skinned"]):
		var gh := _flat(HORN * ctx["mul"])
		for sgn: float in [-1.0, 1.0]:
			box(head, Vector3(0.035 * sgn, hl * 0.45, hl * 0.05), Vector3(0.025, 0.2, 0.03), gh, Vector3(-0.9, 0, -0.1 * sgn))
		box(head, Vector3(0, -hl * 0.35, hl * 0.6), Vector3(0.04, 0.09, 0.04), dark)   # beard
	if sp == "sheep" and not bool(ctx["skinned"]):
		var sh := _flat(HORN * ctx["mul"])
		for sgn: float in [-1.0, 1.0]:
			box(head, Vector3(0.07 * sgn, hl * 0.3, -hl * 0.05), Vector3(0.035, 0.12, 0.05), sh, Vector3(-1.2, 0, 0))
			box(head, Vector3(0.1 * sgn, hl * 0.05, -0.02), Vector3(0.035, 0.1, 0.045), sh, Vector3(0.4, 0, 0))
	var tail := _pivot(b, Vector3(0, mid + H * 0.3, -L * 0.5), "Tail")
	if sp == "fox":
		var hang := _pivot(tail, Vector3.ZERO, "Hang")
		hang.rotation.x = -0.5
		box(hang, Vector3(0, 0, -0.17), Vector3(0.09, 0.09, 0.32), fur)
		box(hang, Vector3(0, 0, -0.35), Vector3(0.08, 0.08, 0.06), _flat(WHITE * ctx["mul"]) if not bool(ctx["skinned"]) else pale)
	elif sp == "boar":
		box(tail, Vector3(0, -0.08, -0.02), Vector3(0.025, 0.18, 0.025), dark)
	else:
		box(tail, Vector3(0, -0.04, -0.02), Vector3(0.06 if sp == "red_deer" else 0.03, 0.1 if sp == "red_deer" else 0.04, 0.03), fur)
	var legs: Array[Node3D] = []
	var hoof := _flat((HOOF if sp != "fox" else Color(0.12, 0.1, 0.09)) * ctx["mul"])
	for z: float in [L * 0.38, -L * 0.38]:
		for sgn: float in [-1.0, 1.0]:
			var leg := _pivot(b, Vector3(W * 0.32 * sgn, leg_l + 0.02, z), "LegF" if z > 0.0 else "LegH")
			box(leg, Vector3(0, -leg_l * 0.25, 0), Vector3(leg_w * 1.4, leg_l * 0.5, leg_w * 1.6), fur)
			box(leg, Vector3(0, -leg_l * 0.72, 0), Vector3(leg_w, leg_l * 0.5, leg_w), dark if sp == "fox" else fur)
			box(leg, Vector3(0, -leg_l + 0.015, 0.01), Vector3(leg_w * 1.1, 0.03, leg_w * 1.3), hoof)
			legs.append(leg)
	_legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.6, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears

