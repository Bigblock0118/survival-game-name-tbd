class_name AnimalMeshes
## Builds what an animal and its carcass are drawn as, for EntityViews
## (moved out of entity_views.gd word for word).


## A simple body and head per animal (M4.1 first draft, flat colour);
## a carcass lies on its side, darker, smaller as it is butchered.
static func animal_mesh(v: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D, dead: bool) -> void:
	# Jointed, textured model (AnimalModels) when the species has one.
	var model := AnimalModels.build(e, Butchery.steps(e).size() if dead else 0)
	if model != null:
		if dead:
			CarcassMarks.dress(model, e)
		root.add_child(model)
		return
	var sp := Animals.spec(e["species"])
	var size := Animals.size_of(e)
	var c: Array = sp.get("color", [0.5, 0.45, 0.4])
	mat.albedo_color = Color(float(c[0]), float(c[1]), float(c[2]))
	var body := CapsuleMesh.new()
	body.radius = size.z * 0.5
	body.height = maxf(size.x, size.z + 0.01)
	mi.mesh = body
	mi.rotation.x = PI * 0.5
	mi.position = Vector3(0, size.y * 0.55, 0)
	if dead:
		mat.albedo_color = mat.albedo_color.darkened(0.25)
		mi.position.y = size.z * 0.5
		mi.rotation.z = PI * 0.5 * 0.3
		var left := 1.0 - float(e.get("step", 0)) / maxf(1.0, float(Butchery.steps(e).size()))
		mi.scale = Vector3.ONE * lerpf(0.6, 1.0, left)
		return
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = size.z * 0.45
	hm.height = size.z * 0.9
	head.mesh = hm
	head.material_override = v._flat(mat.albedo_color)
	head.position = Vector3(0, size.y * 0.75, size.x * 0.5)
	root.add_child(head)
