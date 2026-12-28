class_name Surroundings

## The inventory's Surroundings panel (Block's shelter decisions, "Player
## feedback"): weather, temperature, date, season, region and structure
## status where the player stands. Read only.
##
## Weather and season come from Weather and Calendar (world generation
## phase 2, first draft); the region from the latitude (Climate.latitude_at,
## `region_name`). The structure status comes from `Shelters.evaluate`.

const BIOME_NAMES := {
	"lowland_forest": "Lowland forest",
	"open_plains": "Open plains",
	"conifer_hills": "Conifer hills",
	"wildwood": "Beech and linden wildwood",
	"mixed_forest": "Northern mixed forest",
	"taiga": "Taiga",
	"floodplain": "River floodplain",
	"moor": "Granite moor",
}
## Region names by latitude (degrees north of the start band): the first
## band whose `min_deg` the latitude reaches, from data/climate.json
## "regions".
static func region_name(lat: float) -> String:
	var out := ""
	for r in Climate.cfg("regions")["bands"]:
		if lat >= float(r["min_deg"]):
			out = String(r["name"])
	return out


## {"weather", "air_c", "felt_c", "day", "time", "season", "region", "biome",
##  "structure": Shelters.evaluate(...)}
static func report(a: GameAuthority, pid: int) -> Dictionary:
	var pos: Vector3 = a.players[pid]["pos"]
	var gen := WorldGenerator.new(a.world, a.world.world_seed)
	var biome := gen.biome_at(pos.x, pos.z)
	if WorldGenerator.on_floodplain(a.world, floori(pos.x), floori(pos.z)):
		biome = "floodplain"
	var wood := Woodlands.name_at(gen, pos.x, pos.z, biome)   # which kind of forest (Kyle, 2026-12-28)
	var h := a.clock.hour_of_day()
	var st := Shelters.evaluate(a.world, pos, true)
	var lat := Climate.latitude_at(a.world, pos)
	var cool := Climate.cool_at(a.world, pos)   # colder up high (question 3225)
	if st.has("interior"):   # a closed room: is it a cellar or a smokehouse?
		st["cellar"] = Cellars.status_text(a.world, st["room"], a.air_c(pid), a.clock.hours, lat, cool)
		st["smokehouse"] = Smokehouses.status_text(a, st["room"], st["interior"])
		st["limewash"] = LimeWash.status_text(st["room"])
		st["store_room"] = StoreRooms.status_text(a, st["room"], st["interior"], a.air_c(pid), a.clock.hours, lat, cool)
	var sh := Climate.season_hours(a.clock.hours)
	var where := Weather.place(a.world, pos)
	var w := Weather.report(a.clock.hours, lat, where)
	return {
		"weather": w["name"],
		"wind": Wind.at(a.clock.hours, where),
		"date": Calendar.date_text(sh),
		"daylight": "Sunrise %s, sunset %s" % [clock(Calendar.sunrise_h(sh, lat)), clock(Calendar.sunset_h(sh, lat))],
		# The raw figures the small pictures are chosen by (GlanceIcons).
		"clock_h": a.clock.hours,
		"lat": lat,
		"sunrise_h": Calendar.sunrise_h(sh, lat),
		"sunset_h": Calendar.sunset_h(sh, lat),
		"sky": w,
		"air_c": a.air_c(pid),
		"felt_c": a.felt_c(pid),
		"day": a.clock.day(),
		"time": "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)],
		"season": Calendar.month_name(sh),
		"region": region_name(lat),
		"biome": biome,
		"wood": wood,
		"structure": st,
		"ground": ground_text(a, pos, lat, cool),
		"camp": HomeCamp.status_text(a, pid),
	}


## Lying snow and ice where you stand ("" without either; question 200).
static func ground_text(a: GameAuthority, pos: Vector3, lat: float, cool := 0.0) -> String:
	var parts := PackedStringArray()
	var sn := Snow.describe(Snow.depth_cm(a.clock.hours, lat, cool))
	if sn != "":
		parts.append(sn)
	var ice := Ice.still_cm(a.clock.hours, lat, cool)
	match ThinIce.grade(ice):
		"safe":
			parts.append("ponds frozen hard (%s of ice)" % Units.small(ice))
		"run":
			parts.append("ponds frozen, thin yet: don't run on them (%s of ice)" % Units.small(ice))
		_:
			if ice > 0.0:
				parts.append("thin ice on the ponds, not safe to walk on")
	var deep := Ice.deep_cm(a.clock.hours, lat, cool)
	if deep >= float(Snow.cfg()["walk_cm"]):
		parts.append("lakes frozen over")
	elif ice > 0.0 and deep <= 0.0:
		parts.append("lakes still open")
	return ", ".join(parts)


## The panel's text.
static func text(r: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append("Day %d, %s   %s" % [int(r["day"]), r["time"], r["season"]])
	if r.has("date"):
		lines.append("%s. %s" % [r["date"], r["daylight"]])
	lines.append("Weather: %s" % r["weather"])
	if r.has("wind"):
		var wd: Dictionary = r["wind"]
		lines.append("Wind: %s, %s" % [Wind.describe(wd), Units.speed(float(wd["mean_ms"]))])
	if str(r.get("ground", "")) != "":
		lines.append("Ground: %s" % r["ground"])
	lines.append("Air %s, feels %s" % [Units.temp(float(r["air_c"]), 0), Units.temp(float(r["felt_c"]), 0)])
	lines.append("Region: %s, %s" % [r["region"], BIOME_NAMES.get(r["biome"], str(r["biome"]))])
	if str(r.get("wood", "")) != "":
		lines.append("Forest: %s" % r["wood"])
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
	if str(s.get("store_room", "")) != "":
		lines.append("  - " + str(s["store_room"]))
	lines.append("  - " + str(s["smokehouse"]))
	if str(s.get("limewash", "")) != "":
		lines.append("  - " + str(s["limewash"]))
	if r.has("camp"):   # where you wake after dying (HomeCamp)
		lines.append("")
		lines.append(str(r["camp"]))
	return "\n".join(lines)


## The inventory screen's Shelter column: what would make this place better and
## your camp. `all` lists every tier's needs; otherwise the next one, plus what
## a closed room you stand in can be.
static func shelter_text(r: Dictionary, all: bool) -> String:
	var lines := PackedStringArray()
	var s: Dictionary = r["structure"]
	var nx: Array = s["next"]
	if not nx.is_empty():
		if all:
			lines.append("Next tier:")
			for t in nx:
				lines.append("  - " + str(t))
		else:
			lines.append("Next: " + str(nx[0]))
	if all or s.has("interior"):
		for key in ["cellar", "store_room", "smokehouse", "limewash"]:
			if str(s.get(key, "")) != "":
				lines.append(str(s[key]))
	if r.has("camp"):
		lines.append(str(r["camp"]))
	return "\n\n".join(lines) if not all else "\n".join(lines)


## "06:15" from an hour of the day.
static func clock(h: float) -> String:
	var m := roundi(fposmod(h, 24.0) * 60.0)
	return "%02d:%02d" % [int(m / 60) % 24, m % 60]
