class_name GameClock
extends Node
## World time in game hours since the start of the save. Only this clock
## drives timers (spoilage, drying, burning later), never the OS clock.
## 48 real minutes = 1 game day. Starts at 08:00 on day 1 (early spring).
## Seasons, months and day length: Calendar.

const REAL_SECONDS_PER_DAY := 48.0 * 60.0
const START_HOUR := 8.0

var hours := START_HOUR     # total game hours elapsed since day 1 00:00
var time_scale := 1.0       # >1 while everyone sleeps (later milestone)
var paused := false


func _process(delta: float) -> void:
	if not paused:
		advance(delta)


func advance(real_seconds: float) -> void:
	hours += real_seconds * 24.0 / REAL_SECONDS_PER_DAY * time_scale


func day() -> int:
	return int(hours / 24.0) + 1


func hour_of_day() -> float:
	return fmod(hours, 24.0)


## Hours from now until the clock next reads `hour` (0-24). Always ahead:
## if it reads that hour now, a whole day.
func hours_until(hour: float) -> float:
	var d := fmod(hour - hour_of_day() + 24.0, 24.0)
	return d if d > 0.01 else 24.0


func label() -> String:
	var h := hour_of_day()
	return "Day %d  %02d:%02d" % [day(), int(h), int(fmod(h, 1.0) * 60.0)]


## Sun elevation factor: 0 at night, 1 at noon, by the season's day length
## (Calendar; ~06:15 to ~18:45 on the first day, early spring).
func daylight() -> float:
	return Calendar.daylight(Climate.season_hours(hours))


## Daylight at an hour of the day (0-24) on the first day of the game (early
## spring), from before seasons: 0 at night, 1 at noon. Calendar.daylight
## takes the day of the year into account.
static func daylight_at(h: float) -> float:
	return clampf(sin((h - 6.33) / 12.33 * PI), 0.0, 1.0) if h > 6.33 and h < 18.66 else 0.0
