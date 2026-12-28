extends RefCounted
## Smoke checks for the hunter class reading tracks better than other players
## (Block, question 3553 (c)): longer readable age, further draw range,
## exact hour age words, herd/parallel/merged-column counts, save/load of the
## optional COUNT slot, and fade waiting until max_life_h(). Auto-discovered
## by tests/step_finder.gd via static func run(t).

const HUNTER_PID := 941
const WANDERER_PID := 942


static func run(t) -> void:
	print("-- Hunter tracks")
	var site: Vector3i = t._find_flat_site(160, 470)
	t.check(site != Vector3i(-1, -1, -1), "hunter tracks: found a flat site")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var saved_h := a.clock.hours
	var saved_trails := a.trails
	var saved_actors = a.get_meta("footprint_actors") if a.has_meta("footprint_actors") else null
	var saved_wet = a.get_meta("footprint_wet") if a.has_meta("footprint_wet") else null
	var saved_rain = a.get_meta("footprint_rain") if a.has_meta("footprint_rain") else null
	var saved_blocks := {}
	var b := Vector3i(site.x + 2, w.surface_block_y(site.x + 2, site.z + 2), site.z + 2)
	for dx in range(-2, 9):
		for dz in range(-2, 5):
			var p0 := Vector3i(b.x + dx, b.y, b.z + dz)
			var p1 := Vector3i(b.x + dx, b.y + 1, b.z + dz)
			saved_blocks[p0] = w.get_block(p0.x, p0.y, p0.z)
			saved_blocks[p1] = w.get_block(p1.x, p1.y, p1.z)
			w.set_block(p0.x, p0.y, p0.z, VoxelDefs.SAND)
			w.set_block(p1.x, p1.y, p1.z, VoxelDefs.AIR)

	a.players.erase(HUNTER_PID)
	a.players.erase(WANDERER_PID)
	a.add_player(HUNTER_PID, Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5))
	a.add_player(WANDERER_PID, Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5))
	a.players[HUNTER_PID]["class"] = "hunter"
	a.players[WANDERER_PID]["class"] = "wanderer"
	t.check(Classes.of(a.players[HUNTER_PID]) == "hunter" and Classes.of(a.players[WANDERER_PID]) == "wanderer",
		"hunter tracks: test players have distinct non-1 pids and classes")

	a.trails = Trails.new_state()
	if a.has_meta("footprint_actors"):
		a.remove_meta("footprint_actors")
	a.clock.hours = maxf(saved_h, 24.0)

	_validate(t)
	_arrival_and_counts(t, a, b)
	_age_and_distance(t, a, b)
	_people_and_save(t, a, b)
	_fade(t, a, b)

	a.players.erase(HUNTER_PID)
	a.players.erase(WANDERER_PID)
	a.trails = saved_trails
	a.clock.hours = saved_h
	if saved_actors == null:
		a.remove_meta("footprint_actors")
	else:
		a.set_meta("footprint_actors", saved_actors)
	if saved_wet == null:
		a.remove_meta("footprint_wet")
	else:
		a.set_meta("footprint_wet", saved_wet)
	if saved_rain == null:
		a.remove_meta("footprint_rain")
	else:
		a.set_meta("footprint_rain", saved_rain)
	for pos: Vector3i in saved_blocks:
		w.set_block(pos.x, pos.y, pos.z, int(saved_blocks[pos]))


static func _validate(t) -> void:
	var db := GameData._db().duplicate(true)
	var fp: Dictionary = db["animals"]["footprints"]
	fp["hunter_life_mult"] = 0.5
	fp["hunter_view_m"] = int(fp["view_m"]) - 1
	fp["hunter_group_m"] = 0
	fp["hunter_group_h"] = 0.0
	var errs: Array[String] = []
	Footprints.validate(db, errs)
	t.check(errs.size() == 4, "hunter tracks: validate flags all 4 bad hunter settings (%d: %s)" % [errs.size(), ", ".join(errs)])
	t.check(Footprints.hunter_age_words(0.4) == "under an hour old"
		and Footprints.hunter_age_words(1.0) == "1 hour old"
		and Footprints.hunter_age_words(1.4) == "1 hour old"
		and Footprints.hunter_age_words(4.2) == "4 hours old",
		"hunter tracks: exact hour age wording")


