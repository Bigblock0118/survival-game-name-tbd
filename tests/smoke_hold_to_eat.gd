extends RefCounted
## Smoke checks for eating by holding right click and what a tap does with
## food (EatHold; Block, 2026-12-28), for a right click that works on the
## thing lying there before picking it up, and for the smaller input and
## both-hands fixes of the code review of 2026-12-28.


static func run(t) -> void:
	print("-- Hold right click to eat, tap to lay food down")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(64, 60)
	var mc := site * 2 + Vector3i(1, 1, 1)
	var at := Vector3(mc.x * 0.5 + 0.25, (mc.y + 1) * 0.5, mc.z * 0.5 + 0.25)
	t._clear_inv()
	t._put_player(at + Vector3(0, 0, 1.2))
	var saved: Dictionary = a.players[1]["vitals"]
	var p := Player.new()
	p.setup(a, t.world, t.entities)
	t.get_root().add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	p.input_enabled = true
	p.position = a.players[1]["pos"]
	_holding(t, a, p)
	_laying(t, a, p, mc, at)
	_works_first(t, a, p, at)
	_hints(t, a, mc, at)
	p.free()
	a.players[1]["vitals"] = saved
	_hands_full(t, a, at)
	_c_key(t, a)
	t._clear_inv()


static func _food(a: GameAuthority, item: String, n: int) -> void:
	a.players[1]["vitals"] = Survival.new_vitals()
	a.players[1]["vitals"]["stomach"] = 0.0
	a.players[1]["vitals"]["kcal"] = 1000.0
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["hotbar"][0] = Quality.make_stack(item, n)


static func _run_for(p: Player, seconds: float, dt := 0.05) -> void:
	for i in roundi(seconds / dt):
		p.eat_hold.advance(p, true, dt)


static func _holding(t, a: GameAuthority, p: Player) -> void:
	var inv := a.inventory(1)
	_food(a, "fish_cooked", 4)
	p.target = {}
	p._place()
	t.check(Inventory.count_item(inv, "fish_cooked") == 4, "pressing right click eats nothing yet")
	_run_for(p, 0.3)
	t.check(Inventory.count_item(inv, "fish_cooked") == 4 and p.feedback.current_motion() == "eat", "a moment later the hand starts for the mouth, before anything is eaten")
	_run_for(p, 0.2)
	t.check(Inventory.count_item(inv, "fish_cooked") == 3, "held about half a second, one is eaten")
	_run_for(p, 1.0)
	t.check(Inventory.count_item(inv, "fish_cooked") == 2, "held on, another is eaten after a while")
	p.eat_hold.advance(p, false, 0.05)
	_run_for(p, 2.0)
	t.check(Inventory.count_item(inv, "fish_cooked") == 2, "let go, no more is eaten")
	var said: Array[String] = []
	var listen := func(_pid: int, msg: String) -> void: said.append(msg)
	a.feedback.connect(listen)
	p._place()
	_run_for(p, 0.15)
	p.eat_hold.advance(p, false, 0.05)
	t.check(Inventory.count_item(inv, "fish_cooked") == 2 and " ".join(said).contains("Hold right click to eat"), "a quick click at nothing eats nothing and says to hold (%s)" % " ".join(said))
	p._place()
	p.eat_hold.advance(p, true, 3.0)
	t.check(Inventory.count_item(inv, "fish_cooked") == 2, "one long frame doesn't turn a click into a bite")
	p.eat_hold.advance(p, false, 0.05)
	p._place()
	_run_for(p, 0.3)
	inv["sel"] = 1
	_run_for(p, 0.5)
	inv["sel"] = 0
	_run_for(p, 0.5)
	t.check(Inventory.count_item(inv, "fish_cooked") == 2, "changing what is in hand stops it")
	said.clear()
	a.players[1]["vitals"]["stomach"] = float(Survival.cfg("nutrition")["stomach_size"])
	p._place()
	_run_for(p, 4.0)
	t.check(Inventory.count_item(inv, "fish_cooked") == 2 and said.size() == 1 and said[0].contains("full"), "a full stomach says so once while the button is held (%s)" % str(said))
	p.eat_hold.advance(p, false, 0.05)
	a.feedback.disconnect(listen)
	# Aimed at a fire or a basket, holding still eats.
	_food(a, "fish_raw", 2)
	var fire := Fires.make_fire((a.players[1]["pos"] as Vector3) + Vector3(1.0, 0.0, 0.0))
	var fid: int = a.entities.add(fire, true)
	p.target = {"kind": "entity", "id": fid}
	p._place()
	_run_for(p, 0.6)
	p.eat_hold.advance(p, false, 0.05)
	t.check(Inventory.count_item(inv, "fish_raw") == 1 and (a.entities.get_entity(fid).get("food", []) as Array).is_empty(), "held at a fire, the fish is eaten, not put on")
	a.entities.remove(fid)


