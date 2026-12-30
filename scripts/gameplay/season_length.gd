class_name SeasonLength
extends RefCounted
## How long this world's seasons are (Block, 2026-12-28, question 116501):
## 28 game days or 14, picked on the New game page, fixed for the world, kept
## in world.cfg and the save, and put on the calendar before the world is
## made. A joined player gets the host's with the world (SaveSystem). Only the
## calendar changes: things counted in days (crops, spoiling, breeding) don't.
## Numbers in data/climate.json "calendar".


## The usual length, what a world has when nothing says otherwise.
static func usual() -> int:
	return int(GameData.climate("calendar")["season_days"])


static func short() -> int:
	return int(GameData.climate("calendar")["short_season_days"])


## The choices, the usual one first.
static func choices() -> Array[int]:
	var out: Array[int] = [usual(), short()]
	return out


static func current() -> int:
	return int(Calendar.season_days())


## Put `days` on the calendar; anything that isn't a choice (0: a world from
## before it) is the usual length. What was worked out from the calendar
## before is forgotten.
static func apply(days: int) -> void:
	var want := days if choices().has(days) else usual()
	if want == current():
		return
	Calendar.set_season_days(want)
	Snow.reset()
	BeeForecast.reset()
	for meta: String in [RainWater.META, SummerHeat.DRY_META, GuideBook.INDEX_META, GuideBook.INDEX_JOB]:
		if Engine.has_meta(meta):
			Engine.remove_meta(meta)


## The season length of the world in folder `world_id`; the usual one where
## there is no folder (the dev world, or before joining a host).
static func of_world(world_id: String) -> int:
	if world_id == "" or not FileAccess.file_exists(SaveSlots.info_path(world_id)):
		return usual()
	return int(SaveSlots.info(world_id)["season_days"])


## The day of the game the first winter starts on, with seasons of `days`.
static func first_winter_day(days: int) -> int:
	var cal := GameData.climate("calendar")
	var start := float(cal["start_day"]) * float(days) / float(usual())
	return floori(3.0 * float(days) - start) + 1


## The line under the choice on the New game page. The hours of play are the
## days until then, sleeping eight game hours a night or not at all.
static func first_winter_line(days: int) -> String:
	var until := float(first_winter_day(days) - 1) * GameClock.REAL_SECONDS_PER_DAY / 3600.0
	return "First winter on day %d, after about %d to %d hours of play. This can't be changed later." % [
		first_winter_day(days), int(snappedf(until * 2.0 / 3.0, 10.0)), int(snappedf(until, 10.0))]