static func _arrival_and_counts(t, a: GameAuthority, b: Vector3i) -> void:
	var end_pos := Vector3(b.x + 6.5, b.y + 1.0, b.z + 0.5)
	var herd_id := Animals.add_wild(a, Animals.make("red_deer", end_pos), Vector3.LEFT, 3)
	var lead_cell := Vector3i(b.x + 5, b.y, b.z)
	var p: Array = Footprints.all(a).get(Vector2i(lead_cell.x, lead_cell.z), [])
	t.check(p.size() == 9 and Footprints.print_count(p) == 3,
		"hunter tracks: herd arrival stores COUNT=3 as optional 9th element (%d)" % p.size())
	var w_txt := Footprints.reading(a, lead_cell, WANDERER_PID)
	var h_txt := Footprints.reading(a, lead_cell, HUNTER_PID)
	var expected_age := Footprints.hunter_age_words(Footprints.age_h(a, p))
	t.check(w_txt == "Red deer tracks in the sand, a few hours old, heading east",
		"hunter tracks: non-hunter keeps exact vague reading (%s)" % w_txt)
	t.check(h_txt == "Red deer tracks (3 animals) in the sand, %s, heading east" % expected_age,
		"hunter tracks: hunter reads herd count and exact hour age (%s)" % h_txt)
	a.entities.remove(herd_id)

	# Single animal walking in a line stays (1 animal).
	a.trails = Trails.new_state()
	a.remove_meta("footprint_actors")
	var y := b.y + 1.0
	for dx in range(0, 3):
		Trails.step(a, "boar", Vector3(b.x + dx - 0.05, y, b.z + 0.5), Vector3(b.x + dx + 0.05, y, b.z + 0.5), true, 0, 501)
	var single_txt := Footprints.reading(a, Vector3i(b.x + 1, b.y, b.z), HUNTER_PID)
	t.check(single_txt == "Boar tracks (1 animal) in the sand, under an hour old, heading east",
		"hunter tracks: single animal walking in a line reads 1 animal (%s)" % single_txt)

	# Two parallel side-by-side trails read (2 animals).
	Trails.step(a, "boar", Vector3(b.x + 0.95, y, b.z + 1.5), Vector3(b.x + 1.05, y, b.z + 1.5), true, 0, 502)
	var pair_txt := Footprints.reading(a, Vector3i(b.x + 1, b.y, b.z), HUNTER_PID)
	t.check(pair_txt == "Boar tracks (2 animals) in the sand, under an hour old, heading east",
		"hunter tracks: two parallel boar trails read 2 animals (%s)" % pair_txt)

	# Two distinct animals stepping on the same column merge count to 2; same animal twice stays 1.
	a.trails = Trails.new_state()
	a.remove_meta("footprint_actors")
	Trails.step(a, "wolf", Vector3(b.x - 0.05, y, b.z + 0.5), Vector3(b.x + 0.05, y, b.z + 0.5), true, 0, 601)
	Trails.step(a, "wolf", Vector3(b.x - 0.05, y, b.z + 0.5), Vector3(b.x + 0.05, y, b.z + 0.5), true, 0, 601)
	var same_k := Vector2i(b.x, b.z)
	t.check(Footprints.all(a)[same_k].size() == 8 and Footprints.print_count(Footprints.all(a)[same_k]) == 1,
		"hunter tracks: same actor re-treading stays 8 elements with count 1")
	Trails.step(a, "wolf", Vector3(b.x - 0.05, y, b.z + 0.5), Vector3(b.x + 0.05, y, b.z + 0.5), true, 0, 602)
	t.check(Footprints.all(a)[same_k].size() == 9 and Footprints.print_count(Footprints.all(a)[same_k]) == 2,
		"hunter tracks: second distinct actor on same column merges to count 2")
	var merged_txt := Footprints.reading(a, Vector3i(b.x, b.y, b.z), HUNTER_PID)
	t.check(merged_txt.begins_with("Wolf tracks (2 animals) in the sand,"),
		"hunter tracks: merged column reads 2 animals (%s)" % merged_txt)


