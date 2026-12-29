extends RefCounted
## Smoke checks for Block's 2026-12-20 answers on strikes and howls: every
## strike goes along the look line with the thrust's aim slack and swings at
## the air (question 912), a thrust at a sprint hits harder and takes longer
## to recover from (question 911), and far-off wolf howls are rarer and only
## early in the night (question 794). Kept in their own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Strikes along the look line, sprint thrusts, far-off howls")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the strike tests")
	_line_strikes(t, site)
	_sprint_thrust(t, site)
	_far_howls(t)


## Question 912: a club, throwing stick or bare hands strike along the line.
static func _line_strikes(t, site: Vector3i) -> void:
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(Thrust.can_strike_line("club") and Thrust.can_strike_line("throwing_stick") and Thrust.can_strike_line(ToolDefs.HAND)
		and Thrust.can_strike_line("wooden_spear"), "every strike goes along the look line: club, throwing stick, bare hands and spear")
	t.check(t._approx(Thrust.reach_m("club"), ToolDefs.reach_m()) and t._approx(Thrust.reach_m(ToolDefs.HAND), ToolDefs.reach_m()),
		"a club or bare hands still reach the usual %.1f m" % ToolDefs.reach_m())

	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	for o in ents.near(at, 12.0, "animal"):   # only the test's own animals on the line
		ents.remove(int(o["id"]))
	t._stand(at)
	AnimalSenses.set_speed(a, 1, 0.0)
	t._hold("club")
	var eye := a._eye(1)
	var deer := Animals.make("red_deer", Vector3(site.x + 2.5, site.y + 1, site.z + 0.5))
	var did := ents.add(deer)

	# Straight at it.
	t.tick(5000)
	var hp0 := float(deer["hp"])
	var r := a.request_thrust(1, (Animals.aabb_of(deer).get_center() - eye).normalized())
	t.check(r.get("ok", false) and r.get("hit", false) and str(r.get("action", "")) == "blow" and float(deer["hp"]) < hp0,
		"a club blow along the look line hurts the deer (action \"blow\", not a thrust)")
	t.check(not a.request_thrust(1, (Animals.aabb_of(deer).get_center() - eye).normalized()).get("ok", false),
		"a second blow at once is refused (swing rate)")

	# A little off still lands, as with the thrust.
	t.tick(5000)
	var box := Animals.aabb_of(deer)
	var near_miss := (Vector3(box.get_center().x, box.get_center().y, box.end.z + 0.2) - eye).normalized()
	var hp1 := float(deer["hp"])
	var rn := a.request_thrust(1, near_miss)
	t.check(rn.get("hit", false) and float(deer["hp"]) < hp1, "a club blow 0.2 m beside the deer still catches it (the same aim slack)")

	# A kept animal gets no aim slack (question 1010): a near miss swings at
	# the air, the crosshair on it still hits.
	deer["kept"] = true
	t.tick(5000)
	var hp1k := float(deer["hp"])
	var kbox := Animals.aabb_of(deer)
	var kmiss := (Vector3(kbox.position.x, kbox.get_center().y, kbox.end.z + 0.2) - eye).normalized()   # clear of the box by 0.2 m everywhere
	var rk := a.request_thrust(1, kmiss)
	t.check(rk.get("ok", false) and rk.get("missed", false) and not rk.get("hit", false) and is_equal_approx(float(deer["hp"]), hp1k),
		"a club blow 0.2 m beside a kept animal swings at the air (no aim slack for kept animals)")
	t.tick(5000)
	# At its body as drawn: the middle of its old box is the air between its legs.
	var body: Array = []
	for part: Array in AimShapes.animal(deer)["parts"]:
		if body.is_empty() or (part[1] as AABB).get_volume() > (body[1] as AABB).get_volume():
			body = part
	var trunk: Vector3 = AimShapes.animal_xf(deer) * ((body[0] as Transform3D).origin * Husbandry.scale_of(deer))
	var rk2 := a.request_thrust(1, (trunk - eye).normalized())
	t.check(rk2.get("hit", false) and float(deer["hp"]) < hp1k, "but the look line on a kept animal still hits it")
	deer["kept"] = false

	# Well off: a swing at the air, which still takes the swing's time.
	t.tick(5000)
	var wide := Vector3(0.3, 0.0, 1.0).normalized()   # well to the deer's side
	var rw := a.request_thrust(1, wide)
	t.check(rw.get("ok", false) and rw.get("missed", false) and not rw.get("hit", false) and str(rw.get("action", "")) == "blow",
		"a club blow well wide of the deer swings at the air")
	t.check(not a.request_thrust(1, wide).get("ok", false), "and that swing takes its time too")
	ents.remove(did)

	# Out of a club's reach: its near side 4.5 m off.
	var far := Animals.make("red_deer", Vector3(site.x + 0.5, site.y + 1, site.z + 0.5))
	far["pos"] = Vector3(site.x + 5.0 + Animals.aabb_of(far).size.x * 0.5, site.y + 1, site.z + 0.5)
	var fid := ents.add(far)
	t.tick(5000)
	var fdir := (Animals.aabb_of(far).get_center() - eye).normalized()
	var rf := a.request_thrust(1, fdir)
	t.check(rf.get("ok", false) and rf.get("missed", false), "a deer 4.5 m off is past a club's reach: the blow swings at the air")

	# The throwing stick and bare hands, at the air and at an animal.
	for tool in ["throwing_stick", ToolDefs.HAND]:
		t._hold(tool)
		t.tick(5000)
		var ra := a.request_thrust(1, Vector3(0, 1, 0))
		t.check(ra.get("ok", false) and ra.get("missed", false) and str(ra.get("action", "")) == "blow",
			"%s swing at the air" % ("bare hands" if tool == ToolDefs.HAND else "a throwing stick"))
	far["pos"] = Vector3(site.x + 2.5, site.y + 1, site.z + 0.5)
	ents.changed(fid)
	t.tick(5000)
	var hp2 := float(far["hp"])
	var rh := a.request_thrust(1, (Animals.aabb_of(far).get_center() - eye).normalized())
	t.check(rh.get("hit", false) and float(far["hp"]) < hp2, "bare hands strike an animal on the line")
	ents.remove(fid)
	for c in ents.near(at, 8.0, "carcass"):
		ents.remove(int(c["id"]))
	t._clear_inv()


