class_name PlayerSurvival
extends RefCounted
## Survival meters (M3) applied to the players: stepping every player's
## meters (and every fire) in game time, warmth, water depth, death and
## respawn, and eating, drinking and sleeping. Survival does the maths; this
## applies it per player. Split out of GameAuthority (planned by Block, agreed
## by Kyle). The authority keeps the request_* gateway and its public helpers
## (survive_now, warmth_c, water_depth...) and forwards here; changes go only
## through the authority given, so the one-gateway rule holds.

const MAX_HOURS := 48.0   # longer jumps (debug) skip the excess


## Degrees C added to the air this player feels, by source (fire, shelter...).
static func warmth_breakdown(a: GameAuthority, pid: int) -> Dictionary:
	var out := {}
	for k in a.warmth_sources:
		var c: float = float((a.warmth_sources[k] as Callable).call(pid))
		if absf(c) > 0.001:
			out[k] = c
	if absf(a.debug_warmth_c) > 0.001:
		out["debug warmth"] = a.debug_warmth_c
	return out


static func warmth_c(a: GameAuthority, pid: int) -> float:
	var t := 0.0
	for k in a.warmth_sources:
		t += float((a.warmth_sources[k] as Callable).call(pid))
	return t + a.debug_warmth_c


## How deep the water is where the player stands, in metres (0 = dry).
## The water line is the top of the column of water cells from the feet up.
static func water_depth(a: GameAuthority, pid: int) -> float:
	var p: Vector3 = a.players[pid]["pos"]
	var x := floori(p.x * 2.0)
	var z := floori(p.z * 2.0)
	var y := floori((p.y + 0.05) * 2.0)
	if SeaWaves.height(a.world, p.x, p.z) != 0.0:
		# Out on the sea's waves: the surface as swimming reads it.
		var ws := Swimming.surface_at(a.world, p)
		return maxf(0.0, ws - p.y) if ws != -INF else 0.0
	if a.world.get_micro(x, y, z) != VoxelDefs.WATER:
		return 0.0
	var top := y
	while top - y < 8 and a.world.get_micro(x, top + 1, z) == VoxelDefs.WATER:
		top += 1
	return maxf(0.0, (top + 1) * 0.5 + Sea.surface_shift(a.world, p.x, p.z) - p.y)   # (the tide)


## True when the player's eyes are under water (they can't breathe).
static func head_under(a: GameAuthority, pid: int) -> bool:
	var p: Vector3 = a.players[pid]["pos"]
	var ey := floori((p.y + Player.EYE) * 2.0)
	var ex := floori(p.x * 2.0)
	var ez := floori(p.z * 2.0)
	if SeaWaves.height(a.world, p.x, p.z) != 0.0:
		# Out on the sea's waves: under when the surface stands over the eyes.
		var ws := Swimming.surface_at(a.world, p)
		return ws != -INF and ws > p.y + Player.EYE
	if a.world.get_micro(ex, ey, ez) != VoxelDefs.WATER:
		return false
	# The sea's top cells stand empty when the tide is out, as far as it falls.
	var shift := Sea.surface_shift(a.world, p.x, p.z)
	if shift == 0.0:
		return true
	var top := ey
	while top - ey < 2 + ceili(-shift * 2.0) and a.world.get_micro(ex, top + 1, ez) == VoxelDefs.WATER:
		top += 1
	return p.y + Player.EYE < (top + 1) * 0.5 + shift


## Only the food cost changes. A swimmer treading water works too.
static func swim_burn(a: GameAuthority, pid: int, depth: float) -> float:
	if depth <= 0.0 or not Canoes.riding(a, pid).is_empty():
		return 1.0
	var pos: Vector3 = a.players[pid]["pos"]
	var share := Swimming.rough_share(a.world, pos)
	if share <= 0.0:
		return 1.0
	return 1.0 + share * float(Swimming.cfg()["gale_extra_burn"])


## Movement exertion over the last `real_s` real seconds, from distance moved.
static func move_activity(a: GameAuthority, pid: int, real_s: float) -> float:
	var act := Survival.cfg("activity")
	var mps := float(a.players[pid].get("move_m", 0.0)) / maxf(real_s, 0.001)
	var tread := Treadwheels.activity(a, pid)   # walking a treadwheel tires you (question 100805 (a))
	if tread >= 0.0:
		return tread
	var climb := Climbing.activity(a, pid, mps)   # a ladder climb works like sprinting (question 1744)
	if climb >= 0.0:
		return climb
	var soft := SoftGround.activity(a, pid, mps)   # bog ground tires you (Block, question 2504)
	if soft >= 0.0:
		return soft
	if mps > float(act["sprint_above_mps"]):
		return float(act["sprint"])
	if mps > float(act["walk_above_mps"]):
		return float(act["walk"])
	return 0.0


