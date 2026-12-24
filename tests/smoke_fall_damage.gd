extends RefCounted
## Smoke checks for falls and sprains (FallDamage; Block, questions 330, 2400,
## 3290 and 3291): no harm for steps, jumps and short drops; harm growing
## with the height; a load makes it worse and water softens it; the landing
## as the mover sees it (FallDamage.track); the authority's landing with its
## message, sprain and limp; the sprain healing with time; a lethal fall
## killing at once as "a fall"; the co-op forward; running and jumping down
## a slope counting only the hop over the ground (Block, 2026-12-24) and a
## low sprain being only a chance (question 4050). Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.

const HOUR := 1.0


static func run(t, site: Vector3i) -> void:
	print("-- Falls: harm by height, load, water, sprains")
	_heights(t)
	_load_and_water(t)
	_track(t)
	_slopes(t, site)
	_water_column(t, site)
	_soft_surfaces(t, site)
	_landing(t, site)
	_sprain(t)
	_lethal(t, site)
	var rep := ReplicaAuthority.new()
	t.check(ReplicaAuthority.FORWARDED.has("request_land") and rep.has_method("request_land"),
		"a co-op client forwards its landings to the host (request_land)")
	rep.free()
	t.check(FallDamage.validate(FallDamage.cfg()).is_empty(), "the falls numbers pass their checks")
	var broken := FallDamage.validate({"harm_m": [[3.0, 0.0], [2.0, 5.0]]})
	t.check(not broken.is_empty(), "a falls table whose heights don't rise is refused (%d problems)" % broken.size())


static func _heights(t) -> void:
	t.check(FallDamage.harm_for(0.5) == 0.0 and FallDamage.harm_for(1.0) == 0.0,
		"stepping down a half block or a whole one does no harm")
	t.check(FallDamage.harm_for(1.2) == 0.0 and FallDamage.harm_for(2.2) == 0.0,
		"a jump on flat ground, or off a block (2.2 m from the top of the jump), does no harm")
	t.check(FallDamage.harm_for(3.0) == 0.0 and FallDamage.harm_for(3.4) == 0.0,
		"walking off three blocks, or jumping off two (3.2 m from the top of the jump), does no harm (question 4050)")
	var h4 := FallDamage.harm_for(4.0)
	var h6 := FallDamage.harm_for(6.0)
	var h10 := FallDamage.harm_for(10.0)
	t.check(h4 > 0.0 and h4 < 15.0 and h6 > h4 and h10 > h6, "harm grows with the height (4 m %.0f, 6 m %.0f, 10 m %.0f)" % [h4, h6, h10])
	t.check(h10 < 100.0 and FallDamage.harm_for(14.0) >= 100.0 and FallDamage.harm_for(40.0) > 200.0,
		"a 10 m fall is survivable from full health; 14 m and more is not (and far beyond the table it keeps rising)")
	t.check(FallDamage.sprain_for(4.5) == 0.0 and FallDamage.sprain_for(5.5) > 0.0, "a fall from 5 m on can sprain the ankle (question 4050)")
	var c5 := FallDamage.sprain_chance(5.0)
	var c65 := FallDamage.sprain_chance(6.5)
	t.check(FallDamage.sprain_chance(4.9) == 0.0 and c5 > 0.0 and c5 < 1.0 and c65 > c5 and FallDamage.sprain_chance(9.0) == 1.0,
		"a sprain is a chance that grows with the height (%.0f%% at 5 m, %.0f%% at 6.5 m), certain from 8 m" % [c5 * 100.0, c65 * 100.0])
	var sprained := 0
	for i in 400:
		if FallDamage.sprain_roll(1, Vector3(i * 0.7, 0, i * 1.3), i * 0.37) < c5:
			sprained += 1
	t.check(sprained > 140 and sprained < 260, "the rolls land about as often as the chance says (%d of 400 at %.0f%%)" % [sprained, c5 * 100.0])
	var roll_a := FallDamage.sprain_roll(2, Vector3(3, 4, 5), 7.5)
	var roll_b := FallDamage.sprain_roll(2, Vector3(3.1, 4, 5.1), 7.5)
	t.check(roll_a == roll_b and roll_a != FallDamage.sprain_roll(3, Vector3(3, 4, 5), 7.5),
		"the same landing rolls the same (host and replay agree), another player's differs")
	var s5 := FallDamage.sprain_for(5.0)
	var s10 := FallDamage.sprain_for(10.0)
	t.check(s5 >= 3.0 and s5 < 8.0 and s10 > 24.0 and FallDamage.sprain_for(30.0) <= float(FallDamage.cfg()["sprain_max_h"]),
		"the sprain lasts longer the higher the fall (5 m %.0f h, 10 m %.0f h), up to its cap (question 3290)" % [s5, s10])
	t.check(FallDamage.table_at([[0.0, 0.0], [1.0, 10.0]], 0.5) == 5.0 and FallDamage.table_at([[0.0, 0.0], [1.0, 10.0]], 3.0) == 30.0,
		"the tables read between rows and on past the last one")


