extends RefCounted
## Smoke checks for the dragged haulers (M5 leftovers; Block chose "both, one
## mechanic": a pole travois early, a plank sledge later). Kept in their own
## file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- haulers: pole drag sled and plank sledge (M5 leftovers)")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the hauler tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	a.inventory(1)["back"][0] = null

	# Data: both are placeable storage with a haul block, a recipe and an icon.
	for item in ["travois", "plank_sledge"]:
		t.check(Storage.is_placeable(item) and Haulers.is_hauler_item(item), "%s is placeable storage that can be hauled" % item)
		t.check(GameData.recipes().has(item), "%s has a recipe" % item)
		t.check(ResourceLoader.exists("res://assets/textures/items/%s.png" % item), "%s has an icon" % item)
	t.check(float(Haulers.haul_cfg("plank_sledge")["max_kg"]) > float(Haulers.haul_cfg("travois")["max_kg"]),
		"the sledge carries more than the pole drag sled")

	# Set a travois down, open it and hitch up.
	var top: Dictionary = t._top_target(site)
	var start := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(start + Vector3(0, 0, -1.2))
	a.inventory(1)["hotbar"][0] = Quality.make_stack("travois")
	a.request_select(1, 0)
	var r := a.request_place(1, "", top)
	var hid: int = r.get("id", -1)
	var he := ents.get_entity(hid)
	t.check(Haulers.is_hauler(he), "a pole drag sled is set down as a hauler (%s)" % r.get("reason", ""))
	if he.is_empty():
		_done(t, a, saved_pos)
		return
	r = a.request_hitch(1)
	t.check(not r.get("ok", false), "hitching with nothing open is refused")
	a.request_interact(1, {"kind": "entity", "id": hid})
	r = a.request_hitch(1)
	t.check(r.get("ok", false) and r.get("action", "") == "hitch" and int(he.get("hitched", -1)) == 1, "Hitch up ties the open pole drag sled to the player")
	t.check(not Haulers.hitched_to(a, 1).is_empty(), "the player is pulling it")

	# Walk off: it trails behind at its rope length, facing the player.
	var rope := float(Haulers.haul_cfg("travois")["rope_m"])
	var p: Vector3 = a.players[1]["pos"]
	for i in 8:
		var np := p + Vector3(0.5, 0, 0)
		np.y = a.world.ground_height_at(np.x, np.z, np.y + 1.5)
		a.update_player_position(1, np)
		p = np
	var hp: Vector3 = he["pos"]
	var flat := Vector2(p.x - hp.x, p.z - hp.z).length()
	t.check(absf(flat - rope) < 0.05, "the pole drag sled trails at its rope length (%.2f m, rope %.2f m)" % [flat, rope])
	t.check(hp.x > start.x + 1.0, "the pole drag sled was dragged along (moved %.2f m)" % (hp.x - start.x))
	t.check(absf(float(he.get("yaw", 0.0)) - atan2(p.x - hp.x, p.z - hp.z)) < 0.01, "it faces the player")

	# Load slows the puller; the ground under it matters.
	var empty := Haulers.speed_mult(a, 1)
	t.check(empty < 1.0 and empty > 0.5, "an empty pole drag sled slows the puller a little (x%.2f)" % empty)
	var store_r: Dictionary = {}
	a.give(1, "billet", 4)
	t._select("billet")
	store_r = a.request_place(1, "", {"kind": "entity", "id": hid})
	t.check(store_r.get("action", "") == "store", "raw timber goes onto the pole drag sled (%s)" % store_r.get("reason", ""))
	var loaded := Haulers.speed_mult(a, 1)
	t.check(loaded < empty, "a load slows the puller more (x%.2f vs x%.2f empty)" % [loaded, empty])
	t.check(Haulers.load_kg(he) > 10.0, "the load counts the hauler and what's on it (%s)" % Units.mass(Haulers.load_kg(he)))
	var col := Vector2i(floori(float(he["pos"].x)), floori(float(he["pos"].z)))
	var was = a.trails["wear"].get(col)
	var before := Haulers.ground_at(a, he["pos"])
	a.trails["wear"][col] = [Trails.stage_at("bare") + 1.0, a.clock.hours]
	t.check(Haulers.ground_at(a, he["pos"]) == "trail", "a worn trail under it reads as trail (was %s)" % before)
	t.check(Haulers.speed_mult(a, 1) > loaded or before == "trail", "it pulls easier on a trail")
	if was == null:
		a.trails["wear"].erase(col)
	else:
		a.trails["wear"][col] = was
	var sf_on := a.speed_factor(1)
	var hm := Haulers.speed_mult(a, 1)
	a.players[1].erase("hauling")
	var sf_off := a.speed_factor(1)
	a.players[1]["hauling"] = hid
	t.check(absf(sf_on - sf_off * hm) < 0.001, "the player's speed includes the hauler (x%.2f)" % hm)
	t.check(Haulers.describe(a, he).contains("hitched"), "the target line shows the load and that it is hitched")

	# A jump of 3 m or more (respawn, teleport) drops the traces.
	a.update_player_position(1, p + Vector3(0, 0, 6))
	t.check(Haulers.hitched_to(a, 1).is_empty() and not he.has("hitched"), "a long jump lets go of the traces")
	t.check(Haulers.speed_mult(a, 1) == 1.0, "not hauling, speed is unchanged")

	# Hitch again and unhitch by hand.
	a.players[1]["pos"] = hp + Vector3(0, 0, -1.0)
	a.request_interact(1, {"kind": "entity", "id": hid})
	r = a.request_hitch(1)
	t.check(r.get("action", "") == "hitch", "hitch up again")
	r = a.request_hitch(1)
	t.check(r.get("action", "") == "unhitch" and not he.has("hitched"), "Unhitch leaves it standing")
	t.check(ReplicaAuthority.FORWARDED.has("request_hitch"), "co-op clients forward request_hitch")
	_death_and_leaving(t, a, hid, hp)

	Storage.close(a, 1)
	ents.remove(hid)
	_done(t, a, saved_pos)