## Step every player's meters, and every fire, up to the clock's time, in
## fixed game-minute steps (deterministic). Fires step first in each minute,
## so the warmth a player feels follows the fire as it burns down.
static func step_all(a: GameAuthority, budget_us := -1) -> void:
	var clock := a.clock
	if a.survived_until < 0.0 or clock.hours < a.survived_until:
		a.survived_until = clock.hours
	var step := Survival.STEP_HOURS
	if clock.hours - a.survived_until > MAX_HOURS:
		# Debug jumps: fires burn through the skipped time in one go.
		Fires.step_all(a, clock.hours - MAX_HOURS - a.survived_until)
		HotStones.step_all(a, clock.hours - MAX_HOURS - a.survived_until)
		a.survived_until = clock.hours - MAX_HOURS
	# A catch-up the budget cut short goes on from where it started
	# (`survive_base`, `survive_k` steps in), so every step lands on the same
	# moment as in the jump at once; anything else that moved `survived_until`
	# (a load, a new skip) starts afresh.
	if a.survive_k == 0 or a.survived_until != a.survive_base + a.survive_k * step:
		a.survive_base = a.survived_until
		a.survive_k = 0
	var steps := int((clock.hours - a.survive_base) / step) - a.survive_k
	if steps <= 0:
		return
	var real_s := steps * step * GameClock.REAL_SECONDS_PER_DAY / 24.0 / maxf(clock.time_scale, 1.0)
	var work_level := float(Survival.cfg("activity")["work"])
	var live := {}   # pid -> [move activity, water depth, status before]
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue   # out of a one-life world: nothing steps them (question 1390)
		var p: Dictionary = a.players[pid]
		var move_act := move_activity(a, pid, real_s)
		if not a.survival_frozen:
			SeaDangers.step_wading(a, pid, float(p.get("move_m", 0.0)))   # the weever in the sand of the shallows
		p["move_m"] = 0.0
		if not a.survival_frozen:
			live[pid] = [move_act, water_depth(a, pid), Survival.status_key(p["vitals"]), head_under(a, pid)]
			if live[pid][3]:
				Lights.douse(a, pid)
			else:
				Weather.rain_on_lights(a, pid)
			# Rain and snow on a player out in them (Weather; Kyle: slowly).
			var lat := Climate.latitude_at(a.world, p["pos"])
			live[pid].append(lat)
			live[pid].append(Weather.exposed(a.world, (p["pos"] as Vector3) + Vector3(0, 1.0, 0)))
			live[pid].append(Weather.rain_shed(Inventory.worn_stacks(a.inventory(pid))))
			live[pid].append([Jimbo.colder_c(a, pid), Jimbo.hunger_mult(a, pid) * Classes.mult(a, pid, "hunger") * BodyBuild.hunger_mult(a, pid), Classes.mult(a, pid, "thirst")])   # the F6 Jimbo debuff (Block, 2026-12-23) and the class (Classes)
			live[pid][7][1] *= swim_burn(a, pid, live[pid][1])
	GodMode.keep_all(a)
	var t0 := Time.get_ticks_usec()
	var done := 0
	for i in steps:
		# A long catch-up (a time skip's 48 hours is 2,880 steps, over a second
		# in one frame) stops at the budget and goes on next frame.
		if budget_us >= 0 and i > 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
		done += 1
		var t := a.survive_base + (a.survive_k + i + 0.5) * step
		Fires.step_all(a, step)
		HotStones.step_all(a, step)
		for pid in live.keys():
			var p: Dictionary = a.players[pid]
			var v: Dictionary = p["vitals"]
			Shelters.step(a, pid, step)
			Journal.step(a, pid)
			var act := work_level if t < float(p.get("active_until", -1.0)) else float(live[pid][0])
			var rain := 0.0
			var where := Weather.place(a.world, p["pos"])   # local weather (question 203)
			if live[pid][5]:
				rain = Weather.wet_per_hour(Weather.report(t, live[pid][4], where), live[pid][6])
			var ctx := {"air_c": Survival.air_c(t, live[pid][4], float(where["cool"])), "warmth_c": warmth_c(a, pid) - float(live[pid][7][0]), "burn_mult": live[pid][7][1], "drain_mult": live[pid][7][2], "activity": act, "water_depth_m": live[pid][1], "head_under": live[pid][3],
				"water_c": ColdWater.water_c(a.world, p["pos"], t) if float(live[pid][1]) > 0.0 else 0.0,
				"worn": Inventory.worn_stacks(a.inventory(pid)), "rain_wet_per_hour": rain,
				"dry_mult": Wind.dry_mult(t, where) if live[pid][5] else 1.0,
				"sun_c": SummerHeat.sun_c(t, where) if live[pid][5] else 0.0}   # the sun dries a wet player out in it (summer heat, question 3533)
			for ev in Survival.step(v, step, ctx):
				if ev["kind"] == "death":
					die(a, pid, ev["cause"])
					live.erase(pid)
					break
				if ev["kind"] == "learn":
					# The sickness tells you what that mushroom was (question 2022).
					if Mushrooms.learn(a, pid, str(ev["fungus"])):
						a.feedback.emit(pid, "That was %s: you'll know it again." % ("a " + str(GameData.item(str(ev["fungus"]))["name"]).to_lower()))
					continue
				a.feedback.emit(pid, ev["text"])
			if live.has(pid):
				GearWear.step(a, pid, step, act)
				Clothing.step_wet(a, pid, step, float(ctx["air_c"]) + float(ctx["warmth_c"]) + float(ctx["sun_c"]))
	for pid in live:
		Blizzards.warn(a, pid)   # the sky warns before one (Kyle, 2026-12-28)
		var after := Survival.status_key(a.players[pid]["vitals"])
		if after != live[pid][2]:
			announce_status(a, pid, live[pid][2], after)
	a.survive_k += done
	a.survived_until = a.survive_base + a.survive_k * step
	if done == steps:
		a.survive_k = 0
	update_time_scale(a)


