class_name Hunting
extends RefCounted
## Hunting (M4.1, first draft; tools decided by Block): strike an animal
## within reach with a club, throwing stick or wooden spear (left click; a
## spear, leister or harpoon thrusts further along the look line, Thrust), or
## throw a throwing stick or spear at one further off (right click with
## nothing in reach). A bow or spear-thrower shoots arrows or darts instead
## (right click; batch 4). A kill leaves a carcass for Butchery. Called through
## GameAuthority. Numbers in data/animals.json "hunting" and the tools'
## strike / throw entries in data/items.json.


static func cfg() -> Dictionary:
	return GameData.animals_cfg("hunting")


static func can_strike(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("strike")


static func can_throw(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("throw")


## A launcher (bow, spear-thrower; M4.1 batch 4) shoots its ammunition.
static func can_shoot(tool_id: String) -> bool:
	return ToolDefs.tool_data(tool_id).has("shoot")


## How far a throwable or launcher reaches.
static func reach_m(tool_id: String) -> float:
	var td := ToolDefs.tool_data(tool_id)
	return float(td.get("shoot", td.get("throw", {})).get("range_m", 0.0))


## The strike a held tool makes: its own `strike` block, or for any other
## tool and bare hands an improvised blow from its weight and edge
## (hunting.improvised in data/animals.json; M6 playtest, asked for by Block).
static func strike_data(tool_id: String) -> Dictionary:
	var td := ToolDefs.tool_data(tool_id)
	if td.has("strike"):
		return td["strike"]
	var im: Dictionary = cfg()["improvised"]
	if tool_id == ToolDefs.HAND or tool_id == "":
		return {"damage": float(im["hand_damage"]), "swing": float(im["hand_swing"]), "improvised": true}
	var kg := float(GameData.item(tool_id).get("weight", 0.5))
	var dmg := minf(float(im["base"]) + kg * float(im["per_kg"]), float(im["max"]))
	if td.has("butcher") or td.has("chop"):
		dmg += float(im["edge_bonus"])
	return {"damage": dmg, "swing": minf(float(im["swing_s"]) + kg * float(im["swing_per_kg"]), float(im["swing_max"])), "improvised": true}


## A tool's damage, moved by its quality (quality 100 = full damage).
static func damage(tool_id: String, action: String, q: float) -> float:
	var base := float(ToolDefs.tool_data(tool_id).get(action, {}).get("damage", 0.0))
	if action == "strike":
		base = float(strike_data(tool_id)["damage"])
	var qq := 50.0 if q < 0.0 else q
	var lo := float(cfg()["damage_q_min"])
	return base * (lo + qq / 100.0 * (1.0 - lo))


static func swing_seconds(tool_id: String, q: float) -> float:
	return float(strike_data(tool_id).get("swing", 1.0)) / Quality.tool_speed(q)


## Left click on an animal in reach. A hunting tool strikes with its own
## numbers; anything else held, or bare hands, makes a weaker improvised blow.
static func strike(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	if Weapons.too_short(a, pid, tool_id, Animals.aabb_of(e)):
		return a._fail(pid, "Too far away for the %s: step closer." % ItemDefs.item_name(tool_id).to_lower())
	if not a._rate_ok(pid, swing_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	return land_strike(a, pid, id, e, tool_id, q)


## The blow itself, once the swing's time is allowed: a strike at the aimed
## animal, or a spear's thrust (Thrust) at the one it met. `mult` scales
## the damage (a sprinting thrust, question 911).
static func land_strike(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float, mult := 1.0) -> Dictionary:
	var res := {"ok": true, "action": "strike"}
	var dmg := damage(tool_id, "strike", q) * mult * Classes.mult(a, pid, "melee") * Weapons.edge_mult(a, pid, tool_id)
	if Fighters.is_person(e):
		# One of a band's people or a bandit (Fighters; Block, question 2265).
		Fighters.struck(a, pid, id, e, dmg * Jimbo.strike_mult(a, pid), res)
		a._wear_held(pid, tool_id, -1, res)
		return res
	# A leister's prongs are made for fish.
	if Animals.spec(e["species"]).get("habitat", "") == "water":
		dmg *= float(strike_data(tool_id).get("fish_mult", 1.0))
	_hit(a, pid, id, e, dmg, res)
	if not res.has("killed") and Weapons.stagger(a, e, tool_id, dmg):
		res["staggered"] = true
	a._wear_held(pid, tool_id, -1, res)
	return res


static func _hit(a: GameAuthority, pid: int, id: int, e: Dictionary, dmg: float, res: Dictionary) -> void:
	dmg *= Jimbo.strike_mult(a, pid)   # the F6 Jimbo debuff (Block, 2026-12-23)
	var nm := Animals.name_of(e).to_lower()
	res["hit"] = true
	res["target"] = id
	Villages.took(a, pid, e, "animal")   # striking a village's animal is theft
	if Animals.hurt(a, e, dmg, pid):
		var c := Butchery.make(e)
		a.entities.remove(id)
		res["carcass"] = a.entities.add(c)
		res["killed"] = true
		Journal.note(a, pid, "kill:" + str(e["species"]))
		a.feedback.emit(pid, "You killed the %s. Butcher it with a sharp edge (left click)." % nm)
		if not Husbandry.is_kept(e):
			WildStocks.take(a, str(e["species"]), e["pos"], 1, Husbandry.is_young(e), pid)   # question 2210
		if bool(e.get("kept", false)):
			Ownership.tell_owner(a, e, pid, "killed your %s." % nm)
	else:
		a.entities.changed(id)
		a.feedback.emit(pid, "You hit the %s." % nm)


## Chance that a throw at distance d hits (1 close in, far_chance at range).
static func hit_chance(tool_id: String, d: float, running: bool) -> float:
	var c := cfg()
	var rng := reach_m(tool_id)
	var own: Dictionary = ToolDefs.tool_data(tool_id).get("shoot", {})   # a launcher harder to aim says so itself (the sling)
	var sure := rng * float(own.get("sure_share", c["sure_share"]))
	var ch := 1.0
	if d > sure:
		ch = lerpf(1.0, float(own.get("far_chance", c["far_chance"])), clampf((d - sure) / maxf(0.01, rng - sure), 0.0, 1.0))
	if running:
		ch *= float(c["moving_mult"])
	return ch


## Right click with a throwable and nothing in reach: throw it along `dir`.
## `roll` (0..1) is for tests; by default it comes from the game clock.
static func throw(a: GameAuthority, pid: int, dir: Vector3, roll := -1.0) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.held(inv)
	if st != null and (can_shoot(st["item"]) or can_throw(st["item"])):
		var busy := Hands.busy_reason(a, pid, str(st["item"]))   # a bow or spear takes both hands
		if busy != "":
			return a._fail(pid, busy)
	if st != null and can_shoot(st["item"]):
		return shoot(a, pid, dir, roll)
	if st == null or not can_throw(st["item"]):
		return a._fail(pid, "")
	var tool_id: String = st["item"]
	var q := float(st.get("q", -1.0))
	var on_line := HarpoonLines.is_line_tool(tool_id)
	if on_line and HarpoonLines.holding(a, pid):
		return a._fail(pid, "The harpoon is already fast in an animal: hold right click to haul it in.")
	if not a._rate_ok(pid, swing_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var res := _fly(a, pid, dir, roll, tool_id, damage(tool_id, "throw", q) * Weapons.edge_mult(a, pid, tool_id), "throw")
	res["thrown"] = ItemDefs.look_id(st)   # what is seen to fly (ThrownViews)
	if on_line:
		# A harpoon on a line stays in the hand: fast in what it struck, or
		# hauled back after a miss (HarpoonLines; Kyle, 2026-12-24).
		var addr := Inventory.selected_addr(inv)
		a._wear_held(pid, tool_id, -1, res)
		if res.has("broke"):
			return res
		HarpoonLines.after_throw(a, pid, tool_id, addr, res)
		a.inventory_changed.emit(pid)
		return res
	# The thrown tool wears, leaves the hand and lands on the ground.
	a._wear_held(pid, tool_id, -1, res)
	if res.has("broke"):
		return res
	var one := Inventory.remove(inv, Inventory.selected_addr(inv), 1)
	res["landed"] = a._spawn_item(one, res["land"])
	a.inventory_changed.emit(pid)
	return res


## Where the first ammunition a launcher takes is carried ("" = none).
static func ammo_addr(inv: Dictionary, ammo: String) -> String:
	for addr in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, addr)
		if st != null and st["item"] == ammo:
			return addr
	return ""


## Damage of one shot: the ammunition's own damage times the launcher's
## power, moved by the mean quality of launcher and ammunition.
static func shot_damage(launcher: Dictionary, ammo: Dictionary) -> float:
	var sh: Dictionary = ToolDefs.tool_data(launcher["item"])["shoot"]
	var base := float(GameData.item(ammo["item"])["ammo"]["damage"]) * float(sh.get("power", 1.0))
	var ql := float(launcher.get("q", -1.0))
	var qa := float(ammo.get("q", -1.0))
	var qq := 50.0
	if ql >= 0.0 and qa >= 0.0:
		qq = (ql + qa) * 0.5
	elif ql >= 0.0 or qa >= 0.0:
		qq = maxf(ql, qa)
	var lo := float(cfg()["damage_q_min"])
	return base * (lo + qq / 100.0 * (1.0 - lo))


## Right click with a bow or spear-thrower: shoot one arrow or dart along
## `dir`. The shot lands where it stops (to be picked up again) unless it
## breaks; the launcher wears.
static func shoot(a: GameAuthority, pid: int, dir: Vector3, roll := -1.0) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.held(inv)
	var tool_id: String = st["item"]
	var sh: Dictionary = ToolDefs.tool_data(tool_id)["shoot"]
	var ammo: String = sh["ammo"]
	var addr := ammo_addr(inv, ammo)
	if addr == "":
		return a._fail(pid, "You have no %ss to shoot with the %s." % [ItemDefs.item_name(ammo).to_lower(), ItemDefs.item_name(tool_id).to_lower()])
	var q := float(st.get("q", -1.0))
	if not a._rate_ok(pid, float(sh.get("draw", 1.0)) / Quality.tool_speed(q)):
		return {"ok": false, "reason": "rate"}
	var shot := Inventory.remove(inv, addr, 1)
	var res := _fly(a, pid, dir, roll, tool_id, shot_damage(st, shot), "shoot")
	res["action"] = "shoot"
	a._wear_held(pid, tool_id, -1, res)
	var c := cfg()
	var key := "ammo_break_hit" if res.get("hit", false) else "ammo_break_miss"
	var br := WorldGenerator.hash3(int(a.clock.hours * 3600.0), pid, Inventory.count_item(inv, ammo), 4421)
	if br < float(c.get(key, 0.0)):
		res["ammo_broke"] = true
		a.feedback.emit(pid, "The %s broke." % ItemDefs.item_name(ammo).to_lower())
	else:
		res["landed"] = a._spawn_item(shot, res["land"])
	a.inventory_changed.emit(pid)
	return res


## Fly a thrown or shot missile along `dir` from the eye: hit the first
## animal on the line (by chance with distance and movement) or land where
## the line meets the ground. Returns the result with "land" set.
static func _fly(a: GameAuthority, pid: int, dir: Vector3, roll: float, tool_id: String, dmg: float, kind := "throw") -> Dictionary:
	# A cross wind carries it downwind (Wind; calm in a fixed climate).
	var d := Wind.deflect(a.clock.hours, dir, kind, Weather.place(a.world, a.players[pid]["pos"])) if a.clock != null else dir.normalized()
	var eye := a._eye(pid)
	var rng := reach_m(tool_id)
	var ground := VoxelRaycast.cast(a.world, eye, d, rng)
	var stop := rng
	if ground.get("hit", false):
		stop = float(ground["distance"])
	var target := {}
	var td := stop
	var slack := float(cfg().get("aim_slack_m", 0.25))
	for e in a.entities.typed_shared("animal"):
		var hit = AimShapes.animal_hit(e, eye, d, slack)
		if hit == null:
			continue
		var dist := (hit as Vector3).distance_to(eye)
		if dist < td:
			td = dist
			target = e
	# A person on the line before any animal (Fighters): a band's people or a bandit.
	var pp := Fighters.on_line(a.entities, eye, d, td, slack)
	if not pp.is_empty():
		target = pp["e"]
		td = float(pp["distance"])
	var res := {"ok": true, "action": "throw"}
	var land := eye + d * maxf(0.0, stop - 0.2)
	# PvP (Kyle, 2026-12-28): another player nearer on the line than any animal or person.
	var pf := Pvp.find(a, pid, eye, d, td)
	if not pf.is_empty():
		var tp: int = pf["pid"]
		if roll < 0.0:
			roll = WorldGenerator.hash3(tp, int(a.clock.hours * 3600.0), pid, 9919)
		var pch := hit_chance(tool_id, float(pf["distance"]), Pvp.moving(a, tp))
		if roll < minf(1.0, pch * Classes.mult(a, pid, "throw_hit")):
			land = a.players[tp]["pos"]
			Pvp.hit(a, pid, tp, dmg, res)
		else:
			res["missed"] = true
			a.feedback.emit(pid, "You missed %s." % Pvp.name_of(a, tp))
		target = {}
	elif not target.is_empty() and Fighters.is_person(target):
		if roll < 0.0:
			roll = WorldGenerator.hash3(int(target["id"]), int(a.clock.hours * 3600.0), pid, 9917)
		if roll < minf(1.0, hit_chance(tool_id, td, Fighters.in_fight(target)) * Classes.mult(a, pid, "throw_hit")):
			land = pp["at"]
			res["target"] = int(target["id"])
			Fighters.struck(a, pid, int(target["id"]), target, dmg * Jimbo.strike_mult(a, pid), res)
		else:
			res["missed"] = true
			a.feedback.emit(pid, "You missed %s." % Fighters.name_of(target))
		target = {}
	if not target.is_empty():
		if roll < 0.0:
			roll = WorldGenerator.hash3(int(target["id"]), int(a.clock.hours * 3600.0), pid, 9917)
		var ch := hit_chance(tool_id, td, str(target["state"]) == "flee" or str(target["state"]) == "hunt")
		if roll < minf(1.0, ch * Classes.mult(a, pid, "throw_hit")):   # the hunter's eye, the forager's (Classes)
			land = target["pos"]
			res["target"] = int(target["id"])
			_hit(a, pid, int(target["id"]), target, dmg, res)
		else:
			res["missed"] = true
			Animals.hurt(a, target, 0.0, pid)
			target["hits"] = int(target["hits"]) - 1
			a.feedback.emit(pid, "You missed the %s." % Animals.name_of(target).to_lower())
	res["fly_end"] = land   # where it flew to, before it drops to the ground (HarpoonLineViews draws a miss there)
	land.y = a.world.ground_height_at(land.x, land.z, land.y + 1.0)
	res["land"] = land
	return res
