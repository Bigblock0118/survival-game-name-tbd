class_name GlanceIcons
## The small "at a glance" pictures (Block, 2026-12-28: "possibly small
## pictures to make things like temperature, season, time etc... easy to tell
## at a glance"), shared by the inventory screen and the HUD so both show the
## same picture for the same thing. Drawn by tools/ui/glance_icons.py into
## assets/ui/glance; shelter and warmth are the pack's own icons.

const ART := "res://assets/ui/glance/"
## Every picture here, by name.
const NAMES: Array[String] = ["dawn", "day", "dusk", "night", "spring", "summer", "autumn", "winter",
	"cloud", "rain", "snow", "storm", "wind", "air", "load"]
const TWILIGHT_H := 1.0   # dawn and dusk: this long each side of sunrise and sunset


## The picture called `name`: one of NAMES, or one of UiStyle's icons
## ("shelter", "warmth", "body"). null if there is none.
static func icon(name: String) -> Texture2D:
	if NAMES.has(name):
		return load(ART + name + ".png") as Texture2D
	return UiStyle.icon(name)


## "dawn", "day", "dusk" or "night" at a game time (`a.clock.hours`).
static func time_name(hours: float, lat := 0.0) -> String:
	var sh := Climate.season_hours(hours)
	var h := fposmod(hours, 24.0)
	var rise := Calendar.sunrise_h(sh, lat)
	var down := Calendar.sunset_h(sh, lat)
	if absf(h - rise) <= TWILIGHT_H:
		return "dawn"
	if absf(h - down) <= TWILIGHT_H:
		return "dusk"
	return "day" if h > rise and h < down else "night"


## "spring", "summer", "autumn" or "winter" at a game time.
static func season_name(hours: float) -> String:
	return Calendar.season(Climate.season_hours(hours))


## The sky of a Weather.report: "storm", "rain", "snow" or "cloud", and in
## clear or fair weather the time of day's own picture.
static func weather_name(w: Dictionary, hours: float, lat := 0.0) -> String:
	if bool(w.get("storm", false)):
		return "storm"
	if float(w.get("precip", 0.0)) > 0.0:
		return "snow" if str(w.get("kind", "rain")) == "snow" else "rain"
	if float(w.get("cloud", 0.0)) >= float(Weather.cfg()["names"]["cloudy_cloud"]):
		return "cloud"
	return time_name(hours, lat)


static func time_icon(hours: float, lat := 0.0) -> Texture2D:
	return icon(time_name(hours, lat))


static func season_icon(hours: float) -> Texture2D:
	return icon(season_name(hours))


static func weather_icon(w: Dictionary, hours: float, lat := 0.0) -> Texture2D:
	return icon(weather_name(w, hours, lat))