## Tell the player when a meter crosses into a new stage.
static func announce_status(a: GameAuthority, pid: int, before: String, after: String) -> void:
	var b := before.split("|")
	var af := after.split("|")
	var labels := ["Body", "Water", "Food", "Exhaustion", "Clothes"]
	for i in mini(af.size(), labels.size()):
		if i < b.size() and af[i] != b[i] and af[i] != "Asleep" and b[i] != "Asleep":
			var tip := recovery_tip(a.vitals(pid), labels[i], cold_causes(a, pid) if labels[i] == "Body" else PackedStringArray())
			a.feedback.emit(pid, "%s: %s.%s" % [labels[i], af[i], "" if tip.is_empty() else " " + tip[1]])
	if af.size() > 6 and b.size() > 6 and af[6] != b[6]:
		var tip := recovery_tip(a.vitals(pid), "Health")
		a.feedback.emit(pid, "Health: %s.%s" % [af[6], "" if tip.is_empty() else " " + tip[1]])
	if af.size() > 5 and b.size() > 5 and af[5] != b[5] and af[5] != "":
		var groups: Dictionary = Survival.cfg("nutrition")["groups"]
		for g in af[5].split(","):
			if not b[5].split(",").has(g):
				a.feedback.emit(pid, "%s." % groups[g]["low_name"])


## What is making player pid cold right now, from what the survival code
## already knows (the Stone Age playtest, 2026-12-24: dry on land the warning
## still said "Get out of water"). Any of "water" (standing in it), "wet"
## (wet clothes), "wind" (wind chill), "air" (the air alone is colder than
## you need), "clothes" (nothing warmer on than the rough starting clothes)
## and "no_fire" (no fire's warmth reaching you). Reads only; also works on
## a client's replica, which has the world, the clock and the vitals.
static func cold_causes(a: GameAuthority, pid: int) -> PackedStringArray:
	var out := PackedStringArray()
	if not a.players.has(pid):
		return out
	var v := a.vitals(pid)
	var worn := Inventory.worn_stacks(a.inventory(pid))
	var warmth := a.warmth_breakdown(pid)
	if a.water_depth(pid) > 0.0:
		out.append("water")
	if not Survival.wet_stage(v).is_empty():
		out.append("wet")
	if float(warmth.get("wind", 0.0)) < -0.05:
		out.append("wind")
	if a.air_c(pid) < Survival.comfort_c(v, worn):
		out.append("air")
	if Clothing.comfort_shift(worn, 0.0) >= Clothing.comfort_shift(Inventory.starting_clothes(), 0.0) - 0.001:
		out.append("clothes")
	if float(warmth.get("fire", 0.0)) <= 0.0:
		out.append("no_fire")
	return out


