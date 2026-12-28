extends RefCounted
## The F6 Fog switch (asked for by Kyle, 2026-12-26): off turns the world's
## fog off for this view, on turns it back, and sea fog or morning mist can't
## bring it back while it is off.
static func run(t) -> void:
	print("-- fog switch: F6 turns fog off and on")
	var l := WorldLighting.new()
	t.check(l.fog_wanted and l.env.fog_enabled, "fog starts on")
	l.fog_wanted = false
	l.update(8.0, Vector3(0, 30, 0), 0.0)
	t.check(not l.env.fog_enabled, "fog off hides it")
	l.sea_fog = 1.0
	l.update(8.0, Vector3(0, 30, 0), 1.0)
	t.check(not l.env.fog_enabled, "sea fog and mist don't bring it back")
	l.fog_wanted = true
	l.update(8.0, Vector3(0, 30, 0), 1.0)
	t.check(l.env.fog_enabled, "fog on shows it again")
	l.free()
