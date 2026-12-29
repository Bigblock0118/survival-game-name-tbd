extends RefCounted
## Smoke checks for players using each other's things in co-op (code health
## review, asked for by Block, 2026-12-18; Q530 answered by Block the same
## day: everything is shared like one camp, and the owner is told). Taking a
## half-made piece apart gives every part to whoever takes it apart; whoever
## laid it or put parts in is told, at once or when they next join. Emptying
## another's trap, taking from their storage and killing their kept animal
## tell the owner too. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Co-op: using each other's things (Q530)")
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
	a.players[2]["name"] = "Kyle"
	var heard: Array = []
	var listen := func(pid: int, text: String) -> void: heard.append([pid, text])
	a.feedback.connect(listen)

	# 1. Player 1 lays leather for bellows; player 2 cuts the boards from their own planks.
	# (The axe used to be the example; it is joined in the hands now: smoke_hand_joins.gd.)
	var ln := ItemDefs.stack_name(_stack("leather", 70.0)).to_lower()
	var top: Dictionary = t._top_target(site)
	a.give_stack(1, _stack("leather", 77.0))
	t._select("leather")
	var w := a.request_place(1, "", top)
	var id: int = w.get("id", -1)
	t.check(id >= 0 and int(a.entities.get_entity(id).get("by", -1)) == 1, "a laid workpiece remembers who laid it")
	a.request_craft_choose(1, id, "leather_bellows")
	_give_held(a, 2, "chert_flake")
	a.give_stack(2, _planks(63.0))
	load("res://tests/build_helper.gd").set_parts(a, id, 2)   # set by hand on the piece (question 109104)
	for i in 4:
		t.tick(5000)
		if int(a.entities.get_entity(id).get("stage", 0)) == 0:   # a practised hand needs fewer strokes
			load("res://tests/build_helper.gd").stroke(a, id, 2)
	var e: Dictionary = a.entities.get_entity(id)
	t.check(a.count_item(2, "plank") == 0 and int(e.get("stage", 0)) == 1, "player 2 cuts the boards and their planks go in")
	var tb: Array = (e.get("taken_by", {}) as Dictionary).get("plank", [])
	t.check(tb.has(2) and not tb.has(1), "the piece records that player 2 put the planks in")
	# Player 1 takes it apart: everything comes to them, and player 2 is told.
	heard.clear()
	var ab := a.request_craft_take_back(1, id)
	t.check(ab.get("action", "") == "abandon" and a.count_item(1, "leather") == 1 and a.count_item(1, "plank") == 2 and _q_of(a, 1, "plank") == 63.0,
		"taking it apart gives the one who does it every part, the other player's planks too, unchanged")
	t.check(a.count_item(2, "plank") == 0, "the player who put the planks in doesn't get them back")
	t.check(_told(heard, 2, "took apart the %s you put parts into" % ln), "player 2 is told who took apart the piece they put a part into (%s)" % str(heard))

	# 2. Player 2 takes apart a piece player 1 laid: player 2 keeps it all, player 1 is told by name.
	_clear(a, 1)
	_clear(a, 2)
	a.give_stack(1, _stack("leather", 70.0))
	t._select("leather")
	id = int(a.request_place(1, "", top).get("id", -1))
	a.request_craft_choose(1, id, "leather_bellows")
	_give_held(a, 2, "chert_flake")
	a.give_stack(2, _planks(60.0))
	load("res://tests/build_helper.gd").set_parts(a, id, 2)   # set by hand on the piece (question 109104)
	for i in 4:
		t.tick(5000)
		if int(a.entities.get_entity(id).get("stage", 0)) == 0:   # a practised hand needs fewer strokes
			load("res://tests/build_helper.gd").stroke(a, id, 2)
	heard.clear()
	a.request_craft_take_back(2, id)
	t.check(a.count_item(2, "leather") == 1 and a.count_item(2, "plank") == 2 and a.count_item(1, "leather") == 0,
		"player 2 taking apart player 1's piece keeps the leather and the planks")
	t.check(_told(heard, 1, "Kyle took apart your %s" % ln), "player 1 is told, by name, that player 2 took their piece apart")
	t.check(not _told(heard, 2, "Kyle "), "the one taking it apart isn't told about themselves")

	# 3. Player 1 has left the game: player 2 takes their piece apart, and player 1 hears when they come back.
	_clear(a, 1)
	_clear(a, 2)
	a.give_stack(1, _stack("leather", 70.0))
	t._select("leather")
	id = int(a.request_place(1, "", top).get("id", -1))
	var pos: Vector3 = a.entities.get_entity(id)["pos"]
	# The host (1) never leaves, so swap roles: player 2 lays it and leaves, player 1 takes it apart.
	a.request_craft_take_back(1, id)
	_clear(a, 1)
	a.give_stack(2, _stack("leather", 70.0))
	var inv2 := a.inventory(2)
	inv2["sel"] = _slot_of(a, 2, "leather")
	id = int(a.request_place(2, "", top).get("id", -1))
	t.check(id >= 0 and int(a.entities.get_entity(id).get("by", -1)) == 2, "player 2 lays a piece of their own")
	NetSync.leave_player(a, 2)
	heard.clear()
	a.request_craft_take_back(1, id)
	t.check(a.count_item(1, "leather") == 1, "a piece whose owner has left goes to whoever picks it up")
	var news: Array = a.away.get(2, {}).get("news", [])
	var host := Ownership.name_of(a, 1)   # "The host", or the host's name when an earlier step gave one
	t.check(news.size() == 1 and str(news[0]).begins_with(host + " picked up the " + ln), "the leaver's news is kept for when they come back (%s)" % str(news))
	var back := NetSync.join_player(a, "Kyle", stand + Vector3(1, 0, 0))
	t.check(back == 2, "the leaver comes back as the same player")
	a.tick(0.01)
	t.check(_told(heard, 2, "While you were away: %s picked up the %s" % [host, ln]) and not a.players[2].has("news"),
		"on coming back they are told what happened to their things, once")

	# 4. An old piece with no record of who laid it: nobody is told.
	_clear(a, 1)
	a.give_stack(1, _stack("leather", 70.0))
	t._select("leather")
	id = int(a.request_place(1, "", top).get("id", -1))
	a.entities.get_entity(id).erase("by")
	heard.clear()
	a.request_craft_take_back(2, id)
	t.check(a.count_item(2, "leather") == 1 and heard.filter(func(h): return int(h[0]) == 1).is_empty(),
		"a piece from an older save goes to whoever takes it, and nobody is told")

	# 5. Player 2 empties player 1's snare: player 2 gets the catch, player 1 is told.
	var trap := {"type": "trap", "kind": "snare", "pos": stand + Vector3(0.5, -1.0, 0.5), "kept": [], "by": 1,
		"stack": Quality.make_stack("snare"), "rolled_h": a.clock.hours, "catch": "hare", "caught_h": a.clock.hours}
	var tid := a.entities.add(trap)
	heard.clear()
	var tr := a.request_interact(2, {"kind": "entity", "id": tid})
	t.check(tr.get("action", "") == "take_catch", "player 2 can take the catch from player 1's snare (%s)" % tr.get("reason", ""))
	t.check(_told(heard, 1, "Kyle emptied your snare: hare"), "player 1 is told who emptied their snare and what it held")
	for cid in tr.get("carcasses", []):
		a.entities.remove(int(cid))
	if not a.entities.get_entity(tid).is_empty():
		a.entities.remove(tid)

	# 6. Player 2 takes from player 1's basket: player 1 is told what went.
	_clear(a, 2)
	var basket := Quality.make_stack("grass_basket")
	var slots := []
	slots.resize(int(Storage.cdef("grass_basket").get("slots", 1)))
	slots[0] = Quality.make_stack("acorns", 5)
	basket["contents"] = slots
	var sid := a.entities.add({"type": "storage", "pos": stand + Vector3(0.5, -1.0, -0.5), "item": basket, "by": 1})
	Storage.open(a, 2, sid, a.entities.get_entity(sid))
	heard.clear()
	var mv := a.request_move(2, "store:0", "hotbar:0", 3)
	t.check(mv.get("ok", false) and a.count_item(2, "acorns") == 3, "player 2 can take from player 1's basket (%s)" % mv.get("reason", ""))
	t.check(_told(heard, 1, "Kyle took 3 "), "player 1 is told who took what from their basket (%s)" % str(heard))
	heard.clear()
	a.request_move(2, "hotbar:0", "store:0")
	t.check(heard.filter(func(h): return int(h[0]) == 1).is_empty(), "putting things into someone's basket tells them nothing")

	# A client can act on an older row while another player changes it.
	_clear(a, 1)
	_clear(a, 2)
	Storage.open(a, 1, sid, a.entities.get_entity(sid))
	var stale_drag := Storage.move_selection(a, 2, "store:0", "hotbar:0")
	var stale_quick := Storage.move_selection(a, 2, "store:0")
	a.request_move(1, "store:0", "hotbar:0")
	a.inventory(1)["hotbar"][1] = Quality.make_stack("chert_flake")
	a.request_move(1, "hotbar:1", "store:0")
	heard.clear()
	var rejected := a.request_move(2, "store:0", "hotbar:0", -1, stale_drag)
	t.check(not rejected.get("ok", true) and a.inventory(2)["hotbar"][0] == null
		and slots[0]["item"] == "chert_flake", "a delayed drag refuses a replacement item without touching either stack")
	t.check(not a.request_quick_move(2, "store:0", stale_quick).get("ok", true)
		and slots[0]["item"] == "chert_flake", "a delayed shift-click refuses the replacement too")
	t.check(heard.filter(func(h): return int(h[0]) == 1).is_empty(), "a refused transfer does not notify the owner of a withdrawal")
	# An occupied destination could otherwise swap an unexpected item back.
	a.inventory(2)["hotbar"][0] = Quality.make_stack("stick", 2)
	var stale_target := Storage.move_selection(a, 2, "hotbar:0", "store:1")
	a.inventory(1)["hotbar"][1] = Quality.make_stack("acorns", 2)
	a.request_move(1, "hotbar:1", "store:1")
	t.check(not a.request_move(2, "hotbar:0", "store:1", -1, stale_target).get("ok", true)
		and a.count_item(2, "stick") == 2 and slots[1]["item"] == "acorns", "a newly occupied destination cannot cause an unexpected swap")
	# Freshness progresses while in flight, but crossing a spoilage stage
	# invalidates an old choice.
	var fresh := Storage.move_selection(a, 2, "store:1", "hotbar:1")
	slots[1]["spoil"] = 0.2
	t.check(a.request_move(2, "store:1", "hotbar:1", 1, fresh).get("ok", false),
		"ordinary freshness progress does not block a selected food transfer")
	var spoiling := Storage.move_selection(a, 2, "store:1", "hotbar:2")
	slots[1]["spoil"] = 1.2
	t.check(not a.request_move(2, "store:1", "hotbar:2", -1, spoiling).get("ok", true) and slots[1]["spoil"] == 1.2,
		"a food that started spoiling is not taken by an earlier selection")
	# Opening a different basket with the same row still cannot redirect it.
	var other := a.entities.add({"type": "storage", "pos": stand, "item": basket.duplicate(true), "by": 1})
	var old_store := Storage.move_selection(a, 2, "store:0", "hotbar:2")
	var old_deposit := Storage.move_selection(a, 2, "hotbar:0")
	Storage.open(a, 2, other, a.entities.get_entity(other))
	t.check(not a.request_move(2, "store:0", "hotbar:2", -1, old_store).get("ok", true)
		and a.inventory(2)["hotbar"][2] == null, "an old drag cannot act on an identically stocked different container")
	t.check(not a.request_quick_move(2, "hotbar:0", old_deposit).get("ok", true)
		and a.count_item(2, "stick") == 2, "a shift-click cannot deposit into a different container")
	Storage.close(a, 2)
	t.check(not a.request_quick_move(2, "hotbar:0", old_deposit).get("ok", true)
		and a.count_item(2, "stick") == 2, "closing a store cannot redirect a delayed deposit into carried inventory")
	t.check(not ReplicaAuthority.args_ok("request_move", ["store:0", "hotbar:0", -1, {}])
		and not ReplicaAuthority.args_ok("request_quick_move", ["store:0", {}]),
		"network RPCs cannot omit their storage selection")
	Storage.open(a, 2, sid, a.entities.get_entity(sid))
	var now := Storage.move_selection(a, 2, "store:0", "hotbar:2")
	t.check(ReplicaAuthority.args_ok("request_move", ["store:0", "hotbar:2", -1, now])
		and a.request_move(2, "store:0", "hotbar:2", -1, now).get("ok", false)
		and a.inventory(2)["hotbar"][2]["item"] == "chert_flake" and slots[0] == null,
		"selecting the new item and retrying succeeds without duplication")
	Storage.close(a, 1)
	Storage.close(a, 2)
	a.entities.remove(other)
	a.entities.remove(sid)

	# 7. Player 2 kills player 1's kept goat: player 1 is told.
	var goat := Animals.make("goat", stand + Vector3(2, 0, 0))
	goat["kept"] = true
	goat["owner"] = 1
	var gid := a.entities.add(goat)
	heard.clear()
	var res := {}
	Hunting._hit(a, 2, gid, a.entities.get_entity(gid), 100000.0, res)
	t.check(bool(res.get("killed", false)) and _told(heard, 1, "Kyle killed your wild goat"), "player 1 is told who killed their kept goat (%s, %s)" % [str(res), str(heard)])
	if res.has("carcass"):
		a.entities.remove(int(res["carcass"]))

	# Tidy up: player 2 out of the way, player 1 back where it was.
	a.feedback.disconnect(listen)
	a.away.erase(2)
	a.players.erase(2)
	for it in a.entities.of_type("item").duplicate():
		if (it["pos"] as Vector3).distance_to(pos) < 3.0:
			a.entities.remove(int(it["id"]))
	_clear(a, 1)
	a.survival_frozen = false
	t._stand(saved_pos)


## True when player `pid` was told something starting with or containing `text`.
static func _told(heard: Array, pid: int, text: String) -> bool:
	for h in heard:
		if int(h[0]) == pid and str(h[1]).contains(text):
			return true
	return false


static func _slot_of(a: GameAuthority, pid: int, item: String) -> int:
	var inv := a.inventory(pid)
	for i in Inventory.hotbar_size(inv):
		var st = inv["hotbar"][i]
		if st != null and st["item"] == item:
			return i
	return 0


static func _planks(q: float) -> Dictionary:
	var st := _stack("plank", q)
	st["count"] = 2
	return st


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
