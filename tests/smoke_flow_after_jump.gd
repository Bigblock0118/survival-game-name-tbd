extends RefCounted
## A long jump (an F6 jump to the sea, a load, a join) builds the water's
## flow map round the new place with the land, behind the loading screen
## (Kyle, 2026-12-25: after a jump to the sea "the water texture freezes not
## the hit box": built a little each frame, the new map took a minute or
## more, and the sea there was drawn as still fresh water until then).


static func run(t) -> void:
	print("-- flow map: built round the focus with the land after a long jump")
	var w: VoxelWorld = t.world
	var site: Vector3i = t._find_flat_site(200, 200)
	var focus := Node3D.new()
	t.root.add_child(focus)
	focus.global_position = Vector3(site) + Vector3(0.5, 1.0, 0.5)
	var r := ChunkRenderer.new(w)
	t.root.add_child(r)
	r.set_process(false)
	r.set_view_distance(32.0)
	r.focus_node = focus
	r.build_all_now()
	t.check(not r._flow_stale(focus.global_position) and r._fj_phase < 0,
		"after the land is drawn the flow map covers the focus (window at %s)" % r._flow_origin)
	# Jump 600 m: the old window no longer covers it.
	focus.global_position += Vector3(600, 0, 0) if site.x < 500 else Vector3(-600, 0, 0)
	var moved := r._flow_stale(focus.global_position)
	r.build_all_now()
	var o: Vector2 = r.water_material.get_shader_parameter("flow_origin")
	var size: Vector2 = r.water_material.get_shader_parameter("world_size")
	var p := Vector2(focus.global_position.x, focus.global_position.z)
	var inside := p.x > o.x and p.y > o.y and p.x < o.x + size.x and p.y < o.y + size.y
	t.check(moved and inside and r._fj_phase < 0 and not r._flow_stale(focus.global_position),
		"after a long jump the shader's flow map is already round the new place (origin %s, focus %s)" % [o, p])
	r.focus_node = null
	r.free()
	focus.free()
