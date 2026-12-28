class_name CattleModels
extends RefCounted
## Models of cattle bred from aurochs (Cattle, docs/design/cattle.md): the
## aurochs' build made smaller and squarer with shorter horns, in one of four
## coats (Cattle.coat_of), the calf, and the gear worn on it: the
## rope halter, the carved yoke and the pack saddle. Built from AnimalModels' shared boxes and
## materials; called from AnimalModels.build.

## One pale coat texture, tinted: [coat tint, patch tint or alpha 0 for none].
const COATS := [
	[Color(0.62, 0.3, 0.17), Color(0, 0, 0, 0)],            # red
	[Color(0.24, 0.2, 0.18), Color(0.95, 0.92, 0.86)],      # black with white patches
	[Color(0.8, 0.63, 0.42), Color(0, 0, 0, 0)],            # dun
	[Color(0.5, 0.29, 0.18), Color(0.95, 0.9, 0.82)],       # brown with white patches
]
const ROPE := Color(0.72, 0.6, 0.4)
const YOKE := Color(0.66, 0.47, 0.29)
const PAD := Color(0.6, 0.56, 0.32)
const YOKE_DARK := Color(0.45, 0.31, 0.19)


## A grown cow or ox in coat `coat` (COATS), with what it wears (`gear`).
static func grown(b: Node3D, ctx: Dictionary, rig: AnimalRig, coat: int) -> void:
	var c: Array = COATS[coat]
	var fur := AnimalModels._coat(ctx, c[0])
	var patched := (c[1] as Color).a > 0.0
	var patch := AnimalModels._coat(ctx, c[1]) if patched else fur
	var pale := AnimalModels._m(ctx, "pale")
	var dark := AnimalModels._m(ctx, "dark")
	var hoof := AnimalModels._part(ctx, AnimalModels.LOOK["cattle"]["dark"])
	var L := 1.9
	var H := 0.76
	var W := 0.68
	var leg_l := 0.7
	var mid := leg_l + H * 0.5
	AnimalModels.box(b, Vector3(0, mid + 0.01, L * 0.24), Vector3(W, H + 0.02, L * 0.5), fur)          # chest and shoulders
	AnimalModels.box(b, Vector3(0, mid - 0.01, -L * 0.24), Vector3(W * 0.96, H * 0.95, L * 0.5), fur)  # barrel and rump
	AnimalModels.box(b, Vector3(0, leg_l - 0.02, -L * 0.02), Vector3(W * 0.7, 0.1, L * 0.5), patch if patched else fur)   # the belly
	if patched and not bool(ctx["skinned"]):
		_patches(b, patch, mid, L, H, W)
	var neck := AnimalModels._pivot(b, Vector3(0, mid + H * 0.2, L * 0.47), "Neck")
	neck.rotation.x = 0.25
	AnimalModels.box(neck, Vector3(0, 0.06, 0.18), Vector3(W * 0.56, H * 0.62, 0.48), fur)
	AnimalModels.box(neck, Vector3(0, -H * 0.34, 0.12), Vector3(W * 0.16, 0.14, 0.36), fur)             # dewlap
	var head := AnimalModels._pivot(b, Vector3(0, mid + H * 0.46, L * 0.47 + 0.4), "Head")
	head.rotation.x = 0.4
	AnimalModels.box(head, Vector3(0, 0.0, 0.12), Vector3(0.32, 0.32, 0.3), fur)
	AnimalModels.box(head, Vector3(0, -0.04, 0.36), Vector3(0.25, 0.23, 0.26), fur)
	if patched and not bool(ctx["skinned"]):
		AnimalModels.box(head, Vector3(0, 0.03, 0.27), Vector3(0.12, 0.27, 0.36), patch)               # the blaze
	AnimalModels.box(head, Vector3(0, -0.05, 0.5), Vector3(0.26, 0.21, 0.05), pale)
	AnimalModels.box(head, Vector3(0, -0.03, 0.53), Vector3(0.19, 0.12, 0.014), AnimalModels._flat(AnimalModels.NOSE * ctx["mul"], true))
	AnimalModels.box(head, Vector3(0, 0.17, 0.06), Vector3(0.24, 0.05, 0.16), fur)                     # the forelock
	AnimalModels._box_eyes(head, 0.162, 0.04, 0.2, 0.03)
	var ears: Array[Node3D] = []
	var hm := AnimalModels._part(ctx, AnimalModels.LOOK["cattle"]["horn"])
	for s: float in [-1.0, 1.0]:
		var ear := AnimalModels._pivot(head, Vector3(0.16 * s, 0.05, 0.0), "Ear")
		ear.rotation = Vector3(0, 0, -1.4 * s)
		AnimalModels.box(ear, Vector3(0, 0.09, 0), Vector3(0.1, 0.18, 0.035), fur)
		ears.append(ear)
		# Short horns: out, then up.
		var horn := AnimalModels._pivot(head, Vector3(0.12 * s, 0.16, 0.02), "Horn")
		AnimalModels.box(horn, Vector3(0.09 * s, 0.02, 0.01), Vector3(0.18, 0.08, 0.08), hm, Vector3(0, 0, 0.15 * s))
		AnimalModels.box(horn, Vector3(0.18 * s, 0.1, 0.04), Vector3(0.065, 0.17, 0.065), hm, Vector3(0.25, 0, 0.1 * s))
		AnimalModels.box(horn, Vector3(0.17 * s, 0.2, 0.07), Vector3(0.045, 0.06, 0.045), dark, Vector3(0.25, 0, 0.1 * s))
	var tail := AnimalModels._pivot(b, Vector3(0, mid + H * 0.42, -L * 0.49), "Tail")
	AnimalModels.box(tail, Vector3(0, -0.3, -0.03), Vector3(0.05, 0.6, 0.05), fur)
	AnimalModels.box(tail, Vector3(0, -0.66, -0.03), Vector3(0.09, 0.16, 0.09), patch if patched else dark)
	var legs: Array[Node3D] = []
	for z: float in [L * 0.36, -L * 0.4]:
		for s: float in [-1.0, 1.0]:
			var front := z > 0.0
			legs.append(AnimalModels._leg(b, Vector3(W * 0.32 * s, leg_l + 0.05, z), "LegF" if front else "LegH",
				leg_l + 0.05, 0.19 if front else 0.21, 0.12, fur, patch, hoof, 0.09, 0.15))
	AnimalModels._legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.6, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears
	gear(ctx, b, head, mid, Vector3(W, H, L))