static func _age_and_distance(t, a: GameAuthority, b: Vector3i) -> void:
	a.trails = Trails.new_state()
	a.remove_meta("footprint_actors")
	var y := b.y + 1.0
	var at := Vector3(b.x + 0.5, y, b.z + 0.5)
	Trails.step(a, "red_deer", Vector3(b.x - 0.05, y, b.z + 0.5), Vector3(b.x + 0.05, y, b.z + 0.5), true, 0, 701)

	var h_views := FootprintViews.new()
	var w_views := FootprintViews.new()
	t.root.add_child(h_views)
	t.root.add_child(w_views)
	h_views.set_process(false)
	w_views.set_process(false)
	h_views.setup(a, null, HUNTER_PID)
	w_views.setup(a, null, WANDERER_PID)

	# Distance check at 40 m (between 32 m and 48 m).
	var far_at := at + Vector3(40.0, 0.0, 0.0)
	w_views.scan(far_at)
	h_views.scan(far_at)
	t.check(w_views.drawn() == 0 and h_views.drawn() == 1,
		"hunter tracks: at 40 m wanderer draws 0 (%d) and hunter draws 1 (%d)" % [w_views.drawn(), h_views.drawn()])

	# Sand track aged 13 h (past 10 h base, within 15 h hunter).
	a.clock.hours += 13.0
	t.check(Footprints.reading(a, Vector3i(b.x, b.y, b.z), WANDERER_PID) == "",
		"hunter tracks: at 13 h on sand non-hunter reads nothing")
	var old_h_txt := Footprints.reading(a, Vector3i(b.x, b.y, b.z), HUNTER_PID)
	t.check(old_h_txt == "Red deer tracks (1 animal) in the sand, 13 hours old, heading east",
		"hunter tracks: at 13 h on sand hunter still reads track (%s)" % old_h_txt)
	w_views.scan(at)
	h_views.scan(at)
	t.check(w_views.drawn() == 0 and h_views.drawn() == 1,
		"hunter tracks: at 13 h on sand wanderer draws 0 (%d) and hunter draws 1 (%d)" % [w_views.drawn(), h_views.drawn()])

	h_views.queue_free()
	w_views.queue_free()


static func _people_and_save(t, a: GameAuthority, b: Vector3i) -> void:
	a.trails = Trails.new_state()
	a.remove_meta("footprint_actors")
	var y := b.y + 1.0
	# Two parallel player tracks read "2 people".
	Footprints.lay(a, "player", Vector3(b.x - 0.05, y, b.z + 0.5), Vector3(b.x + 0.05, y, b.z + 0.5))
	Footprints.lay(a, "moccasins", Vector3(b.x + 0.95, y, b.z + 0.5), Vector3(b.x + 1.05, y, b.z + 0.5))
	var p1 := Footprints.reading(a, Vector3i(b.x, b.y, b.z), HUNTER_PID)
	t.check(p1 == "Footprints (1 person) in the sand, under an hour old, heading east",
		"hunter tracks: single bare footprint reads 1 person (%s)" % p1)
	Footprints.lay(a, "player", Vector3(b.x - 0.05, y, b.z + 1.5), Vector3(b.x + 0.05, y, b.z + 1.5))
	var p2 := Footprints.reading(a, Vector3i(b.x, b.y, b.z), HUNTER_PID)
	t.check(p2 == "Footprints (2 people) in the sand, under an hour old, heading east",
		"hunter tracks: parallel footprints read 2 people (%s)" % p2)

	# Save/load preserves COUNT, and old 8-element prints load with count 1.
	var k_group := Vector2i(b.x + 2, b.z)
	var k_old := Vector2i(b.x + 3, b.z)
	Trails.put(a, "prints", k_group, ["red_deer", a.clock.hours, b.x + 2.5, y, b.z + 0.5, PI * 0.5, "sand", 0.0, 3])
	Trails.put(a, "prints", k_old, ["hare", a.clock.hours, b.x + 3.5, y, b.z + 0.5, 0.0, "sand", 0.0])
	var loaded := Trails.from_save(Trails.to_save(a.trails))
	var lg: Array = loaded["prints"][k_group]
	var lo: Array = loaded["prints"][k_old]
	t.check(lg.size() == 9 and Footprints.print_count(lg) == 3 and lo.size() == 8 and Footprints.print_count(lo) == 1,
		"hunter tracks: save/load preserves COUNT=3 and old 8-element prints default to 1")


static func _fade(t, a: GameAuthority, b: Vector3i) -> void:
	a.trails = Trails.new_state()
	a.remove_meta("footprint_actors")
	var y := b.y + 1.0
	Footprints.lay(a, "hare", Vector3(b.x - 0.05, y, b.z + 0.5), Vector3(b.x + 0.05, y, b.z + 0.5))
	# Still kept past base snow life (36 h) while under hunter max_life_h() (54 h).
	a.clock.hours += float(Footprints.cfg()["life_h"]["snow"]) + 2.0
	Footprints.fade(a)
	t.check(Footprints.all(a).size() == 1, "hunter tracks: fade keeps prints between base life and max_life_h()")
	a.clock.hours += Footprints.max_life_h()
	Footprints.fade(a)
	t.check(Footprints.all(a).is_empty(), "hunter tracks: fade clears prints past max_life_h()")
