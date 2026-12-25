extends SceneTree
## Inventory icons for the log raft and the hide boat (Kyle, 2026-12-24):
## each drawn from its own voxel model (RaftMeshes, HideBoatMeshes) from the
## icon angle, on a clear background, 64x64, into assets/textures/items/.
## Needs a display (the renderer), so it can't run headless:
##   godot --path . -s res://tools/items/boat_icons.gd
## then `godot --headless --path . --import`.

func _initialize() -> void:
	_run.call_deferred()


func _icon(mesh: Mesh, path: String, dist: float) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 2.2
	vp.add_child(sun)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation_degrees.y = 45.0
	vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = dist
	vp.add_child(cam)
	cam.position = Vector3(0, dist, dist)
	cam.look_at(Vector3(0, 0.2, 0))
	for i in 6:
		await process_frame
	var img := vp.get_texture().get_image()
	img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
	img.save_png(path)
	vp.queue_free()


func _run() -> void:
	var wood := Color(0.56, 0.43, 0.28)
	await _icon(RaftMeshes.build(5, 2.75, 0.15, wood), "res://assets/textures/items/log_raft.png", 3.4)
	await _icon(HideBoatMeshes.build(4.5, 1.3, Color(0.76, 0.62, 0.43)), "res://assets/textures/items/hide_boat.png", 4.6)
	quit()