## What it wears (Cattle.gear_of), on an animal `size` big (width, height and
## length of its body) whose body's middle is `mid` up: a tamed aurochs wears
## the same gear as a cow.
static func gear(ctx: Dictionary, b: Node3D, head: Node3D, mid: float, size: Vector3) -> void:
	var on: Dictionary = ctx.get("gear", {})
	if bool(on.get("halter", false)):
		_halter(ctx, head)
	if bool(on.get("yoke", false)):
		_yoke(ctx, b, mid, size.z, size.y, size.x, bool(on.get("pulling", false)))
	if bool(on.get("saddle", false)):
		_saddle(ctx, b, mid, size, on.get("cargo", []))


## White patches, a different few on each side, each of overlapping boxes so
## no edge runs straight across the body.
static func _patches(b: Node3D, patch: Material, mid: float, length: float, height: float, width: float) -> void:
	# [side, z, y, length, height], in shares of L and H from the body's middle.
	for p: Array in [
			[-1, -0.33, 0.02, 0.2, 0.5], [-1, -0.27, 0.24, 0.24, 0.34], [-1, -0.38, -0.2, 0.14, 0.3],
			[-1, 0.12, -0.24, 0.24, 0.4], [-1, 0.17, -0.02, 0.13, 0.3],
			[1, -0.12, 0.2, 0.26, 0.42], [1, -0.06, -0.02, 0.17, 0.36], [1, -0.18, 0.3, 0.14, 0.26],
			[1, 0.33, -0.22, 0.18, 0.36], [1, -0.4, -0.24, 0.14, 0.34]]:
		AnimalModels.box(b, Vector3(width * 0.42 * p[0], mid + height * p[2], length * p[1]), Vector3(width * 0.19, height * p[4], length * p[3]), patch)
	AnimalModels.box(b, Vector3(-width * 0.16, mid + height * 0.44, -length * 0.27), Vector3(width * 0.7, height * 0.13, length * 0.24), patch)   # over the back


