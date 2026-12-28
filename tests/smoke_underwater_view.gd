extends RefCounted
## The view from under water (asked for by Kyle, 2026-12-28): the murk and the
## dimmer light come in with the eye under the drawn surface and leave nothing
## behind once it is out.
static func run(t) -> void:
	print("-- under water: the view goes murky, darker with depth, and clears again")
	var shallow := UnderwaterView.look(1.0, false, 1.0)
	var deep := UnderwaterView.look(8.0, false, 1.0)
	t.check((deep["colour"] as Color).get_luminance() < (shallow["colour"] as Color).get_luminance(), "darker the deeper you are")
	t.check((UnderwaterView.look(1.0, false, 0.0)["colour"] as Color).get_luminance() < (shallow["colour"] as Color).get_luminance() * 0.2, "dark at night")
	t.check(float(UnderwaterView.look(1.0, true, 1.0)["density"]) < float(shallow["density"]), "you see further in the sea than in a pond")
	var river := UnderwaterView.look(1.0, false, 1.0, 1.0)
	t.check(float(river["density"]) < float(shallow["density"]), "a pond is murkier than a river")
	var sea: Color = UnderwaterView.look(1.0, true, 1.0)["colour"]
	t.check(sea.b > sea.g * 1.3 and sea.g > sea.r, "the sea is blue")
	t.check(UnderwaterView.river_share(0.0) == 0.0 and UnderwaterView.river_share(1.0) == 1.0, "still water is a pond's, running water a river's")

	# Kyle, 2026-12-28: the lines follow the flow, not the camera.
	var v := UnderwaterView.new()
	t.check(v._streaks.transform_align == GPUParticles3D.TRANSFORM_ALIGN_DISABLED and not v._streaks.local_coords \
		and (v._streaks.process_material as ParticleProcessMaterial).particle_flag_align_y, "a river's streaks lie along their way through the water, not to the camera")
	v.free()
	t.check(UnderwaterView.streak_m(0.06) < 0.05 and UnderwaterView.streak_m(0.6) > 0.2, "slack water hardly draws them out, a current does")

	var l := WorldLighting.new()
	var eye := Vector3(0, 30, 0)
	l.update(12.0, eye, 0.0)
	var before := _state(l)
	l.under = 1.0
	l.under_depth = 3.0
	l.update(12.0, eye, 0.0)
	t.check(l.env.fog_density > float(before[0]) * 5.0 and l.env.fog_sky_affect == 1.0, "under water the murk closes in and hides the sky")
	t.check(l.sun.light_energy < float(before[4]) and l.env.ambient_light_energy < float(before[5]), "less light gets down there")
	l.fog_wanted = false
	l.update(12.0, eye, 0.0)
	t.check(not l.env.fog_enabled, "the F6 Fog switch hides the murk too")
	l.fog_wanted = true
	l.under = 0.0
	l.update(12.0, eye, 0.0)
	t.check(_state(l) == before, "back in the air the light is as it was: %s, was %s" % [_state(l), before])
	l.free()

	# In the world: the eye's depth is measured to the surface as it is drawn.
	var w: VoxelWorld = t.authority.world
	var at := Vector3.INF
	for r in range(4, 400, 4):
		for i in 16:
			var q := Vector2(108.0, 128.0) + Vector2.from_angle(i * TAU / 16.0) * r
			var x := floori(q.x)
			var z := floori(q.y)
			if at == Vector3.INF and w.in_map_xz(x, z) and w.water_surface(x, z) - w.gen_height(x, z) >= 2 and not Sea.at(w, x, z) \
				and w.get_micro(x * 2, w.water_surface(x, z) * 2 + 1, z * 2) == VoxelDefs.WATER:
				at = Vector3(x + 0.25, w.water_surface(x, z) + 1.0, z + 0.25)
	t.check(at != Vector3.INF, "found deep fresh water")
	if at == Vector3.INF:
		return
	t.check(UnderwaterView.depth_at(w, at + Vector3(0, 0.3, 0)) == 0.0, "an eye over the water is in the air")
	t.check(UnderwaterView.depth_at(w, at - Vector3(0, ChunkMesher.WATER_DROP * 0.5, 0)) == 0.0, "and so is one over the drawn surface but inside its top cell")
	t.check(absf(UnderwaterView.depth_at(w, at - Vector3(0, 1.0, 0)) - (1.0 - ChunkMesher.WATER_DROP)) < 0.01, "an eye 1 m down has that much water over it, less the drawn surface's drop")


static func _state(l: WorldLighting) -> Array:
	var e := l.env
	return [e.fog_density, e.fog_light_color, e.fog_sky_affect, e.fog_aerial_perspective, l.sun.light_energy, e.ambient_light_energy,
		e.fog_sun_scatter, e.fog_light_energy, e.fog_height_density, l.sun.light_color, e.ambient_light_color]