static func _load_and_water(t) -> void:
	var light := FallDamage.effective_m(5.0, 5.0, 0.0)
	var heavy := FallDamage.effective_m(5.0, 60.0, 0.0)
	t.check(light == 5.0 and heavy > 6.0, "a heavy load makes a fall count higher (5 m with 60 kg counts %.1f m)" % heavy)
	t.check(FallDamage.harm_for(FallDamage.effective_m(3.2, 80.0, 0.0)) > 0.0 and FallDamage.harm_for(FallDamage.effective_m(3.2, 0.0, 0.0)) < 2.0,
		"a drop that barely hurts empty-handed hurts with a big load")
	t.check(FallDamage.effective_m(8.0, 0.0, 2.0) == 0.0, "two metres of water take all of an 8 m fall")
	var shallow := FallDamage.effective_m(8.0, 0.0, 0.5)
	t.check(shallow > 0.0 and shallow < 8.0, "half a metre of water takes only some of it (%.1f m left)" % shallow)
	t.check(FallDamage.effective_m(40.0, 0.0, 10.0) >= 40.0 - float(FallDamage.cfg()["water_max_m"]) - 0.001,
		"water never takes more than its cap: a very high fall into a deep lake still hurts")


## The mover's view of a fall: the top of the time in the air to the landing.
static func _track(t) -> void:
	var st := {}
	var dt := 1.0 / 60.0
	t.check(FallDamage.track(st, Vector3(0, 10, 0), false, false, 0.0, dt) < 0.0, "standing still is no fall")
	FallDamage.track(st, Vector3(0, 10.5, 0), true, false, 6.0, dt)   # a jump: up first
	FallDamage.track(st, Vector3(0, 11.2, 0), true, false, 3.0, dt)
	FallDamage.track(st, Vector3(0, 8.0, 0), true, false, 12.0, 0.3)
	var drop := FallDamage.track(st, Vector3(0, 5.0, 0), false, false, 14.0, 0.3)
	t.check(absf(drop - 6.2) < 0.01, "a fall is measured from the top of the jump to the landing (%.2f m)" % drop)
	t.check(FallDamage.track(st, Vector3(0, 5.0, 0), false, false, 0.0, dt) < 0.0, "a landing is reported once")
	st.clear()
	FallDamage.track(st, Vector3(0, 30.0, 0), true, false, 0.0, dt)
	FallDamage.track(st, Vector3(0, 29.0, 0), false, true, 5.0, 0.2)   # on a ladder, or flying
	t.check(FallDamage.track(st, Vector3(0, 28.8, 0), false, false, 2.0, dt) < 0.0, "climbing down a ladder, or flying down, is no fall")
	st.clear()
	FallDamage.track(st, Vector3(0, 40.0, 0), true, false, 0.0, dt)
	t.check(FallDamage.track(st, Vector3(200, 10.0, 0), false, false, 0.0, dt) < 0.0,
		"a jump of the position far beyond the speed (a respawn, a load) forgets the fall")
	st.clear()
	FallDamage.track(st, Vector3(0, 300.0, 0), true, false, 0.0, dt)
	var y := 300.0
	var vy := 0.0
	var landed := -1.0
	while landed < 0.0 and y > 0.0:   # a long fall down a tall cliff, frame by frame
		vy += 16.0 * dt
		y = maxf(y - vy * dt, 0.0)
		landed = FallDamage.track(st, Vector3(0, y, 0), y > 0.0, false, vy, dt)
	t.check(absf(landed - 300.0) < 0.01, "a 300 m fall, falling fast frame by frame, is still one fall (%.1f m)" % landed)