## Dying or leaving the game while hitched drops the traces where the player
## was (bug check, 2026-12-24): dying moved the player to where they woke and
## the next step dragged the hauler and its load there, and a co-op player
## who left kept it hitched, so nobody else could pull it.
static func _death_and_leaving(t, a: GameAuthority, hid: int, hp: Vector3) -> void:
	var he := a.entities.get_entity(hid)
	a.players[1]["pos"] = hp + Vector3(0, 0, -1.0)
	a.request_interact(1, {"kind": "entity", "id": hid})
	t.check(a.request_hitch(1).get("action", "") == "hitch", "hitch up before dying")
	Storage.close(a, 1)
	var at: Vector3 = he["pos"]
	PlayerSurvival.die(a, 1, "fall")
	var wake: Vector3 = a.players[1]["pos"]
	a.update_player_position(1, wake)
	t.check(not he.has("hitched") and Haulers.hitched_to(a, 1).is_empty() and (he["pos"] as Vector3).distance_to(at) < 0.01,
		"dying drops the traces: the hauler stays where its puller fell, not dragged to where they wake (%s from it)" % Units.length((he["pos"] as Vector3).distance_to(at)))
	a.add_player(2, at + Vector3(0, 0, -1.0))
	a.players[2]["name"] = "HaulTester"
	Storage.open(a, 2, hid, he)
	t.check(a.request_hitch(2).get("action", "") == "hitch" and int(he.get("hitched", -1)) == 2, "a second player hitches it up")
	NetSync.leave_player(a, 2)
	t.check(not he.has("hitched") and not (a.away.get(2, {}) as Dictionary).has("hauling"),
		"when its puller leaves the game the hauler is left unhitched where it was")
	a.players[1]["pos"] = at + Vector3(0, 0, -1.0)
	a.request_interact(1, {"kind": "entity", "id": hid})
	t.check(a.request_hitch(1).get("action", "") == "hitch", "another player can pull it after its puller has left")
	a.request_hitch(1)
	a.away.erase(2)


static func _done(t, a: GameAuthority, saved_pos: Vector3) -> void:
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false
