extends RefCounted
## Smoke checks for the Grass distance option (Block, question 1274: "make
## grass distance a Graphics option (46, 70, 92 m), so a weaker card can pull
## it in; 92 m stays the High default"; Kyle added 128 m, 2026-12-21, with
## the far tufts thinned out by distance, and 160, 192 and 256 m for fast
## cards, 2026-12-22): the option and its presets, the
## reach it gives with a view distance, and a drawn meadow following it. Own
## file so parallel branches don't collide in smoke_test.gd; run from there
## with `t` = the smoke test.


static func run(t) -> void:
	print("-- tall grass distance option")
	GameSettings.reset(false)
	_option(t)
	_reach(t)
	var site: Vector3i = t._find_flat_site(700, 240)
	if site.x < 0:
		t.check(false, "found a grass site for the grass distance checks")
	else:
		_view(t, site)
	GameSettings.reset(false)


static func _option(t) -> void:
	var o := GameSettings.option("graphics", "grass_m")
	t.check(not o.is_empty() and int(GameSettings.get_value("graphics", "grass_m")) == int(TallGrassView.DRAW_M) and String(o[3]) == "range" and (o[4] as Array) == [0, 256, 2]
		and GameSettings.GRASS_MIN_M == TallGrassView.MIN_REACH_M and float((o[4] as Array)[1]) == TallGrassView.MAX_DRAW_M,
		"Graphics has a Grass distance slider from Off to 256 m in 2 m steps, 92 unless changed (Kyle, 2026-12-23)")
	GameSettings.use_preset(2, false)
	var high := int(GameSettings.get_value("graphics", "grass_m"))
	GameSettings.use_preset(0, false)
	var low := int(GameSettings.get_value("graphics", "grass_m"))
	t.check(high == 92 and low == 24, "the High preset keeps grass out to 92 m, Low pulls it in to 24 m (question 1611)")
	GameSettings.use_preset(2, false)
	GameSettings.set_value("graphics", "grass_m", 70, false)
	t.check(int(GameSettings.get_value("graphics", "grass_m")) == 70 and GameSettings.preset_name() == "Custom", "changing the grass distance by hand makes the preset Custom")
	var fits := []
	for x in [61, 999, 20, 10, 140]:
		GameSettings.set_value("graphics", "grass_m", x, false)
		fits.append(int(GameSettings.get_value("graphics", "grass_m")))
	t.check(fits == [62, 256, 24, 0, 140], "the slider keeps to 2 m steps up to 256 m, and below 24 m it is Off or 24 m (%s)" % str(fits))
	GameSettings.reset(false)
	GameSettings.stage("graphics", "grass_m", 200)
	var staged := int(GameSettings.shown_value("graphics", "grass_m")) == 200 and int(GameSettings.get_value("graphics", "grass_m")) == 92
	GameSettings.apply_staged(false)
	t.check(staged and int(GameSettings.get_value("graphics", "grass_m")) == 200, "moving the slider waits for Apply or leaving the menu before the grass changes (Kyle, 2026-12-23)")
	GameSettings.reset(false)
	Units.set_imperial(false, false)
	GameSettings.set_value("graphics", "grass_m", 46, false)
	t.check(GameSettings.value_text("graphics", "grass_m") == Units.length(46.0, 0) and OptionsPanel._choice_text(o, 70) == Units.length(70.0, 0),
		"the grass distance reads in the player's units")
	GameSettings.set_value("graphics", "grass_m", 0, false)
	t.check(int(GameSettings.get_value("graphics", "grass_m")) == 0 and GameSettings.value_text("graphics", "grass_m") == "Off" and OptionsPanel._choice_text(o, 0) == "Off",
		"the grass distance has an Off step that reads Off (question 1611)")
	GameSettings.reset(false)


