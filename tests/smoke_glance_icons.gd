extends RefCounted
## The small "at a glance" pictures (GlanceIcons): every one is there, and
## the time, season and weather pick the right one.


static func run(t) -> void:
	for n in GlanceIcons.NAMES:
		t.check(GlanceIcons.icon(n) != null, "glance icon '%s' is there" % n)
	t.check(GlanceIcons.icon("shelter") != null and GlanceIcons.icon("warmth") != null, "the pack's shelter and warmth icons answer too")
	var noon := 13.0
	var rise := Calendar.sunrise_h(Climate.season_hours(noon), 0.0)
	var down := Calendar.sunset_h(Climate.season_hours(noon), 0.0)
	t.check(GlanceIcons.time_name(noon) == "day", "early afternoon is day")
	t.check(GlanceIcons.time_name(1.0) == "night", "one in the morning is night")
	t.check(GlanceIcons.time_name(rise) == "dawn", "sunrise is dawn")
	t.check(GlanceIcons.time_name(down) == "dusk", "sunset is dusk")
	t.check(GlanceIcons.season_name(noon) == Calendar.season(Climate.season_hours(noon)), "the season picture is the calendar's season")
	var clear := {"cloud": 0.0, "precip": 0.0, "kind": "none", "storm": false}
	t.check(GlanceIcons.weather_name(clear, noon) == "day", "a clear afternoon shows the sun")
	t.check(GlanceIcons.weather_name({"cloud": 1.0, "precip": 0.0}, noon) == "cloud", "an overcast sky shows a cloud")
	t.check(GlanceIcons.weather_name({"cloud": 1.0, "precip": 0.5, "kind": "rain"}, noon) == "rain", "rain shows rain")
	t.check(GlanceIcons.weather_name({"cloud": 1.0, "precip": 0.5, "kind": "snow"}, noon) == "snow", "snow shows snow")
	t.check(GlanceIcons.weather_name({"cloud": 1.0, "precip": 0.9, "kind": "rain", "storm": true}, noon) == "storm", "a thunderstorm shows the bolt")