## The cold warning built from what is making you cold (cold_causes): each
## cause named once, with the advice that answers it. With no causes known
## (a caller that can't tell, or cold from hunger alone) it gives the short
## general advice, never "get out of water" for a player who isn't in it.
static func cold_tip(causes: PackedStringArray) -> String:
	var why := PackedStringArray()
	var todo := PackedStringArray()
	if causes.has("water"):
		why.append("you are standing in water")
		todo.append("get out of the water")
	if causes.has("wet"):
		why.append("your clothes are wet")
		todo.append("dry off")
	if causes.has("wind"):
		why.append("the wind is chilling you")
		todo.append("get out of the wind")
	if causes.has("air"):
		why.append("the air is cold")
	if causes.has("clothes"):
		why.append("you have little on")
		todo.append("put on warmer clothes")
	if causes.has("no_fire"):
		why.append("you have no fire near")
		todo.append("warm up by a fire")
	elif not causes.is_empty():
		todo.append("get closer to the fire or build it up")
	if why.is_empty():
		return "Your body is cold. Warm up by a fire or in a shelter."
	if todo.is_empty():
		todo.append("warm up by a fire or in a shelter")
	var advice := _and_list(todo)
	return "Your body is cold: %s. %s." % [_and_list(why), advice.substr(0, 1).to_upper() + advice.substr(1)]


## "a", "a and b", "a, b and c".
static func _and_list(parts: PackedStringArray) -> String:
	if parts.size() <= 1:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[parts.size() - 1]


## [action, explanation] for the current stage of a meter. Both the host's
## stage-change messages and the persistent HUD action use these same hints.
## Normal/recovered stages need no advice. No rates or thresholds are changed.
## cold: what is making the player cold (cold_causes), for the Body line.
static func recovery_tip(v: Dictionary, meter: String, cold := PackedStringArray()) -> Array:
	match meter:
		"Body":
			if not Survival.temp_stage(v).is_empty():
				if float(v["core"]) > float(Survival.cfg("body")["normal_c"]):
					return ["Cool down", "Your body is too hot. Get into shade, take off heavy clothes, rest, drink, and wet yourself or wade into water."]
				return ["Warm up", cold_tip(cold)]
		"Water":
			if not Survival.water_stage(v).is_empty():
				return ["Drink fresh water", "Your water reserves are low. Hold E at fresh water or drink from a filled container."]
		"Food":
			if not Survival.food_stage(v).is_empty():
				if float(v["stomach"]) >= float(Survival.cfg("nutrition")["stomach_size"]) - 10.0:
					return ["Wait for digestion", "Your energy is low but your stomach is full. Wait before eating more."]
				return ["Eat food", "Your energy is low. Forage for edible plants or cook food; hold right click to eat."]
		"Exhaustion":
			if not Survival.rest_stage(v).is_empty() and not bool(v.get("asleep", false)):
				return ["Sleep somewhere warm", "Too many hours awake. Find a warm, sheltered spot and press Z to sleep."]
		"Clothes":
			if not Survival.wet_stage(v).is_empty():
				return ["Dry off", "Wet clothes make you need more warmth. Leave the water or rain and dry by a fire."]
		"Health":
			if not Survival.health_stage(v).is_empty():
				var blocked := PackedStringArray()
				if FoodPoisoning.is_ill(v):
					blocked.append("illness")
				if not Survival.water_stage(v).is_empty():
					blocked.append("thirst")
				var food := Survival.food_stage(v)
				if not food.is_empty() and not bool(food.get("heals", false)):
					blocked.append("very low food")
				if float(v["core"]) < float(Survival.cfg("body")["shiver_below"]):
					blocked.append("cold")
				if not bool(SummerHeat.hot_stage(v).get("heals", true)):
					blocked.append("overheating")
				if not Survival.rest_stage(v).is_empty() and not bool(v.get("asleep", false)):
					blocked.append("exhaustion")
				if not blocked.is_empty():
					return ["Treat illness" if blocked.has("illness") else "Meet survival needs", "Natural healing is blocked by " + ", ".join(blocked) + ". Treat those needs first."]
				return ["Recover health", "Health returns slowly while warm, fed, hydrated and rested. Avoid further harm."]
	return []


