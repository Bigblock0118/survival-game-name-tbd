extends RefCounted
## Smoke checks for the second code review (asked for by Block, 2026-12-18):
## the shared "what is near" lookups (docs/design/near-checks.md):
## EntityManager.near() reaches any radius, and the Fires helpers every
## system uses to ask about a fire nearby; the save version message. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- near checks: lookups past 8 m, shared fire-near helpers")
	var em := EntityManager.new()
	var p0 := Vector3(4.5, 40.0, 4.5)

	# near() looked only one 8 m bucket out, so anything past about 8 m was
	# missed in some directions (wolves sensed prey at 8-16 m, not 45 m).
	var ids := []
	for d in [3.0, 12.0, 20.0, 31.0]:
		var f := Fires.make_fire(p0 + Vector3(-d, 0, d * 0.2))
		f["stage"] = "fuel"
		ids.append(em.add(f))
	t.check(em.near(p0, 5.0, "fire").size() == 1, "near() with a small radius finds only the close fire")
	t.check(em.near(p0, 25.0, "fire").size() == 3, "near() finds fires 12 and 20 m away within 25 m (%d)" % em.near(p0, 25.0, "fire").size())
	t.check(em.near(p0, 40.0, "fire").size() == 4, "near() reaches 31 m with a 40 m radius")
	var same := true
	for r in [0.5, 4.0, 8.0, 13.0, 21.0, 35.0]:
		var want := []
		for id in ids:
			if (em.get_entity(id)["pos"] as Vector3).distance_to(p0) <= r:
				want.append(id)
		var got := []
		for e in em.near(p0, r, "fire"):
			got.append(int(e["id"]))
		if got != want:
			same = false
	t.check(same, "near() returns exactly the fires within each radius, in id order")
	for id in ids:
		em.remove(id)

	# The shared fire-near helpers keep each stage set apart.
	var fe := Fires.make_fire(p0 + Vector3(1.0, 0, 0))
	fe["stage"] = "embers"
	fe["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	var eid := em.add(fe)
	t.check(not Fires.fire_near(em, p0, 2.0, Fires.LIT).is_empty(), "embers count as a lit fire (animals keep off)")
	t.check(not Fires.fire_near(em, p0, 2.0, Fires.WORKING).is_empty(), "embers count as a fire to work beside")
	t.check(Fires.fire_near(em, p0, 2.0, Fires.FLAMING).is_empty(), "embers aren't open flames")
	t.check(Fires.fire_near(em, p0, 0.5, Fires.LIT).is_empty(), "a fire outside the radius isn't near")
	var warm := Fires.warmth_near(em, p0)
	t.check(warm > 0.0 and is_equal_approx(warm, Fires.warmth_at(fe, p0)), "warmth_near is the fire's own warmth_at (%.2f)" % warm)
	t.check(Fires.light_within(em, p0, 3.0), "glowing embers give light within 3 m")
	fe["stage"] = "out"
	t.check(Fires.fire_near(em, p0, 2.0, Fires.LIT).is_empty() and Fires.warmth_near(em, p0) == 0.0
		and not Fires.light_within(em, p0, 3.0), "a cold pit is no fire at all")
	em.remove(eid)
	em.free()

	# A wolf senses prey at its full sense_m, not only within 8 m.
	var a: GameAuthority = t.authority
	var c := Predators.cfg("wolf")
	var far := float(c.get("sense_m", 45.0)) * 0.8
	var spot := Vector3(-6000.5, 60.0, -6000.5)
	var wolf := Animals.make("wolf", spot)
	var deer := Animals.make("roe_deer", spot + Vector3(far * 0.6, 0, far * 0.8))
	var wid := a.entities.add(wolf)
	var did := a.entities.add(deer)
	var got_prey := Predators.pick_prey(a, a.entities.get_entity(wid), c)
	t.check(int(got_prey.get("id", -1)) == did, "a wolf senses a deer %.0f m away (inside its %.0f m sense)" % [far, float(c.get("sense_m", 45.0))])
	a.entities.remove(did)
	a.entities.remove(wid)

	# A save from another build says which build made it and what to do.
	var old := SaveSystem.version_error(SaveSystem.VERSION - 1)
	var newer := SaveSystem.version_error(SaveSystem.VERSION + 1)
	t.check(old.contains(str(SaveSystem.VERSION - 1)) and old.contains("older") and old.contains("new game"),
		"an older save's message names its version and says to start a new game")
	t.check(newer.contains("newer") and newer.contains("update"), "a newer save's message says to update the game")
	var r := SaveSystem.apply_snapshot({"version": SaveSystem.VERSION - 1}, a.world, a.entities, a, a.clock)
	t.check(not bool(r["ok"]) and str(r["error"]) == old, "loading an older save is refused with that message")

	# surface_block_y reads the block arrays straight: the same answer as
	# walking get_block down the column, on every column near the site.
	var w: VoxelWorld = a.world
	var bad := 0
	var n := 0
	for dz in range(-24, 25, 3):
		for dx in range(-24, 25, 3):
			var x := site.x + dx
			var z := site.z + dz
			var want := 0
			for y in range(w.size_blocks.y - 1, -1, -1):
				var m := w.get_block(x, y, z)
				if m == VoxelDefs.SUBDIV or VoxelDefs.solid(m):
					want = y
					break
			n += 1
			if w.surface_block_y(x, z) != want:
				bad += 1
	t.check(bad == 0, "surface_block_y matches a walk down the column on %d columns (%d differ)" % [n, bad])
	t.check(w.surface_block_y(w.min_blocks.x - 50, 0) == 0, "surface_block_y off the map is 0")

	# An animal's cover from a player is kept between frames, and worked out
	# again once a block changes or either of them moves.
	var sy := w.surface_block_y(site.x, site.z)
	var pp := Vector3(site.x + 0.5, sy + 1.0, site.z + 0.5)
	var was_pos: Vector3 = a.players[1]["pos"]
	a.players[1]["pos"] = pp
	var hy := w.surface_block_y(site.x + 20, site.z)
	var hind := Animals.make("red_deer", Vector3(site.x + 20.5, hy + 1.0, site.z + 0.5))
	var hid := a.entities.add(hind)
	hind = a.entities.get_entity(hid)
	var fresh := AnimalSenses.cover_mult(a, hind["pos"], Animals.size_of(hind).y * 0.85, pp)
	t.check(is_equal_approx(AnimalSenses.cover_kept(a, hind, 1, pp), fresh), "kept cover starts as the line-of-sight answer")
	t.check(is_equal_approx(AnimalSenses.cover_kept(a, hind, 1, pp), fresh), "and stays it while nothing moves")
	var wall := Vector3i(site.x + 10, sy + 1, site.z)
	var keep_walls := []
	for dy in range(0, 3):
		keep_walls.append(w.get_block(wall.x, wall.y + dy, wall.z))
		w.set_block(wall.x, wall.y + dy, wall.z, VoxelDefs.GRANITE)
	var walled := AnimalSenses.cover_kept(a, hind, 1, pp)
	t.check(walled < fresh, "a wall built between them counts at once (%.2f, was %.2f)" % [walled, fresh])
	for dy in range(0, 3):
		w.set_block(wall.x, wall.y + dy, wall.z, int(keep_walls[dy]))
	t.check(is_equal_approx(AnimalSenses.cover_kept(a, hind, 1, pp), fresh), "and taking it down counts too")

	# Animals look for wild fires through a list kept until entities change.
	var n_wild := FireSpread.wild_fires(a).size()
	var wf := Fires.make_fire(hind["pos"] + Vector3(3, 0, 0))
	wf["wild"] = "grass"
	wf["stage"] = "fuel"
	var wfid := a.entities.add(wf)
	t.check(FireSpread.wild_fires(a).size() == n_wild + 1, "a new wild fire joins the list at once")
	var spread_was := a.fire_spread
	t.check(FireSpread.animal_flees(a, hind, Animals.spec("red_deer"), 0.05), "an animal 3 m from a new wild fire runs from it")
	a.entities.remove(wfid)
	t.check(FireSpread.wild_fires(a).size() == n_wild, "a wild fire put out leaves the list at once")
	a.fire_spread = spread_was
	a.entities.remove(hid)
	a.players[1]["pos"] = was_pos
