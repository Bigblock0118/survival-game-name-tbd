class_name MaterialLook
extends RefCounted
## How a thing's material state shows on it by eye (Block, 2026-12-28: "make
## material laws audible and visible"): green wood is greener than dry wood,
## punky wood is darker, and unfired clay is dark and glossy while wet and
## dries to a matte pale buff.
##
## One answer for every drawing of the thing: a colour it is multiplied by,
## whose alpha is how matte it is (1 matte, 0 as wet as it gets; voxel_pixel
## reads it, everything else ignores it). Looks only: nothing here reads or
## changes game state beyond the stack it is given.

const PLAIN := Color(1, 1, 1, 1)
const GREEN := Color(0.78, 1.1, 0.6)        # sap still in it
const PUNKY := Color(0.7, 0.66, 0.6)
const WET_CLAY := Color(0.56, 0.48, 0.45)    # dark, a little warm
const DRY_CLAY := Color(1.52, 1.25, 0.86)     # pale buff, bone dry
const STEPS := 8                            # wetness is drawn in steps


## Wood cut green and not yet seasoned (conditions "green" in materials.json).
static func is_green_wood(st: Dictionary) -> bool:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	if parts.is_empty():
		return false
	var p: Dictionary = parts[0]
	return str(p.get("condition", "")) == "green" and _is_wood(str(p.get("material", "")))


static func is_punky_wood(st: Dictionary) -> bool:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	if parts.is_empty():
		return false
	var p: Dictionary = parts[0]
	return str(p.get("condition", "")) == "punky" and _is_wood(str(p.get("material", "")))


static func _is_wood(material: String) -> bool:
	return str(GameData.material(material).get("category", "")) == "wood"


## How wet unfired clay is, 0 (bone dry) to 1 (just made), in STEPS; rain
## soaked into it counts too. 0 for anything that isn't greenware.
static func wetness(st: Dictionary) -> float:
	if not Pottery.is_greenware(str(st.get("item", ""))):
		return 0.0
	var w := clampf(1.0 - Pottery.dryness(st) + float(st.get("soak", 0.0)), 0.0, 1.0)
	return ceilf(w * STEPS - 0.001) / STEPS


## The colour a stack is multiplied by; alpha is how matte it is.
static func tint(st: Dictionary) -> Color:
	if Pottery.is_greenware(str(st.get("item", ""))):
		var w := wetness(st)
		var c := DRY_CLAY.lerp(WET_CLAY, w)
		c.a = 1.0 - w
		return c
	if is_green_wood(st):
		return GREEN
	if is_punky_wood(st):
		return PUNKY
	return PLAIN


## Multiply the materials of a model built for one stack (a held tool, a
## part in the hand) by its tint. Materials are copied, since they are shared;
## `cache` keeps the copies so each is made once.
static func paint(root: Node, look: Color, cache: Dictionary) -> void:
	if root == null or look == PLAIN:
		return
	var rgb := Color(look.r, look.g, look.b, 1.0)
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			if src == null:
				continue
			var made := [src, look]
			var copy: Material = cache.get(made)
			if copy != null:
				if mi.material_override != null:
					mi.material_override = copy
					break
				mi.set_surface_override_material(i, copy)
				continue
			copy = src.duplicate() as Material
			cache[made] = copy
			if copy is BaseMaterial3D:
				(copy as BaseMaterial3D).albedo_color *= rgb
				(copy as BaseMaterial3D).roughness = lerpf(0.28, (copy as BaseMaterial3D).roughness, look.a)
			elif copy is ShaderMaterial:
				var sm := copy as ShaderMaterial
				for key in ["tint", "flat_colour", "albedo"]:
					var c: Variant = sm.get_shader_parameter(key)
					if c is Color:
						sm.set_shader_parameter(key, (c as Color) * rgb)
				sm.set_shader_parameter("wet", 1.0 - look.a)
			if mi.material_override != null:
				mi.material_override = copy
				break
			mi.set_surface_override_material(i, copy)