## Running and jumping down a slope: a staircase of half-block steps in the
## sky, the player's own movement (VoxelMover, walk and sprint speeds, the
## jump) frame by frame. Before 2026-12-24 a fall counted everything lost
## since the top, so sprinting down a 45 degree hill read as a 5 to 6 m fall
## (a sprain every time) and walking down it as 2.5 m.
static func _slopes(t, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var mover := VoxelMover.new(w, null)
	var base := Vector3i(site.x + 6, site.y + 50, site.z + 6)
	var g := BlockRegistry.state_of("granite")
	var top0 := base.y * 2 + 48
	for i in 48:   # 24 m long, 0.5 m down every 0.5 m (45 degrees), 3 m wide
		for zc in 6:
			for y in range(base.y * 2, top0 + 1):
				w.set_micro(base.x * 2 + i, y, base.z * 2 + zc, g if y < top0 - i else VoxelDefs.AIR)
	var start := Vector3(base.x + 0.3, top0 * 0.5, base.z + 1.5)
	t.check(FallDamage.ground_gap(w, start + Vector3(0, 1.5, 0), 0.3, 24.0) == 1.5 and FallDamage.ground_gap(w, start, 0.3, 24.0) == 0.0,
		"the ground under the feet is found (1.5 m below, and standing on it)")
	t.check(FallDamage.ground_gap(w, Vector3(base.x - 30, base.y + 60, base.z), 0.3, 10.0) == INF, "nothing within the look reads as no ground near, never cutting a long fall short")
	var walk := _run_down(w, mover, start, 4.3, false)
	var sprint := _run_down(w, mover, start, 6.8, false)
	var hop := _run_down(w, mover, start, 6.8, true)
	t.check(walk.x < 1.5 and sprint.x < FallDamage.report_min_m() and sprint.y > 4.0,
		"walking (%.1f m) and sprinting (%.1f m, %.1f m lost in the air) down a 45 degree slope are no fall" % [walk.x, sprint.x, sprint.y])
	t.check(hop.x < hop.y * 0.6, "jumping as you sprint down it counts the hop over the ground (%.1f m), not the hillside passed over (%.1f m)" % [hop.x, hop.y])
	# Open air beside it: the whole height counts.
	var cliff := Vector3(base.x - 0.6, top0 * 0.5 + 6.0, base.z + 1.5)
	var st := {}
	var p := cliff
	var vy := 0.0
	var landed := -1.0
	var guard := 0
	while landed < 0.0 and guard < 600:
		guard += 1
		vy -= 16.0 / 60.0
		var r := mover.move(p, Vector3(0, vy / 60.0, 0), false)
		p = r["pos"]
		var air := not bool(r["on_floor"])
		landed = FallDamage.track(st, p, air, false, absf(vy), 1.0 / 60.0, FallDamage.ground_gap(w, p, 0.3, 24.0) if air else INF)
	t.check(landed > 15.0, "falling past its edge to the land far below counts the whole drop (%.1f m)" % landed)
	for i in 48:
		for zc in 6:
			for y in range(base.y * 2, top0 + 1):
				w.set_micro(base.x * 2 + i, y, base.z * 2 + zc, VoxelDefs.AIR)


## Moves like the player on land (Player._physics_process_step) down the
## slope along +x for 3 s; returns the biggest fall reported (x) and the
## most height lost in one time in the air (y).
static func _run_down(w: VoxelWorld, mover: VoxelMover, start: Vector3, speed: float, jump: bool) -> Vector2:
	var dt := 1.0 / 60.0
	var pos := start
	var vel := Vector3.ZERO
	var on_floor := true
	var st := {}
	var st_lost := {}
	var worst := 0.0
	var lost := 0.0
	for f in 180:
		var accel := 12.0 if on_floor else 3.0
		vel.x = lerpf(vel.x, speed, clampf(accel * dt, 0.0, 1.0))
		vel.y -= 16.0 * dt
		if jump and on_floor and f % 40 == 20:
			vel.y = 6.2
		var r := mover.move(pos, vel * dt, on_floor)
		pos = r["pos"]
		on_floor = r["on_floor"]
		if on_floor and vel.y < 0.0:
			vel.y = 0.0
		var gap := FallDamage.ground_gap(w, pos, mover.half_width, FallDamage.gap_look_m()) if not on_floor else INF
		worst = maxf(worst, FallDamage.track(st, pos, not on_floor, false, vel.length(), dt, gap))
		lost = maxf(lost, FallDamage.track(st_lost, pos, not on_floor, false, vel.length(), dt))
	return Vector2(worst, lost)


static func _water_column(t, site: Vector3i) -> void:
	var w: VoxelWorld = t.world
	var x := site.x * 2 + 1
	var z := site.z * 2 + 1
	var y0 := (site.y + 40) * 2
	for i in 4:   # 2 m of water hanging in the air, high above the site
		w.set_micro(x, y0 + i, z, VoxelDefs.WATER)
	var feet := Vector3((x + 0.5) * 0.5, (y0 + 3) * 0.5 + 0.2, (z + 0.5) * 0.5)
	var d := FallDamage.water_below(w, feet)
	var on_top := FallDamage.water_below(w, Vector3(feet.x, (y0 + 4) * 0.5, feet.z))
	t.check(absf(d - 2.0) < 0.01 and absf(on_top - 2.0) < 0.01, "the water under a landing is the whole column (%.1f m, %.1f m at its surface)" % [d, on_top])
	t.check(FallDamage.water_below(w, feet + Vector3(2.0, 0, 0)) == 0.0, "dry air beside it has none")
	for i in 4:
		w.set_micro(x, y0 + i, z, VoxelDefs.AIR)


## Test actual collision landings rather than assuming the block at the
## player's feet is the block they hit.
static func _soft_surfaces(t, site: Vector3i) -> void:
	var a: GameAuthority = t.authority
	var w: VoxelWorld = a.world
	var b := site + Vector3i(0, 30, 0)
	var p: Dictionary = a.players[1]
	var saved := p.duplicate(true)
	var frozen := a.survival_frozen
	a.survival_frozen = false
	p["inv"] = Inventory.create()
	var mover := VoxelMover.new(w, null)
	var start := Vector3(b) + Vector3(0.5, 2.0, 0.5)
	var bare := FallDamage.effective_m(6.0, 0.0, 0.0)
	var cfg := FallDamage.cfg()
	for kind in ["leaf_bedding", "thatch_roof", "bough_roof", "bark_roof"]:
		var state := BlockRegistry.state_of(kind)
		w.set_block(b.x, b.y, b.z, state)
		var move := mover.move(start, Vector3(0, -2.5, 0), false)
		var feet: Vector3 = move["pos"]
		p["pos"] = feet
		p["vitals"]["health"] = 100.0
		p["vitals"].erase(FallDamage.SPRAIN)
		var r := a.request_land(1, 6.0, feet)
		var expected := float(cfg["soft_piece_m"]) if kind != "bark_roof" else 0.0
		t.check(bool(move["on_floor"]) and is_equal_approx(float(r["soft_m"]), expected)
			and is_equal_approx(float(r["effective"]), bare - expected),
			"%s softens only an actual landing by %.2f m" % [kind, expected])
		t.check(FallDamage.soft_piece_at(w, feet + Vector3.UP * 0.8).is_empty(), "the piece below the feet does not soften a fall from above")
		t.check(FallDamage.soft_piece_at(w, feet + Vector3.RIGHT).is_empty(), "a piece beside the feet does not soften a fall")
	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	t.check(FallDamage.effective_m(40.0, 0.0, 2.0, 0.5) == FallDamage.effective_m(40.0, 0.0, 2.0), "water and soft surfaces do not stack")
	t.check(FallDamage.sprain_for(FallDamage.effective_m(5.2, 0.0, 0.0, 0.5)) == 0.0, "softening can prevent a borderline sprain")
	p.clear()
	p.merge(saved)
	a.survival_frozen = frozen


static func _landing(t, site: Vector3i) -> void:
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var v: Dictionary = p["vitals"]
	var saved_pos: Vector3 = p["pos"]
	var saved_frozen := a.survival_frozen
	a.survival_frozen = false
	var ground := Vector3(site.x + 0.5, a.world.ground_height_at(site.x + 0.5, site.z + 0.5, site.y + 4.0), site.z + 0.5)
	p["pos"] = ground
	v["health"] = 100.0
	v.erase(FallDamage.SPRAIN)
	var msgs: Array = []
	var on_msg := func(pid: int, text: String) -> void:
		if pid == 1:
			msgs.append(text)
	a.feedback.connect(on_msg)
	var low := a.request_land(1, 2.5, ground)
	t.check(bool(low["ok"]) and Survival.health(v) == 100.0 and msgs.is_empty(), "a 2.5 m drop costs nothing and says nothing")
	var r := a.request_land(1, 6.0, ground)
	var lost := 100.0 - Survival.health(v)
	t.check(bool(r["ok"]) and lost > 15.0 and lost < 40.0 and absf(lost - float(r["harm"])) < 0.01, "a 6 m fall costs health (%.0f)" % lost)
	t.check(msgs.any(func(m): return str(m).begins_with("Hurt by a fall") and str(m).contains(Units.length(6.0, 1))),
		"the player is told: \"Hurt by a fall of %s\"" % Units.length(6.0, 1))
	v.erase(FallDamage.SPRAIN)
	msgs.clear()
	var high := a.request_land(1, 8.5, ground)
	t.check(bool(high["ok"]) and float(high["sprain_h"]) > 0.0 and FallDamage.sprained(v) and msgs.any(func(m): return str(m).contains("sprained your ankle")),
		"an 8.5 m fall always sprains the ankle, and says so")
	t.check(Survival.speed_mult(v) < 0.9 and not Survival.can_sprint(v), "a sprain slows you (%.2f) and stops sprinting" % Survival.speed_mult(v))
	var badges := HudStatus.badges(v, 20.0, {})
	t.check(badges.any(func(b): return str(b[0]) == "Sprained ankle"), "the HUD shows a Sprained ankle badge")
	var far := a.request_land(1, 6.0, ground + Vector3(50, -40, 0))
	t.check(bool(far["ok"]) and float(far["water"]) == 0.0, "a landing place far from where the player is known to be is ignored")
	a.feedback.disconnect(on_msg)
	v["health"] = 100.0
	v.erase(FallDamage.SPRAIN)
	p["pos"] = saved_pos
	a.survival_frozen = saved_frozen


static func _sprain(t) -> void:
	var v := Survival.respawn_vitals()
	v[FallDamage.SPRAIN] = 30.0
	var bad := Survival.speed_mult(v)
	v[FallDamage.SPRAIN] = 2.0
	var mild := Survival.speed_mult(v)
	t.check(bad < mild and mild < 1.0, "the limp eases as the sprain heals (%.2f with 30 h left, %.2f with 2 h)" % [bad, mild])
	v["eased_h"] = 4.0   # willow bark (Block, question 3291: it does nothing for a sprain)
	t.check(Survival.speed_mult(v) == mild, "willow bark doesn't ease the limp")
	v.erase("eased_h")
	var texts: Array = []
	for i in 3:
		for ev in Survival.step(v, HOUR, {"air_c": 18.0}):
			texts.append(str(ev.get("text", "")))
	t.check(not FallDamage.sprained(v) and Survival.can_sprint(v) and texts.any(func(s): return s.contains("ankle has healed")),
		"time heals it, with a message, and you can sprint again")


static func _lethal(t, site: Vector3i) -> void:
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var saved := p.duplicate(true)
	var saved_frozen := a.survival_frozen
	a.survival_frozen = false
	p["inv"] = Inventory.create()   # nothing to drop
	var ground := Vector3(site.x + 0.5, a.world.ground_height_at(site.x + 0.5, site.z + 0.5, site.y + 4.0), site.z + 0.5)
	p["pos"] = ground
	p["vitals"]["health"] = 100.0
	var died := [""]
	var on_died := func(pid: int, cause: String, _at: Vector3) -> void:
		if pid == 1:
			died[0] = cause
	a.player_died.connect(on_died)
	var r := a.request_land(1, 20.0, ground)
	a.player_died.disconnect(on_died)
	t.check(bool(r.get("died", false)) and died[0] == "fall" and PlayerSurvival.cause_text("fall") == "a fall",
		"a 20 m fall onto the ground kills at once, of a fall")
	t.check(DeathScreen.TIPS.has("fall"), "the death screen has a tip for falls")
	p.clear()
	p.merge(saved)
	a.survival_frozen = saved_frozen
