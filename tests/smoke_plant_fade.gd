extends RefCounted
## Smoke checks for grass and plants fading in instead of popping (Block,
## 2026-12-19): tall grass is drawn the same distance all round and its
## shader brings clumps in over a band inside that; plants and ground items
## with a near model hand over to their sprite or shape by a dither, each
## model carrying its own band; the scatter thins out toward the view
## distance. Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- grass and plants fade in")
	# Tall grass: every spot the shader can still show lies in a drawn column,
	# wherever the player stands in their own column.
	var holes := 0
	var most := 0
	for at in [Vector3(0.1, 0, 0.1), Vector3(15.9, 0, 15.9), Vector3(8, 0, 8), Vector3(-3.5, 0, 40.2), Vector3(1000.7, 0, -777.3)]:
		var cols := {}
		for cc in TallGrassView.columns_within(at, TallGrassView.DRAW_M):
			cols[cc] = true
		most = maxi(most, cols.size())
		var r := int(TallGrassView.FADE_TO_M)
		for dz in range(-r, r + 1, 2):
			for dx in range(-r, r + 1, 2):
				if Vector2(dx, dz).length() > TallGrassView.FADE_TO_M:
					continue
				var q: Vector3 = at + Vector3(dx, 0, dz)
				if not cols.has(Vector2i(floori(q.x / VoxelDefs.CHUNK), floori(q.z / VoxelDefs.CHUNK))):
					holes += 1
	t.check(holes == 0 and most <= 140, "every spot within the grass's fade distance lies in a drawn column (%d holes, at most %d columns)" % [holes, most])
	t.check(TallGrassView.FADE_FROM_M < TallGrassView.FADE_TO_M and TallGrassView.FADE_TO_M <= TallGrassView.DRAW_M and TallGrassView.DRAW_M < TallGrassView.KEEP_M,
		"grass fades out inside the distance it is drawn to, and a drawn column is kept a little longer")
	t.check(is_equal_approx(TallGrassView.column_distance(Vector2i(2, 0), Vector3(8, 0, 8)), 24.0) and TallGrassView.column_distance(Vector2i(0, 0), Vector3(8, 0, 8)) == 0.0,
		"a column's distance is to its nearest point")
	var gm := TallGrassView._material(true)
	var sway := FileAccess.get_file_as_string("res://scripts/world/grass_sway.gdshaderinc")
	t.check(gm.get_shader_parameter("grass_fade") == Vector2(TallGrassView.FADE_FROM_M, TallGrassView.FADE_TO_M)
		and sway.contains("grass_fade") and sway.contains("instance uniform float appear") and sway.contains("discard"),
		"the grass shader brings clumps in between %d and %d m, and a new column in over a moment" % [int(TallGrassView.FADE_FROM_M), int(TallGrassView.FADE_TO_M)])
	# Detail levels (the performance patch, Kyle, 2026-12-20): lighter copies
	# of each voxel clump further off, handed over by the shared dither.
	var lods := TallGrassView.make_lod_meshes()
	var clumps := TallGrassView.make_meshes()
	var lighter := lods.size() == TallGrassView.LOD_CUBES.size()
	var tris := []
	for lv in lods.size():
		var sum := 0
		lighter = lighter and (lods[lv] as Array).size() == clumps.size()
		for i in (lods[lv] as Array).size():
			var m: ArrayMesh = lods[lv][i]
			if m == null:
				lighter = lighter and lv > 0
				continue
			var arr := m.surface_get_arrays(0)
			var n: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			sum += n
			# A lighter copy stands in the same place at about the same size.
			var full: AABB = (lods[0][i] as ArrayMesh).get_aabb()
			var box := m.get_aabb()
			var slack := 0.03 * float(TallGrassView.LOD_CUBES[lv]) + 0.001
			lighter = lighter and absf(box.position.y - full.position.y) <= slack and absf(box.end.y - full.end.y) <= slack \
				and absf(box.get_center().x - full.get_center().x) <= slack and absf(box.get_center().z - full.get_center().z) <= slack
		tris.append(sum)
	t.check(lighter and int(tris[1]) * 3 < int(tris[0]) and int(tris[2]) * 2 < int(tris[1]),
		"each grass clump has lighter copies for further off, standing where the full one does (%s triangles a level)" % str(tris))
	var m0 := (lods[0][0] as ArrayMesh).surface_get_material(0) as ShaderMaterial
	var m1 := (lods[1][0] as ArrayMesh).surface_get_material(0) as ShaderMaterial
	var m2 := (lods[2][0] as ArrayMesh).surface_get_material(0) as ShaderMaterial
	t.check(m0.get_shader_parameter("fade_out") == TallGrassView.LOD_NEAR_M and m1.get_shader_parameter("fade_in") == TallGrassView.LOD_NEAR_M
		and m1.get_shader_parameter("fade_out") == TallGrassView.LOD_FAR_M and m2.get_shader_parameter("fade_in") == TallGrassView.LOD_FAR_M
		and m0.get_shader_parameter("fade_in") == null and m2.get_shader_parameter("fade_out") == TallGrassView.LOD_DISTANT_M
		and float(m0.get_shader_parameter("fade_jitter")) == TallGrassView.LOD_JITTER_M and float(m2.get_shader_parameter("fade_jitter")) == TallGrassView.LOD_JITTER_M
		and gm.get_shader_parameter("fade_out") == null and sway.contains("fade_levels(") and sway.contains("fade_hidden(grass_lod"),
		"one level hands a clump over to the next over the same distances, each clump at its own; a clump with no copies is drawn at any distance")
	# Every distance a clump can be at has a level shown for it, with the
	# jitter either way, and levels no clump can need are hidden.
	var gaps := 0
	var gd := 0.0
	while gd < TallGrassView.KEEP_M + 20.0:
		var mask := TallGrassView.levels_between(gd, gd)
		for j in [-TallGrassView.LOD_JITTER_M, 0.0, TallGrassView.LOD_JITTER_M]:
			var dj: float = gd + j
			if dj < TallGrassView.LOD_NEAR_M.y and (mask & 1) == 0:
				gaps += 1
			if dj > TallGrassView.LOD_NEAR_M.x and dj < TallGrassView.LOD_FAR_M.y and (mask & 2) == 0:
				gaps += 1
			if dj > TallGrassView.LOD_FAR_M.x and dj < TallGrassView.LOD_DISTANT_M.y and (mask & 4) == 0:
				gaps += 1
			if dj > TallGrassView.LOD_DISTANT_M.x and (mask & TallGrassView.DISTANT_BIT) == 0:
				gaps += 1
		gd += 0.25
	t.check(gaps == 0 and TallGrassView.levels_between(0.0, 3.0) == 1 and TallGrassView.levels_between(40.0, 60.0) == TallGrassView.DISTANT_BIT
		and TallGrassView.levels_between(5.0, 26.0) == 7 and TallGrassView.levels_between(5.0, 30.0) == 7 | TallGrassView.DISTANT_BIT and TallGrassView.LOD_NEAR_M.y + TallGrassView.LOD_JITTER_M < TallGrassView.LOD_FAR_M.x - TallGrassView.LOD_JITTER_M,
		"a column shows only the levels its clumps can be drawn at, and never misses one (%d gaps)" % gaps)
	var reach := TallGrassView.column_reach(Vector2i(0, 0), 10.0, 12.0, Vector3(8, 31, 8))
	var reach2 := TallGrassView.column_reach(Vector2i(2, 0), 10.0, 10.0, Vector3(8, 10, 8))
	t.check(is_equal_approx(reach.x, 19.0) and is_equal_approx(reach.y, Vector3(8, 21, 8).length())
		and is_equal_approx(reach2.x, 24.0) and is_equal_approx(reach2.y, Vector2(40, 8).length()),
		"a column's nearest and furthest clump are measured from the camera, height included")
	# The shared fade: the models' own jitter matches the sprites', and the
	# mark on a model's band matches the shaders'.
	var inc := FileAccess.get_file_as_string("res://scripts/entities/fade_dither.gdshaderinc")
	t.check(inc.contains("FADE_INSTANCE_JITTER = %.1f;" % EntityViews.MODEL_JITTER_M) and inc.contains("band.w < %.1f" % ModelFade.MARK),
		"the fade shader's jitter and band mark match EntityViews and ModelFade")
	for sh in ModelFade.FADING + ["res://scripts/entities/entity_textured.gdshader"]:
		var code := FileAccess.get_file_as_string(String(sh))
		t.check(code.contains("fade_dither.gdshaderinc") and code.contains("fade_hidden("), "%s fades by distance" % String(sh).get_file())
	# Plants and items: one with a near model, one without, of each.
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var barley := ents.add(Gathering.make_plant("wild_barley", Vector3(2, 0, 2)), false)
	var acorns := ents.add(Gathering.make_plant("oak_acorns", Vector3(4, 0, 2)), false)
	var lamp := ents.add({"type": "item", "item": "clay_lamp", "count": 1, "pos": Vector3(6, 0, 2), "q": 50.0}, false)
	var pair := views._model_pair(ents.get_entity(barley))
	t.check(pair.size() == 2 and views._model_pair(ents.get_entity(acorns)).is_empty() and views._model_pair(ents.get_entity(lamp)).size() == 2,
		"wild barley and a clay lamp have a near model, fallen acorns are their sprite at any distance")
	views.build_near_now()
	var tile: Dictionary = views._tiles.get(EntityViews.tile_of(Vector3(2, 0, 2)), {})
	var mmis: Dictionary = tile.get("mmi", {})
	var far_plant: MultiMeshInstance3D = mmis.get(EntityViews.FADE_PREFIX + "plant")
	var any_plant: MultiMeshInstance3D = mmis.get("plant")
	var far_item: MultiMeshInstance3D = mmis.get(EntityViews.FADE_PREFIX + EntityViews.shape_of("clay_lamp"))
	t.check(far_plant != null and far_plant.multimesh.instance_count == 1 and any_plant != null and any_plant.multimesh.instance_count == 1
		and far_item != null and far_item.multimesh.instance_count == 1,
		"the tiles always hold every sprite and shape, the ones with a near model apart (%s)" % ", ".join(PackedStringArray(mmis.keys())))
	var hand := Vector2(EntityViews.MODEL_FAR_M - EntityViews.MODEL_FADE_M, EntityViews.MODEL_FAR_M)
	var fm := far_plant.material_override as ShaderMaterial if far_plant != null else null
	var pm := any_plant.material_override as ShaderMaterial if any_plant != null else null
	t.check(fm != null and pm != null and fm != pm and fm.get_shader_parameter("fade_in") == hand
		and is_equal_approx(float(fm.get_shader_parameter("fade_jitter")), EntityViews.MODEL_JITTER_M) and pm.get_shader_parameter("fade_in") == null,
		"a sprite with a near model fades in where the model ends; one without is always there")
	var edge: Vector2 = pm.get_shader_parameter("fade_out") if pm != null else Vector2.ZERO
	var edge_f: Vector2 = fm.get_shader_parameter("fade_out") if fm != null else Vector2.ZERO
	t.check(is_equal_approx(edge.y + EntityViews.EDGE_JITTER_M, views.view_distance) and edge.x < edge.y
		and is_equal_approx(edge_f.y + EntityViews.MODEL_JITTER_M, views.view_distance) and edge_f.x > hand.y,
		"sprites and shapes thin out toward the view distance (%s)" % edge)
	views.set_view_distance(240.0)
	edge = pm.get_shader_parameter("fade_out") if pm != null else Vector2.ZERO
	t.check(is_equal_approx(edge.y + EntityViews.EDGE_JITTER_M, 240.0), "and follow the view distance option")
	# Which model shows where, and the band each instance carries.
	var two: Array[String] = ["near.glb", "far.glb"]
	var slack := EntityViews.MODEL_REFOCUS_M + EntityViews.MODEL_JITTER_M
	t.check(EntityViews.model_paths_at(pair, 3.0, slack).size() == 1 and EntityViews.model_paths_at(pair, EntityViews.MODEL_FAR_M + slack - 0.1, slack).size() == 1
		and EntityViews.model_paths_at(pair, EntityViews.MODEL_FAR_M + slack + 0.1, slack).is_empty(),
		"a model is drawn out to where its hand-over can still show it")
	t.check(EntityViews.model_paths_at(two, 3.0, 0.0) == ["near.glb"] and EntityViews.model_paths_at(two, EntityViews.MODEL_NEAR_M - 1.0, 0.0) == ["near.glb", "far.glb"]
		and EntityViews.model_paths_at(two, 30.0, 0.0) == ["far.glb"],
		"a full model hands over to its lighter one round %d m, both drawn there" % int(EntityViews.MODEL_NEAR_M))
	var b_one := EntityViews.model_band(pair, pair[0])
	var b_near := EntityViews.model_band(two, "near.glb")
	var b_far := EntityViews.model_band(two, "far.glb")
	t.check(is_equal_approx(b_one.b, hand.x) and is_equal_approx(b_one.a, ModelFade.MARK + hand.y) and b_one.g < 0.0
		and is_equal_approx(b_near.a, ModelFade.MARK + EntityViews.MODEL_NEAR_M) and is_equal_approx(b_far.g, EntityViews.MODEL_NEAR_M) and is_equal_approx(b_far.a, ModelFade.MARK + hand.y),
		"each model's band ends where the next look's begins")
	# Near the camera the models are drawn, each instance with its band.
	var edge_id := ents.add(Gathering.make_plant("wild_barley", Vector3(2, 0, 2 + EntityViews.MODEL_FAR_M + 3.0)), false)
	var gone_id := ents.add(Gathering.make_plant("wild_barley", Vector3(2, 0, 2 + EntityViews.MODEL_FAR_M + slack + 3.0)), false)
	views._focus = Vector3(2, 0, 2)
	views._rebuild_models()
	var shown := 0
	var banded := true
	var crisp := true
	for id in [barley, edge_id, gone_id]:
		var mp := views._model_pair(ents.get_entity(id))[0]
		var mi: MultiMeshInstance3D = views._model_mmis.get(mp)
		if mi == null:
			continue
		# (The bands themselves can't be read back without a renderer.)
		banded = banded and mi.multimesh.use_custom_data and mi.multimesh.use_colors
		for s in mi.multimesh.mesh.get_surface_count():
			crisp = crisp and ModelFade.fades(mi.multimesh.mesh.surface_get_material(s))
	var seen := {}
	for mp in views._model_mmis:
		var mi: MultiMeshInstance3D = views._model_mmis[mp]
		if mi != null and not seen.has(mi):
			seen[mi] = true
			shown += mi.multimesh.instance_count
	t.check(shown == 3 and banded and crisp,
		"the models near the camera, and the one in the hand-over's reach, are drawn, set up to carry their bands (%d drawn)" % shown)
	t.check(views._model_path(ents.get_entity(barley), Vector3(2, 0, 2)) == pair[0] and views._model_path(ents.get_entity(edge_id), Vector3(2, 0, 2 + EntityViews.MODEL_FAR_M + 3.0)) == "",
		"past the hand-over a plant is its sprite")
	# A voxel model keeps its own mesh and materials; a plain pack material
	# is swapped for one that fades, pixel art kept crisp.
	var vm := VoxelItems.mesh("clay_lamp")
	var cache := {}
	t.check(vm != null and ModelFade.mesh(vm, cache) == vm and cache.is_empty(), "a voxel model fades as it is, sharing its materials with the same thing held or placed")
	var plain := StandardMaterial3D.new()
	plain.albedo_texture = BlockTextures.icon("clay_lamp")
	plain.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var box := BoxMesh.new()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	am.surface_set_material(0, plain)
	var fmesh := ModelFade.mesh(am, cache)
	var sm := fmesh.surface_get_material(0) as ShaderMaterial if fmesh != null else null
	t.check(fmesh != am and sm != null and ModelFade.fades(sm) and bool(sm.get_shader_parameter("px_tex")) and sm.get_shader_parameter("albedo_px") == plain.albedo_texture
		and ModelFade.mesh(am, cache).surface_get_material(0) == sm,
		"a plain pack material is drawn by the fading shader, pixel art kept crisp, shared between models")
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	am.surface_set_material(0, glow)
	t.check(ModelFade.mesh(am, cache) == am, "a material that can't be carried over is left as it is")
	views.queue_free()
	ents.queue_free()