## A calf, drawn at a grown one's size (Husbandry.scale_of makes it small):
## long legs, a short body, a big head and no horns.
static func calf(b: Node3D, ctx: Dictionary, rig: AnimalRig, coat: int) -> void:
	var c: Array = COATS[coat]
	var fur := AnimalModels._coat(ctx, c[0])
	var patched := (c[1] as Color).a > 0.0
	var patch := AnimalModels._coat(ctx, c[1]) if patched else fur
	var pale := AnimalModels._m(ctx, "pale")
	var hoof := AnimalModels._part(ctx, AnimalModels.LOOK["cattle"]["dark"])
	var L := 1.5
	var H := 0.62
	var W := 0.52
	var leg_l := 0.84
	var mid := leg_l + H * 0.5
	AnimalModels.box(b, Vector3(0, mid, 0), Vector3(W, H, L), fur)
	if patched and not bool(ctx["skinned"]):
		_patches(b, patch, mid, L, H, W)
	var neck := AnimalModels._pivot(b, Vector3(0, mid + H * 0.25, L * 0.46), "Neck")
	neck.rotation.x = -0.35
	AnimalModels.box(neck, Vector3(0, 0.08, 0.14), Vector3(W * 0.55, H * 0.6, 0.42), fur)
	var head := AnimalModels._pivot(b, Vector3(0, mid + H * 0.72, L * 0.46 + 0.32), "Head")
	head.rotation.x = 0.35
	AnimalModels.box(head, Vector3(0, 0.0, 0.14), Vector3(0.38, 0.38, 0.34), fur)
	AnimalModels.box(head, Vector3(0, -0.06, 0.38), Vector3(0.28, 0.24, 0.2), fur)
	AnimalModels.box(head, Vector3(0, -0.07, 0.49), Vector3(0.29, 0.21, 0.05), pale)
	AnimalModels.box(head, Vector3(0, -0.04, 0.52), Vector3(0.2, 0.12, 0.014), AnimalModels._flat(AnimalModels.NOSE * ctx["mul"], true))
	if patched and not bool(ctx["skinned"]):
		AnimalModels.box(head, Vector3(0, 0.04, 0.26), Vector3(0.14, 0.32, 0.34), patch)
	AnimalModels._box_eyes(head, 0.192, 0.03, 0.22, 0.045)
	var ears: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var ear := AnimalModels._pivot(head, Vector3(0.18 * s, 0.1, 0.02), "Ear")
		ear.rotation = Vector3(0, 0, -1.4 * s)
		AnimalModels.box(ear, Vector3(0, 0.12, 0), Vector3(0.14, 0.24, 0.045), fur)
		ears.append(ear)
	var tail := AnimalModels._pivot(b, Vector3(0, mid + H * 0.4, -L * 0.49), "Tail")
	AnimalModels.box(tail, Vector3(0, -0.24, -0.03), Vector3(0.06, 0.48, 0.06), fur)
	var legs: Array[Node3D] = []
	for z: float in [L * 0.38, -L * 0.4]:
		for s: float in [-1.0, 1.0]:
			legs.append(AnimalModels._leg(b, Vector3(W * 0.3 * s, leg_l + 0.05, z), "LegF" if z > 0.0 else "LegH",
				leg_l + 0.05, 0.17, 0.12, fur, patch, hoof, 0.09, 0.15))
	AnimalModels._legs(rig, legs, [0.0, PI, PI, 0.0], leg_l * 1.6, "quad")
	if rig != null:
		rig.head = head
		rig.tail = tail
		rig.ears = ears


## A rope halter: a loop round the muzzle, cheek ropes up to one behind the
## ears, a knot under the jaw and a short end hanging from it.
static func _halter(ctx: Dictionary, head: Node3D) -> void:
	var rope := AnimalModels._part(ctx, ROPE)
	var t := 0.035
	AnimalModels.box(head, Vector3(0, 0.085, 0.38), Vector3(0.29, t, t), rope)
	AnimalModels.box(head, Vector3(0, -0.165, 0.38), Vector3(0.29, t, t), rope)
	AnimalModels.box(head, Vector3(0, 0.17, -0.03), Vector3(0.35, t, t), rope)
	for s: float in [-1.0, 1.0]:
		AnimalModels.box(head, Vector3(0.14 * s, -0.04, 0.38), Vector3(t, 0.28, t), rope)
		AnimalModels.box(head, Vector3(0.17 * s, 0.05, 0.17), Vector3(t, t, 0.44), rope, Vector3(0.24, 0, 0))
		AnimalModels.box(head, Vector3(0.17 * s, 0.1, -0.03), Vector3(t, 0.16, t), rope)
	AnimalModels.box(head, Vector3(0, -0.2, 0.36), Vector3(0.07, 0.07, 0.07), rope)
	AnimalModels.box(head, Vector3(0, -0.36, 0.3), Vector3(t, 0.3, t), rope, Vector3(0.4, 0, 0))


