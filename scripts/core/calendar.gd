class_name Calendar
extends RefCounted
## The calendar (world generation phase 2, seasons; first draft): seasons,
## months and day length from game hours, numbers in data/climate.json
## "calendar". Static and stateless, so anything that has the game time can
## ask (the sky, plants, crops, spoilage, the HUD), and co-op clients get the
## same answer as the host.
##
## A year is four seasons of 28 game days (Block, question 52), spring first;
## a season is about three months (Block), so a month is 28/3 days. Game
## hour 0 (00:00 on day 1) is `start_day` days into spring.
## `lat` arguments are degrees north of the start band (Climate.latitude_at);
## 0 is today's temperate climate.

## The sun's declination at midsummer (degrees): the sky's sun path.
const SUN_DECL_MAX_DEG := 23.44


static func cfg() -> Dictionary:
	return GameData.climate("calendar")


static func season_days() -> float:
	return float(cfg()["season_days"])


static func year_days() -> float:
	return season_days() * 4.0


static func month_days() -> float:
	return season_days() / float(cfg()["months_per_season"])


## Days since the first day of the first spring (fractional).
static func days_since_spring(hours: float) -> float:
	return float(cfg()["start_day"]) + hours / 24.0


## Day of the year, 0 to year_days() (fractional), from the first day of spring.
static func day_of_year(hours: float) -> float:
	return fposmod(days_since_spring(hours), year_days())


## Year number, from 1.
static func year(hours: float) -> int:
	return int(floor(days_since_spring(hours) / year_days())) + 1


## Season index: 0 spring, 1 summer, 2 autumn, 3 winter.
static func season_index(hours: float) -> int:
	return clampi(int(day_of_year(hours) / season_days()), 0, 3)


## "spring", "summer", "autumn" or "winter".
static func season(hours: float) -> String:
	return str((cfg()["seasons"] as Array)[season_index(hours)])


## How far through its season the day is, 0 to 1.
static func season_frac(hours: float) -> float:
	return fposmod(day_of_year(hours), season_days()) / season_days()


## Day of the season, from 1.
static func day_of_season(hours: float) -> int:
	return int(fposmod(day_of_year(hours), season_days())) + 1


## Month of the year, 0 (early spring) to 11 (late winter).
static func month(hours: float) -> int:
	var per := int(cfg()["months_per_season"])
	return clampi(int(day_of_year(hours) / month_days()), 0, per * 4 - 1)


## "Early spring", "Mid summer", ...
static func month_name(hours: float) -> String:
	var c := cfg()
	var per := int(c["months_per_season"])
	var parts: Array = c["month_parts"]
	var m := month(hours)
	var part := str(parts[mini(m % per, parts.size() - 1)])
	return "%s %s" % [part, season(hours)]


## "Spring", "Summer", ...
static func season_name(hours: float) -> String:
	return str((cfg()["season_names"] as Dictionary).get(season(hours), season(hours)))


## A short date: "Day 12 of spring, year 1".
static func date_text(hours: float) -> String:
	return "Day %d of %s, year %d" % [day_of_season(hours), season(hours), year(hours)]


# --- day length -------------------------------------------------------------------

## -1 at the shortest day, 0 at the equinoxes, 1 at the longest day.
static func light_phase(hours: float) -> float:
	return sin(TAU * (day_of_year(hours) - (float(cfg()["longest_day"]) - year_days() * 0.25)) / year_days())


## Hours of daylight on the day of `hours`.
static func day_length_h(hours: float, lat := 0.0) -> float:
	var c := cfg()
	var amp := float(c["longest_day_h"]) - float(c["mean_day_h"]) + float(c["day_h_per_lat_deg"]) * lat
	return clampf(float(c["mean_day_h"]) + amp * light_phase(hours), 0.0, 24.0)


static func sunrise_h(hours: float, lat := 0.0) -> float:
	return float(cfg()["solar_noon_h"]) - day_length_h(hours, lat) * 0.5


static func sunset_h(hours: float, lat := 0.0) -> float:
	return float(cfg()["solar_noon_h"]) + day_length_h(hours, lat) * 0.5


## Sun factor at a game time: 0 at night, 1 at solar noon (the seasonal
## version of GameClock.daylight_at).
static func daylight(hours: float, lat := 0.0) -> float:
	var len_h := day_length_h(hours, lat)
	if len_h <= 0.0:
		return 0.0
	if len_h >= 24.0:
		return 1.0
	var rise := sunrise_h(hours, lat)
	var h := fposmod(hours, 24.0)
	if h <= rise or h >= rise + len_h:
		return 0.0
	return clampf(sin((h - rise) / len_h * PI), 0.0, 1.0)


## The sky's latitude (degrees, for SkyLight's sun path) at a game latitude
## (degrees north of the start band): the one whose midsummer day is as long
## as this calendar's there, so the sun seen in the sky rises and sets when
## the game says it does. About 51 at the start band, 62 at the north limit.
static func sky_latitude_deg(lat := 0.0) -> float:
	var c := cfg()
	var longest := clampf(float(c["longest_day_h"]) + float(c["day_h_per_lat_deg"]) * lat, 12.05, 23.95)
	var half := longest / 24.0 * PI   # the sun's hour angle at sunset, radians
	return rad_to_deg(atan(-cos(half) / tan(deg_to_rad(SUN_DECL_MAX_DEG))))


## Is the sun up?
static func is_day(hours: float, lat := 0.0) -> bool:
	var h := fposmod(hours, 24.0)
	return h > sunrise_h(hours, lat) and h < sunset_h(hours, lat)


# --- integrals ----------------------------------------------------------------------

## Hours between `from_h` and `to_h` weighted by a per-season multiplier
## (mults: season name -> factor). Exact over season boundaries, so a patch
## sown in late autumn waits out the winter.
static func season_weighted_hours(from_h: float, to_h: float, mults: Dictionary) -> float:
	if to_h <= from_h:
		return 0.0
	var season_h := season_days() * 24.0
	var start_off := float(cfg()["start_day"]) * 24.0
	var seasons: Array = cfg()["seasons"]
	var total := 0.0
	var t := from_h
	var guard := 0
	while t < to_h and guard < 4000:
		guard += 1
		var since := t + start_off
		var idx := int(floor(since / season_h))
		var end_t := float(idx + 1) * season_h - start_off
		var seg_end := minf(end_t, to_h)
		total += (seg_end - t) * float(mults.get(seasons[posmod(idx, 4)], 1.0))
		t = seg_end
	return total
