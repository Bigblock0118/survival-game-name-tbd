extends RefCounted
## Smoke checks for cattle, step two (Block, 2026-12-28: "Halter in stone,
## yoke with copper"; an ox that pulls the sledge): the halter and yoke go on
## and come back whole, a haltered one is led and tied up, and a yoked one
## pulls a plank sledge (Leading, Draft). A found step.


static func run(t) -> void:
	print("-- Leading cattle, and an ox on the sledge")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var site: Vector3i = t._find_flat_site(160, 300)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the ox tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var before := {}
	for e in a.entities.typed("animal") + a.entities.typed("item") + a.entities.typed("carcass") + a.entities.typed("storage"):
		before[int(e["id"])] = true
	a.survival_frozen = true
	t._clear_inv()
	var at := Vector3(site.x + 2.5, w.surface_block_y(site.x + 2, site.z + 2) + 1.0, site.z + 2.5)
	t._stand(at)
	_recipes(t)
	_gear(t, a, at)
	_lead(t, a, at)
	_pull(t, a, at)
	_death(t, a, at)
	_look(t, a, at)
	_hints(t, a, at)
	for ty in ["animal", "item", "carcass", "storage"]:
		for e in a.entities.typed(ty):
			if not before.has(int(e["id"])):
				a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _ox(a: GameAuthority, at: Vector3, tame: float) -> Dictionary:
	var e := Animals.make("aurochs", at)
	Herding.make_kept(a, e, 1)
	e["fed"] = 0.9
	e["born_h"] = a.clock.hours - 2000.0
	e["bred"] = tame
	e["tame"] = tame
	return a.entities.get_entity(a.entities.add(e))


## An ox already wearing these.
static func _geared(a: GameAuthority, at: Vector3, yoke: bool) -> Dictionary:
	var e := _ox(a, at, 0.9)
	e["halter"] = Quality.make_stack("rope_halter")
	e["tie_at"] = e["pos"]
	if yoke:
		e["yoke"] = Quality.make_stack("ox_yoke")
	return e


static func _hit(e: Dictionary) -> Dictionary:
	return {"kind": "entity", "id": int(e["id"])}


static func _recipes(t) -> void:
	var r: Dictionary = GameData.recipes()["ox_yoke"]
	var st: Dictionary = r["stages"][0]
	t.check(not Crafting.tool_ok(st, "stone_knife") and Crafting.tool_ok(st, "copper_chisel"), "the yoke's beam takes a copper edge, not a stone knife")
	for s in GameData.recipes()["rope_halter"]["stages"]:
		t.check(str(s.get("tool", "")) == "" and not s.has("edge"), "the halter is knotted with bare hands")


