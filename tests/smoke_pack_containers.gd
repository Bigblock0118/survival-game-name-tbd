extends RefCounted
## Smoke checks for the voxel water carriers (Block's 2026-12-18 water
## containers reference, over the rounded pack models): the bark bucket, log
## trough and waterskin are built by VesselModels, a set-down pail or trough
## shows its water at the level it holds, and ground items and the hand use
## the same models. Own file; run from smoke_test.gd with `t` = the smoke test.


static func _water_y(n: Node) -> float:
	# The water slab is the box drawn in surface.pix_water.
	var layer := float(BlockTextures.entity_layer("surface.pix_water"))
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var m := (c as MeshInstance3D).material_override as ShaderMaterial
		if m != null and is_equal_approx(float(m.get_shader_parameter("layer")), layer):
			return (c as Node3D).position.y
	return -1.0


static func run(t) -> void:
	print("-- voxel water carriers")
	var bad: Array[String] = []
	for id in ["bark_bucket", "log_trough", "waterskin"]:
		var n := VesselModels.build(id)
		if n == null or n.get_child_count() < 5 or VesselModels.mesh(id) == null or not HeldModels.has_model(id):
			bad.append(id)
		if n != null:
			n.free()
	for key in ["surface.pix_birch", "surface.pix_wood", "surface.pix_leather", "surface.pix_water"]:
		if BlockTextures.entity_layer(key) < 0:
			bad.append(key)
	t.check(bad.is_empty(), "the bucket, trough and waterskin are built in Block's voxel style, in their pixel textures (%s)" % ", ".join(bad))
	var half := VesselModels.build("bark_bucket", 0.5)
	var full := VesselModels.build("bark_bucket", 1.0)
	var empty := VesselModels.build("log_trough", 0.0)
	t.check(_water_y(half) > 0.0 and _water_y(full) > _water_y(half) and _water_y(empty) < 0.0,
		"a fuller pail shows its water higher, an empty trough none")
	half.free()
	full.free()
	empty.free()
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var st := {"item": "log_trough", "count": 1, "q": 50.0, "water_l": 15.0}
	var vid := ents.add({"type": "vessel", "pos": Vector3(1, 0, 1), "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": []}, false)
	var node: Node3D = views._nodes.get(vid)
	t.check(node != null and node.find_child("Vessel_log_trough", true, false) != null and _water_y(node) > 0.0,
		"a set-down trough with water is the voxel trough, water showing")
	views.queue_free()
	ents.queue_free()
