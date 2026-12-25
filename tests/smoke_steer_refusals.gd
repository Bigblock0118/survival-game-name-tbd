extends RefCounted
## Canoe steering refusals for players outside the canoe.


static func run(t) -> void:
	var a: GameAuthority = t.authority
	var pos: Vector3 = a.players[1]["pos"]
	var old_boat: Variant = a.players[1].get("boat", null)
	var length := 4.0
	var st := Gathering.stack_of(Canoes.ITEM, "pine", "green")
	var slots: Array = []
	slots.resize(Canoes.load_slots_for_length(length))
	st["contents"] = slots
	var id := a.entities.add({
		"type": "storage", "pos": pos, "item": st, "by": 1, "yaw": 0.2,
		"length": length, "radius": 0.3,
		"load_slots": Canoes.load_slots_for_length(length),
		"max_load_kg": Canoes.load_kg_for_length(length),
	}, true)
	var canoe: Dictionary = a.entities.get_entity(id)
	var no_ride: Dictionary = a.request_steer(1, 0.8)
	t.check(not no_ride.get("ok", true) and absf(float(canoe["yaw"]) - 0.2) < 0.001,
		"a player outside a canoe is refused without turning it")

	var second_player := 9001
	a.add_player(second_player, pos)
	canoe["rider"] = 1
	a.players[1]["boat"] = id
	var other_rider: Dictionary = a.request_steer(second_player, 1.1)
	t.check(not other_rider.get("ok", true) and absf(float(canoe["yaw"]) - 0.2) < 0.001,
		"a second player can't steer someone else's canoe")

	var unknown: Dictionary = a.request_steer(9002, -0.7)
	t.check(not unknown.get("ok", true) and absf(float(canoe["yaw"]) - 0.2) < 0.001,
		"an unknown player can't turn a canoe")

	if old_boat == null:
		a.players[1].erase("boat")
	else:
		a.players[1]["boat"] = old_boat
	a.players.erase(second_player)
	a.entities.remove(id)
