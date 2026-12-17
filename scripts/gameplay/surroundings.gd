class_name Surroundings

## The inventory's Surroundings panel (Block's shelter decisions, "Player
## feedback"): weather, temperature, date, season, region and structure
## status where the player stands. Read only.
##
## Hooks for systems not built yet (FIRST DRAFT): weather is always clear
## and the season always early spring until world generation phase 2 brings
## seasons, weather and latitude climates; then `weather` and `season` should
## read them and `region` the player's latitude. The structure status comes
## from `Shelters.evaluate`, which M5's room evaluation replaces.

const BIOME_NAMES := {
	"lowland_forest": "Lowland forest",
	"open_plains": "Open plains",
	"conifer_hills": "Conifer hills",
}
## The one climate the world has today (early spring, temperate).
const REGION := "Temperate lowlands"
const SEASON := "Early spring"
const WEATHER := "Clear and dry"


## {"weather", "air_c", "felt_c", "day", "time", "season", "region", "biome",
##  "structure": Shelters.evaluate(...)}
static func report(a: GameAuthority, pid: int) -> Dictionary:
	var pos: Vector3 = a.players[pid]["pos"]
	var biome := WorldGenerator.new(a.world, a.world.world_seed).biome_at(pos.x, pos.z)
	var h := a.clock.hour_of_day()
	var st := Shelters.evaluate(a.world, pos, true)
	if st.has("interior"):   # a closed room: is it a cellar or a smokehouse?
		st["cellar"] = Cellars.status_text(a.world, st["room"], a.air_c())
		st["smokehouse"] = Smokehouses.status_text(a, st["room"], st["interior"])
	return {
		"weather": WEATHER,
		"air_c": a.air_c(),
		"felt_c": a.felt_c(pid),
		"day": a.clock.day(),
		"time": "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)],
		"season": SEASON,
		"region": REGION,
		"biome": biome,
		"structure": st,
	}


## The panel's text.
static func text(r: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append("Day %d, %s   %s" % [int(r["day"]), r["time"], r["season"]])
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
	lines.append("(Weather and seasons come later.)")
	return "\n".join(lines)
