class_name Surroundings

## The inventory's Surroundings panel (Block's shelter decisions, "Player
## feedback"): weather, temperature, date, season, region and structure
## status where the player stands. Read only.
##
## Weather and season come from Weather and Calendar (world generation
## phase 2, first draft). The region is still the one temperate climate until
## latitude climates exist (Climate.latitude_at). The structure status comes
## from `Shelters.evaluate`.

const BIOME_NAMES := {
	"lowland_forest": "Lowland forest",
	"open_plains": "Open plains",
	"conifer_hills": "Conifer hills",
}
## The one climate the world has today (temperate), until latitude climates.
const REGION := "Temperate lowlands"


## {"weather", "air_c", "felt_c", "day", "time", "season", "region", "biome",
##  "structure": Shelters.evaluate(...)}
static func report(a: GameAuthority, pid: int) -> Dictionary:
	var pos: Vector3 = a.players[pid]["pos"]
	var biome := WorldGenerator.new(a.world, a.world.world_seed).biome_at(pos.x, pos.z)
	var h := a.clock.hour_of_day()
	var st := Shelters.evaluate(a.world, pos, true)
	if st.has("interior"):   # a closed room: is it a cellar or a smokehouse?
		st["cellar"] = Cellars.status_text(a.world, st["room"], a.air_c(), a.clock.hours)
		st["smokehouse"] = Smokehouses.status_text(a, st["room"], st["interior"])
	var sh := Climate.season_hours(a.clock.hours)
	var w := Weather.report(a.clock.hours, Climate.latitude_at(a.world, pos))
	return {
		"weather": w["name"],
		"date": Calendar.date_text(sh),
		"daylight": "Sunrise %s, sunset %s" % [_clock(Calendar.sunrise_h(sh)), _clock(Calendar.sunset_h(sh))],
		"air_c": a.air_c(),
		"felt_c": a.felt_c(pid),
		"day": a.clock.day(),
		"time": "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)],
		"season": Calendar.month_name(sh),
		"region": REGION,
		"biome": biome,
		"structure": st,
	}


## The panel's text.
static func text(r: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append("Day %d, %s   %s" % [int(r["day"]), r["time"], r["season"]])
	if r.has("date"):
		lines.append("%s. %s" % [r["date"], r["daylight"]])
	lines.append("Weather: %s" % r["weather"])
	lines.append("Air %s, feels %s" % [Units.temp(float(r["air_c"]), 0), Units.temp(float(r["felt_c"]), 0)])
	lines.append("Region: %s, %s" % [r["region"], BIOME_NAMES.get(r["biome"], str(r["biome"]))])
	var s: Dictionary = r["structure"]
	lines.append("")
	lines.append("Structure: %s (%s)" % [s["name"], s["effect"]])
	var nx: Array = s["next"]
	if not nx.is_empty():
		lines.append("Next tier:")
		for t in nx:
			lines.append("  - " + str(t))
	if s.has("cellar"):
		lines.append("  - " + str(s["cellar"]))
	lines.append("  - " + str(s["smokehouse"]))
	return "\n".join(lines)


## "06:15" from an hour of the day.
static func _clock(h: float) -> String:
	var m := roundi(fposmod(h, 24.0) * 60.0)
	return "%02d:%02d" % [int(m / 60) % 24, m % 60]
