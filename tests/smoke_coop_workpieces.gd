extends RefCounted
## Smoke checks for two players working one workpiece (code health review,
## asked for by Block, 2026-12-18): taking a half-made piece apart gives the
## piece back to whoever laid it and each part to whoever put it in; a part
## whose owner has left the game is dropped at the piece. Own file so parallel
## branches don't collide in smoke_test.gd; run from there with `t` = the
## smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Co-op: two players on one workpiece")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the co-op workpiece tests")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	var stand := Vector3(site.x + 0.5, site.y + 1.0, site.z + 1.5)
	t._clear_inv()
	t._stand(stand)
	a.add_player(2, stand + Vector3(1, 0, 0))

	# 1. Player 1 lays an axe head; player 2 carves the socket with their own haft.
	var top: Dictionary = t._top_target(site)
	a.give_stack(1, _stack("stone_axe_head", 77.0))
	t._select("stone_axe_head")
	var w := a.request_place(1, "", top)
	var id: int = w.get("id", -1)
	t.check(id >= 0 and int(a.entities.get_entity(id).get("by", -1)) == 1, "a laid workpiece remembers who laid it")
	_give_held(a, 2, "chert_flake")
	a.give_stack(2, _stack("haft", 63.0))
	for i in 4:
		t.tick(5000)
		a.request_swing(2, {"kind": "entity", "id": id})
	var e: Dictionary = a.entities.get_entity(id)
	t.check(a.count_item(2, "haft") == 0 and int(e.get("stage", 0)) == 1, "player 2 carves the socket and their haft goes in")
	t.check(((e.get("taken_by", {}) as Dictionary).get("haft", []) as Array) == [2], "the piece records that player 2 put the haft in")
	# Player 1 takes it apart: the head comes back to them, the haft to player 2.
	var ab := a.request_craft_take_back(1, id)
	t.check(ab.get("action", "") == "abandon" and a.count_item(1, "stone_axe_head") == 1 and a.count_item(1, "haft") == 0,
		"taking it apart gives player 1 back only their axe head")
	t.check(a.count_item(2, "haft") == 1 and _q_of(a, 2, "haft") == 63.0, "player 2 gets their haft back unchanged")

	# 2. Player 2 takes apart a piece player 1 laid: the head still goes to player 1.
	_clear(a, 1)
	_clear(a, 2)
	a.give_stack(1, _stack("stone_axe_head", 70.0))
	t._select("stone_axe_head")
	id = int(a.request_place(1, "", top).get("id", -1))
	_give_held(a, 2, "chert_flake")
	a.give_stack(2, _stack("haft", 60.0))
	for i in 4:
		t.tick(5000)
		a.request_swing(2, {"kind": "entity", "id": id})
	a.request_craft_take_back(2, id)
	t.check(a.count_item(1, "stone_axe_head") == 1 and a.count_item(2, "stone_axe_head") == 0 and a.count_item(2, "haft") == 1,
		"player 2 taking it apart gives the head to player 1 and keeps their own haft")

	# 3. Player 2 has left the game: their haft is dropped at the piece.
	_clear(a, 1)
	_clear(a, 2)
	a.give_stack(1, _stack("stone_axe_head", 70.0))
	t._select("stone_axe_head")
	id = int(a.request_place(1, "", top).get("id", -1))
	var pos: Vector3 = a.entities.get_entity(id)["pos"]
	_give_held(a, 2, "chert_flake")
	a.give_stack(2, _stack("haft", 60.0))
	for i in 4:
		t.tick(5000)
		a.request_swing(2, {"kind": "entity", "id": id})
	NetSync.leave_player(a, 2)
	var before := _hafts_near(a, pos)
	a.request_craft_take_back(1, id)
	t.check(a.count_item(1, "haft") == 0 and _hafts_near(a, pos) == before + 1,
		"a part whose owner has left the game is dropped at the piece, not handed to the one taking it apart")
	t.check(a.away.has(2) and a.away[2].get("inv", {}) is Dictionary, "the leaver is kept aside as before")

	# 4. An old piece with no record of who laid it gives everything to whoever takes it apart.
	_clear(a, 1)
	a.give_stack(1, _stack("stone_axe_head", 70.0))
	t._select("stone_axe_head")
	id = int(a.request_place(1, "", top).get("id", -1))
	a.entities.get_entity(id).erase("by")
	a.request_craft_take_back(1, id)
	t.check(a.count_item(1, "stone_axe_head") == 1, "a piece from an older save goes back to whoever takes it apart")

	# Tidy up: player 2 out of the way, player 1 back where it was.
	a.away.erase(2)
	a.players.erase(2)
	for it in a.entities.of_type("item").duplicate():
		if (it["pos"] as Vector3).distance_to(pos) < 3.0:
			a.entities.remove(int(it["id"]))
	_clear(a, 1)
	a.survival_frozen = false
	t._stand(saved_pos)


static func _stack(item: String, q: float) -> Dictionary:
	var st := Quality.make_stack(item)
	st["q"] = q
	Durability.init(st)
	return st


## A fresh `tool` in player `pid`'s last hotbar slot, selected.
static func _give_held(a: GameAuthority, pid: int, tool: String) -> void:
	var inv := a.inventory(pid)
	var last := Inventory.hotbar_size(inv) - 1
	inv["hotbar"][last] = _stack(tool, 50.0)
	inv["sel"] = last


static func _clear(a: GameAuthority, pid: int) -> void:
	var inv := a.inventory(pid)
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = null
	var pk := Inventory.pack(inv)
	for i in pk.size():
		pk[i] = null


static func _q_of(a: GameAuthority, pid: int, item: String) -> float:
	for pair in Inventory.stacks(a.inventory(pid)):
		if pair[1]["item"] == item:
			return float(pair[1]["q"])
	return -1.0


static func _hafts_near(a: GameAuthority, pos: Vector3) -> int:
	var n := 0
	for it in a.entities.of_type("item"):
		if (it["pos"] as Vector3).distance_to(pos) < 3.0 and str(it.get("item", "")) == "haft":
			n += 1
	return n