## Question 911: a thrust at a sprint hits harder and takes longer to recover from.
static func _sprint_thrust(t, site: Vector3i) -> void:
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	var sc := Thrust.sprint_cfg()
	t.check(not sc.is_empty() and t._approx(float(sc["damage_mult"]), 1.3) and float(sc["recover_mult"]) > 1.0
		and float(sc["min_mps"]) > 4.3 * 1.1 and float(sc["min_mps"]) < 6.8 * 0.85,
		"a sprint thrust hits about 1.3 times as hard and recovers slower; walking pace never counts as a sprint")

	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at)
	t._hold("wooden_spear")
	var eye := a._eye(1)
	var swing := Hunting.swing_seconds("wooden_spear", 50.0)

	# Standing: the usual damage, the usual wait.
	AnimalSenses.set_speed(a, 1, 0.0)
	var d1 := Animals.make("red_deer", Vector3(site.x + 4.5, site.y + 1, site.z + 0.5))
	var id1 := ents.add(d1)
	t.tick(5000)
	var hp_a := float(d1["hp"])
	var r1 := a.request_thrust(1, (Animals.aabb_of(d1).get_center() - eye).normalized())
	var dmg_stand := hp_a - float(d1["hp"])
	t.check(r1.get("hit", false) and not r1.get("sprint", false) and t._approx(float(r1.get("recover_s", 0.0)), swing),
		"a thrust standing still recovers in the swing's time (%.2f s)" % swing)
	t.tick(int(swing * 1000.0) + 50)
	var r1b := a.request_thrust(1, Vector3(0, 1, 0))
	t.check(r1b.get("ok", false), "and the next blow comes after that")
	ents.remove(id1)

	# Sprinting: harder, and a longer wait.
	var d2 := Animals.make("red_deer", Vector3(site.x + 4.5, site.y + 1, site.z + 0.5))
	var id2 := ents.add(d2)
	t.tick(5000)
	AnimalSenses.set_speed(a, 1, 6.8)
	t.check(Thrust.sprinting(a, 1, "wooden_spear") and not Thrust.sprinting(a, 1, "club"),
		"at a sprint, a spear thrust counts as a sprint thrust; a club blow doesn't")
	var hp_b := float(d2["hp"])
	var r2 := a.request_thrust(1, (Animals.aabb_of(d2).get_center() - eye).normalized())
	var dmg_sprint := hp_b - float(d2["hp"])
	t.check(r2.get("hit", false) and r2.get("sprint", false) and dmg_stand > 0.0
		and t._approx(dmg_sprint / dmg_stand, float(sc["damage_mult"])),
		"a sprinting thrust does %.2f times the damage (%.1f vs %.1f)" % [dmg_sprint / maxf(dmg_stand, 0.001), dmg_sprint, dmg_stand])
	var rec := float(r2.get("recover_s", 0.0))
	t.check(t._approx(rec, swing * float(sc["recover_mult"])), "and takes %.2f s to recover from, not %.2f" % [rec, swing])
	t.tick(int(swing * 1000.0) + 50)
	t.check(str(a.request_thrust(1, Vector3(0, 1, 0)).get("reason", "")) == "rate", "a blow in the usual swing time after it is still refused")
	t.tick(int((rec - swing) * 1000.0) + 50)
	t.check(a.request_thrust(1, Vector3(0, 1, 0)).get("ok", false), "once recovered, the next blow goes")
	AnimalSenses.set_speed(a, 1, 0.0)
	ents.remove(id2)
	for c in ents.near(at, 8.0, "carcass"):
		ents.remove(int(c["id"]))
	t._clear_inv()


