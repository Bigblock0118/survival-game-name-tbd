extends RefCounted
## Smoke checks for carrying a full basket, box or jar in both hands
## (Lifting; Block, question 95505 (a), 2026-12-27): Shift+E lifts a full
## plank box whole with what is in it, the weight limit refuses a heavier
## one, carrying slows you, stops sprinting and climbing and keeps both
## hands busy, right click sets it down where aimed, Shift+E just ahead, it
## rides on a sledge as cargo (weighing on it, refusing the sledge's pick up)
## and is lifted off again from the sledge's panel, deep water or a jump sets
## it down at the edge, dying leaves it where you fell, nothing is gained or
## lost on the way, and co-op forwards the three requests. A found step: its
## own flat site, everything it puts down taken away after.


static func run(t) -> void:
	print("-- carrying a full container in both hands (question 95505)")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	var site: Vector3i = t._find_flat_site(160, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the lifting tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	var made: Array[int] = []
	var ground := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(ground + Vector3(0, 0, -1.2))
	a.update_player_facing(1, PI)   # facing +Z, toward the site
	var box_id := _box(a, ground, 6)
	made.append(box_id)
	var before := _count_sticks(a, ents, made)

	# Lift it: the entity goes, its contents ride in both hands.
	var speed0 := a.speed_factor(1)
	var r := a.request_lift(1, box_id)
	t.check(r.get("ok", false) and ents.get_entity(box_id).is_empty() and Lifting.is_lifting(a, 1),
		"Shift+E lifts a full plank box whole (%s)" % r.get("reason", ""))
	t.check(Lifting.held_stacks(a, 1).size() == 6, "its six stacks come with it (%d)" % Lifting.held_stacks(a, 1).size())
	t.check(a.carry_kg(1) >= Lifting.kg(a, 1) and Lifting.kg(a, 1) > 8.0, "its weight counts as carried (%.1f kg)" % Lifting.kg(a, 1))
	t.check(a.speed_factor(1) < speed0 * 0.9, "carrying it slows you (%.2f -> %.2f)" % [speed0, a.speed_factor(1)])
	t.check(not a.can_sprint(1), "no sprinting while carrying it")
	t.check(Climbing.refuse(a, 1) != "", "no climbing a ladder while carrying it")
	var sw := a.request_swing(1, t._top_target(site))
	t.check(not sw.get("ok", true) and "hands are full" in str(sw.get("reason", "")), "both hands are busy: a swing waits (%s)" % sw.get("reason", ""))
	t.check(not a.request_interact(1, {"kind": "entity", "id": -1}).get("ok", true), "E waits too")
	t.check(Hands.busy_reason(a, 1, ToolDefs.HAND, "spinning") != "", "two-handed work waits")

	# Right click sets it down where aimed; nothing gained or lost.
	var top: Dictionary = t._top_target(Vector3i(site.x + 1, site.y, site.z))
	r = a.request_lift_down(1, top)
	var put := int(r.get("id", -1))
	made.append(put)
	t.check(r.get("ok", false) and not Lifting.is_lifting(a, 1) and Storage.used(ents.get_entity(put)) == 6,
		"right click sets it down where aimed, still full (%s)" % r.get("reason", ""))
	t.check(_count_sticks(a, ents, made) == before, "no sticks gained or lost lifting and setting it down")

	# Shift+E while carrying sets it down just ahead.
	r = a.request_lift(1, put)
	t.check(r.get("ok", false), "lifted again")
	r = a.request_lift(1, -1)
	put = int(r.get("id", -1))
	made.append(put)
	t.check(r.get("ok", false) and not Lifting.is_lifting(a, 1) and not ents.get_entity(put).is_empty(),
		"Shift+E while carrying sets it down just ahead (%s)" % r.get("reason", ""))

	# Too heavy: a box packed with stone is refused.
	var heavy := _box(a, ground + Vector3(3, 0, 0), 0)
	made.append(heavy)
	var he := ents.get_entity(heavy)
	for i in 20:
		(he["item"]["contents"] as Array)[i] = Quality.make_stack("billet", 4)
	r = a.request_lift(1, heavy)
	t.check(not r.get("ok", true) and "too heavy" in str(r.get("reason", "")) and not ents.get_entity(heavy).is_empty(),
		"a box heavier than the limit can't be lifted (%s)" % r.get("reason", ""))
	t.check(not Lifting.liftable({"type": "storage", "item": {"item": "travois"}}) and not Lifting.liftable({"type": "storage", "item": {"item": "bark_basket"}}),
		"haulers and small baskets aren't lifted this way (a small basket is picked up with hold E)")

	# Off-hand full: lifting takes both hands.
	a.inventory(1)["offhand"][0] = Quality.make_stack("stick", 1)
	r = a.request_lift(1, put)
	t.check(not r.get("ok", true) and "both hands" in str(r.get("reason", "")), "something in the off hand stops a lift (%s)" % r.get("reason", ""))
	a.inventory(1)["offhand"][0] = null

	_sledge(t, a, ents, ground, put, made)

	# A jump (a teleport) sets it down where you were.
	var box2 := _box(a, ground + Vector3(-1, 0, 1), 2)
	made.append(box2)
	r = a.request_lift(1, box2)
	var from: Vector3 = a.players[1]["pos"]
	var n0 := ents.typed("storage").size()
	a.update_player_position(1, from + Vector3(40, 0, 0))
	t.check(not Lifting.is_lifting(a, 1) and ents.typed("storage").size() == n0 + 1, "a jump sets it down where you were")
	for e in ents.near(from, 2.0, "storage"):
		made.append(int(e["id"]))
	t._stand(ground + Vector3(0, 0, -1.2))

	# Dying leaves it where you fell (Lifting.drop from PlayerSurvival.die).
	var box3 := _box(a, ground + Vector3(1, 0, 1), 1)
	made.append(box3)
	a.request_lift(1, box3)
	var dropped := Lifting.drop(a, 1, a.players[1]["pos"])
	made.append(dropped)
	t.check(dropped >= 0 and not Lifting.is_lifting(a, 1) and Storage.used(ents.get_entity(dropped)) == 1, "dropped, it lands full where you are")

	for k in ["request_lift", "request_lift_down", "request_lift_cargo"]:
		t.check(ReplicaAuthority.FORWARDED.has(k), "co-op forwards %s to the host" % k)
	var looks := [LiftViews.model(Quality.make_stack("plank_box")), LiftViews.model(Quality.make_stack("storage_jar"))]
	t.check(looks[0] != null and looks[1] != null, "a carried box and jar have a look")
	for n in looks:
		if n != null:
			(n as Node).free()

	for id in made:
		if id >= 0 and not ents.get_entity(id).is_empty():
			ents.remove(id)
	a.players[1].erase(Lifting.KEY)
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false


static func _data(t) -> void:
	for it in ["storage_basket", "plank_box", "storage_jar"]:
		t.check(Lifting.liftable_item(it), "%s can be lifted whole" % it)
	t.check(Lifting.max_kg() > 0.0 and float(Lifting.cfg().get("full_speed", 1.0)) < float(Lifting.cfg().get("empty_speed", 0.0)),
		"a weight limit, and a fuller one is slower")


## A placed plank box holding `n` stacks of 3 sticks.
static func _box(a: GameAuthority, at: Vector3, n: int) -> int:
	var st := Quality.make_stack("plank_box", 1)
	var slots := []
	slots.resize(int(Storage.cdef("plank_box")["slots"]))
	for i in n:
		slots[i] = Quality.make_stack("stick", 3)
	st["contents"] = slots
	return a.entities.add({"type": "storage", "pos": at, "item": st, "by": 1}, true)


## Sticks in the inventory, in the hands and in the storage `ids`.
static func _count_sticks(a: GameAuthority, ents: EntityManager, ids: Array[int]) -> int:
	var n := a.count_item(1, "stick")
	for st in Lifting.held_stacks(a, 1):
		if str(st["item"]) == "stick":
			n += int(st["count"])
	for id in ids:
		var e := ents.get_entity(id)
		if e.is_empty():
			continue
		for st in Storage.contents(e):
			if st != null and str(st["item"]) == "stick":
				n += int(st["count"])
	return n


## Set the box on a sledge, it weighs there and holds the sledge down; lift
## it off from the sledge's open panel.
static func _sledge(t, a: GameAuthority, ents: EntityManager, ground: Vector3, box_id: int, made: Array[int]) -> void:
	var st := Quality.make_stack("plank_sledge", 1)
	var slots := []
	slots.resize(int(Storage.cdef("plank_sledge")["slots"]))
	st["contents"] = slots
	var sid := ents.add({"type": "storage", "pos": ground + Vector3(2, 0, 1), "item": st, "by": 1}, true)
	made.append(sid)
	var se := ents.get_entity(sid)
	var kg0 := Haulers.load_kg(se)
	var r := a.request_lift(1, box_id)
	t.check(r.get("ok", false), "the box is lifted to load (%s)" % r.get("reason", ""))
	var held_kg := Lifting.kg(a, 1)
	r = a.request_lift_down(1, {"kind": "entity", "id": sid})
	t.check(r.get("ok", false) and not Lifting.is_lifting(a, 1) and Lifting.cargo_of(se).size() == 1,
		"right click at a sledge sets the box on it (%s)" % r.get("reason", ""))
	t.check(absf(Haulers.load_kg(se) - kg0 - held_kg) < 0.01, "it weighs on the sledge (%.1f -> %.1f kg)" % [kg0, Haulers.load_kg(se)])
	t.check(Haulers.take_up_refusal(se) != "" and not TakeUp.holds(se), "a sledge with a box on it isn't picked up")
	t.check(Lifting.cargo_stacks(se).size() == 6, "the box's stacks spoil with the sledge's")
	Storage.open(a, 1, sid, se)
	r = a.request_lift_cargo(1)
	t.check(r.get("ok", false) and Lifting.is_lifting(a, 1) and Lifting.cargo_of(se).is_empty() and Lifting.held_stacks(a, 1).size() == 6,
		"its panel's Lift it off brings it back into both hands, still full (%s)" % r.get("reason", ""))
	r = a.request_lift_down(1, t._top_target(Vector3i(int(floor(ground.x)) + 1, int(ground.y) - 1, int(floor(ground.z)))))
	made.append(int(r.get("id", -1)))
	t.check(r.get("ok", false), "and down on the ground again (%s)" % r.get("reason", ""))
