extends RefCounted
## Smoke checks for dugout canoes (Canoes; Block, question 3531: paddled in
## deep water, carrying one player and a small load): the paddle and its
## recipe, hollowing a canoe-length log, the refusals (too thin, too long,
## picking it up, getting in on dry land or overloaded), floating, getting
## in, paddling with a paddle and with bare hands, turning, the bow grounding
## at the bank, the canoe following its rider and its heading, getting out
## onto the bank, a rider leaving the game freeing the seat, the seated pose,
## the model and co-op forwarding. Builds its
## own pond in the flat site and puts the ground back after. Own file; run
## from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- dugout canoes (question 3531)")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the canoe tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	var ground := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(ground + Vector3(0, 0, -1.2))
	var id := _hollow(t, a, ents, ground)
	if id >= 0:
		var dug := _dig_pond(a, site)
		_float_and_paddle(t, a, ents, id, site)
		for k in dug:
			a.world.set_block(k.x, k.y, k.z, int(dug[k]))
		var e := ents.get_entity(id)
		if not e.is_empty():
			ents.remove(id)
	_views_and_coop(t)
	a.players[1].erase("boat")
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _data(t) -> void:
	t.check(GameData.has_item(Canoes.ITEM) and Canoes.is_canoe_item(Canoes.ITEM) and not Storage.is_placeable(Canoes.ITEM),
		"the dugout canoe is a container item that is never set down from the hand")
	t.check(Canoes.load_slots_for_length(3.0) == 6 and Canoes.load_slots_for_length(5.0) == 10
		and Canoes.load_kg_for_length(3.0) == 40.0 and Canoes.load_kg_for_length(5.0) == 60.0,
		"a 3 m canoe carries six slots and 40 kg; a 5 m canoe carries ten slots and 60 kg")
	t.check(Canoes.load_slots_for_length(4.0) == 8 and Canoes.load_kg_for_length(4.0) == 50.0,
		"a 4 m canoe scales to eight slots and 50 kg")
	t.check(Canoes.is_paddle("paddle") and Canoes.paddle_mult("paddle") > Canoes.paddle_mult("") * 2.0,
		"a paddle paddles more than twice as fast as bare hands")
	var r: Dictionary = GameData.recipes().get("paddle", {})
	t.check(str(r.get("input", "")) == "billet" and str(r.get("tool", "")) == "carve" and str(r.get("output", "")) == "paddle",
		"a paddle is carved from raw timber")
	t.check(VoxelItems.has_model("paddle"), "the paddle has a voxel model")
	t.check(int(Storage.cdef(Canoes.ITEM).get("slots", 0)) <= 8 and float(Canoes.cfg().get("load_kg", 0.0)) <= 60.0,
		"a canoe carries only a small load")


static func _log(ents: EntityManager, at: Vector3, length: float, radius: float) -> int:
	return ents.add({"type": "log", "species": "pine", "condition": "green", "pos": at + Vector3(0, radius, 0),
		"dir": Vector3(1, 0, 0), "length": length, "radius": radius}, true)


