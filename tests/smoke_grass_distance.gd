extends RefCounted
## Smoke checks for the Grass distance option (Block, question 1274: "make
## grass distance a Graphics option (46, 70, 92 m), so a weaker card can pull
## it in; 92 m stays the High default"): the option and its presets, the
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
	t.check(not o.is_empty() and int(GameSettings.get_value("graphics", "grass_m")) == int(TallGrassView.DRAW_M) and (o[4] as Array) == [0, 24, 46, 70, 92],
		"Graphics has a Grass distance option: Off, 24, 46, 70 or 92 m, 92 unless changed")
	GameSettings.use_preset(2, false)
	var high := int(GameSettings.get_value("graphics", "grass_m"))
	GameSettings.use_preset(0, false)
	var low := int(GameSettings.get_value("graphics", "grass_m"))
	t.check(high == 92 and low == 24, "the High preset keeps grass out to 92 m, Low pulls it in to 24 m (question 1611)")
	GameSettings.use_preset(2, false)
	GameSettings.set_value("graphics", "grass_m", 70, false)
	t.check(int(GameSettings.get_value("graphics", "grass_m")) == 70 and GameSettings.preset_name() == "Custom", "changing the grass distance by hand makes the preset Custom")
	GameSettings.set_value("graphics", "grass_m", 60, false)
	t.check(int(GameSettings.get_value("graphics", "grass_m")) == 92, "a distance that isn't offered falls back to 92 m")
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
	t.check(v.reach_for(300.0, 92.0) == 92.0 and v.reach_for(300.0, 70.0) == 70.0 and v.reach_for(300.0, 46.0) == 46.0 and v.reach_for(300.0) == v.DRAW_M,
		"on a long view the grass reaches the chosen distance")
	t.check(v.reach_for(96.0, 92.0) == 96.0 - v.VIEW_MARGIN_M and v.reach_for(96.0, 70.0) == 70.0 and v.reach_for(64.0, 70.0) == 64.0 - v.VIEW_MARGIN_M
		and v.reach_for(30.0, 92.0) == v.MIN_REACH_M and v.reach_for(300.0, 10.0) == v.MIN_REACH_M and v.reach_for(300.0, 500.0) == v.DRAW_M,
		"a short view distance still holds the grass inside it, and it is never under %d m or over %d m" % [int(v.MIN_REACH_M), int(v.DRAW_M)])
	t.check(v.reach_for(96.0, 24.0) == 24.0 and v.reach_for(300.0, 0.0) == 0.0 and v.reach_for(96.0, 0.0) == 0.0,
		"Low's 24 m is a reach of its own, and Off draws none (question 1611)")
	t.check(v.fade_band(92.0) == v.FADE_BAND_M and v.fade_band(46.0) == v.FADE_BAND_M and v.fade_band(24.0) < v.FADE_BAND_M and v.fade_band(24.0) > 0.0,
		"the fade band keeps its width from 46 m up and narrows on 24 m, so the near grass isn't thinned")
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
	view.queue_free()
	follow.queue_free()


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