## Every recipe that starts from food lies down with a plain click.
static func _laying(t, a: GameAuthority, p: Player, mc: Vector3i, at: Vector3) -> void:
	var ground := {"kind": "voxel", "micro": mc, "normal": Vector3i.UP, "position": at, "material": a.world.get_micro(mc.x, mc.y, mc.z)}
	var foods := {}
	for rid: String in GameData.recipes():
		var input := str(GameData.recipe(rid).get("input", ""))
		if input != "" and Survival.is_food(input) and GameData.recipes_for_input(input).has(rid):
			foods[input] = true
	t.check(foods.size() >= 6, "several foods have recipes worked where they lie (%s)" % ", ".join(foods.keys()))
	var stuck := PackedStringArray()
	for food: String in foods:
		_food(a, food, 12)
		var before: Array = a.entities.entities.keys()
		p.target = ground.duplicate()
		p._place()
		p.eat_hold.advance(p, false, 0.05)
		var laid := -1
		for id: int in a.entities.entities:
			if not before.has(id):
				laid = id
		if laid < 0 or str(a.entities.get_entity(laid).get("type", "")) != "workpiece":
			stuck.append(food)
		if laid >= 0:
			a.entities.remove(laid)
	t.check(stuck.is_empty(), "a plain click lays each of them on the ground to work (%s)" % ("all" if stuck.is_empty() else "not: " + ", ".join(stuck)))


static func _drop(a: GameAuthority, item: String, at: Vector3) -> int:
	a.inventory(1)["hotbar"][0] = Quality.make_stack(item)
	a.inventory(1)["sel"] = 0
	return int(a.request_drop(1, "hotbar:0", 1, at).get("id", -1))


static func _works_first(t, a: GameAuthority, p: Player, at: Vector3) -> void:
	t._clear_inv()
	var inv := a.inventory(1)
	var pot := _drop(a, "unfired_pot", at)
	var e := a.entities.get_entity(pot)
	e["dry"] = (float(Pottery.cfg()["leather_min"]) + float(Pottery.cfg()["leather_max"])) * 0.5
	var aimed := {"kind": "entity", "id": pot, "ground_item": true, "position": at}
	inv["hotbar"][0] = Quality.make_stack("hammerstone")
	t.check(Pottery.burnish_refusal(e) == "", "the pot is leather-hard (%s)" % Pottery.burnish_refusal(e))
	p.target = aimed
	p._place()
	t.check(int(e.get("burnish_n", 0)) == 1 and not a.entities.get_entity(pot).is_empty(), "a hammerstone right-clicked at a leather-hard pot burnishes it instead of picking it up")
	e["dry"] = 0.0
	t.check(RightClick.picks_up(a, aimed, false, 1, inv["hotbar"][0]), "a pot still too soft to burnish is picked up")
	inv["hotbar"][0] = null
	t.check(RightClick.picks_up(a, aimed, false, 1, null), "with empty hands it is picked up")
	a.entities.remove(pot)
	var knife := _drop(a, "stone_knife", at)
	var ka := {"kind": "entity", "id": knife, "ground_item": true, "position": at}
	inv["hotbar"][0] = Quality.make_stack("red_paint")
	t.check(not RightClick.picks_up(a, ka, false, 1, inv["hotbar"][0]), "paint goes on a tool lying there")
	a.entities.get_entity(knife)["tint"] = str(Paint.paint_cfg("red_paint").get("name", "red"))
	t.check(RightClick.picks_up(a, ka, false, 1, inv["hotbar"][0]), "one already that colour is picked up")
	a.entities.remove(knife)


static func _box(t, a: GameAuthority, target: Dictionary) -> Array:
	var c := HintCtx.new()
	c.bind(a, t.entities, t.world, t.clock, 1)
	c.look(target, a.players[1]["pos"], false)
	return TargetHints.info(c)[2]


static func _keys(acts: Array) -> Dictionary:
	var out := {}
	for act in acts:
		out[str(act[0])] = str(act[1])
	return out