static func _reach(t) -> void:
	var v := TallGrassView
	t.check(v.reach_for(300.0, 92.0) == 92.0 and v.reach_for(300.0, 70.0) == 70.0 and v.reach_for(300.0, 46.0) == 46.0 and v.reach_for(300.0, 128.0) == 128.0 and v.reach_for(300.0) == v.DRAW_M
		and v.reach_for(300.0, 192.0) == 192.0 and v.reach_for(300.0, 256.0) == 256.0 and v.MAX_DRAW_M == 256.0,
		"on a long view the grass reaches the chosen distance")
	t.check(v.reach_for(96.0, 92.0) == 96.0 - v.VIEW_MARGIN_M and v.reach_for(96.0, 70.0) == 70.0 and v.reach_for(64.0, 70.0) == 64.0 - v.VIEW_MARGIN_M
		and v.reach_for(30.0, 92.0) == v.MIN_REACH_M and v.reach_for(300.0, 10.0) == v.MIN_REACH_M and v.reach_for(300.0, 500.0) == v.MAX_DRAW_M
		and v.reach_for(96.0, 128.0) == 96.0 - v.VIEW_MARGIN_M and v.reach_for(160.0, 128.0) == 128.0
		and v.reach_for(160.0, 256.0) == 160.0 - v.VIEW_MARGIN_M and v.reach_for(250.0, 256.0) == 250.0 - v.VIEW_MARGIN_M,
		"a short view distance still holds the grass inside it, and it is never under %d m or over %d m" % [int(v.MIN_REACH_M), int(v.MAX_DRAW_M)])
	t.check(v.reach_for(96.0, 24.0) == 24.0 and v.reach_for(300.0, 0.0) == 0.0 and v.reach_for(96.0, 0.0) == 0.0,
		"Low's 24 m is a reach of its own, and Off draws none (question 1611)")
	t.check(v.fade_band(92.0) == v.FADE_BAND_M and v.fade_band(46.0) == v.FADE_BAND_M and v.fade_band(24.0) < v.FADE_BAND_M and v.fade_band(24.0) > 0.0,
		"the fade band keeps its width from 46 m up and narrows on 24 m, so the near grass isn't thinned")
	# Only the distant tufts thin out with distance (Kyle, 2026-12-21), from
	# THIN_M.x on, down to THIN_KEEP of the stands, the kept ones wider; past
	# THIN_M.y (128 m) a longer reach keeps that share (Kyle, 2026-12-22).
	var dist_mat := v._material(true, v.LOD_CUBES.size())
	var near_mat := v._material(true, 0)
	var thin: Vector3 = dist_mat.get_shader_parameter("grass_thin")
	var off = near_mat.get_shader_parameter("grass_thin")
	t.check(thin == Vector3(v.THIN_M.x, v.THIN_M.y, v.THIN_KEEP) and off == null and v.THIN_M.x > v.LOD_DISTANT_M.y and v.THIN_M.y <= v.MAX_DRAW_M
		and v.THIN_KEEP > 0.0 and v.THIN_KEEP < 1.0 and float(dist_mat.get_shader_parameter("grass_widen")) > 0.0,
		"the distant tufts alone thin out past %d m, to %d%% of the stands at %d m and beyond, the kept ones wider" % [int(v.THIN_M.x), int(v.THIN_KEEP * 100.0), int(v.THIN_M.y)])
	GameSettings.set_value("graphics", "view_m", 160, false)
	GameSettings.set_value("graphics", "grass_m", 70, false)
	t.check(v.wanted_reach() == 70.0, "the view asks for the reach the options give")
	GameSettings.reset(false)


## A drawn meadow follows the option: pulled in, the far columns are let go
## and the shader's edge moves; put back, they come again.
static func _view(t, site: Vector3i) -> void:
	var follow := Node3D.new()
	t.get_root().add_child(follow)
	follow.position = Vector3(site.x + 0.5, site.y + 2.6, site.z + 0.5)
	var view := TallGrassView.new()
	t.get_root().add_child(view)
	view.setup(t.world, t.authority, follow)
	_settle(view)
	var full := view._cols.size()
	var full_far := _furthest(view, follow.position)
	GameSettings.set_value("graphics", "grass_m", 46, false)
	_settle(view)
	var near := view._cols.size()
	var near_far := _furthest(view, follow.position)
	var fade_ok := true
	for mat in view._materials:
		if mat.get_shader_parameter("grass_fade") != Vector2(46.0 - TallGrassView.fade_band(46.0), 46.0):
			fade_ok = false
	t.check(view._reach == 46.0 and near < full and near_far <= 46.0 + TallGrassView.KEEP_MARGIN_M and full_far > 70.0 and fade_ok,
		"with the grass distance at 46 m the columns past it are let go (%d of %d columns left, furthest %.0f m, was %.0f m)" % [near, full, near_far, full_far])
	GameSettings.set_value("graphics", "grass_m", 24, false)
	_settle(view)
	var low_n := view._cols.size()
	t.check(view._reach == 24.0 and low_n < near and _furthest(view, follow.position) <= 24.0 + TallGrassView.KEEP_MARGIN_M,
		"with the grass distance at 24 m (Low) fewer columns are drawn still (%d, was %d at 46 m)" % [low_n, near])
	GameSettings.set_value("graphics", "grass_m", 0, false)
	_settle(view)
	t.check(view._reach == 0.0 and view._cols.is_empty(), "with the grass distance Off no grass column is kept (%d)" % view._cols.size())
	GameSettings.set_value("graphics", "grass_m", 92, false)
	_settle(view)
	t.check(view._reach == TallGrassView.DRAW_M and view._cols.size() == full, "put back to 92 m, the far grass comes again (%d columns)" % view._cols.size())
	_thinned(t, view, follow.position)
	view.queue_free()
	follow.queue_free()


