extends RefCounted
## Smoke checks for five early hurdles a new player met (chosen by Block on a
## card, 2026-12-28): the cheap shelter the tips name can be built and counts,
## hints show beside the shelter step, the hafted axe hint matches what the
## game does, and a roof over a fire keeps the rain off it. Found by
## tests/step_finder.gd; it finds its own site.

const UP := Vector3i(0, 1, 0)


static func run(t) -> void:
	print("-- early hurdles: the brush hut, hints beside the shelter step, the axe hint, a roofed fire")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var site: Vector3i = t._find_flat_site(116, 26)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the early hurdle checks")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	_earth_hut(t, a, w, site)
	_brush_hut(t, a, w, site)
	_roofed_fire(t, a, w, site)
	_beside_the_shelter_step(t)
	_axe_hint(t, a)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _clear(w: VoxelWorld, site: Vector3i) -> void:
	for dx in range(-3, 8):
		for dz in range(-3, 8):
			w.set_block(site.x + dx, site.y, site.z + dz, VoxelDefs.GRASS)
			for dy in range(1, 6):
				w.set_block(site.x + dx, site.y + dy, site.z + dz, VoxelDefs.AIR)


## Start tip 6's fastest way: sod blocks two high on three sides of one block,
## a block on one wall top and one off its side over the middle.
static func _earth_hut(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	_clear(w, site)
	t._clear_inv()
	var inside := site + Vector3i(2, 1, 2)
	var mid := Vector3(inside.x + 0.5, inside.y, inside.z + 0.5)
	var sides := [Vector3i(-1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, -1)]
	a.give(1, "sod_block", 8)
	var whys := []
	for side: Vector3i in sides:
		for level in 2:
			a.update_player_position(1, mid)
			t.tick(3000)
			var r := a.request_place(1, t._addr_of("sod_block"), t._top_target(inside + side + Vector3i(0, level - 1, 0)))
			if not r.get("ok", false):
				whys.append(str(r.get("reason", "")))
	var stand := Vector3(inside.x - 2.0, inside.y, inside.z + 0.5)
	var on_wall := inside + Vector3i(-1, 2, 0)
	for target: Dictionary in [t._top_target(on_wall - UP), t._side_target(on_wall, Vector3i(1, 0, 0))]:
		a.update_player_position(1, stand)
		t.tick(3000)
		var r := a.request_place(1, t._addr_of("sod_block"), target)
		if not r.get("ok", false):
			whys.append(str(r.get("reason", "")))
	var st := Shelters.evaluate(w, mid)
	t.check(whys.is_empty() and str(st["class"]) == "solid_shelter",
		"sod blocks two high and a sod roof with an open doorway are a %s (%s)" % [str(st["name"]), str(whys)])


## Start tip 6's other way: three brush walls round one block, boughs laid onto
## their tops from outside, then onto the first roof piece.
static func _brush_hut(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	_clear(w, site)
	t._clear_inv()
	var inside := site + Vector3i(2, 1, 2)
	var mid := Vector3(inside.x + 0.5, inside.y, inside.z + 0.5)
	var west := inside + Vector3i(-1, 0, 0)
	var east := inside + Vector3i(1, 0, 0)
	var north := inside + Vector3i(0, 0, -1)
	a.give(1, "brush_wall", 3)
	var stood := 0
	for b: Vector3i in [west, east, north]:
		a.update_player_position(1, mid)
		t.tick(3000)
		if a.request_place(1, t._addr_of("brush_wall"), t._top_target(b - UP)).get("ok", false):
			stood += 1
	t.check(stood == 3, "three brush walls stand round one block (%d)" % stood)
	a.give(1, "boughs", 9)
	var west_side := Vector3(west.x - 1.0, west.y, west.z + 0.5)
	var east_side := Vector3(east.x + 2.0, east.y, east.z + 0.5)
	var whys := []
	for pair in [[west, west_side], [west + UP, west_side], [east, east_side]]:
		a.update_player_position(1, pair[1])
		t.tick(3000)
		var r := a.request_place(1, t._addr_of("boughs"), t._top_target(pair[0]))
		if not r.get("ok", false):
			whys.append(str(r.get("reason", "")))
	t.check(whys.is_empty() and t._have("boughs") == 0, "9 boughs roof it from the wall tops (%s)" % str(whys))
	var st := Shelters.evaluate(w, mid)
	t.check(str(st["class"]) in ["shelter", "solid_shelter"], "the brush hut with a bough roof and an open doorway is a %s" % str(st["name"]))
	var brush := w.get_block(north.x, north.y, north.z)
	t.check(VoxelDefs.carries(brush) and VoxelDefs.light_only(brush), "a brush wall carries light things only, not a hewn beam or a sod roof")


## A bough roof on pole uprights beside a fire reaches over it, so rain doesn't
## fall on it (what the rain's message says).
static func _roofed_fire(t, a: GameAuthority, w: VoxelWorld, site: Vector3i) -> void:
	_clear(w, site)
	var fire_at := site + Vector3i(2, 1, 2)
	var post := fire_at + Vector3i(-1, 0, 0)
	var pos := Vector3(fire_at.x + 0.5, fire_at.y, fire_at.z + 0.5)
	t.check(Weather.exposed(w, pos), "a fire in the open is under the rain")
	var pole := BlockRegistry.state_of("pole_post", {})
	w.set_block(post.x, post.y, post.z, pole)
	w.set_block(post.x, post.y + 1, post.z, pole)
	t._clear_inv()
	a.give(1, "boughs", 6)
	var stand := Vector3(post.x - 1.0, post.y, post.z + 0.5)
	for under: Vector3i in [post + UP, post + UP * 2]:
		a.update_player_position(1, stand)
		t.tick(3000)
		a.request_place(1, t._addr_of("boughs"), t._top_target(under))
	t.check(not Weather.exposed(w, pos), "boughs from two pole uprights reach over the fire and keep the rain off")


## The shelter step lasts until a shelter stands, so the other hints show
## beside it; the earlier steps still hold them back.
static func _beside_the_shelter_step(t) -> void:
	var cf := ConfigFile.new()
	cf.load(Units.SETTINGS_PATH)
	var were: Variant = cf.get_value("gameplay", "hints", true)
	GameSettings.set_value("gameplay", "hints", true)
	var tips := StartTips.new(false)
	var hints := ProgressHints.new(false)
	var fire := {"fire": true, "have": {"billet": 1, "stone_axe_head": 1, "haft": 1, "cordage": 1}, "hour": 12.0}
	tips.step = StartTips.STEPS.size() - 2   # the fire step, not yet done
	tips._begun = true
	t.check(tips.hint_beside(hints, fire.duplicate(), "5.").is_empty(), "during the fire step the hints wait")
	tips.step = StartTips.STEPS.size() - 1
	var beside := tips.hint_beside(hints, fire.duplicate(), "6.")
	t.check(str(beside.get("id", "")) == "hafted_bind", "beside the shelter step the hafted axe hint shows (%s)" % str(beside))
	var night := tips.hint_beside(hints, {"fire": true, "have": {}, "hour": 22.0, "fire_h": 1.0}, "6.")
	t.check(str(night.get("id", "")) == "night_load", "and the night's load-the-fire hint")
	var hafted := tips.hint_beside(hints, {"fire": true, "have": {"billet": 1, "hafted_stone_axe": 1}, "hour": 12.0}, "6.")
	t.check(hafted.is_empty(), "only the shelter line stays out, since the step says it (%s)" % str(hafted))
	GameSettings.set_value("gameplay", "hints", were)


## What the hint says to do with the three parts is what the game does.
static func _axe_hint(t, a: GameAuthority) -> void:
	var r := GameData.recipe("hafted_stone_axe")
	var text := str(ProgressHints.hafted_hint({"cordage": 1, "stone_axe_head": 1, "haft": 1})[1])
	t.check(HandAssembly.hands_only(r) and text.contains("hold R"), "the axe is joined in the hands only, and the hint says so")
	var piece := str(ProgressHints.hafted_hint({"cordage": 1, HandAssembly.PIECE: 1})[1])
	t.check(piece.contains("unfinished") and piece.contains("hold R"), "an unfinished piece in the pack: give it the next part and hold R")
	t.check(piece.length() <= 110 and text.length() <= 110, "both lines fit the tips box")
	t._clear_inv()
