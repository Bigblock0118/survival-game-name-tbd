class_name Survival
extends RefCounted
## Survival meters (M3): body temperature, wetness, hydration, nutrition and
## fatigue. Pure static helpers over a per-player "vitals" Dictionary that the
## GameAuthority owns, steps and saves. Every number comes from
## data/survival.json.
##
## The authority advances vitals in fixed STEP_HOURS steps of game time, so
## the result depends only on game time and on what the player did, never on
## frame rate: a co-op host and a reloaded save get the same numbers.
##
## Hooks for later milestones: `warmth_c` in the step context is added to the
## air temperature you feel. Fire (M4) and shelter (M5) will feed it through
## GameAuthority.warmth_sources; today only the F6 debug stand-in does.

const STEP_HOURS := 1.0 / 60.0   # one game minute
const GROUPS := ["protein", "fat", "carbs", "greens"]


static func cfg(section: String) -> Dictionary:
	return GameData.survival_cfg(section)


# --- climate -------------------------------------------------------------------

## Air temperature (degrees C) at a game time: the season, the time of day
## and the weather (Climate; world generation phase 2). `lat` is degrees
## north of the start band (Climate.latitude_at).
static func air_c(hours: float, lat := 0.0, cool := 0.0) -> float:
	return Climate.air_c(hours, lat, cool)


# --- state -----------------------------------------------------------------------

static func new_vitals() -> Dictionary:
	var n := cfg("nutrition")
	var groups := {}
	for g in GROUPS:
		groups[g] = float(n["group_start"])
	return {"core": float(cfg("body")["normal_c"]), "wet": 0.0, "water": float(cfg("hydration")["start"]),
		"kcal": float(n["start_kcal"]), "groups": groups, "stomach": 0.0,
		"awake": float(cfg("fatigue")["start_awake"]), "asleep": false, "zero_water_h": 0.0, "starving_h": 0.0,
		"health": float(cfg("health")["start"]), "breath": 100.0, "drowning_h": 0.0}


## Meters after death: fresh warmth and rest, part-filled water and food.
static func respawn_vitals() -> Dictionary:
	var v := new_vitals()
	var r := cfg("respawn")
	v["water"] = float(r["hydration"])
	v["kcal"] = float(r["kcal"])
	v["awake"] = float(r["awake"])
	for g in GROUPS:
		v["groups"][g] = float(r["groups"])
	return v


# --- stages and effects ----------------------------------------------------------

## The worst stage whose "below" the value is under, or {}.
static func _stage_below(stages: Array, value: float) -> Dictionary:
	var found := {}
	for st in stages:
		if value < float(st["below"]):
			found = st
	return found


static func _stage_above(stages: Array, value: float) -> Dictionary:
	var found := {}
	for st in stages:
		if value > float(st["above"]):
			found = st
	return found


static func temp_stage(v: Dictionary) -> Dictionary:
	if float(v["core"]) > float(cfg("body")["normal_c"]):
		return SummerHeat.hot_stage(v)   # body heat running hot (Block, questions 2503 and 3630)
	return _stage_below(cfg("body")["stages"], float(v["core"]))


static func water_stage(v: Dictionary) -> Dictionary:
	return _stage_below(cfg("hydration")["stages"], float(v["water"]))


static func food_stage(v: Dictionary) -> Dictionary:
	return _stage_below(cfg("nutrition")["stages"], float(v["kcal"]))


static func rest_stage(v: Dictionary) -> Dictionary:
	return _stage_above(cfg("fatigue")["stages"], float(v["awake"]))


static func wet_stage(v: Dictionary) -> Dictionary:
	return _stage_above(cfg("wetness")["stages"], float(v["wet"]))


## Health (M4, decided by Block). Saves from before M4 spoilage have none:
## they start healthy.
static func health(v: Dictionary) -> float:
	return float(v.get("health", cfg("health")["start"]))


static func health_stage(v: Dictionary) -> Dictionary:
	return _stage_below(cfg("health")["stages"], health(v))


static func hurt(v: Dictionary, amount: float, cause := "") -> void:
	if amount > 0.0 and v.has(GodMode.KEY):
		return   # god mode (F6): nothing hurts
	var before := health(v)
	v["health"] = clampf(before - amount, 0.0, 100.0)
	# Smoke and poisoning are resolved in this survival step, before recovery.
	if cause != "" and before > 0.0 and health(v) <= 0.0:
		v["fatal_cause"] = cause


