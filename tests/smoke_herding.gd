extends RefCounted
## Smoke checks for herding goats and sheep with drive fences (Block's answer
## to question 421: grown ones can be driven into a pit or a hurdle pen and
## kept; first draft, Herding). Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Herding: drive fences, pits and pens for grown goats and sheep")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the herding tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	a.survival_frozen = true
	t._clear_inv()
	var gy := w.surface_block_y(site.x + 2, site.z + 2) + 1
	var inside := Vector3(site.x + 2.5, gy, site.z + 2.5)
	t._stand(inside + Vector3(0, 0, 9))
	_data(t, a, w, site, gy)
	_pit(t, a, inside)
	_pen(t, a, w, site, inside)
	for e in a.entities.typed("animal"):
		if e["species"] in ["goat", "sheep"]:
			a.entities.remove(int(e["id"]))
	for e in a.entities.typed("trap"):
		a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## The numbers and what a fence does to goats and sheep.
static func _data(t, a: GameAuthority, w: VoxelWorld, site: Vector3i, gy: int) -> void:
	var dc: Dictionary = GameData.animals_cfg("drive_fences")
	t.check((dc["turns"] as Array).has("goat") and (dc["turns"] as Array).has("sheep"), "drive fences turn goats and sheep (data)")
	var fst := BlockRegistry.state_of("drive_fence")
	var fb := Vector3i(site.x + 12, gy, site.z + 12)
	w.set_block(fb.x, fb.y, fb.z, fst)
	var onto := Vector3(fb.x + 0.5, fb.y, fb.z + 0.5)
	t.check(Animals.fenced_off(a, "goat", onto) and Animals.fenced_off(a, "sheep", onto) and not Animals.fenced_off(a, "hare", onto),
		"a goat or sheep won't step into a drive fence, a hare slips through")
	w.set_block(fb.x, fb.y, fb.z, VoxelDefs.AIR)
	var base: Dictionary = Traps.kind_cfg("pit_cover")["catch"]
	t.check(base.has("goat") and base.has("sheep"), "a pit can catch goats and sheep")
	var plain := Traps.driven_catch(base, 0)
	var one := Traps.driven_catch(base, 1)
	var funnel := Traps.driven_catch(base, 2)
	t.check(not plain.has("goat") and not plain.has("sheep") and not one.has("goat") and plain.has("red_deer") and plain.has("hare"),
		"without two fence arms a pit never takes a goat or sheep, and still takes deer")
	t.check(t._approx(float(funnel["goat"]), float(base["goat"]) * float(dc["pit_mult"]), 0.0001) and funnel.has("sheep"),
		"with two arms meeting at it a pit takes goats and sheep")
	t.check(Herding.herded("goat") and Herding.herded("sheep") and not Herding.herded("red_deer"), "goats and sheep are the herded kinds")


## A goat caught in a driven pit is hauled out alive as a kept animal.
static func _pit(t, a: GameAuthority, at: Vector3) -> void:
	var tp := {"type": "trap", "kind": "pit_cover", "pos": at + Vector3(6, 0, 0), "stack": Quality.make_stack("pit_cover"),
		"catch": "goat", "caught_h": a.clock.hours, "rolled_h": a.clock.hours}
	var id := a.entities.add(tp)
	t.check(Traps.describe(a.entities.get_entity(id)).contains("alive"), "a pit holding a goat says it is alive")
	t._stand(at + Vector3(6, 0, 2))
	var r := a.request_interact(1, {"kind": "entity", "id": id})
	t.check(bool(r.get("ok", false)) and r.get("action", "") == "haul_out", "E on a pit holding a goat hauls it out (%s)" % r.get("reason", ""))
	var g := a.entities.get_entity(int(r.get("id", -1)))
	t.check(not g.is_empty() and Husbandry.is_kept(g) and int(g["owner"]) == 1 and g["species"] == "goat", "the hauled goat is a kept animal of the player")
	t.check(str(a.entities.get_entity(id).get("catch", "x")) == "", "the pit is empty and set again")
	a.entities.remove(int(r.get("id", -1)))
	a.entities.remove(id)
	# A deer is still butchered as a carcass, not hauled out.
	var dp := {"type": "trap", "kind": "pit_cover", "pos": at + Vector3(6, 0, 0), "stack": Quality.make_stack("pit_cover"),
		"catch": "red_deer", "caught_h": a.clock.hours, "rolled_h": a.clock.hours}
	var did := a.entities.add(dp)
	var r2 := a.request_interact(1, {"kind": "entity", "id": did})
	t.check(r2.get("action", "") == "take_catch", "a deer in a pit still comes out as a carcass")
	for c in r2.get("carcasses", []):
		a.entities.remove(int(c))
	a.entities.remove(did)