## A 4 m log hollows into a canoe; a thin one and one too long are refused.
static func _hollow(t, a: GameAuthority, ents: EntityManager, ground: Vector3) -> int:
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("hafted_stone_adze"))
	t._select("hafted_stone_adze")
	var thin := _log(ents, ground + Vector3(-1, 0, 1), 4.0, 0.2)
	var r := a.request_place(1, "", {"kind": "entity", "id": thin})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("canoe"), "a long thin log is too thin for a canoe (%s)" % str(r.get("reason", "")))
	ents.remove(thin)
	var long := _log(ents, ground + Vector3(-1, 0, 1), 6.0, 0.3)
	r = a.request_place(1, "", {"kind": "entity", "id": long})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("Cut"), "a log longer than a canoe must be cut down first")
	ents.remove(long)
	var lid := _log(ents, ground + Vector3(-1, 0, 1), 4.0, 0.3)
	t.check(Hollowing.result_of(ents.get_entity(lid)) == Canoes.ITEM and Hollowing.why_not(ents.get_entity(lid)) == "",
		"a 4 m log 60 cm across hollows into a canoe")
	var need := Hollowing.strokes_needed(ents.get_entity(lid))
	var strokes := 0
	while strokes < need + 5:
		t.tick(5000)
		r = a.request_place(1, "", {"kind": "entity", "id": lid})
		strokes += 1
		if r.get("completed", false) or not r.get("ok", false):
			break
	var c := ents.get_entity(int(r.get("id", -1)))
	t.check(r.get("completed", false) and ents.get_entity(lid).is_empty() and Canoes.is_canoe(c)
		and absf(float(c.get("length", 0.0)) - 4.0) < 0.001 and Storage.contents(c).size() == Canoes.load_slots(c),
		"%d adze strokes hollow the log where it lies into a dugout canoe with an empty load grid (%s)" % [strokes, str(r.get("reason", ""))])
	if c.is_empty():
		return -1
	t.check(not Storage.take_entity(a, 1, c).get("ok", true) and t._have(Canoes.ITEM) == 0, "a canoe can't be picked up")
	t.check(Haulers.is_hauler(c) and absf(Canoes.aabb(c).size.x - 4.0) < 0.05, "on land it is dragged like a sledge, and is aimed at along its length")
	Storage.open(a, 1, int(c["id"]), c)
	r = a.request_board(1, true)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("water"), "you can't get in on dry land")
	Storage.close(a, 1)
	t._clear_inv()
	return int(c["id"])


## A pond 12 m by 2 m and 2 m deep dug along the flat site, its surface
## level with the ground round it (the flat site's -z row is its bank). Returns what was there, to put back.
static func _dig_pond(a: GameAuthority, site: Vector3i) -> Dictionary:
	var was := {}
	for bx in range(site.x - 1, site.x + 11):
		for bz in range(site.z, site.z + 2):
			for by in [site.y - 1, site.y]:
				var k := Vector3i(bx, by, bz)
				was[k] = a.world.get_block(bx, by, bz)
				a.world.set_block(bx, by, bz, VoxelDefs.WATER)
			for by in [site.y + 1, site.y + 2]:
				var k := Vector3i(bx, by, bz)
				was[k] = a.world.get_block(bx, by, bz)
				a.world.set_block(bx, by, bz, VoxelDefs.AIR)
	return was


