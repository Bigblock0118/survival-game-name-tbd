extends RefCounted
## Smoke checks for the spear thrust (Thrust; asked for by Block,
## 2026-12-19: "Spears need a melee attack"). Kept in their own file so
## parallel branches don't collide in smoke_test.gd; run from there with
## `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Spear thrust")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the spear thrust tests")

	# Which tools thrust, and how far.
	var all_thrust := true
	for id in ["wooden_spear", "stone_tipped_spear", "leister", "harpoon"]:
		all_thrust = all_thrust and Thrust.can_thrust(id) and Thrust.reach_m(id) > ToolDefs.reach_m() + 0.5
	t.check(all_thrust, "spears, the fish spear and the harpoon thrust, further than the 3.5 m reach")
	t.check(not Thrust.can_thrust("club") and not Thrust.can_thrust("throwing_stick") and not Thrust.can_thrust(ToolDefs.HAND),
		"a club, throwing stick and bare hands don't thrust")
	t.check(ActionMotions.pick("wooden_spear", "swing", "thrust") == "stab", "a thrust plays the stab motion")
	t.check(ReplicaAuthority.FORWARDED.has("request_thrust") and NetSession.ACTIONS.has("request_thrust"),
		"co-op clients can thrust, and others see it")

	t._clear_inv()
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at)
	t._hold("wooden_spear")
	var eye := a._eye(1)

	# A hare 4 m off: past a club's reach, within a spear's.
	var hare := Animals.make("hare", Vector3(site.x + 4.5, site.y + 1, site.z + 0.5))
	var hid := ents.add(hare)
	t.tick(5000)
	var rh := a.request_thrust(1, (Animals.aabb_of(hare).get_center() - eye).normalized())
	var hd := eye.distance_to(rh.get("position", eye))
	t.check(rh.get("hit", false) and hd > ToolDefs.reach_m(), "a thrust hits a hare past the 3.5 m reach (%.2f m)" % hd)
	if ents.get_entity(hid).is_empty():
		if rh.has("carcass"):
			ents.remove(int(rh["carcass"]))
	else:
		ents.remove(hid)

	var deer := Animals.make("red_deer", Vector3(site.x + 4.5, site.y + 1, site.z + 0.5))
	var did := ents.add(deer)
	var aim := Animals.aabb_of(deer).get_center()
	var dir := (aim - eye).normalized()

	# Straight at it, past a club's reach.
	t.tick(5000)
	var hp0 := float(deer["hp"])
	var r := a.request_thrust(1, dir)
	var e2 := ents.get_entity(did)
	t.check(r.get("ok", false) and r.get("hit", false) and str(r.get("action", "")) == "thrust"
		and (e2.is_empty() or float(e2["hp"]) < hp0), "a thrust at a deer hurts it")
	t.check(not a.request_thrust(1, dir).get("ok", false), "a second thrust at once is refused (swing rate)")

	# A little off still catches it; well off misses but still swings.
	var side := Vector3(0, 0, 1)
	if not e2.is_empty():
		t.tick(5000)
		# Its drawn nose, not the corner of a square round it (AimShapes; Kyle, 2026-12-28).
		var nose := Vector3.ZERO
		for p: Array in AimShapes.animal(e2)["parts"]:
			var c := (p[0] as Transform3D).origin + Vector3(0, 0, (p[1] as AABB).size.z * 0.5)
			if c.z > nose.z:
				nose = c
		var near_miss := ((e2["pos"] as Vector3) + nose + side * 0.2 - eye).normalized()
		var rn := a.request_thrust(1, near_miss)
		t.check(rn.get("hit", false), "a thrust 0.2 m beside the deer still catches it")
		e2 = ents.get_entity(did)
	if not e2.is_empty():
		t.tick(5000)
		var box2 := Animals.aabb_of(e2)
		var wide := (box2.get_center() + side * (box2.size.z * 0.5 + 1.0) - eye).normalized()
		var rw := a.request_thrust(1, wide)
		t.check(rw.get("ok", false) and rw.get("missed", false) and not rw.get("hit", false),
			"a thrust a metre wide misses, but still swings")

		# Rock between stops it.
		t.tick(5000)
		var wx := site.x + 2
		var wy := site.y + 1
		var was := a.world.get_block(wx, wy, site.z)
		var was2 := a.world.get_block(wx, wy + 1, site.z)
		a.world.set_block(wx, wy, site.z, VoxelDefs.GRANITE)
		a.world.set_block(wx, wy + 1, site.z, VoxelDefs.GRANITE)
		var dir2 := (Animals.aabb_of(e2).get_center() - eye).normalized()
		t.check(Thrust.find(a.world, ents, eye, dir2, "wooden_spear").is_empty(), "rock between stops a thrust")
		a.world.set_block(wx, wy, site.z, was)
		a.world.set_block(wx, wy + 1, site.z, was2)
		t.check(not Thrust.find(a.world, ents, eye, dir2, "wooden_spear").is_empty(), "with the rock gone it reaches the deer again")

		# Too far: the deer moved out to 7 m.
		e2["pos"] = Vector3(site.x + 7.5, site.y + 1, site.z + 0.5)
		ents.changed(did)
		var dir3 := (Animals.aabb_of(e2).get_center() - eye).normalized()
		t.check(Thrust.find(a.world, ents, eye, dir3, "wooden_spear").is_empty(), "a deer 7 m off is out of a spear's reach")

		# A spear takes both hands.
		t.tick(5000)
		e2["pos"] = Vector3(site.x + 4.5, site.y + 1, site.z + 0.5)
		ents.changed(did)
		var inv := a.inventory(1)
		inv["offhand"][0] = Quality.make_stack("chert_flake")
		var rb := a.request_thrust(1, (Animals.aabb_of(e2).get_center() - eye).normalized())
		t.check(not rb.get("ok", false) and not rb.get("hit", false), "a thrust is refused with the off-hand full")
		inv["offhand"][0] = null
		ents.remove(did)

	# A club doesn't thrust: it strikes along the same line at the usual
	# reach instead (Block, question 912; smoke_strikes checks it in full).
	t._hold("club")
	t.tick(5000)
	var rc := a.request_thrust(1, dir)
	t.check(rc.get("ok", false) and str(rc.get("action", "")) == "blow", "a club doesn't thrust: it strikes along the line instead")
	var leftover := ents.near(at, 8.0, "carcass")
	for c in leftover:
		ents.remove(int(c["id"]))
	t._clear_inv()
