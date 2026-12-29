extends RefCounted
## Smoke check for CopperModels material sharing: two models of the same piece
## should share their materials per colour, reducing memory and draw calls.


static func run(t) -> void:
	print("-- CopperModels shares materials between instances")
	_materials_shared()


static func _materials_shared() -> void:
	var model1: Node3D = CopperModels.build("copper_pick", "")
	var model2: Node3D = CopperModels.build("copper_pick", "")
	
	var materials1: Array = _collect_materials(model1)
	var materials2: Array = _collect_materials(model2)
	
	for i in range(materials1.size()):
		var m1 = materials1[i] as Material
		var m2 = materials2[i] as Material
		if m1 != null and m2 != null:
			if m1 != m2:
				print("FAIL: Material %d is NOT shared between two models of the same piece" % i)
				return
	print("PASS: Materials are shared between instances")


static func _collect_materials(node: Node3D) -> Array:
	var mats: Array = []
	for child in node.get_children():
		if child is MeshInstance3D:
			mats.append(child.material_override)
	return mats
