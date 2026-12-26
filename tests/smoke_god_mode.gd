extends RefCounted
## Smoke checks for god mode (asked for by Kyle, 2026-12-24; F6 debug menu).


static func run(t, _site: Vector3i) -> void:
	print("-- God mode: the F6 playtest switch")
	var a: GameAuthority = t.authority
	var p: Dictionary = a.players[1]
	var saved: Dictionary = (p["vitals"] as Dictionary).duplicate(true)
	var v: Dictionary = p["vitals"]
	t.check(not GodMode.is_on(a, 1), "god mode starts off")
	Survival.hurt(v, 30.0)
	t.check(Survival.health(v) < 100.0, "harm hurts with it off")
	a.debug_set_god(1, true)
	t.check(GodMode.is_on(a, 1) and Survival.health(v) >= 100.0, "switching it on heals")
	Survival.hurt(v, 50.0)
	t.check(Survival.health(v) >= 100.0, "nothing hurts with it on")
	Survival.hurt(v, -5.0)
	v["water"] = 3.0
	v["kcal"] = 10.0
	v["core"] = 30.0
	GodMode.keep_all(a)
	t.check(float(v["water"]) >= 100.0 and float(v["core"]) > 36.0, "meters are held full")
	var saved_players: Dictionary = a.to_save()["players"]
	t.check(not (saved_players[1]["vitals"] as Dictionary).has(GodMode.KEY), "the mark is never saved")
	a.debug_set_god(1, false)
	Survival.hurt(v, 20.0)
	t.check(not GodMode.is_on(a, 1) and Survival.health(v) < 100.0, "switching it off lets harm through again")
	p["vitals"] = saved
	_client_checkbox(t)


## On a co-op client the F6 checkbox reads the player's own god mark, which
## reaches clients with the vitals, since the host's switch list is host-only
## metadata (task T-0102).
static func _client_checkbox(t) -> void:
	var client := ReplicaAuthority.new()
	client.ui_pid = 7
	client.players[7] = {"vitals": {GodMode.KEY: true}}
	t.check(not GodMode.is_on(client, 7) and GodMode.shown_on(client, 7),
		"a client's F6 checkbox shows god mode on from the player's own mark")
	(client.players[7]["vitals"] as Dictionary).erase(GodMode.KEY)
	t.check(not GodMode.shown_on(client, 7), "and off once the host clears the mark")
	t.check(not GodMode.shown_on(client, 8), "a player the client hasn't heard of shows off")
	client.free()