## A wild goat or sheep shut in a closed pen becomes a kept animal.
static func _pen(t, a: GameAuthority, w: VoxelWorld, site: Vector3i, inside: Vector3) -> void:
	var hs := BlockRegistry.state_of("pen_hurdle", {"facing": "north"})
	var old := {}
	var gap := Vector3i(-1, -1, -1)
	for z in range(-1, 7):
		for x in range(-1, 7):
			if x >= 0 and x <= 5 and z >= 0 and z <= 5:
				continue
			var bx := site.x + x
			var bz := site.z + z
			var by := w.surface_block_y(bx, bz) + 1
			if w.is_half_block(bx, by - 1, bz):
				old[Vector3i(bx, by - 1, bz)] = w.get_block_raw(bx, by - 1, bz)
				w.set_block(bx, by - 1, bz, w.ground_block(bx, by - 1, bz))
			old[Vector3i(bx, by, bz)] = w.get_block_raw(bx, by, bz)
			if x == 6 and z == 2:
				gap = Vector3i(bx, by, bz)   # the gate: left open first
				continue
			w.set_block(bx, by, bz, hs)
	t._stand(inside + Vector3(0, 0, 8))
	var goat := Animals.make("goat", inside)
	var gid := a.entities.add(goat)
	goat = a.entities.get_entity(gid)
	var sheep := Animals.make("sheep", inside + Vector3(1, 0, 1))
	var sid := a.entities.add(sheep)
	sheep = a.entities.get_entity(sid)
	var kid := Animals.make("goat", inside + Vector3(-1, 0, 1))
	kid["young"] = true
	var kid_id := a.entities.add(kid)
	kid = a.entities.get_entity(kid_id)
	t.check(not bool(Husbandry.pen_of(a, inside)["closed"]), "a ring of hurdles with the gate open isn't a closed pen")
	for i in 12:
		Animals.step(a, goat, 0.5)
	t.check(not Husbandry.is_kept(goat), "a goat in a pen with the gate open is still wild")
	w.set_block(gap.x, gap.y, gap.z, hs)
	t.check(bool(Husbandry.pen_of(a, inside)["closed"]), "shutting the gate closes the pen")
	for i in 12:
		Animals.step(a, goat, 0.5)
	t.check(Husbandry.is_kept(goat) and int(goat["owner"]) == 1, "a wild goat shut in a closed pen becomes the player's kept animal")
	for i in 12:
		Animals.step(a, sheep, 0.5)
	t.check(Husbandry.is_kept(sheep), "so does a sheep shut in with it")
	for i in 12:
		Animals.step(a, kid, 0.5)
	t.check(not Husbandry.is_kept(kid), "a young one isn't driven in (it is grabbed by hand)")
	t.check(float(goat["fed"]) > 0.0 and float(goat["health"]) > 0.0 and goat["state"] != "flee",
		"the penned goat starts fed, healthy and calm")
	# A kept animal keeps its pen needs: it doesn't run off while the pen is shut.
	t.check(bool(Husbandry.pen_of(a, goat["pos"])["closed"]), "and it stands in a closed pen")
	# Out of reach of every player nothing is kept.
	a.entities.remove(gid)
	a.entities.remove(sid)
	var far_goat := Animals.make("goat", inside)
	var fid := a.entities.add(far_goat)
	far_goat = a.entities.get_entity(fid)
	t._stand(inside + Vector3(0, 0, 120))
	for i in 12:
		Animals.step(a, far_goat, 0.5)
	t.check(not Husbandry.is_kept(far_goat), "with no player near, a goat in a pen isn't claimed by anyone")
	# A hollow with no fences round it isn't a pen.
	w.set_block(gap.x, gap.y, gap.z, VoxelDefs.AIR)
	a.entities.remove(fid)
	a.entities.remove(kid_id)
	for b in old:
		var bb: Vector3i = b
		w.set_block(bb.x, bb.y, bb.z, int(old[b]))
	t._stand(inside)
	var loose := Animals.make("goat", inside)
	var lid := a.entities.add(loose)
	loose = a.entities.get_entity(lid)
	for i in 12:
		Animals.step(a, loose, 0.5)
	t.check(not Husbandry.is_kept(loose), "a goat on open ground with no fence round it stays wild")
	a.entities.remove(lid)