static func _gear(t, a: GameAuthority, at: Vector3) -> void:
	var e := _ox(a, at + Vector3(1.5, 0, 0), 0.0)
	var id := int(e["id"])
	a.give(1, "rope_halter", 1)
	a.give(1, "ox_yoke", 1)
	t._select("rope_halter")
	var r := a.request_place(1, "", _hit(e))
	t.check(not r.get("ok", true) and not e.has("halter") and a.count_item(1, "rope_halter") == 1, "a wild one won't take a halter (%s)" % str(r.get("reason", "")))
	e["tame"] = float(Leading.cfg()["halter_tame"])
	t.check(RightClick.sends(a, 1, "rope_halter", _hit(e)), "right click with the halter is sent to the host")
	r = a.request_place(1, "", _hit(e))
	t.check(r.get("ok", false) and e.has("halter") and a.count_item(1, "rope_halter") == 0, "a tamer one takes the halter (%s)" % str(r.get("reason", "")))
	t._select("ox_yoke")
	r = a.request_place(1, "", _hit(e))
	t.check(not r.get("ok", true) and not e.has("yoke"), "it isn't tame enough for the yoke yet (%s)" % str(r.get("reason", "")))
	e["tame"] = 0.9
	e["young"] = true
	t.check(Leading.refusal(e, "ox_yoke") != "", "a calf is never yoked")
	e.erase("young")
	r = a.request_place(1, "", _hit(e))
	t.check(r.get("ok", false) and e.has("yoke") and a.count_item(1, "ox_yoke") == 0, "tame enough, it takes the yoke")
	t.check(TakeUp.holds(e) and TakeUp.label(e).contains("yoke"), "hold E offers to take the yoke off first")
	r = a.request_take_up(1, _hit(e))
	t.check(r.get("ok", false) and not e.has("yoke") and e.has("halter") and a.count_item(1, "ox_yoke") == 1, "the yoke comes back")
	r = a.request_take_up(1, _hit(e))
	t.check(not e.has("halter") and a.count_item(1, "rope_halter") == 1 and a.count_item(1, "ox_yoke") == 1 and not TakeUp.holds(e), "then the halter, one of each and no more")
	var goat := Animals.make("goat", at + Vector3(0, 0, 1.5))
	Herding.make_kept(a, goat, 1)
	goat = a.entities.get_entity(a.entities.add(goat))
	t._select("rope_halter")
	r = a.request_place(1, "", _hit(goat))
	t.check(not r.get("ok", true) and a.count_item(1, "rope_halter") == 1, "a goat straight from the wild shies from a halter (%s)" % str(r.get("reason", "")))
	a.give(1, "cut_grass", 40)
	t._select("cut_grass")
	var fed := 0
	while Cattle.tame(goat) < float(Leading.cfg()["halter_tame"]) and fed < 40:
		goat["fed"] = 0.3
		a.request_place(1, "", _hit(goat))
		fed += 1
	t.check(fed > 1 and fed < 20, "hand fed %d times, it is used to you" % fed)
	t._select("rope_halter")
	r = a.request_place(1, "", _hit(goat))
	t.check(r.get("ok", false) and goat.has("halter") and AnimalModels.look_key(goat).contains("halter"), "then it takes the halter (%s)" % str(r.get("reason", "")))
	t.check(a.request_interact(1, _hit(goat)).get("action", "") == "lead", "and E leads it")
	t.check(Leading.refusal(goat, "ox_yoke") != "", "it is too small for a yoke")
	var hare := {"type": "animal", "species": "hare", "kept": true}
	t.check(Leading.refusal(hare, "rope_halter") != "", "a hare isn't led at all")
	a.entities.remove(int(goat["id"]))
	a.entities.remove(id)
	t._clear_inv()


## Walk player 1 `n` steps of `by`, stepping the ox after each.
static func _walk(a: GameAuthority, e: Dictionary, by: Vector3, n: int) -> void:
	for i in n:
		var p: Vector3 = a.players[1]["pos"] + by
		p.y = a.world.ground_height_at(p.x, p.z, p.y + 1.5)
		a.update_player_position(1, p)
		for k in 6:
			Husbandry.step_move(a, e, 0.05)


static func _lead(t, a: GameAuthority, at: Vector3) -> void:
	t._stand(at)
	var e := _geared(a, at + Vector3(1.5, 0, 0), false)
	var r := a.request_interact(1, _hit(e))
	t.check(r.get("action", "") == "lead" and int(e.get("led", -1)) == 1, "E takes the rope of one with a halter")
	t.check(Leading.led_by(a, 1).size() == 1 and Husbandry.describe(e, 1).contains("on your rope"), "the box says it is on your rope (%s)" % Husbandry.describe(e, 1))
	var from: Vector3 = e["pos"]
	_walk(a, e, Vector3(0.4, 0, 0), 20)
	var d := Leading._flat(e["pos"], a.players[1]["pos"])
	t.check(Leading._flat(e["pos"], from) > 0.8 and d < 5.0, "it walks after you and stays near (%.1f m moved, %.1f m behind)" % [Leading._flat(e["pos"], from), d])
	a.add_player(2, at)
	r = a.request_interact(2, _hit(e))
	t.check(not r.get("ok", true) and int(e["led"]) == 1, "nobody else takes it off your rope")
	a.players.erase(2)
	r = a.request_interact(1, _hit(e))
	t.check(r.get("action", "") == "tie" and not e.has("led"), "E again ties it up")
	# Loose animals run off in escape_h; one tied up doesn't.
	e["need_h"] = a.clock.hours - float(Husbandry.cfg().get("escape_h", 6.0)) - 2.0
	Husbandry.step(a, int(e["id"]), e)
	t.check(Husbandry.is_kept(e) and float(e.get("loose_h", 0.0)) == 0.0, "tied up outside a pen it doesn't run off")
	# The rope slips when you are suddenly far off.
	a.request_interact(1, _hit(e))
	var p: Vector3 = a.players[1]["pos"]
	a.players[1]["pos"] = p + Vector3(60, 0, 0)
	Husbandry.step_move(a, e, 0.05)
	t.check(not e.has("led") and e.has("tie_at"), "a jump away slips the rope, and it stands where it was")
	a.players[1]["pos"] = p
	var saved: Dictionary = bytes_to_var(var_to_bytes(a.entities.to_save()))
	t.check(str(saved).contains("rope_halter"), "the halter is saved with the animal")
	a.entities.remove(int(e["id"]))


