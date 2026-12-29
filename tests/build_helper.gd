extends RefCounted
## Puts a big thing up piece by piece for tests that only need it made
## (BuildSites), with what the player carries, and takes it up again: the
## result says "completed" and the thing is in the player's hands, as if it
## had been made on the ground.


## Starts the thing that was just chosen, at `at`: the site's id, or -1.
static func start(t, a: GameAuthority, at: Vector3i) -> int:
	var item := BuildSites.plan_of(a, 1)
	t._select(str(GameData.recipe(item)["input"]))
	t.tick(5000)
	var r := a.request_place(1, "", t._top_target(at))
	t.check(str(r.get("action", "")) == "site", "%s is started where it will stand (%s)" % [item, str(r.get("reason", ""))])
	return int(r.get("id", -1))


static func put_up(t, a: GameAuthority, id: int, tools: Dictionary) -> Dictionary:
	var e := a.entities.get_entity(id)
	var pos: Vector3 = e["pos"]
	var before := a.entities.entities.keys()
	var r := {}
	for k in 200:
		t.tick(5000)
		var j := BuildSites.next_part(e)
		if j >= 0:
			t._select(str(BuildParts.sets(BuildParts.key(e), int(e["stage"]))[j]["item"]))
			r = a.request_place(1, "", {"kind": "entity", "id": id})
		else:
			var tool := str(Crafting.current_stage(e).get("tool", ""))
			t._hold_last(str(tools.get(tool, "chert_flake")))
			r = a.request_swing(1, {"kind": "entity", "id": id, "spot": BuildSites.open_marks(e)[0]})
		if r.get("completed", false) or not r.get("ok", false):
			break
	if not r.get("completed", false):
		return r
	for n: Dictionary in a.entities.entities.values().duplicate():
		if not before.has(n["id"]) and (n["pos"] as Vector3).distance_to(pos) < 0.5:
			a.entities.remove(int(n["id"]))
	t._hold_last(ToolDefs.HAND)
	a.give_stack(1, r["output"])
	return r


## Player `pid` sets the parts this stage of site `id` still needs, from their
## own hotbar, and holds what they held before.
static func set_parts(a: GameAuthority, id: int, pid := 1) -> void:
	var e := a.entities.get_entity(id)
	var inv := a.inventory(pid)
	var was: int = inv["sel"]
	for k in 20:
		var j := BuildSites.next_part(e) if BuildSites.is_site(e) else -1
		if j < 0:
			break
		var item := str(BuildParts.sets(BuildParts.key(e), int(e["stage"]))[j]["item"])
		var slots: Array = inv["hotbar"]
		var at := range(slots.size()).filter(func(i: int) -> bool: return slots[i] != null and str(slots[i]["item"]) == item)
		if at.is_empty():
			break
		inv["sel"] = at[0]
		if not a.request_place(pid, "", {"kind": "entity", "id": id}).get("ok", false):
			break
	inv["sel"] = was


## One stroke of player `pid` at the first place of site `id` that can be worked.
static func stroke(a: GameAuthority, id: int, pid := 1) -> Dictionary:
	var open := BuildSites.open_marks(a.entities.get_entity(id))
	return a.request_swing(pid, {"kind": "entity", "id": id, "spot": open[0] if not open.is_empty() else -1})
