extends RefCounted
## 28-day or 14-day seasons, picked for a new world (SeasonLength; Block,
## 2026-12-28, question 116501): the year's dates move with the choice, things
## counted in days don't, and the world keeps it.


static func run(t) -> void:
	print("-- Season length: 14-day or 28-day seasons")
	var was_fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	SeasonLength.apply(0)
	var long := _dates()
	t.check(SeasonLength.current() == 28 and Calendar.year_days() == 112.0,
		"season length: a world that says nothing has 28-day seasons")
	t.check(SeasonLength.first_winter_day(28) == 77 and SeasonLength.first_winter_day(14) == 39,
		"season length: the first winter starts on day 77, or on day 39")
	t.check(SeasonLength.first_winter_line(28).contains("40 to 60") and SeasonLength.first_winter_line(14).contains("20 to 30"),
		"season length: the New game line says the hours of play (%s)" % SeasonLength.first_winter_line(14))

	SeasonLength.apply(14)
	t.check(SeasonLength.current() == 14 and Calendar.year_days() == 56.0, "season length: a year of 14-day seasons is 56 days")
	var before_winter := float(SeasonLength.first_winter_day(14) - 1) * 24.0 - 1.0
	t.check(Calendar.season(before_winter) == "autumn" and Calendar.season(before_winter + 2.0) == "winter",
		"season length: winter does start on that day")
	var short := _dates()
	for key: String in long:
		t.check(is_equal_approx(float(short[key]), float(long[key])),
			"season length: %s keeps its place in the year (%s against %s)" % [key, str(short[key]), str(long[key])])
	t.check(Calendar.season(0.0) == "spring" and Calendar.date_text(0.0).contains("of spring, year 1"),
		"season length: the game still starts in early spring")
	t.check(SaveSlots.date_text(37.0 * 24.0, 28).contains("summer") and SeasonLength.current() == 14,
		"season length: the load list reads another world's date by its own calendar")

	# The world keeps it: world.cfg, and the save.
	var w := SaveSlots.create("season test", 5, false, false, 14)
	t.check(int(SaveSlots.info(w["id"])["season_days"]) == 14 and SeasonLength.of_world(w["id"]) == 14
		and SaveSlots.describe(SaveSlots.info(w["id"])).begins_with("14-day seasons"),
		"season length: a new world keeps its choice and the load list says it")
	SaveSlots.rename(w["id"], "season test 2")
	SaveSlots.note_saved(w["id"], 30.0, 1.0)
	t.check(SeasonLength.of_world(w["id"]) == 14, "season length: and keeps it through saving and renaming")
	SaveSlots.delete(w["id"])
	var path := "user://test_season.sav"
	var view := {"pos": t.authority.players[1]["pos"], "yaw": 0.0, "pitch": 0.0, "flying": false}
	SaveSystem.save_game(path, t.world, t.entities, t.authority, t.clock, view)
	SeasonLength.apply(28)
	var r := SaveSystem.load_game(path, t.world, t.entities, t.authority, t.clock)
	t.check(r["ok"] and SeasonLength.current() == 14, "season length: loading the save brings its calendar back (%s)" % str(r.get("error", "")))
	var snap := SaveSystem.snapshot(t.world, t.entities, t.authority, t.clock)
	t.check(int(snap["season_days"]) == 14, "season length: a joining player is sent it with the world")
	var old := {"version": 124}
	SaveMigrations._from_124(old)
	t.check(int(old["season_days"]) == 28, "season length: a save from before it has 28-day seasons")
	DirAccess.remove_absolute(path)

	# The New game page.
	var menu: StartMenu = load("res://scenes/start_menu.tscn").instantiate()
	menu.change_scene = false
	t.get_root().add_child(menu)
	menu.show_page("new")
	var short_button: Button = menu.find_child("Days14", true, false)
	var note: Label = menu.find_child("SeasonNote", true, false)
	t.check(short_button != null and menu.season_days == 28 and note.text.contains("day 77"),
		"season length: New game starts on 28 days")
	if short_button != null:
		short_button.button_pressed = true
		short_button.pressed.emit()
		t.check(menu.season_days == 14 and note.text.contains("day 39"), "season length: and picking 14 says when winter comes")
	menu.queue_free()

	SeasonLength.apply(0)
	Climate.set_fixed(was_fixed)


## Things that have their own day in the year, as how far through the year
## they fall, so both lengths can be set side by side.
static func _dates() -> Dictionary:
	var year := Calendar.year_days()
	var out := {}
	out["the start"] = float(Calendar.cfg()["start_day"]) / year
	out["the longest day"] = float(Calendar.cfg()["longest_day"]) / year
	out["the late-spring swarm"] = BeeForecast.swarm_day() / year
	out["the start's day length"] = Calendar.day_length_h(0.0)
	var mid_h := (year * 0.375 - float(Calendar.cfg()["start_day"])) * 24.0
	out["midsummer's temperature"] = Climate.seasonal_mean_c(mid_h)
	out["midsummer's ground temperature"] = Climate.ground_c(mid_h)
	# Sap stops 16 days into a 28-day spring: rising a little before that
	# share of the year, over a little after it.
	var spring_h := (year - float(Calendar.cfg()["start_day"])) * 24.0
	out["the last of the sap"] = float(SapTaps.in_season(spring_h + year * 15.5 / 112.0 * 24.0)) * 2.0 \
		+ float(SapTaps.in_season(spring_h + year * 16.5 / 112.0 * 24.0))
	return out