## Show a single persistent next action. Urgent stages that prevent sprinting
## come before early warnings; temperature, water, food and sleep are checked
## in that order within a tier. Other active meters remain visible.
## cold: what is making the player cold (cold_causes), for the Body line.
static func next_recovery(v: Dictionary, cold := PackedStringArray()) -> Array:
	var meters := [["Body", Survival.temp_stage(v)], ["Water", Survival.water_stage(v)],
		["Food", Survival.food_stage(v)], ["Exhaustion", Survival.rest_stage(v)]]
	for urgent in [true, false]:
		for pair in meters:
			var stage: Dictionary = pair[1]
			if stage.is_empty() or (not bool(stage.get("sprint", true))) != urgent:
				continue
			var tip := recovery_tip(v, pair[0], cold)
			if not tip.is_empty():
				return [tip[0], tip[1], urgent]
	var health := recovery_tip(v, "Health")
	if not health.is_empty():
		return [health[0], health[1], not bool(Survival.health_stage(v).get("sprint", true))]
	var wet := recovery_tip(v, "Clothes")
	if not wet.is_empty():
		return [wet[0], wet[1], false]
	return []


## While every player sleeps, time runs faster.
static func update_time_scale(a: GameAuthority) -> void:
	if a.clock == null:
		return
	var all_asleep := false
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue   # an out player (one life) can't sleep, so doesn't hold the night back
		if not bool(a.players[pid]["vitals"].get("asleep", false)):
			all_asleep = false
			break
		all_asleep = true
	a.clock.time_scale = float(Survival.cfg("fatigue")["sleep_time_scale"]) if all_asleep else 1.0


## Death: everything carried stays where the player fell (but worn clothes
## and the map slot, which stay with you); they start again
## on their camp's bed (HomeCamp) or at their spawn point, with fresh meters.
static func die(a: GameAuthority, pid: int, cause: String) -> void:
	if OneLife.is_out(a, pid):
		return   # already out of a one-life world: they die only once
	var p: Dictionary = a.players[pid]
	var at: Vector3 = p["pos"]
	var inv := a.inventory(pid)
	# Worn clothes never drop (Block, Q60): you respawn wearing them. Carried
	# starting clothes go back on if their slot is free.
	var kept: Array = (inv.get("worn", []) as Array).duplicate()
	Maps.on_death(a, pid)   # maps that don't age are damaged (Block, Q73)
	# The map slot stays with you (Block, 2026-12-22), and its map marks
	# where you fell, so you can find your things again.
	var kept_map = Inventory.get_slot(inv, Inventory.MAP_SLOT)
	var fell_marked := Maps.mark_auto(a, pid, "fell", at)
	# Tools hanging on the belt are carried things: they drop; the belt stays.
	var belt_addrs: Array[String] = []
	for i in Belt.hangs(inv).size():
		belt_addrs.append("belt:%d" % i)
	# Everything else carried is heaped beside your body where you fell
	# (Remains; Block, question 95501).
	var dropped: Array = []
	for addr in ["back:0", "offhand:0"] + hotbar_addrs(inv) + belt_addrs:
		var st = Inventory.get_slot(inv, addr)
		if st == null:
			continue
		if GameData.item(st["item"]).has("starting"):
			var wi := Inventory.WORN_SLOTS.find(str(GameData.item(st["item"]).get("wear", "")))
			if wi >= 0 and wi < kept.size() and kept[wi] == null:
				kept[wi] = st
			continue
		dropped.append(st)
	Remains.leave(a, pid, at, dropped)
	for i in Belt.hangs(inv).size():
		Belt.hangs(inv)[i] = null
	var fresh := Inventory.create()
	if not kept.is_empty():
		fresh["worn"] = kept
	fresh["map"][0] = kept_map
	BagRules.carry_over(inv, fresh)
	p["inv"] = fresh
	p["vitals"] = Survival.respawn_vitals()
	Classes.refit(a, pid)   # the class's own tunic again, and its traits on the vitals
	# Wake on your camp's bed while it is still a camp (HomeCamp; Block,
	# 2026-12-20), else at the spawn point.
	var wake := HomeCamp.respawn_at(a, pid)
	# A hauler's traces drop and a canoe is left where you fell: moving the
	# player to where they wake would otherwise drag the hauler and its load
	# there with them (Haulers.follow), and keep the canoe's seat taken.
	Haulers.unhitch(a, pid)
	Lifting.drop(a, pid, at)   # a basket or box carried in both hands is set down where they fell
	Canoes.get_out(a, pid)
	if p.has("tread"):
		Treadwheels.step_out(a, pid)   # a treadwheel is left standing still where you fell
	p["pos"] = wake["pos"]
	p["woke_at_camp"] = bool(wake["camp"])
	p["move_m"] = 0.0
	p["active_until"] = -1.0
	# How long this life lasted, for the death screen (DeathScreen; Kyle,
	# 2026-12-20). A save from before "life_start_h" knows only the first life.
	if a.clock != null:
		var start := float(p.get("life_start_h", GameClock.START_HOUR if int(p.get("deaths", 0)) == 0 else -1.0))
		p["last_life_h"] = a.clock.hours - start if start >= 0.0 else -1.0
		p["life_start_h"] = a.clock.hours
	p["deaths"] = int(p.get("deaths", 0)) + 1
	var map_line := ""
	if kept_map != null:
		map_line = " Your %s stays with you%s." % [ItemDefs.item_name(str(kept_map["item"])).to_lower(), ", marked where you fell" if fell_marked else ""]
	a.feedback.emit(pid, "You died of %s. Your clothes stay on you; everything you carried lies heaped beside your body where you fell (%d, %d).%s" % [cause_text(cause), roundi(at.x), roundi(at.z), map_line])
	if str(wake["lost"]) != "":
		a.feedback.emit(pid, str(wake["lost"]) + " You wake where you first started.")
	a.inventory_changed.emit(pid)
	OneLife.on_death(a, pid, cause, at)   # one life: this player is out, and the world ends with the last (Block, questions 1062 and 1390)
	PlaytestLog.death(pid, cause, at, a.clock.hours if a.clock != null else -1.0, int(p["deaths"]))
	a.player_died.emit(pid, cause, at)
	if a.far_entities:
		FarEntities.arrive(a.world, a.entities, p["pos"])   # waking far away: the trees there are back at once
	a.player_respawned.emit(pid, p["pos"])
	update_time_scale(a)


