extends RefCounted
## Smoke checks for CopperModels' shared part materials (Block's task T-0103,
## .claude/rules/rendering.md: share materials between things the world has
## many of): two models of the same piece draw each colour with the same
## material, a recoloured metal gets materials of its own, and the colours stay
## as they were. Found by tests/step_finder.gd.


static func run(t) -> void:
	print("-- CopperModels: one material per colour, shared by every model built")
	var a := CopperModels.build("copper_pick")
	var b := CopperModels.build("copper_pick")
	var bronze := CopperModels.build("copper_pick", "bronze")
	var mats_a := _materials(a)
	var mats_b := _materials(b)
	var shared := not mats_a.is_empty() and mats_a.size() == mats_b.size()
	for i in mats_a.size():
		shared = shared and mats_a[i] != null and mats_a[i] == mats_b[i]
	t.check(shared, "two copper picks share every part's material (%d parts)" % mats_a.size())
	var distinct := {}
	for m in mats_a:
		distinct[m] = true
	t.check(distinct.size() == mats_a.size(), "each colour of a pick has its own material (%d colours)" % distinct.size())
	var cu := CopperModels.part_material("cu")
	var cu_bronze := CopperModels.part_material("cu", "bronze")
	t.check(_materials(bronze).has(cu_bronze) and not _materials(bronze).has(cu) and cu != cu_bronze,
		"a bronze pick takes the bronze material for its copper parts, not copper's")
	t.check(cu.albedo_color.is_equal_approx(CopperModels.COLORS["cu"]) and is_equal_approx(cu.metallic, 0.5) and is_equal_approx(cu.roughness, 0.6)
		and cu_bronze.albedo_color.is_equal_approx(StoneLooks.recolour(CopperModels.COLORS["cu"], "bronze")),
		"the shared copper material keeps the colour, shine and roughness each part had, and bronze its recolour")
	var wood := CopperModels.part_material("wood", "bronze")
	t.check(wood.albedo_color.is_equal_approx(CopperModels.COLORS["wood"]) and wood.metallic == 0.0,
		"a wooden part isn't recoloured for the metal")
	for n: Node3D in [a, b, bronze]:
		n.free()


## The material of each part of `model`, in the order its parts were added.
static func _materials(model: Node3D) -> Array:
	var out: Array = []
	for child in model.get_children():
		if child is MeshInstance3D:
			out.append((child as MeshInstance3D).material_override)
	return out
