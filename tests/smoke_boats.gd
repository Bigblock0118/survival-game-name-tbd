extends RefCounted
## Smoke checks for the log raft and the hide boat (Rafts, HideBoats, Canoes;
## Kyle, 2026-12-24: a log raft first, then a hide boat that carries more and
## handles rougher water): lashing logs into a raft (refusals, start, join,
## unready until four), the hide boat's recipe, setting it down and taking it
## up, seats for a crew (the steerer at the stern, the crew in front, a full
## boat refused), crew paddling adding speed, the steering passing on,
## storm waves washing over a raft, how hard a wave must roll each boat,
## soaking and greasing a hide boat, the models and co-op forwarding. Builds
## its own pond (smoke_canoes' _dig_pond) in the flat site and puts the
## ground back after. Own file; run from smoke_test.gd with `t` = the smoke test.

const CANOE_TESTS := "res://tests/smoke_canoes.gd"


static func run(t, site: Vector3i) -> void:
	print("-- rafts and hide boats (Kyle, 2026-12-24)")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the boat tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	var ground := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(ground + Vector3(0, 0, -1.2))
	var dug: Dictionary = load(CANOE_TESTS)._dig_pond(a, site)
	var rid := _raft(t, a, ents, site)
	if rid >= 0:
		_crew(t, a, ents, rid, site)
		ents.remove(rid)
	_hide_boat(t, a, ents, site)
	for k in dug:
		a.world.set_block(k.x, k.y, k.z, int(dug[k]))
	for pid in [2, 3]:
		if a.players.has(pid):
			NetSync.leave_player(a, pid)
	a.players[1].erase("boat")
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _data(t) -> void:
	for it in [Rafts.ITEM, HideBoats.ITEM]:
		t.check(GameData.has_item(it) and Canoes.is_canoe_item(it), "%s is a boat item" % it)
	t.check(not Storage.is_placeable(Rafts.ITEM) and Storage.is_placeable(HideBoats.ITEM), "a raft is never set down from the hand, a hide boat is")
	var raft := {"type": "storage", "item": {"item": Rafts.ITEM}, "logs": 4}
	var hide := {"type": "storage", "item": {"item": HideBoats.ITEM}}
	var canoe := {"type": "storage", "item": {"item": Canoes.ITEM}}
	t.check(Canoes.seats(raft) == 2 and Canoes.seats(hide) == 3 and Canoes.seats(canoe) == 1, "a raft carries two, a hide boat three, a canoe one")
	t.check(Canoes.max_load_kg(raft) > Canoes.max_load_kg(hide) and Canoes.max_load_kg(hide) > Canoes.max_load_kg(canoe), "a raft carries the biggest load, then a hide boat, then a canoe")
	t.check(float(Canoes.cfg(raft)["paddle_mps"]) < float(Canoes.cfg(canoe)["paddle_mps"]) and float(Canoes.cfg(hide)["paddle_mps"]) >= float(Canoes.cfg(canoe)["paddle_mps"]),
		"a raft is slower than a canoe; a hide boat as fast or faster")
	t.check(float(Canoes.cfg(raft)["tip_slope"]) == 0.0 and float(Canoes.cfg(hide)["tip_slope"]) > float(Canoes.cfg(canoe)["tip_slope"]) * 1.5,
		"a raft never rolls over; a hide boat takes a much steeper wave than a canoe")
	var five := raft.duplicate()
	five["logs"] = 6
	t.check(Canoes.max_load_kg(five) > Canoes.max_load_kg(raft), "more logs carry a bigger load")
	var r: Dictionary = GameData.recipes().get("hide_boat", {})
	t.check(str(r.get("input", "")) == "pole" and str(r.get("output", "")) == HideBoats.ITEM and str(r.get("kind", "")) == "steps", "a hide boat is worked in steps from a pole")
	var needs := Crafting.stages(r)
	var uses := {}
	for sg in needs:
		for k in sg.get("uses", {}):
			uses[k] = true
	t.check(uses.has("withies") and uses.has("cordage") and uses.has("red_deer_rawhide") and uses.has("animal_fat"), "it takes willow rods, cordage, rawhide and fat")
	t.check(RaftMeshes.build(5, 2.5, 0.15, Color(0.5, 0.4, 0.3)) != null and HideBoatMeshes.build(4.5, 1.3, Color(0.7, 0.6, 0.4)) != null, "both have voxel models")
	t.check(ReplicaAuthority.FORWARDED.has("request_paddle"), "co-op forwards the crew's paddling to the host")


static func _log(ents: EntityManager, at: Vector3, length: float, radius: float) -> int:
	return ents.add({"type": "log", "species": "pine", "condition": "green", "pos": at + Vector3(0, radius, 0),
		"dir": Vector3(1, 0, 0), "length": length, "radius": radius}, true)