## Nutrient groups that are low right now.
static func low_groups(v: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var low := float(cfg("nutrition")["group_low"])
	for g in GROUPS:
		if float(v["groups"][g]) < low:
			out.append(g)
	return out


## Every effect that applies now: [stage dict, ...] including nutrient groups.
static func _effects(v: Dictionary) -> Array:
	var out := [temp_stage(v), water_stage(v), food_stage(v), rest_stage(v), Remedies.acting_health_stage(v), FallDamage.effect(v), SeaDangers.effect(v), Frostbite.effect(v)]
	var groups: Dictionary = cfg("nutrition")["groups"]
	for g in low_groups(v):
		out.append(groups[g])
	return out


static func _product(v: Dictionary, key: String) -> float:
	var m := 1.0
	for e in _effects(v):
		m *= float((e as Dictionary).get(key, 1.0))
	return m


## Movement speed multiplier from the body's state.
static func speed_mult(v: Dictionary) -> float:
	return _product(v, "speed")


static func can_sprint(v: Dictionary) -> bool:
	for e in _effects(v):
		if not bool((e as Dictionary).get("sprint", true)):
			return false
	return true


## Crafting quality multiplier (fatigue, cold hands, hunger...). It joins the
## recipe's process modifiers, so the 0.6-1.1 clamp still applies.
static func craft_mult(v: Dictionary) -> float:
	return _product(v, "craft")


static func fatigue_mult(v: Dictionary) -> float:
	var m := _product(v, "fatigue")
	if float(v["core"]) < float(cfg("body")["shiver_below"]):
		m *= 1.2
	return m


## The air temperature you need to be comfortable now (°C).
## worn: the worn clothing stacks (Inventory.worn_stacks), each lowering the
## warmth needed. null means the rough fibre starting clothes; body.comfort_c
## is the comfort temperature with nothing on (Block, Q61).
static func comfort_c(v: Dictionary, worn: Variant = null) -> float:
	var b := cfg("body")
	var c := float(b["comfort_c"])
	var on: Array = Inventory.starting_clothes() if worn == null else worn
	c += Clothing.comfort_shift(on, float(v.get("wet", 0.0)))
	c += float(cfg("wetness")["comfort_penalty_c"]) * float(v["wet"]) / 100.0
	for e in [food_stage(v)] + _low_group_defs(v):
		c += float((e as Dictionary).get("comfort_c", 0.0))
	if v.get("asleep", false) and not v.get("bedding", false):
		c += float(b["sleep_comfort_penalty_c"])   # bare ground; bedding (Shapes) spares it
	if v.get("asleep", false):
		c -= float(v.get("bedding_c", 0.0))   # a woven mat is warmer to lie on
	return c


static func _low_group_defs(v: Dictionary) -> Array:
	var out := []
	var groups: Dictionary = cfg("nutrition")["groups"]
	for g in low_groups(v):
		out.append(groups[g])
	return out


# --- stepping ----------------------------------------------------------------------

## Advance one player's vitals by `dt` game hours.
## ctx: {"air_c", "warmth_c", "activity" (0-1), "water_depth_m" (how deep the
## water is where the player stands, 0 when dry), "worn" (worn clothing
## stacks, Inventory.worn_stacks), "rain_wet_per_hour" (rain or snow falling
## on the player, Weather.wet_per_hour; 0 under cover), "dry_mult" (the wind
## drying a player out in it faster, Wind.dry_mult; 1 under cover), "sun_c"
## (the sun's heat on a player out in it, SummerHeat.sun_c: it counts as felt
## warmth for drying, and in the heat load that runs body heat hot,
## SummerHeat.heat_load_c; 0 under cover)}.
## Returns events: {"kind": "wake"|"collapse"|"death", "text", "cause"}.
static func step(v: Dictionary, dt: float, ctx: Dictionary) -> Array:
	var events := []
	if dt <= 0.0:
		return events
	var b := cfg("body")
	var hy := cfg("hydration")
	var nu := cfg("nutrition")
	var fa := cfg("fatigue")
	var we := cfg("wetness")
	var asleep: bool = v.get("asleep", false)
	var act: float = 0.0 if asleep else clampf(float(ctx.get("activity", 0.0)), 0.0, 1.0)
	var felt: float = float(ctx.get("air_c", 10.0)) + float(ctx.get("warmth_c", 0.0))
	var shivering: bool = float(v["core"]) < float(b["shiver_below"])

	# Wetness: water soaks you fast; out of it you dry with felt warmth.
	var depth := float(ctx.get("water_depth_m", 0.0))
	if depth > 0.0:
		var cap := wet_cap(depth)
		if float(v["wet"]) < cap:
			v["wet"] = minf(cap, float(v["wet"]) + float(we["soak_per_hour"]) * dt)
	# Rain and snow (Weather): slowly, up to a cap below soaked by water;
	# while it falls on you, you don't dry.
	var rain := float(ctx.get("rain_wet_per_hour", 0.0))
	if rain > 0.0 and depth <= 0.0:
		var rcap := float(GameData.climate("effects")["rain_wet_cap"])
		if float(v["wet"]) < rcap:
			v["wet"] = minf(rcap, float(v["wet"]) + rain * dt)
	elif depth <= 0.0 or float(v["wet"]) > wet_cap(depth):
		var dry_felt := felt + float(ctx.get("sun_c", 0.0))   # the summer sun dries you out in it (question 3533)
		var dry := (float(we["dry_base_per_hour"]) + float(we["dry_per_c_hour"]) * maxf(0.0, dry_felt)) * float(ctx.get("dry_mult", 1.0))
		v["wet"] = maxf(0.0, float(v["wet"]) - dry * dt)

	# Body temperature.
	var normal := float(b["normal_c"])
	var heat := act * float(b["exertion_heat_per_hour"])
	if shivering:
		heat += float(b["shiver_heat_per_hour"])
	var comfort := comfort_c(v, ctx.get("worn"))
	var d: float
	if felt < comfort:
		# Up to the neck in a hot spring's pool the cold air hardly reaches you (HotSprings).
		var soak_cover := soak_share(depth, float(ctx.get("water_c", 0.0)))
		d = heat - float(b["cool_per_c_hour"]) * (comfort - felt) * (1.0 - soak_cover * float(cfg("water")["hot"]["air_shelter"]))
	else:
		# Warmer air brings you back faster (a big fire close by), up to a cap.
		d = minf(float(b["warm_max_per_hour"]), float(b["warm_per_hour"]) + float(b["warm_per_c_hour"]) * (felt - comfort)) + heat
	# Cold water (Kyle, questions 93721 to 93724): its temperature by season
	# (ctx "water_c", ColdWater.water_c), less the share wet clothes keep off.
	var wc := float(ctx.get("water_c", cfg("water")["water_c"]))
	var chill := water_chill_per_hour(depth, wc) * (1.0 - ColdWater.clothes_keep(ctx.get("worn")) if depth > 0.0 else 1.0)
	d -= chill
	d += water_warm_per_hour(depth, wc)   # soaking in a hot spring's pool warms you (HotSprings)
	if float(v["core"]) <= normal:
		v["core"] = minf(normal, float(v["core"]) + d * dt)
	# Body heat runs hot in hot weather (Block, questions 2503 (a) and 3630 (c)).
	SummerHeat.step_body(v, dt, SummerHeat.heat_load_c(v, ctx) + soak_heat_c(depth, wc), chill)

	# Hydration.
	var drain := float(hy["drain_per_hour"]) + act * float(hy["exertion_drain_per_hour"])
	if asleep:
		drain *= float(hy["sleep_mult"])
	drain *= float(ctx.get("drain_mult", 1.0))   # the class (Classes "thirst")
	drain *= _product(v, "thirst")   # hot and overheating make you thirsty (body heat, question 2503)
	v["water"] = maxf(0.0, float(v["water"]) - drain * dt)
	v["zero_water_h"] = float(v["zero_water_h"]) + dt if float(v["water"]) <= 0.0 else 0.0

	# Nutrition: energy burn, nutrient fade, digestion.
	var burn := float(nu["burn_per_hour"]) + act * float(nu["exertion_burn_per_hour"])
	if shivering:
		burn += float(nu["shiver_burn_per_hour"])
	burn *= float(ctx.get("burn_mult", 1.0))   # the F6 Jimbo debuff (Jimbo.hunger_mult)
	v["kcal"] = maxf(0.0, float(v["kcal"]) - burn * dt)
	v["starving_h"] = float(v["starving_h"]) + dt if float(v["kcal"]) <= 0.0 else 0.0
	for g in GROUPS:
		v["groups"][g] = maxf(0.0, float(v["groups"][g]) - float(nu["group_fade_per_hour"]) * dt)
	v["stomach"] = maxf(0.0, float(v["stomach"]) - float(nu["digest_per_hour"]) * dt)

	# Fatigue (shown to the player as exhaustion).
	if asleep:
		v["awake"] = maxf(0.0, float(v["awake"]) - rest_per_hour(v) * dt)
		if float(v["core"]) < float(fa["wake_below_core_c"]):
			v["asleep"] = false
			v.erase("sleep_from")
			events.append({"kind": "wake", "text": "You wake up shivering: too cold to sleep here. Find a warm, sheltered spot near a fire and dry off if you're wet."})
		elif float(v["awake"]) <= 0.0 and (float(v["zero_water_h"]) > 0.0 or float(v["starving_h"]) > 0.0):
			# Rested, you may go on sleeping (Block, 2026-12-28), but not through dying of thirst or hunger.
			v["asleep"] = false
			v.erase("sleep_from")
			events.append({"kind": "wake", "text": "You wake rested, but parched or starving: you can't sleep any longer."})
	else:
		v["awake"] = float(v["awake"]) + (1.0 + act * float(fa["exertion_extra_per_hour"])) * fatigue_mult(v) * dt
		if float(v["awake"]) >= float(fa["collapse_hours"]):
			v["asleep"] = true
			v.erase("bed_rest")   # collapsed where you stood, not in a bed
			v["sleep_from"] = float(v["awake"])
			events.append({"kind": "collapse", "text": "Exhausted, you collapse and fall asleep where you stand."})

	# Breath (asked for by Block with swimming): it runs down while your head
	# is under water and comes back in the air; with none left you drown.
	var wa := cfg("water")
	var br0 := float(v.get("breath", 100.0))
	var br := br0
	if bool(ctx.get("head_under", false)):
		# Cold shock: fresh in cold water the breath goes in a gasp (ColdWater).
		br -= 100.0 * dt * 60.0 / (float(wa["breath_minutes"]) * ColdWater.breath_mult(v, wc))
	else:
		br += 100.0 * dt * 60.0 / float(wa["breath_recover_minutes"])
	br = clampf(br, 0.0, 100.0)
	v["breath"] = br
	v["drowning_h"] = float(v.get("drowning_h", 0.0)) + dt if br <= 0.0 else 0.0
	if br0 > 30.0 and br <= 30.0:
		events.append({"kind": "breath", "text": "You're running out of breath. Get to the surface!"})
	events.append_array(ColdWater.step(v, dt, depth, wc))   # time in cold water, numb arms
	events.append_array(FoodPoisoning.step(v, dt))   # spoiled food, raw shellfish, pond water, mushrooms
	if v.has("fatal_cause"):
		events.append({"kind": "death", "cause": v["fatal_cause"]})
		v.erase("fatal_cause")
		return events
	events.append_array(Remedies.step(v, dt))   # yarrow, moss, salve, willow bark
	events.append_array(FallDamage.step(v, dt))   # a sprained ankle heals with time (question 3291)
	events.append_array(SeaDangers.step(v, dt))   # a sea sting eases with time
	events.append_array(Frostbite.step(v, dt, felt, ctx.get("worn")))   # numb hands and feet (Kyle, 2026-12-28)
	# Heatstroke costs health (body heat, question 2503).
	var hot := SummerHeat.hot_stage(v)
	# Heatstroke is the cause only when its harm takes the last health, not when something earlier this step already had.
	var heat_hurt := hot.has("health_per_hour") and health(v) > 0.0
	if hot.has("health_per_hour"):
		hurt(v, float(hot["health_per_hour"]) * dt)
	# Health recovers slowly while fed, watered, warm and rested.
	# Mild hunger (a food stage with "heals") doesn't stop healing (Block, 2026-12-19).
	# Burned this minute (FireBurns): no healing while you stand in the fire.
	var burned := bool(v.get(FireBurns.MARK, false))
	v.erase(FireBurns.MARK)
	if not burned and not FoodPoisoning.is_ill(v) and (food_stage(v).is_empty() or bool(food_stage(v).get("heals", false))) and water_stage(v).is_empty() and float(v["core"]) >= float(b["shiver_below"]) \
			and (asleep or rest_stage(v).is_empty()) and bool(hot.get("heals", true)):
		v["health"] = minf(100.0, health(v) + float(cfg("health")["recover_per_hour"]) * dt)

	# Death.
	var cause := ""
	if health(v) <= 0.0:
		# Heatstroke when the hot stage that harms (Heatstroke) took the last of it, so the label and the stage agree.
		cause = "heatstroke" if heat_hurt else ("burns" if burned else "illness")
	elif float(v["core"]) <= float(b["fatal_below"]):
		cause = "hypothermia"
	elif float(v["zero_water_h"]) >= float(hy["fatal_hours_at_zero"]):
		cause = "thirst"
	elif float(v["starving_h"]) >= float(nu["fatal_hours_starving"]):
		cause = "starvation"
	elif float(v.get("drowning_h", 0.0)) * 60.0 >= float(wa["drown_minutes"]):
		cause = "drowning"
	if cause != "":
		events.append({"kind": "death", "cause": cause})
	return events


## How wet standing in water this deep (metres) gets you: 0 at the surface,
## Extra core cooling per game hour from standing or swimming in cold water
## (asked for by Block): full at soaked_depth_m, less the shallower you stand.
## water_c: the water's temperature (ColdWater.water_c); NAN uses water.water_c.
static func water_chill_per_hour(depth_m: float, water_c := NAN) -> float:
	if depth_m <= 0.0:
		return 0.0
	var w: Dictionary = cfg("water")
	var wc := float(w["water_c"]) if is_nan(water_c) else water_c
	var s := clampf(depth_m / float(cfg("wetness")["soaked_depth_m"]), 0.0, 1.0)
	return s * float(w["cool_per_c_hour"]) * maxf(0.0, float(w["skin_c"]) - wc)


## Core warming per game hour from standing or swimming in water warmer than
## the skin (a hot spring's pool, HotSprings): the mirror of the chill, full at
## soaked_depth_m, less the shallower you stand. Settings: water "hot".
static func water_warm_per_hour(depth_m: float, water_c := NAN) -> float:
	if depth_m <= 0.0 or is_nan(water_c):
		return 0.0
	var w: Dictionary = cfg("water")
	var s := clampf(depth_m / float(cfg("wetness")["soaked_depth_m"]), 0.0, 1.0)
	return s * float(w["hot"]["warm_per_c_hour"]) * maxf(0.0, water_c - float(w["skin_c"]))


## Degrees added to the body-heat load by soaking in hot water, so a soak in
## a hot summer overheats you (SummerHeat.heat_load_c).
static func soak_heat_c(depth_m: float, water_c := NAN) -> float:
	var s := soak_share(depth_m, water_c)
	if s <= 0.0:
		return 0.0
	var w: Dictionary = cfg("water")
	return s * (float(w["hot"]["heat_per_c"]) * (water_c - float(w["skin_c"])) + float(w["hot"]["wet_cancel_c"]))   # (hot water doesn't cool like wetness does)


## How far into water warmer than the skin you stand, 0 to 1 (0 in cool water
## or out of it): the share of the soak's effects.
static func soak_share(depth_m: float, water_c := NAN) -> float:
	if depth_m <= 0.0 or is_nan(water_c) or water_c <= float(cfg("water")["skin_c"]):
		return 0.0
	return clampf(depth_m / float(cfg("wetness")["soaked_depth_m"]), 0.0, 1.0)


## 100 at soaked_depth_m (chest height) or deeper.
static func wet_cap(depth_m: float) -> float:
	return 100.0 * clampf(depth_m / float(cfg("wetness")["soaked_depth_m"]), 0.0, 1.0)


# --- eating and drinking ----------------------------------------------------------

static func food_of(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("food", {})


static func is_food(item_id: String) -> bool:
	return not food_of(item_id).is_empty()


## "" if one portion fits in the stomach now, otherwise why not.
## food: the portion's own values when the stack carries them (a stew's
## "meal", Stews.food_of_stack); {} uses the item's.
static func refuse_eat(v: Dictionary, item_id: String, food: Dictionary = {}) -> String:
	var f := food if not food.is_empty() else food_of(item_id)
	if f.is_empty():
		return "You can't eat that."
	if GameData.item(item_id).has("eat_refuse"):
		return str(GameData.item(item_id)["eat_refuse"])
	if float(v["stomach"]) + float(f["bulk"]) > float(cfg("nutrition")["stomach_size"]) + 0.001:
		return "You're full. Wait a while before eating more."
	return ""


## Eat one portion (call refuse_eat first). `worth` (0-1) scales the food
## value: lower for boiled spoiled food and for spoiled food (Spoilage.worth).
static func eat(v: Dictionary, item_id: String, worth := 1.0, food: Dictionary = {}) -> void:
	var f := food if not food.is_empty() else food_of(item_id)
	var nu := cfg("nutrition")
	v["kcal"] = minf(float(nu["max_kcal"]), float(v["kcal"]) + float(f.get("kcal", 0.0)) * worth)
	for g in GROUPS:
		v["groups"][g] = minf(100.0, float(v["groups"][g]) + float(f.get(g, 0.0)) * worth)
	v["water"] = minf(100.0, float(v["water"]) + float(f.get("water", 0.0)))
	v["stomach"] = float(v["stomach"]) + float(f["bulk"])


static func drink(v: Dictionary) -> void:
	v["water"] = minf(100.0, float(v["water"]) + float(cfg("hydration")["sip_amount"]))


# --- readability ------------------------------------------------------------------

static func temp_name(v: Dictionary) -> String:
	var st := temp_stage(v)
	return cfg("body")["normal_name"] if st.is_empty() else st["name"]


static func water_name(v: Dictionary) -> String:
	var st := water_stage(v)
	return cfg("hydration")["normal_name"] if st.is_empty() else st["name"]


static func food_name(v: Dictionary) -> String:
	var st := food_stage(v)
	return cfg("nutrition")["normal_name"] if st.is_empty() else st["name"]


## Hours of exhaustion one hour asleep takes away. Sleep clears it all in
## full_rest_hours on the bare ground, however much there is (Block,
## 2026-12-20): the pace comes from the hours awake you lay down with
## (vitals "sleep_from", set here the first time it is asked), never slower
## than a full_rest_floor_h day, times a better bed's bed_rest (Kyle,
## 2026-12-20).
static func rest_per_hour(v: Dictionary) -> float:
	var fa := cfg("fatigue")
	if not v.has("sleep_from"):
		v["sleep_from"] = float(v["awake"])
	var from := maxf(float(v["sleep_from"]), float(fa["full_rest_floor_h"]))
	return from / float(fa["full_rest_hours"]) * float(v.get("bed_rest", 1.0))


static func rest_name(v: Dictionary) -> String:
	if v.get("asleep", false):
		return "Asleep"
	var st := rest_stage(v)
	return cfg("fatigue")["normal_name"] if st.is_empty() else st["name"]


static func health_name(v: Dictionary) -> String:
	var st := health_stage(v)
	return cfg("health")["normal_name"] if st.is_empty() else st["name"]


static func wet_name(v: Dictionary) -> String:
	var st := wet_stage(v)
	return "Dry" if st.is_empty() else st["name"]


## A short key that changes when any visible stage changes (for messages).
static func status_key(v: Dictionary) -> String:
	return "|".join([temp_name(v), water_name(v), food_name(v), rest_name(v), wet_name(v), ",".join(low_groups(v)), health_name(v)])


## Lines for an item's inspect text: what one portion gives.
static func describe_food(item_id: String, food: Dictionary = {}) -> PackedStringArray:
	var lines := PackedStringArray()
	var f := food if not food.is_empty() else food_of(item_id)
	if f.is_empty():
		return lines
	var groups: Dictionary = cfg("nutrition")["groups"]
	var parts := PackedStringArray()
	for g in GROUPS:
		if float(f.get(g, 0.0)) > 0.0:
			parts.append("%s +%d" % [groups[g]["name"].to_lower(), int(f[g])])
	if float(f.get("water", 0.0)) > 0.0:
		parts.append("water +%d" % int(f["water"]))
	lines.append("Food: %d kcal per portion%s; fills %d%% of the stomach" % [int(f["kcal"]),
		"" if parts.is_empty() else " (" + ", ".join(parts) + ")", int(f["bulk"])])
	var cooks: String = GameData.item(item_id).get("cooks_into", "")
	if cooks != "":
		lines.append("Better cooked: %s gives %d kcal (cooking comes with fire)" % [
			GameData.item(cooks)["name"].to_lower(), int(food_of(cooks).get("kcal", 0))])
	lines.append("Hold right click with it in hand to eat one")
	return lines