## What a death's cause reads as after "You died of ".
const HARM_NAMES := {
	"bees": "bee stings", "cave_in": "a cave-in", "smoke": "smoke inhalation",
	"food_poisoning": "food poisoning", "bad_water": "drinking contaminated water",
	"weever": "a weever sting",
}


static func cause_text(cause: String) -> String:
	if cause.begins_with(Pvp.CAUSE):
		return Pvp.cause_text(cause)   # killed by another player (PvP, Kyle)
	if HARM_NAMES.has(cause):
		return HARM_NAMES[cause]
	if not Animals.spec(cause).is_empty():
		var animal := Animals.name_of({"species": cause}).to_lower()
		return ("an " if animal.left(1) in "aeiou" else "a ") + animal
	return {"hypothermia": "the cold (hypothermia)", "thirst": "thirst", "starvation": "starvation",
		"illness": "illness", "drowning": "drowning", "burns": "burns (you stood in a fire)", "fall": "a fall", "heatstroke": "heatstroke",
		"bandit": "the ash-marked (bandits)", "person": "a band's people (you fought them)"}.get(cause, cause)


static func hotbar_addrs(inv: Dictionary) -> Array:
	var out := []
	for i in Inventory.hotbar_size(inv):
		out.append("hotbar:%d" % i)
	return out


