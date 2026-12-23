extends RefCounted
## Smoke checks for the "Full grass detail distance" Graphics option (Block,
## 2026-12-21, question 1711): on Low the near grass hands over to its
## lighter copies at about 6 m and 12 m instead of 12 m and 24 m, so only the
## grass at the player's feet is drawn whole. Own file so parallel branches
## don't collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- Grass detail (Low's nearer hand-over)")
	GameSettings.reset(false)
	var o := GameSettings.option("graphics", "grass_detail_m")
	t.check(not o.is_empty() and (o[4] as Array) == [6, 12] and int(GameSettings.get_value("graphics", "grass_detail_m")) == 12,
		"Graphics has a Full grass detail distance option: 6 or 12 m, 12 unless changed")
	var got: Array[int] = []
	for p in 3:
		GameSettings.use_preset(p, false)
		got.append(int(GameSettings.get_value("graphics", "grass_detail_m")))
	t.check(got == [6, 12, 12], "Low draws full grass detail to 6 m, Medium and High to 12 m (%s)" % str(got))
	GameSettings.reset(false)
	var normal := TallGrassView.bands_for(12.0)
	var light := TallGrassView.bands_for(6.0)
	t.check(normal == [TallGrassView.LOD_NEAR_M, TallGrassView.LOD_FAR_M] and light == [TallGrassView.LOD_LIGHT_NEAR_M, TallGrassView.LOD_LIGHT_FAR_M]
		and TallGrassView.wanted_bands() == normal and TallGrassView.lod_bands() == normal,
		"12 m keeps the hand-overs as they were; 6 m uses the nearer pair")
	# The nearer pair still leaves no distance without a level, with the
	# jitter either way, and keeps its bands apart.
	var view := TallGrassView.new()
	var mats: Array[ShaderMaterial] = []
	for lv in TallGrassView.LOD_CUBES.size() + 1:
		mats.append(TallGrassView._material(true, lv))
	view._materials.assign(mats)
	view.set_detail(light)
	var near := TallGrassView.lod_near()
	var far := TallGrassView.lod_far()
	var gaps := 0
	var gd := 0.0
	while gd < TallGrassView.KEEP_M + 20.0:
		var mask := TallGrassView.levels_between(gd, gd)
		for j in [-TallGrassView.LOD_JITTER_M, 0.0, TallGrassView.LOD_JITTER_M]:
			var dj: float = gd + j
			if dj < near.y and (mask & 1) == 0:
				gaps += 1
			if dj > near.x and dj < far.y and (mask & 2) == 0:
				gaps += 1
			if dj > far.x and dj < TallGrassView.LOD_DISTANT_M.y and (mask & 4) == 0:
				gaps += 1
			if dj > TallGrassView.LOD_DISTANT_M.x and (mask & TallGrassView.DISTANT_BIT) == 0:
				gaps += 1
		gd += 0.25
	t.check(near == TallGrassView.LOD_LIGHT_NEAR_M and far == TallGrassView.LOD_LIGHT_FAR_M and gaps == 0
		and near.y + TallGrassView.LOD_JITTER_M < far.x - TallGrassView.LOD_JITTER_M and far.y + TallGrassView.LOD_JITTER_M < TallGrassView.LOD_DISTANT_M.x
		and (TallGrassView.levels_between(12.0, 12.0) & 1) == 0 and (TallGrassView.levels_between(20.0, 20.0) & 2) == 0,
		"with full detail to 6 m no grass 12 m off is drawn whole and none 20 m off at half; no distance is left without a level (%d gaps)" % gaps)
	t.check(mats[0].get_shader_parameter("fade_out") == light[0] and mats[1].get_shader_parameter("fade_in") == light[0]
		and mats[1].get_shader_parameter("fade_out") == light[1] and mats[2].get_shader_parameter("fade_in") == light[1]
		and mats[2].get_shader_parameter("fade_out") == TallGrassView.LOD_DISTANT_M and mats[3].get_shader_parameter("fade_in") == TallGrassView.LOD_DISTANT_M,
		"the detail levels' materials take the nearer hand-overs; the distant tufts keep theirs")
	var cells := TallGrassView.cell_masks(Vector2i(0, 0), 0.0, 1.0, Vector3(-12.0, 1.0, 8.0))
	t.check(cells[0] == 0 and cells[1] != 0, "a column 12 m off is sent no full-detail cells with the nearer hand-overs (%s)" % str(cells))
	view.set_detail(normal)
	t.check(TallGrassView.lod_bands() == normal and mats[0].get_shader_parameter("fade_out") == TallGrassView.LOD_NEAR_M
		and mats[2].get_shader_parameter("fade_in") == TallGrassView.LOD_FAR_M and TallGrassView.cell_masks(Vector2i(0, 0), 0.0, 1.0, Vector3(-12.0, 1.0, 8.0))[0] != 0,
		"putting it back to 12 m puts every hand-over back")
	view.free()
