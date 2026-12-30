class_name HudStatus
## Status badges for the HUD: the conditions acting on the player right now
## that the survival meters don't already show as a stage (losing or gaining
## heat, warmth sources, load, low nutrient groups, sleep). Pure functions of
## the player's state, so the smoke test can check them without a scene.
## Each badge is [text, colour, tooltip]. Numbers go through Units.

const GOOD := Color(0.45, 0.8, 0.45)
const WARN := Color(0.95, 0.75, 0.3)
const BAD := Color(0.9, 0.35, 0.25)
const COLD := Color(0.45, 0.65, 0.95)
const WARM := Color(0.98, 0.62, 0.3)


## v: the player's vitals; felt_c: air plus warmth; warmth: source -> °C;
## load_speed: carry speed factor (1 = unhindered); sprint_ok: load allows sprinting;
## worn: worn clothing stacks (Inventory.worn_stacks).
## smoky: standing in a closed room filled with smoke (Smokehouses.indoor_smoke).
## cold: what is making the player cold (PlayerSurvival.cold_causes), for the Warm up advice.
static func badges(v: Dictionary, felt_c: float, warmth: Dictionary, load_speed := 1.0, sprint_ok := true, worn: Variant = null, smoky := false,
		cold := PackedStringArray()) -> Array:
	var out := []
	if smoky:
		out.append(["Smoky", BAD, "A fire is burning in this closed room with no chimney: the smoke slowly costs health. Get out, let the fire die or build a chimney block into the wall or roof."])
	var need := Survival.comfort_c(v, worn)
	var core := float(v["core"])
	var normal := float(Survival.cfg("body")["normal_c"])
	if felt_c < need - 0.05:
		# "get dry" only when wet (the second Stone Age playtest, 2026-12-24).
		var dry := ", get dry," if cold.has("wet") or cold.has("water") else ","
		out.append(["Losing heat", COLD if core >= float(Survival.cfg("body")["shiver_below"]) else BAD,
			"The air feels %s; you need %s to stay warm. Find a fire or shelter%s or keep moving." % [
				Units.temp(felt_c, 0), Units.temp(need, 0), dry]])
	elif core < normal - 0.05:
		out.append(["Warming up", GOOD, "Warm enough here: your body is warming back toward %s." % Units.temp(normal, 0)])
	# Body heat running hot (Block, questions 2503 and 3630).
	if SummerHeat.heating(v):
		out.append(["Heating up", BAD if not SummerHeat.hot_stage(v).is_empty() else WARN,
			"The heat on you feels like %s: sun, clothes and work are heating your body. Get into shade, take off heavy clothes, rest or get wet." % Units.temp(float(v["heat_c"]), 0)])
	elif core > normal + 0.05:
		out.append(["Cooling down", GOOD, "Cool enough here: your body is cooling back toward %s." % Units.temp(normal, 0)])
	for k in warmth:
		var c := float(warmth[k])
		if c > 0.0:
			out.append(["%s %s" % [String(k).capitalize(), Units.temp_diff(c, 0, true)], WARM,
				"%s adds %s to the air you feel." % [String(k).capitalize(), Units.temp_diff(c, 0)]])
		elif c < -0.05:   # wind (Weather), or a shelter keeping a hot day out
			out.append(["%s %s" % [String(k).capitalize(), Units.temp_diff(c, 0, true)], COLD,
				"%s takes %s off the air you feel." % [String(k).capitalize(), Units.temp_diff(-c, 0)]])
	if load_speed < 0.999:
		out.append(["Heavy load", WARN if sprint_ok else BAD,
			"Your load slows you to %s speed%s." % [Percent.of(load_speed), "" if sprint_ok else " and stops you sprinting"]])
	var groups: Dictionary = Survival.cfg("nutrition")["groups"]
	for g in Survival.low_groups(v):
		out.append(["Low %s" % String(groups[g]["name"]).to_lower(), WARN, String(groups[g]["low_name"])])
	for b in FoodPoisoning.badges(v):
		out.append([b[0], BAD, b[1]])
	if Remedies.mend_left(v) > 0.0:
		out.append(["Mending", GOOD, "A remedy is working: about %d more health is coming back." % roundi(Remedies.mend_left(v))])
	if Remedies.eased(v):
		out.append(["Aches eased", GOOD, "Willow bark eases the aches: being Unwell or Sick doesn't slow you or spoil your work for about %d more game hours." % ceili(float(v["eased_h"]))])
	if FallDamage.sprained(v):
		out.append(["Sprained ankle", BAD, "You hurt your ankle in a fall: you limp (%s speed) and can't sprint for about %d more game hours. Only time heals it." % [
			Percent.of(float(FallDamage.effect(v)["speed"])), ceili(FallDamage.sprain_left(v))]])
	for b in Frostbite.badges(v):
		out.append([b[0], BAD if b[2] else COLD, b[1]])
	# Keep an actionable reminder after the stage-change toast disappears.
	# The smoke and breath warnings already give more immediate instructions.
	if not smoky and float(v.get("breath", 100.0)) > 30.0:
		var next := PlayerSurvival.next_recovery(v, cold)
		if not next.is_empty():
			out.append([next[0], BAD if next[2] else WARN, next[1]])
	if v.get("asleep", false):
		out.append(["Asleep", GOOD, PadPrompts.words("Time runs faster while you sleep. Z gets you up.")])
	return out


## The badges for player pid, read from the authority (also a client's
## replica), as the HUD shows them.
static func of(a: GameAuthority, pid: int) -> Array:
	var inv := a.inventory(pid)
	return badges(a.vitals(pid), a.felt_c(pid), a.warmth_breakdown(pid), a.load_speed_factor(pid), a.can_sprint_load(pid),
		Inventory.worn_stacks(inv), bool(a.players.get(pid, {}).get("smoky", false)), PlayerSurvival.cold_causes(a, pid))


## The badges spelled out, one per line, for the Tab panel: while playing
## the mouse is captured, so the chips' tooltips can't be hovered (the night-3
## path review, 2026-12-24). "" with no badges.
static func explained(badge_list: Array) -> String:
	var lines := PackedStringArray()
	for b in badge_list:
		lines.append("• %s: %s" % [str(b[0]), str(b[2])])
	return "\n".join(lines)