static func _hints(t, a: GameAuthority, mc: Vector3i, at: Vector3) -> void:
	t._clear_inv()
	_food(a, "honeycomb", 1)
	_food(a, "fish_cooked", 2)
	var ground := {"kind": "voxel", "micro": mc, "normal": Vector3i.UP, "position": at, "material": a.world.get_micro(mc.x, mc.y, mc.z)}
	var k := _keys(_box(t, a, ground))
	t.check(str(k.get("Hold RMB", "")).begins_with("Eat the"), "with food in hand the box says holding right click eats it (%s)" % str(k))
	var stick := _drop(a, "stick", at)
	a.inventory(1)["hotbar"][0] = Quality.make_stack("fish_cooked", 2)
	var aimed := {"kind": "entity", "id": stick, "ground_item": true, "position": at}
	k = _keys(_box(t, a, aimed))
	t.check(str(k.get("RMB", "")).begins_with("Pick up") and str(k.get("Hold RMB", "")).begins_with("Eat"), "at a stick on the ground, a click picks it up and holding eats (%s)" % str(k))
	a.inventory(1)["hotbar"][0] = Quality.make_stack("wooden_spear")
	k = _keys(_box(t, a, aimed))
	t.check(str(k.get("RMB", "")).begins_with("Pick up") and str(k.get("Shift+RMB", "")).begins_with("Throw"), "a spear in hand: a click picks the stick up, Shift+click throws (%s)" % str(k))
	a.entities.remove(stick)


## A basket carried in both hands: nothing else is worked, and nothing more
## is lifted off a hauler with the hands already busy.
static func _hands_full(t, a: GameAuthority, at: Vector3) -> void:
	t._clear_inv()
	var p: Dictionary = a.players[1]
	p[Lifting.KEY] = {"type": "storage", "kind": "basket", "item": Quality.make_stack("storage_basket")}
	var ok := PackedStringArray()
	var asks := {
		"map": func() -> Dictionary: return a.request_map_stroke(1),
		"spin": func() -> Dictionary: return a.request_spin(1),
		"join": func() -> Dictionary: return a.request_hand_work(1),
		"apart": func() -> Dictionary: return a.request_hand_take_apart(1),
		"mend": func() -> Dictionary: return a.request_mend(1),
		"swap": func() -> Dictionary: return a.request_offhand_swap(1),
		"draw": func() -> Dictionary: return a.request_quick_draw(1),
	}
	for k: String in asks:
		var r: Dictionary = (asks[k] as Callable).call()
		if r.get("ok", false) or not str(r.get("reason", "")).contains("Your hands are full"):
			ok.append("%s: %s" % [k, r.get("reason", "done")])
	t.check(ok.is_empty(), "with a basket in both hands none of that works, and it says why (%s)" % ", ".join(ok))
	p.erase(Lifting.KEY)
	p["hauling"] = 999999
	t.check(Lifting.hands_refusal(a, 1).contains("hauler"), "pulling one hauler, nothing is lifted off another")
	p.erase("hauling")
	var wheel: int = a.entities.add({"type": Treadwheels.TYPE, "pos": at + Vector3(4, 0, 0), "axis": "x", "walker": 1}, true)
	p["tread"] = wheel
	t.check(Lifting.hands_refusal(a, 1).contains("treadwheel"), "nor from inside a treadwheel")
	Treadwheels.step_out(a, 1)
	t.check(not p.has("tread") and not a.entities.get_entity(wheel).has("walker"), "stepping out frees the wheel")
	a.entities.remove(wheel)
	var src := FileAccess.get_file_as_string("res://scripts/gameplay/player_survival.gd")
	t.check(src.contains("Treadwheels.step_out(a, pid)"), "dying in a treadwheel lets go of it")


## C sets a beam's pitch by torchlight; it puts the torch out only when C
## means nothing else.
static func _c_key(t, a: GameAuthority) -> void:
	t._clear_inv()
	var p := Player.new()
	p.setup(a, t.world, t.entities)
	t.get_root().add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	var inv := a.inventory(1)
	inv["sel"] = 0
	inv["offhand"][0] = Quality.make_stack("bark_torch")
	inv["hotbar"][0] = Quality.make_stack("hewn_beam")
	t.check(not p._holds_light(), "with a torch in the off hand and a beam in the other, C is for the beam")
	inv["hotbar"][0] = null
	t.check(p._holds_light(), "with nothing else in hand, C is for the torch")
	inv["hotbar"][0] = Quality.make_stack("bark_torch")
	inv["offhand"][0] = null
	t.check(p._holds_light(), "a torch in the main hand is always C's")
	p.free()