## Four logs lashed into a raft on the pond's bank; then it is floated.
static func _raft(t, a: GameAuthority, ents: EntityManager, site: Vector3i) -> int:
	var bank := Vector3(site.x + 1.0, site.y + 1, site.z - 1.0)
	t._stand(bank + Vector3(0, 0, -1.0))
	a.give_stack(1, Quality.make_stack("rope", 8))
	t._select("rope")
	var long := _log(ents, bank, 5.0, 0.15)
	var r := a.request_place(1, "", {"kind": "entity", "id": long})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("length"), "a log too long for a raft is refused (%s)" % str(r.get("reason", "")))
	ents.remove(long)
	var first := _log(ents, bank, 2.5, 0.15)
	r = a.request_place(1, "", {"kind": "entity", "id": first})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("pole"), "starting a raft needs two poles")
	for i in 2:
		a.give_stack(1, Quality.make_stack("pole"))
	t._select("rope")
	r = a.request_place(1, "", {"kind": "entity", "id": first})
	var rid := int(r.get("id", -1))
	var e := ents.get_entity(rid)
	t.check(r.get("ok", false) and Rafts.is_raft(e) and int(e["logs"]) == 1 and ents.get_entity(first).is_empty() and t._have("pole") == 0 and t._have("rope") == 7,
		"rope and two poles start a raft on the first log, using it up")
	if e.is_empty():
		return -1
	Storage.open(a, 1, rid, e)
	r = a.request_board(1, true)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("logs"), "a raft of one log carries no one")
	Storage.close(a, 1)
	for i in 3:
		var lid := _log(ents, bank + Vector3(0, 0, 0.3 * (i + 1)), 2.75, 0.15)
		r = a.request_place(1, "", {"kind": "entity", "id": lid})
	t.check(int(e["logs"]) == 4 and t._have("rope") == 4 and Rafts.unready(e) == "", "three more logs beside it, a rope each, make a raft of four")
	t.check(Canoes.describe(a, e).contains("long"), "its target line says how long it is")
	return rid


## Two aboard a raft: the steerer at the stern, the crew in front paddling.
static func _crew(t, a: GameAuthority, ents: EntityManager, rid: int, site: Vector3i) -> void:
	var e := ents.get_entity(rid)
	var surf := float(site.y + 1)
	e["pos"] = Vector3(site.x + 4.0, surf - 1.0, site.z + 1.0)
	e["yaw"] = PI * 0.5
	Canoes.settle(a, e)
	t.check(Canoes.afloat(a.world, e), "the raft floats in the pond")
	t._stand(e["pos"])
	Storage.open(a, 1, rid, e)
	var r := a.request_board(1, true)
	t.check(r.get("ok", false) and Canoes.steers(e, 1) and Canoes.seat_of(e, 1) == 0, "the first aboard steers")
	var stern := Canoes.seat_pos(e, 1)
	t.check((stern - (e["pos"] as Vector3)).x < -0.3, "the steerer sits at the stern (the bow faces east)")
	a.add_player(2, e["pos"])
	a.players[2]["name"] = "Crew"
	Storage.open(a, 2, rid, e)
	r = a.request_board(2, true)
	t.check(r.get("ok", false) and Canoes.seat_of(e, 2) == 1 and Canoes.riding(a, 2) == e and not Canoes.steers(e, 2), "a second player sits in front as crew")
	t.check((Canoes.seat_pos(e, 2) - (e["pos"] as Vector3)).x > 0.3, "the crew sit toward the bow")
	a.add_player(3, e["pos"])
	a.players[3]["name"] = "Third"
	Storage.open(a, 3, rid, e)
	r = a.request_board(3, true)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("seat"), "a third is refused: a raft carries two")
	Storage.close(a, 3)
	t.check(not a.request_steer(2, 1.0).get("ok", true), "the crew can't steer")
	var alone := Canoes.crew_mult(e)
	a.request_paddle(2, true)
	t.check(Canoes.crew_mult(e) > alone + 0.3, "the crew paddling makes it go faster (%.2f to %.2f)" % [alone, Canoes.crew_mult(e)])
	a.request_paddle(2, false)
	t.check(is_equal_approx(Canoes.crew_mult(e), alone), "and stops when they stop")
	# The crew's position follows the boat, not their own steps.
	var before: Vector3 = e["pos"]
	a.update_player_position(2, Canoes.seat_pos(e, 2) + Vector3(0.5, 0, 0))
	t.check(((e["pos"] as Vector3) - before).length() < 0.001, "the crew moving doesn't move the boat")
	# Storm waves wash over a raft and wet those aboard.
	var v: Dictionary = a.players[1]["vitals"]
	v["wet"] = 0.0
	e["wash_t"] = a.clock.hours - 0.2
	Rafts.wash(a, e)
	t.check(float(v["wet"]) == 0.0, "on a calm pond the raft stays dry")
	# Steerer gets out: the crew take the steering.
	r = a.request_board(1, false)
	t.check(r.get("ok", false) and Canoes.steers(e, 2) and not e.has("crew"), "when the steerer gets out the crew take the steering")
	NetSync.leave_player(a, 2)
	t.check(not e.has("rider") and Canoes.afloat(a.world, e), "the last to leave leaves it empty and afloat")
	NetSync.leave_player(a, 3)