static func _sledge(a: GameAuthority, at: Vector3) -> Dictionary:
	var p := at
	p.y = a.world.ground_height_at(p.x, p.z, p.y + 1.5)
	return a.entities.get_entity(a.entities.add({"type": "storage", "pos": p, "yaw": 0.0, "item": Quality.make_stack("plank_sledge")}))


static func _pull(t, a: GameAuthority, at: Vector3) -> void:
	t._stand(at)
	var e := _geared(a, at + Vector3(1.5, 0, 0), true)
	var s := _sledge(a, at + Vector3(-1.5, 0, 0))
	var sid := int(s["id"])
	var r := a.request_drag(1, sid)
	t.check(r.get("action", "") == "hitch" and int(s.get("hitched", -1)) == 1, "with the ox tied up, Shift+E still hitches the sledge to you")
	a.request_drag(1, sid)
	a.request_interact(1, _hit(e))
	t.check(not Draft.team_for(a, 1, s).is_empty(), "leading a yoked ox beside it, the sledge can take the ox")
	r = a.request_drag(1, sid)
	t.check(r.get("action", "") == "hitch_ox" and int(s.get("ox", -1)) == int(e["id"]) and int(e.get("pulls", -1)) == sid and not a.players[1].has("hauling"),
		"Shift+E hitches the ox to the sledge (%s)" % str(r))
	t.check(Haulers.take_up_refusal(s) != "" and Haulers.describe(a, s).contains("hitched to an ox"), "it can't be picked up from behind an ox (%s)" % Haulers.describe(a, s))
	_walk(a, e, Vector3(0.4, 0, 0), 25)
	var rope := float(Draft.ox_cfg(s)["rope_m"])
	var d := Leading._flat(s["pos"], e["pos"])
	t.check((s["pos"] as Vector3).x > at.x + 1.0 and absf(d - rope) < 0.1, "the sledge comes along behind it (%.2f m back, traces %.2f m)" % [d, rope])
	t.check(Haulers.speed_mult(a, 1) == 1.0, "the load isn't on your own back")
	# A load no person could move well is light work for the ox.
	var hc := Haulers.haul_cfg("plank_sledge")
	s["log"] = {"species": "oak", "condition": "green", "length": 4.0, "radius": 0.18}
	t.check(Haulers.load_kg(s) > float(hc["max_kg"]) and Haulers.pull_mult(a, s, Draft.ox_cfg(s)) > 2.0 * Haulers.pull_mult(a, s, hc),
		"a load too big for a person (%s) the ox pulls at more than twice the pace" % Units.mass(Haulers.load_kg(s)))
	t.check(Draft.speed_mult(a, e) < 1.0, "though it slows the ox (x%.2f)" % Draft.speed_mult(a, e))
	var p: Vector3 = a.players[1]["pos"]
	a.players[1]["pos"] = (e["pos"] as Vector3) + Vector3(6, 0, 0)
	t.check(is_equal_approx(Draft.leader_mult(a, 1), Draft.speed_mult(a, e)), "with the rope taut you walk at its pace")
	a.players[1]["pos"] = p
	s.erase("log")
	a.request_interact(1, _hit(e))
	var ep: Vector3 = e["pos"]
	for i in 40:
		Husbandry.step_move(a, e, 0.5)
	t.check(Leading._flat(ep, e["pos"]) < 0.01, "tied up in its traces it stands still")
	a.players[1]["pos"] = s["pos"] + Vector3(1.0, 0, 0)
	r = a.request_drag(1, sid)
	t.check(r.get("action", "") == "unhitch_ox" and not s.has("ox") and not e.has("pulls"), "Shift+E on the sledge takes the ox out again")
	var travois := {"type": "storage", "item": Quality.make_stack("travois")}
	t.check(Draft.ox_cfg(travois).is_empty(), "a pole drag sled stays a person's to pull")
	a.entities.remove(sid)
	a.entities.remove(int(e["id"]))
	for k in ["request_place", "request_interact", "request_take_up", "request_drag"]:
		t.check(ReplicaAuthority.FORWARDED.has(k), "co-op clients forward %s" % k)