## The same halter on a goat's or sheep's head, `w` its body's width and `hl`
## its head's length.
static func small_halter(ctx: Dictionary, head: Node3D, w: float, hl: float) -> void:
	var rope := AnimalModels._part(ctx, ROPE)
	var t := 0.018
	var x := w * 0.18 + t * 0.4
	AnimalModels.box(head, Vector3(0, hl * 0.12, hl * 0.66), Vector3(x * 2.0 + t, t, t), rope)
	AnimalModels.box(head, Vector3(0, -hl * 0.33, hl * 0.66), Vector3(x * 2.0 + t, t, t), rope)
	AnimalModels.box(head, Vector3(0, hl * 0.33, -hl * 0.02), Vector3(w * 0.58, t, t), rope)
	for s: float in [-1.0, 1.0]:
		AnimalModels.box(head, Vector3(x * s, -hl * 0.1, hl * 0.66), Vector3(t, hl * 0.46, t), rope)
		AnimalModels.box(head, Vector3(w * 0.285 * s, -hl * 0.18, hl * 0.3), Vector3(t, t, hl * 0.72), rope)   # under the eye
		AnimalModels.box(head, Vector3(w * 0.285 * s, hl * 0.075, -hl * 0.02), Vector3(t, hl * 0.52, t), rope)
	AnimalModels.box(head, Vector3(0, -hl * 0.75, hl * 0.6), Vector3(t, hl * 0.8, t), rope, Vector3(0.35, 0, 0))


## A single ox's yoke: a carved beam resting on the neck before the withers,
## bent down at both ends and a bow round the throat; while it pulls, ropes back
## along the flanks to the load.
static func _yoke(ctx: Dictionary, b: Node3D, mid: float, length: float, height: float, width: float, pulling: bool) -> void:
	var wood := AnimalModels._part(ctx, YOKE)
	var dark := AnimalModels._part(ctx, YOKE_DARK)
	var rope := AnimalModels._part(ctx, ROPE)
	var y := mid + height * 0.5 + 0.09
	var z := length * 0.47 + 0.06
	AnimalModels.box(b, Vector3(0, y, z), Vector3(width * 0.7, 0.13, 0.15), wood)
	for s: float in [-1.0, 1.0]:
		AnimalModels.box(b, Vector3(width * 0.45 * s, y - 0.05, z), Vector3(0.24, 0.12, 0.14), wood, Vector3(0, 0, -0.45 * s))
		AnimalModels.box(b, Vector3(width * 0.6 * s, y - 0.12, z), Vector3(0.05, 0.16, 0.17), dark)            # the notch the rope sits in
		AnimalModels.box(b, Vector3(width * 0.34 * s, y - 0.34, z), Vector3(0.05, 0.6, 0.05), dark)             # the bow's sides
		if pulling:
			AnimalModels.box(b, Vector3(width * 0.6 * s, y - 0.27, z - length * 0.5), Vector3(0.035, 0.035, length), rope, Vector3(-0.13, 0, 0))
	AnimalModels.box(b, Vector3(0, y - 0.64, z), Vector3(width * 0.72, 0.05, 0.05), dark)                       # and its foot under the throat


## A pack saddle: a grass pad over the back, two crossed pairs of poles lashed
## to a rail along each flank, a girth under the belly, and what it carries
## hung one on each side.
static func _saddle(ctx: Dictionary, b: Node3D, mid: float, size: Vector3, cargo: Array) -> void:
	var pad := AnimalModels._part(ctx, PAD)
	var wood := AnimalModels._part(ctx, YOKE)
	var rope := AnimalModels._part(ctx, ROPE)
	var top := mid + size.y * 0.5
	var z := -size.z * 0.08
	AnimalModels.box(b, Vector3(0, top + 0.03, z), Vector3(size.x * 0.9, 0.08, 0.72), pad)
	for s: float in [-1.0, 1.0]:
		AnimalModels.box(b, Vector3((size.x * 0.5 + 0.025) * s, top - 0.13, z), Vector3(0.05, 0.36, 0.72), pad)
		AnimalModels.box(b, Vector3((size.x * 0.5 + 0.07) * s, top - 0.02, z), Vector3(0.06, 0.06, 0.8), wood)      # the rail
		AnimalModels.box(b, Vector3((size.x * 0.5 + 0.012) * s, mid - 0.1, z), Vector3(0.03, size.y * 0.8, 0.06), rope)   # the girth
		for e: float in [-1.0, 1.0]:
			AnimalModels.box(b, Vector3(size.x * 0.17 * s, top + 0.17, z + 0.26 * e + 0.03 * s), Vector3(0.055, 0.6, 0.055), wood, Vector3(0, 0, 0.95 * s))
	for e: float in [-1.0, 1.0]:
		AnimalModels.box(b, Vector3(0, top + 0.21, z + 0.26 * e), Vector3(0.1, 0.09, 0.14), rope)                   # the lashing where they cross
	AnimalModels.box(b, Vector3(0, mid - size.y * 0.5 - 0.02, z), Vector3(size.x * 1.02, 0.03, 0.06), rope)
	for i in mini(cargo.size(), 2):
		var side := 1.0 if i == 0 else -1.0
		var m := LiftViews.model(cargo[i])
		m.scale = Vector3.ONE * 0.8
		m.rotation.y = PI * 0.5 * side
		m.position = Vector3((size.x * 0.5 + 0.34) * side, top - 0.42, z)
		b.add_child(m)