## Far tiles are sent only the tufts they can show (Kyle, 2026-12-21): a
## tile keeps its tufts by thinning number, lowest first, and the MultiMesh
## draws only the first of them where the shader would fold the rest away.
static func _thinned(t, view: TallGrassView, p: Vector3) -> void:
	var v := TallGrassView
	t.check(v.thin_keep(0.0) == 1.0 and v.thin_keep(v.THIN_M.x) == 1.0 and is_equal_approx(v.thin_keep(v.THIN_M.y), v.THIN_KEEP)
		and v.thin_keep(500.0) == v.thin_keep(v.THIN_M.y) and v.thin_keep(70.0) < v.thin_keep(60.0),
		"every far stand is drawn up to %d m, then fewer with distance" % int(v.THIN_M.x))
	view._levels_dirty = true
	view._show_levels()
	var ordered := true
	var all_in := true
	var held := 0
	var sent := 0
	var cut_far := 0
	var whole_near := true
	var covered := true
	for tc: Vector2i in view._tiles:
		var tile: Dictionary = view._tiles[tc]
		var mm: MultiMesh = (tile["node"] as MultiMeshInstance3D).multimesh
		var buf := mm.buffer
		var n := mm.instance_count
		var cuts: PackedInt32Array = tile["cuts"]
		var from_cols := 0
		for i in v.DISTANT_TILE * v.DISTANT_TILE:
			var cc := Vector2i(tc.x * v.DISTANT_TILE + i % v.DISTANT_TILE, tc.y * v.DISTANT_TILE + i / v.DISTANT_TILE)
			if view._cols.has(cc) and (view._cols[cc] as Dictionary).has("dbuf"):
				from_cols += int(view._cols[cc]["dcount"])
		all_in = all_in and n == from_cols and cuts.size() == v.THIN_STEPS + 1 and cuts[v.THIN_STEPS] == n and v.tile_sent(cuts, 1.0) == n
		for b in v.THIN_STEPS:
			for i in range(cuts[b], cuts[b + 1]):
				var num := fposmod(buf[i * 16 + 15] * 2.0, 1.0)
				var own := v.thin_number(t.world.world_seed, floori(buf[i * 16 + 3]), floori(buf[i * 16 + 11]))
				ordered = ordered and int(num * v.THIN_STEPS) == b and absf(num - own) < 0.0001
		if not bool(tile["on"]):
			continue
		var d := v.tile_distance(tc, p)
		var vis := mm.visible_instance_count if mm.visible_instance_count >= 0 else n
		held += n
		sent += vis
		if d < v.THIN_M.x:
			whole_near = whole_near and vis == n
		elif vis < n:
			cut_far += 1
		# Whatever the shader can show anywhere in the tile is sent.
		var keep := v.thin_keep(d)
		for i in range(vis, n):
			covered = covered and fposmod(buf[i * 16 + 15] * 2.0, 1.0) >= keep
	t.check(all_in and ordered, "a tile holds every distant tuft of its columns, in runs by thinning number, each tuft carrying its own")
	t.check(whole_near and cut_far > 0 and covered and sent < held,
		"far tiles are sent only the tufts they can show (%d of %d here; %d tiles cut), near ones all of theirs" % [sent, held, cut_far])


## Step `view` until it has taken the options in and has nothing left to find.
static func _settle(view: TallGrassView) -> void:
	for i in 20000:
		view._process_step(1.0 / 60.0)
		if i > 60 and view._job.is_empty() and view._queue.is_empty() and view._redraw.is_empty() and view._tiles_dirty.is_empty():
			break


## How far the nearest point of the furthest drawn column is from p.
static func _furthest(view: TallGrassView, p: Vector3) -> float:
	var far := 0.0
	for cc: Vector2i in view._cols:
		var dx := maxf(maxf(cc.x * 16.0 - p.x, p.x - (cc.x * 16.0 + 16.0)), 0.0)
		var dz := maxf(maxf(cc.y * 16.0 - p.z, p.z - (cc.y * 16.0 + 16.0)), 0.0)
		far = maxf(far, sqrt(dx * dx + dz * dz))
	return far