## The target box says what each key does to a led, milkable or moulting one.
static func _hints(t, a: GameAuthority, at: Vector3) -> void:
	var e := _ox(a, at, 0.9)
	var id := int(e["id"])
	t._clear_inv()
	a.give(1, "rope_halter", 1)
	t._select("rope_halter")
	t.check(_keys(a, id).has("RMB Put the halter on it"), "the box offers the halter in hand (%s)" % str(_keys(a, id)))
	e["halter"] = Quality.make_stack("rope_halter")
	e["milk_l"] = 2.0
	t.check(_keys(a, id).has("E Lead it") and _keys(a, id).has("Hold RMB Milk it into a vessel: squeeze, let go at the mark, go on"), "leading and milking are named")
	e["led"] = 1
	t.check(_keys(a, id).has("E Tie it up here"), "so is tying it up")
	t.check(TakeUp.label(e) != "", "and what holding E takes off (%s)" % TakeUp.label(e))
	a.entities.remove(id)
	t._clear_inv()


static func _keys(a: GameAuthority, id: int) -> Array:
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	c.target = {"kind": "entity", "id": id}
	var b := HintBox.new()
	AnimalHints.animal(c, a.entities.get_entity(id), b)
	return b.acts.map(func(x: Array) -> String: return "%s %s" % [x[0], x[1]])


static func _death(t, a: GameAuthority, at: Vector3) -> void:
	var e := _geared(a, at + Vector3(1.5, 0, 0), true)
	var s := _sledge(a, at + Vector3(-1.5, 0, 0))
	s["ox"] = int(e["id"])
	e["pulls"] = int(s["id"])
	var c := Butchery.make(e)
	a.entities.remove(int(e["id"]))
	t.check(not s.has("ox"), "a dead ox is out of the traces at once")
	var cid := a.entities.add(c)
	var n0 := _lying(a)
	Butchery.swing(a, 1, cid, a.entities.get_entity(cid), "stone_knife", 50.0)
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000
	Butchery.swing(a, 1, cid, a.entities.get_entity(cid), "stone_knife", 50.0)
	t.check(_lying(a) == n0 + 2, "the first cut frees its halter and yoke, once (%d)" % (_lying(a) - n0))
	e = _geared(a, at + Vector3(1.5, 0, 0), true)
	s["ox"] = int(e["id"])
	e["pulls"] = int(s["id"])
	a.entities.remove(int(s["id"]))
	t.check(not e.has("pulls"), "a sledge that goes lets the ox loose")


static func _lying(a: GameAuthority) -> int:
	var n := 0
	for it in a.entities.typed("item"):
		if str(it.get("item", "")) in ["rope_halter", "ox_yoke"]:
			n += 1
	return n


static func _look(t, a: GameAuthority, at: Vector3) -> void:
	var wild := {"species": "aurochs", "id": 3}
	var cow := {"species": "aurochs", "id": 3, "bred": 0.9, "tame": 0.9}
	var k0 := AnimalModels.look_key(cow)
	t.check(k0 != AnimalModels.look_key(wild), "cattle are drawn as cattle, not as aurochs")
	cow["halter"] = {}
	var k1 := AnimalModels.look_key(cow)
	cow["yoke"] = {}
	t.check(k1 != k0 and AnimalModels.look_key(cow) != k1, "the halter and the yoke each change its look")
	for e in [wild, cow, {"species": "goat", "id": 6, "halter": {}}, {"species": "sheep", "id": 7, "halter": {}}, {"species": "aurochs", "id": 4, "bred": 0.9, "young": true}, {"species": "aurochs", "type": "carcass", "id": 5, "bred": 0.9, "coat": 2, "step": 1}]:
		var m := AnimalModels.build(e, 3)
		t.check(m != null and m.find_children("*", "MeshInstance3D", true, false).size() > 10, "a model is built for %s" % str(e))
		if m != null:
			m.free()
	var bare := AnimalModels.build({"species": "aurochs", "id": 8}, 3)
	var worn := AnimalModels.build({"species": "aurochs", "id": 8, "halter": {}, "yoke": {}}, 3)
	t.check(worn.find_children("*", "MeshInstance3D", true, false).size() > bare.find_children("*", "MeshInstance3D", true, false).size(), "a tamed aurochs that isn't cattle yet is drawn with its gear too")
	bare.free()
	worn.free()
	t.check(BlockTextures.entity_layer("surface.coat_cattle") >= 0, "cattle have their own coat texture")
	var mother := _ox(a, at, 0.9)
	mother["coat"] = 2
	var y := {"species": "aurochs", "young": true, "born_h": 5.0}
	Cattle.on_born(y, mother, [mother])
	t.check(int(y.get("coat", -1)) == 2, "a calf takes a parent's coat")
	a.entities.remove(int(mother["id"]))