## Question 794: far-off howls are rarer and only in the night's first hours.
static func _far_howls(t) -> void:
	var far: Dictionary = AnimalSounds.cfg().get("far_howl", {})
	var first := float(far.get("first_hours", 0.0))
	t.check(float(far.get("per_min", 1.0)) < 0.4 and first > 0.0 and first < 8.0,
		"far-off howls are rarer than the first draft's 0.4 a minute (%.2f), and only in the night's first %.0f hours" % [float(far.get("per_min", 0.0)), first])
	var dt := 60.0 / float(far["per_min"])   # a check this long always rolls a howl
	t.check(AnimalSounds.far_howl(true, false, true, dt, 0.5, 0.5) != "", "an hour into a wolf night, a far-off howl can sound")
	t.check(AnimalSounds.far_howl(true, false, true, dt, 0.5, first + 0.5) == "", "later in the night, none")
	# The node, on a real wolf night late in the night.
	var a: GameAuthority = t.authority
	var spec := Animals.spec("wolf")
	var was_hours: float = a.clock.hours
	var night := -1
	for n in range(int(spec.get("first_day", 1)), 60):
		if WorldGenerator.hash3(n, 0, 0, Animals.SALT_NIGHT) < float(spec["night_chance"]):
			night = n
			break
	GameSettings.apply_audio()
	var node := AnimalSounds.new()
	t.root.add_child(node)
	node.setup(a, 1)
	var ear: Vector3 = a.players[1]["pos"]
	for w in a.entities.within_xz(ear, 200.0, ["animal"]):
		if str(w["species"]) == "wolf":
			a.entities.remove(int(w["id"]))
	var cap := str(far["caption"])
	a.clock.hours = float(spec["night_from"]) + 24.0 * night + first + 1.0
	t.check(night >= 0 and Animals.night_on(a, "wolf"), "found a wolf night for the test (night %d)" % (night + 1))
	node._far_howl(far, "wolf", ear, false, dt * 2.0)
	t.check(not node.captions().has(cap), "the node plays no far-off howl %.0f hours into the night" % (first + 1.0))
	a.clock.hours = float(spec["night_from"]) + 24.0 * night + 0.5
	node._far_howl(far, "wolf", ear, false, dt * 2.0)
	t.check(node.captions().has(cap), "but does half an hour in")
	a.clock.hours = was_hours
	node.queue_free()