## A hide boat set down by the water, floated, soaked, greased and taken up.
static func _hide_boat(t, a: GameAuthority, ents: EntityManager, site: Vector3i) -> void:
	t._clear_inv()
	var surf := float(site.y + 1)
	var st := Quality.make_stack(HideBoats.ITEM)
	st["contents"] = []
	(st["contents"] as Array).resize(int(Storage.cdef(HideBoats.ITEM)["slots"]))
	var id := ents.add({"type": "storage", "pos": Vector3(site.x + 4.0, surf - 1.0, site.z + 1.0), "item": st, "by": 1, "yaw": PI * 0.5}, true)
	var e := ents.get_entity(id)
	Canoes.settle(a, e)
	t.check(Canoes.afloat(a.world, e) and absf(Canoes.length_of(e) - 4.5) < 0.01, "a hide boat floats and is 4.5 m long")
	t.check(absf(Canoes.aabb(e).size.x - 4.5) < 0.1, "it is aimed at along its length")
	# It eases into a turn rather than snapping round (Kyle, 2026-12-26).
	var dt := 1.0 / 60.0
	var s1 := Canoes.step(a.world, e, e["pos"], 0.0, 0.0, 0.0, 1.0, 1.0, dt, 0.0)
	var full := deg_to_rad(float(Canoes.cfg(e)["turn_dps"]))
	t.check(float(s1["spin"]) > 0.0 and float(s1["spin"]) < full * 0.5, "a hide boat swings into a turn, not all at once (%.3f of %.3f rad/s)" % [float(s1["spin"]), full])
	var sp := 0.0
	var hd := 0.0
	for i in 60:
		var si := Canoes.step(a.world, e, e["pos"], hd, 0.0, 0.0, 1.0, 1.0, dt, sp)
		sp = si["spin"]
		hd = si["heading"]
	t.check(absf(sp - full) < 0.001, "and after a second it turns at its full rate")
	var cd := {"type": "storage", "item": Quality.make_stack("dugout_canoe"), "pos": e["pos"]}
	t.check(absf(float(Canoes.step(a.world, cd, e["pos"], 0.0, 0.0, 0.0, 1.0, 1.0, dt, 0.0)["spin"]) - deg_to_rad(float(Canoes.cfg(cd)["turn_dps"]))) < 0.001,
		"a dugout canoe still turns at once, as before")
	e["soak_t"] = a.clock.hours - 200.0
	e["soak"] = 0.0
	HideBoats.update(a, e)
	t.check(float(e["soak"]) >= float(HideBoats.cfg()["leak_at"]) and HideBoats.leak_mult(e) < 1.0 and Canoes.describe(a, e).contains("leaking"),
		"left in the water for days its hides soak through and it leaks, slower")
	a.give_stack(1, Quality.make_stack("animal_fat", 2))
	t._select("animal_fat")
	t._stand(e["pos"])
	var r := a.request_place(1, "", {"kind": "entity", "id": id})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("water"), "it can't be greased afloat")
	e["pos"] = Vector3(site.x + 4.0, surf, site.z - 1.0)   # pulled up on the bank
	Canoes.settle(a, e)
	t._stand(e["pos"])
	r = a.request_place(1, "", {"kind": "entity", "id": id})
	t.check(r.get("ok", false) and float(e["soak"]) == 0.0 and t._have("animal_fat") == 1 and HideBoats.leak_mult(e) == 1.0, "on the bank fat greases it, using one")
	# Shift+E drags it with no panel open (Kyle, 2026-12-26).
	Storage.close(a, 1)
	r = a.request_drag(1, id)
	t.check(r.get("action", "") == "hitch" and int(e.get("hitched", -1)) == 1 and Haulers.hitched_to(a, 1).get("id", -1) == id,
		"Shift+E at the boat hitches it up to drag, with no panel open (%s)" % str(r))
	t.check(Storage.open_entity(a, 1).is_empty(), "and opens no panel, so you can walk off with it")
	r = a.request_drag(1, -1)
	t.check(r.get("action", "") == "unhitch" and not e.has("hitched") and Haulers.hitched_to(a, 1).is_empty(), "Shift+E again lets go of it")
	t._stand(e["pos"] + Vector3(30, 0, 0))
	r = a.request_drag(1, id)
	t.check(not r.get("ok", true) and not e.has("hitched"), "out of reach Shift+E doesn't hitch it")
	t._stand(e["pos"])
	t.check(Haulers.take_up_refusal(e) == "", "an empty hide boat can be taken up")
	var tr := Storage.take_entity(a, 1, e)
	t.check(tr.get("ok", false) and t._have(HideBoats.ITEM) == 1, "and comes back as one hide boat")
	if ents.get_entity(id).size() > 0:
		ents.remove(id)
	t._clear_inv()