static func _float_and_paddle(t, a: GameAuthority, ents: EntityManager, id: int, site: Vector3i) -> void:
	var e := ents.get_entity(id)
	var surf := float(site.y + 1)
	var w := a.world
	# Into the pond's west end, its bow east.
	e["pos"] = Vector3(site.x + 2.3, surf - 1.0, site.z + 1.0)
	e["yaw"] = PI * 0.5
	Canoes.settle(a, e)
	var draft := float(Canoes.cfg()["draft_m"])
	t.check(Canoes.afloat(w, e) and absf((e["pos"] as Vector3).y - (surf - draft)) < 0.01,
		"in water 2 m deep the canoe floats, its hull %s under the surface" % Units.length(draft, 2))
	t._stand(e["pos"])
	var hold: Dictionary = a.request_take_up(1, {"kind": "entity", "id": id})
	t.check(hold.get("ok", false) and Canoes.riding(a, 1) == e,
		"hold E on the canoe goes through the board request and seats the rider (%s)" % str(hold.get("reason", "")))
	var left: Dictionary = a.request_board(1, false)
	t.check(left.get("ok", false) and Canoes.riding(a, 1).is_empty(),
		"Space/board get-out leaves the canoe and clears the rider")
	# Too heavy a load, then empty.
	var slots: Array = Storage.contents(e)
	slots[0] = Quality.make_stack("dugout_trough")
	slots[1] = Quality.make_stack("dugout_trough")
	t._stand(e["pos"])
	Storage.open(a, 1, id, e)
	var r := a.request_board(1, true)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("low"), "overloaded (%s in it), it won't take you" % Units.mass(Canoes.load_kg(e)))
	slots[0] = null
	slots[1] = null
	r = a.request_board(1, true)
	t.check(r.get("ok", false) and Canoes.riding(a, 1) == e and int(e.get("rider", -1)) == 1 and int(a.players[1].get("open_store", -1)) < 0,
		"\"Get in\" seats you in it and closes its panel")
	var seat: Vector3 = (e["pos"] as Vector3) + Vector3(0, Canoes.seat_m(), 0)
	t.check(Swimming.surface_at(w, seat) == -INF, "sitting in it you stay out of the water")
	t.check(Canoes.hitch_refusal(a, e, 1) != "", "you can't hitch up a canoe you sit in")

	# Paddling east with a paddle for 4 s, then with bare hands.
	var p_go := _paddle(w, e, seat, PI * 0.5, 1.0, 0.0, Canoes.paddle_mult("paddle"), 4.0)
	var h_go := _paddle(w, e, seat, PI * 0.5, 1.0, 0.0, Canoes.paddle_mult(""), 4.0)
	var p_m := (p_go["pos"] as Vector3).x - seat.x
	var h_m := (h_go["pos"] as Vector3).x - seat.x
	t.check(p_m > 4.0 and h_m > 0.5 and h_m < p_m * 0.5, "a paddle takes it %s in 4 s, bare hands %s" % [Units.length(p_m), Units.length(h_m)])
	t.check(absf((p_go["pos"] as Vector3).y - seat.y) < 0.01, "it rides level on the water")
	var back := _paddle(w, e, seat, -PI * 0.5, -1.0, 0.0, 1.0, 4.0)
	t.check((back["pos"] as Vector3).x > seat.x + 0.5 and (back["pos"] as Vector3).x - seat.x < p_m * 0.7, "S back-paddles, slower")
	var turned := _paddle(w, e, seat, PI * 0.5, 0.0, 1.0, 1.0, 1.0)
	t.check(absf(rad_to_deg(angle_difference(PI * 0.5, float(turned["heading"]))) - float(Canoes.cfg()["turn_dps"])) < 2.0, "A turns it left")
	# On east until the bow meets the far bank: it stops with the bow still in the water.
	var far := _paddle(w, e, seat, PI * 0.5, 1.0, 0.0, 1.0, 15.0)
	var bow := (far["pos"] as Vector3).x + float(e["length"]) * 0.5
	t.check(far["grounded"] and bow <= float(site.x + 11) + 0.6 and float(far["speed"]) == 0.0,
		"the bow grounds at the far bank (bow at %.1f, bank at %d)" % [bow, site.x + 11])

	# The canoe comes along under its rider, and turns with them.
	var to := seat + Vector3(1.0, 0.0, 0.0)
	a.update_player_position(1, seat)
	a.update_player_position(1, to)
	t.check(((e["pos"] as Vector3) - (to - Vector3(0, Canoes.seat_m(), 0))).length() < 0.001, "the canoe follows its rider")
	a.request_steer(1, 0.3)
	t.check(absf(float(e["yaw"]) - 0.3) < 0.001, "and turns to where they steer it")
	t.check(PlayerRig.stance_of(PlayerRig.new_state(), false, true, false, false, true) == "sit", "others see the rider sitting")

	# Getting out onto the bank to the north (-z), looking that way.
	var pond_mover := VoxelMover.new(w, ents)
	var out := Canoes.exit_spot(w, pond_mover, to, Vector3(0, 0, -1))
	var op: Vector3 = out["pos"]
	t.check(out["bank"] and op.z < float(site.z) and absf(op.y - surf) < 0.05 and Swimming.surface_at(w, op) == -INF,
		"Space gets you out onto the bank beside it (%s)" % str(op))
	r = a.request_board(1, false)
	t.check(r.get("ok", false) and Canoes.riding(a, 1).is_empty() and not e.has("rider") and Canoes.afloat(w, e),
		"getting out leaves the canoe afloat where it is")
	a.update_player_position(1, op)
	# A teleport (a respawn) leaves it behind too.
	Storage.open(a, 1, id, e)
	a.update_player_position(1, e["pos"])
	t.check(a.request_board(1, true).get("ok", false), "you can get back in")
	a.update_player_position(1, (e["pos"] as Vector3) + Vector3(40, 0, 0))
	t.check(Canoes.riding(a, 1).is_empty() and not e.has("rider"), "a respawn far off leaves the canoe behind")
	t.check(Canoes.describe(a, e).contains("afloat"), "its target line says it is afloat")
	_rider_leaves(t, a, e, id)