## Drink a sip from the water cell `mc` (aimed at with E).
static func drink(a: GameAuthority, pid: int, mc: Vector3i) -> Dictionary:
	if not a.players.has(pid) or a._asleep(pid):
		return a._fail(pid, "")
	if a.world.get_micro(mc.x, mc.y, mc.z) != VoxelDefs.WATER:
		return a._fail(pid, "There's no water there.")
	if not Sea.water_left(a.world, mc.x, mc.y, mc.z):
		return a._fail(pid, "The tide has gone out there.")
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away to drink.")
	var iced := Ice.fill_refuse(a, pid, mc)
	if iced != "":
		return a._fail(pid, iced)
	if HotSprings.hot_water_at(a.world, mc.x >> 1, mc.z >> 1):
		return a._fail(pid, HotSprings.refuse_water())
	if Salt.is_brine_water(a.world, mc.x >> 1, mc.z >> 1):
		# A salt spring (question 2010) or the sea (question 2452).
		return a._fail(pid, Salt.refuse_drink(not SaltSprings.brine_at(a.world, mc.x >> 1, mc.z >> 1)))
	var hy := Survival.cfg("hydration")
	var now: int = a.now_ms.call()
	if now - int(a.players[pid]["last_sip"]) < int(float(hy["sip_seconds"]) * 1000.0 * 0.9):
		return {"ok": false, "reason": "rate"}
	var v := a.vitals(pid)
	if float(v["water"]) >= 99.5:
		return a._fail(pid, "You're not thirsty.")
	a.players[pid]["last_sip"] = now
	Survival.drink(v)
	var unsafe := UnsafeWater.is_unsafe(a.world, mc.x >> 1, mc.z >> 1)
	UnsafeWater.sip(v, unsafe)   # any sickness shows hours later (question 2024)
	return {"ok": true, "action": "drink", "water": float(v["water"]), "unsafe": unsafe}


## Eat one portion of the food in slot `addr` ("" = the selected hotbar slot).
static func eat(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	if not a.players.has(pid) or a._asleep(pid):
		return a._fail(pid, "")
	if addr == "":
		addr = Inventory.selected_addr(a.inventory(pid))
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st != null and Remedies.is_remedy(st["item"]) and not Survival.is_food(st["item"]):
		return use_remedy(a, pid, addr, st)
	if st == null or not Survival.is_food(st["item"]):
		return a._fail(pid, "Select some food to eat it.")
	var item: String = st["item"]
	var v := a.vitals(pid)
	var meal := Salting.meal(st, Stews.food_of_stack(st))   # a stew's own values, else the item's; salted fills more (question 2016)
	var why := Survival.refuse_eat(v, item, meal)
	if why == "" and not Stews.in_bowl(st):   # a portion ladled into a bowl is eaten from it
		why = Bowls.eat_refusal(a, pid, item)
	if why != "":
		return a._fail(pid, why)
	var worth := Spoilage.worth(st)
	var bad := Spoilage.spoiled(st)
	var name := Spoilage.display_name(st, Mushrooms.name_for(a, pid, item) if Mushrooms.is_mushroom(item) else ItemDefs.stack_name(st)).to_lower()
	Inventory.remove(a.inventory(pid), addr, 1)
	Stews.return_bowl(a, pid, addr, st)   # the empty bowl stays in your hand (question 2004)
	Survival.eat(v, item, worth, meal)
	var salt_heal := Salting.eat_heal(st) * worth   # salted food heals a little (question 4021)
	if salt_heal > 0.0:
		Survival.hurt(v, -salt_heal)
	var kcal := float(meal["kcal"]) * worth
	if bad > 0.0:
		# Partly spoiled and not boiled: it makes you ill (decided by Block),
		# some hours later (food poisoning, Block, question 2024).
		FoodPoisoning.start(v, "spoiled", bad, item)
	a.inventory_changed.emit(pid)
	var msg := "You eat the %s (%+d kcal%s)." % [name, roundi(kcal), ", salted: more filling and a little healing" if Salting.eat_bonus(st) > 0.0 or salt_heal > 0.0 else ""]
	if bad > 0.0:
		msg += "  It tastes off."
	msg += WildFoods.after_eating(a, pid, v, item)
	msg += SeaBlooms.after_eating(v, st, item)   # shellfish from a bloom, acid weed
	msg += Mushrooms.after_eating(a, pid, v, item)
	Stews.after_eating(v, st)   # a poisonous mushroom in the pot poisons the stew
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "eat", "item": item, "spoiled": bad}


## Use one healing remedy from slot `addr` (Remedies; through request_eat).
static func use_remedy(a: GameAuthority, pid: int, addr: String, st: Dictionary) -> Dictionary:
	var item: String = st["item"]
	var v := a.vitals(pid)
	var why := Remedies.refusal(v, item)
	if why != "":
		return a._fail(pid, why)
	var q := float(st.get("q", Quality.NONE))
	var msg := Remedies.use(v, item, q if q >= 0.0 else 50.0, PoorBatch.worth(st))
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, msg)
	return {"ok": true, "action": "remedy", "item": item}