## Co-op: a rider who leaves the game frees the seat (Codex review of pull
## request 658): the target line shows it empty and another player can get in.
static func _rider_leaves(t, a: GameAuthority, e: Dictionary, id: int) -> void:
	var at: Vector3 = e["pos"]
	a.add_player(2, at)
	a.players[2]["name"] = "CanoeTester"
	Storage.open(a, 2, id, e)
	t.check(a.request_board(2, true).get("ok", false) and int(e.get("rider", -1)) == 2, "a second player gets in")
	t.check(Canoes.describe(a, e).contains("someone sits in it"), "its target line says someone sits in it")
	NetSync.leave_player(a, 2)
	t.check(not e.has("rider") and not (a.away.get(2, {}) as Dictionary).has("boat") and Canoes.afloat(a.world, e),
		"when its rider leaves the game the canoe is left empty, afloat where it was")
	t.check(not Canoes.describe(a, e).contains("someone sits"), "its target line no longer says someone sits in it (%s)" % Canoes.describe(a, e))
	a.update_player_position(1, at)
	Storage.open(a, 1, id, e)
	t.check(a.request_board(1, true).get("ok", false) and Canoes.riding(a, 1) == e, "another player can get in after the rider has left")
	var back := NetSync.join_player(a, "CanoeTester", at)
	t.check(back == 2 and Canoes.riding(a, 2).is_empty() and int(e.get("rider", -1)) == 1, "the leaver comes back out of the canoe, and its new rider keeps it")
	# Dying frees the seat even with no client to step the rider out (bug check, 2026-12-24).
	PlayerSurvival.die(a, 1, "drowning")
	t.check(not e.has("rider") and Canoes.riding(a, 1).is_empty() and Canoes.afloat(a.world, e),
		"a rider who dies is out of the canoe, left afloat where it was")
	a.update_player_position(1, at)
	a.request_board(1, false)
	# A seat still held by someone who isn't in the game (an older save) frees when another gets in.
	e["rider"] = 99
	Storage.open(a, 2, id, e)
	t.check(a.request_board(2, true).get("ok", false) and int(e.get("rider", -1)) == 2, "a seat held by a player not in the game is free to take")
	a.request_board(2, false)
	a.players.erase(2)
	a.away.erase(2)


## Paddle canoe `e` for `secs` at 60 steps a second from `from`.
static func _paddle(w: VoxelWorld, e: Dictionary, from: Vector3, heading: float, fwd: float, turn: float, mult: float, secs: float) -> Dictionary:
	var st := {"pos": from, "heading": heading, "speed": 0.0, "grounded": false}
	for i in int(secs * 60.0):
		var g := bool(st["grounded"])
		st = Canoes.step(w, e, st["pos"], st["heading"], st["speed"], fwd, turn, mult, 1.0 / 60.0)
		st["grounded"] = g or bool(st["grounded"])
	return st


static func _views_and_coop(t) -> void:
	var m := CanoeMeshes.build(4.0, 0.3, Color(0.6, 0.47, 0.3))
	var box := m.get_aabb() if m != null else AABB()
	t.check(m != null and absf(box.size.z - 4.0) < 0.15 and box.size.x <= 0.65 and box.size.y > 0.3,
		"the canoe is drawn as a voxel hull along its length (%s)" % str(box.size))
	t.check(ReplicaAuthority.args_ok("request_board", [true]) and ReplicaAuthority.args_ok("request_steer", [1.5]),
		"co-op clients can get in, out and steer")