## Lie down and sleep where you are (Z). Time runs faster once every player
## is asleep. Rested, you stay asleep (Block, 2026-12-28) until too cold, parched or starving, or request_wake.
static func sleep(a: GameAuthority, pid: int, bed := Vector3i(0, -1, 0)) -> Dictionary:
	if not a.players.has(pid):
		return a._fail(pid, "")
	var v := a.vitals(pid)
	if a._asleep(pid):
		return a._fail(pid, "")
	var fa := Survival.cfg("fatigue")
	if float(v["awake"]) < float(fa["min_to_sleep"]):
		return a._fail(pid, "You're not exhausted enough to sleep yet.")
	if float(v["core"]) < float(fa["sleep_min_core_c"]):
		return a._fail(pid, "Too cold to sleep. Warm up first: sit by a fire.")
	if water_depth(a, pid) > 0.0:
		return a._fail(pid, "You can't sleep in the water.")
	var theirs := CampWelcome.lie_down(a, pid, Vector3(bed) + Vector3(0.5, 0.5, 0.5) if bed.y >= 0 else a.players[pid]["pos"])
	if theirs != "":
		return a._fail(pid, theirs)   # a camp's bed is for its friends
	var res := {"ok": true, "action": "sleep"}
	if bed.y >= 0:
		# E on bedding (asked for by Kyle, 2026-12-20): lie down on it, in its
		# middle, so the bed counts wherever you stood beside it.
		var lie := Shapes.lie_point(a.world, bed)
		a.players[pid]["pos"] = lie
		res["lie_at"] = lie
	v["asleep"] = true
	v["bedding"] = Shapes.on_bedding(a, a.players[pid]["pos"])
	v["bedding_c"] = Shapes.bedding_c(a, a.players[pid]["pos"])
	v["bed_rest"] = Shapes.bed_rest(a, a.players[pid]["pos"])
	v["sleep_from"] = float(v["awake"])   # the pace that clears it in full_rest_hours (Survival.rest_per_hour)
	update_time_scale(a)
	return res


## E on a bedding piece at block b: lie down on it and sleep (Kyle,
## 2026-12-20). Same rules as Z, but you lie on the bed.
static func sleep_in_bed(a: GameAuthority, pid: int, b: Vector3i) -> Dictionary:
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.1, 0.5)):
		return a._fail(pid, "Too far away.")
	var lie := Shapes.lie_point(a.world, b)
	if VoxelDefs.solid(a.world.get_block(floori(lie.x), floori(lie.y) + 1, floori(lie.z))):
		return a._fail(pid, "No room to lie down here.")
	return sleep(a, pid, b)


static func wake(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid) or not a._asleep(pid):
		return a._fail(pid, "")
	a.vitals(pid)["asleep"] = false
	a.vitals(pid).erase("bedding")
	a.vitals(pid).erase("bedding_c")
	a.vitals(pid).erase("bed_rest")
	a.vitals(pid).erase("sleep_from")
	update_time_scale(a)
	a.feedback.emit(pid, "You get up.")
	return {"ok": true, "action": "wake"}


## "Exhausted, mild hypothermia": the states that hold the player back now.
static func body_summary(a: GameAuthority, pid: int) -> String:
	var v := a.vitals(pid)
	var parts := PackedStringArray()
	for pair in [[Survival.rest_stage(v), "craft"], [Survival.temp_stage(v), "craft"], [Survival.water_stage(v), "craft"],
			[Survival.food_stage(v), "craft"], [Remedies.acting_health_stage(v), "craft"]]:
		var st: Dictionary = pair[0]
		if not st.is_empty() and float(st.get("craft", 1.0)) < 0.999:
			parts.append(st["name"])
	var groups: Dictionary = Survival.cfg("nutrition")["groups"]
	for g in Survival.low_groups(v):
		if float(groups[g].get("craft", 1.0)) < 0.999:
			parts.append(groups[g]["name"].to_lower() + " low")
	return ", ".join(parts).to_lower()


## Debug (F6): fill every meter and warm the player up.
static func debug_refill(a: GameAuthority, pid: int) -> void:
	var v := Survival.new_vitals()
	v["water"] = 100.0
	v["awake"] = 0.0
	a.players[pid]["vitals"] = v
	update_time_scale(a)
