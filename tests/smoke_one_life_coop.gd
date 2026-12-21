extends RefCounted
## Smoke checks for one life in co-op (Block, 2026-12-21: question 1390 (b),
## only the player who dies is out and the others play on; 1700 (a), the
## dead player can watch the others, then leave; 1391 (c), an ended world
## can be opened to look around but not to play; 1392 (b), a "One life"
## badge beside the clock). Out players aren't stepped, hurt, seen by
## animals or raiders, can't act and can't rejoin; the world ends when every
## player, here or away, is out; the death screen, the Spectator, the badge
## and the start screen's Look around; and over real ENet on loopback, an
## out client's calls are refused and it can't join again.
## Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test.

const TEST_ROOT := "user://smoke_one_life_coop_saves"
const PORT := 17791


static func run(t, site: Vector3i) -> void:
	print("-- one life in co-op: out players, watching, looking around (OneLife, Spectator)")
	var a: GameAuthority = t.authority
	var saved_p1: Dictionary = a.players[1].duplicate(true)
	var saved_ol: Dictionary = a.one_life.duplicate(true)
	var saved_away: Dictionary = a.away.duplicate(true)
	var saved_scale := a.clock.time_scale
	var stand := Vector3(site) + Vector3(0.5, 1.0, 0.5)
	t._stand(stand)
	a.survival_frozen = true
	_out_rules(t, a, stand)
	_screens(t, a)
	_spectator(t, a, stand)
	_worlds(t)
	_coop(t, stand)
	for pid in a.players.keys():
		if pid != 1:
			a.players.erase(pid)
	a.players[1] = saved_p1
	a.one_life = saved_ol
	a.away = saved_away
	a.clock.time_scale = saved_scale
	a.survival_frozen = false


## Who is out, what an out player is to the rest of the game, and when the
## world ends.
static func _out_rules(t, a: GameAuthority, stand: Vector3) -> void:
	OneLife.set_on(a, true)
	a.players[1].erase("out")
	a.players[1]["name"] = "Block"
	a.add_player(2, stand + Vector3(2, 0, 0))
	a.players[2]["name"] = "Kyle"
	var deaths := int(a.players[2].get("deaths", 0))
	var fell := stand + Vector3(2, 0, 0)
	a.players[2]["pos"] = fell
	PlayerSurvival.die(a, 2, "thirst")
	t.check(OneLife.is_out(a, 2) and not OneLife.is_out(a, 1) and not OneLife.is_over(a),
		"one life in co-op: a death puts only that player out, and the world goes on (question 1390)")
	t.check(str(a.players[2]["out"]["cause"]) == "thirst" and OneLife.died_at(a.players[2]["out"]).distance_to(fell) < 0.01,
		"the out record keeps the cause and where they fell")
	t.check(OneLife.living(a) == [1], "only the living can be watched (%s)" % str(OneLife.living(a)))
	PlayerSurvival.die(a, 2, "starvation")
	t.check(int(a.players[2]["deaths"]) == deaths + 1 and str(a.players[2]["out"]["cause"]) == "thirst",
		"an out player can't die again")
	# The night passes when every player still in it sleeps.
	a.players[1]["vitals"]["asleep"] = true
	PlayerSurvival.update_time_scale(a)
	t.check(a.clock.time_scale > 1.0, "an out player doesn't hold the night back when the others sleep")
	a.players[1]["vitals"]["asleep"] = false
	PlayerSurvival.update_time_scale(a)
	# Nothing sees or hurts an out player.
	var far := stand + Vector3(600, 0, 0)
	a.players[1]["pos"] = far
	a.players[2]["pos"] = stand
	t.check(int(Animals._nearest_player(a, stand)[0]) == 1, "animals don't see an out player (they find the living one)")
	t.check(Animals.far_from_players(a, stand, 30.0), "an out player keeps no animals or raiders off")
	t.check(not ActiveArea.is_active(a, stand), "the land round an out player isn't kept active")
	var moved := float(a.players[2].get("move_m", 0.0))
	a.update_player_position(2, stand + Vector3(1, 0, 0))
	t.check(float(a.players[2].get("move_m", 0.0)) == moved and (a.players[2]["pos"] as Vector3).distance_to(stand + Vector3(1, 0, 0)) < 0.01,
		"an out player's view moves without walking (no trails, no work)")
	a.players[1]["pos"] = stand
	# Calls and joining.
	t.check(OneLife.request_refusal(a, 2) == "out" and OneLife.request_refusal(a, 1) == "", "the host refuses an out player's calls only")
	t.check(OneLife.join_refusal(a, "Kyle") != "" and OneLife.join_refusal(a, "Ada") == "",
		"an out player can't join the world again; anyone else can (question 1700)")
	NetSync.leave_player(a, 2)
	t.check(OneLife.join_refusal(a, "Kyle") != "", "not after leaving either")
	# The world ends with the last player in it; one away and alive keeps it going.
	a.away[7] = {"name": "Ada", "pos": stand, "inv": Inventory.create(), "vitals": Survival.new_vitals()}
	PlayerSurvival.die(a, 1, "hypothermia")
	t.check(OneLife.is_out(a, 1) and not OneLife.is_over(a), "a living player who is away keeps the world going")
	a.away.erase(7)
	a.players[1].erase("out")
	PlayerSurvival.die(a, 1, "hypothermia")
	var end := OneLife.ended(a)
	t.check(OneLife.is_over(a) and int(end.get("pid", -1)) == 1 and str(end.get("name", "")) == "Block" and OneLife.died_at(end) != Vector3.INF,
		"the world ends when the last player in it dies, here or away (%s)" % str(end))
	t.check(OneLife.join_refusal(a, "Ada") != "", "nobody joins an ended world")
	# Solo is as before: the first death ends it.
	a.away.erase(2)
	a.players[1].erase("out")
	OneLife.set_on(a, true)
	PlayerSurvival.die(a, 1, "drowning")
	t.check(OneLife.is_over(a) and str(OneLife.ended(a)["cause"]) == "drowning", "alone, the first death still ends the world")
	# An old ended world whose save has no end in it takes the end from its world.cfg.
	a.players[1].erase("out")
	OneLife.set_on(a, true)
	OneLife.end_from_info(a, {"ended": true, "ended_who": "Block", "ended_cause": "thirst", "ended_hours": 40.0})
	t.check(OneLife.is_over(a) and str(OneLife.ended(a)["cause"]) == "thirst", "an old ended world's end is read from its world.cfg")
	OneLife.set_on(a, false)
	a.players[1].erase("out")


## The death screen's words and buttons for an out player and an ended world.
static func _screens(t, a: GameAuthority) -> void:
	var ds := DeathScreen.new()
	t.get_root().add_child(ds)
	var out_info := {"cause": "thirst", "lived_h": 30.0, "one_life_out": {"lived_h": 30.0, "host": true}}
	var tx := DeathScreen.texts(out_info)
	t.check(DeathScreen.wake_label(out_info) == "Watch the others" and tx["body"].contains("out of it for good") and tx["body"].contains("close"),
		"an out player's screen offers watching the others, and warns the host that leaving closes the world (%s)" % tx["body"])
	t.check(not DeathScreen.texts({"cause": "thirst", "one_life_out": {"host": false}})["body"].contains("host"), "a client isn't warned about hosting")
	ds.open(out_info.merged({"can_load": true}))
	t.check(ds._wake_btn.visible and not ds._load_btn.visible and ds._menu_btn.visible, "it has Watch the others and Main menu, never Load last save")
	var over := {"cause": "thirst", "one_life_over": {"name": "Kyle", "cause": "thirst", "mine": false}}
	t.check(DeathScreen.wake_label(over) == "Look around" and DeathScreen.texts(over)["body"].contains("look around"),
		"an ended world's screen offers looking around it (question 1391)")
	t.check(DeathScreen.wake_label({"cause": "thirst"}) == "Get up", "an ordinary death still gets up")
	ds.free()


## The Spectator follows the living, flies when nobody is left, and gives the
## player back as it was; the HUD shows the badge and the watching line.
static func _spectator(t, a: GameAuthority, stand: Vector3) -> void:
	OneLife.set_on(a, true)
	a.players[1]["pos"] = stand
	a.players[1]["yaw"] = 0.5
	a.add_player(2, stand + Vector3(3, 0, 0))
	a.players[2]["name"] = "Kyle"
	a.players[2]["out"] = {"cause": "thirst"}
	var p := Player.new()
	p.setup(a, t.world, t.entities)
	p.player_id = 2
	t.get_root().add_child(p)
	var sp := Spectator.new()
	sp.setup(a, p)
	t.get_root().add_child(sp)
	sp.start(false)
	t.check(sp.active and not sp.flying and sp.watching == 1 and not p.input_enabled and not p.is_processing(),
		"an out player watches the living one, with the player's own input and hands off (question 1700)")
	t.check(sp.status_text().contains("Watching Block"), "the line names whom they watch (%s)" % sp.status_text())
	for i in 30:
		sp._process(0.1)
	var head := stand + Vector3(0, Spectator.HEAD_M, 0)
	var eye := p.camera.global_position
	t.check(absf(eye.distance_to(head) - Spectator.ORBIT_M) < 0.3, "the view circles the watched player's head (%.2f m)" % eye.distance_to(head))
	t.check((a.players[2]["pos"] as Vector3).distance_to(p.position) < 0.01, "the out player's place in the authority follows the view")
	a.players[1]["out"] = {"cause": "thirst"}
	sp._process(0.1)
	t.check(sp.flying and sp.watching == -1, "with nobody left to watch, it flies freely")
	a.players[1].erase("out")
	sp.stop()
	t.check(not sp.active and p.is_processing(), "stopping gives the player back")
	sp.start(true, stand + Vector3(0, 10, 0))
	sp._process(0.1)
	t.check(sp.flying and p.camera.global_position.distance_to(stand + Vector3(0, 10, 0)) < 0.01, "looking around starts where it is told (an ended world: above the last death)")
	sp.stop()
	sp.free()
	p.free()
	a.players.erase(2)
	# The badge and the watching line.
	var hud := HUD.new()
	t.get_root().add_child(hud)
	var oh := OneLifeHud.new()
	hud.add_child(oh)
	oh.setup(hud)
	oh.set_state(false, false, "")
	t.check(not oh.badge_visible(), "an ordinary world has no badge")
	oh.set_state(true, false, "")
	t.check(oh.badge_visible() and ResourceLoader.exists(OneLifeHud.ICON), "a one-life world shows the badge beside the clock, with its ember (question 1392)")
	oh.set_state(true, false, "Watching Block.")
	t.check(oh.watch_text() == "Watching Block." and not hud._vitals_panel.visible and not hud._bottom.visible,
		"watching shows its line and hides the meters and hotbar")
	oh.set_state(true, false, "")
	t.check(oh.watch_text() == "" and hud._vitals_panel.visible and hud._bottom.visible, "and they come back after")
	hud.free()
	OneLife.set_on(a, false)


## The start screen: an ended world can be opened to look around, never to play.
static func _worlds(t) -> void:
	_wipe(TEST_ROOT)
	Engine.set_meta(SaveSlots.ROOT_META, TEST_ROOT)
	var w := SaveSlots.create("Hard", SaveSlots.DEFAULT_SEED, true)
	var f := FileAccess.open(SaveSlots.save_path(w["id"]), FileAccess.WRITE)
	f.store_8(0)
	f.close()
	SaveSlots.note_saved(w["id"], 100.0, 60.0)
	t.check(not bool(SaveSlots.info(w["id"])["lookable"]), "a world that goes on isn't for looking around")
	SaveSlots.mark_ended(w["id"], {"name": "Block", "cause": "thirst", "hours": 130.0})
	var info := SaveSlots.info(w["id"])
	t.check(bool(info["lookable"]) and not bool(info["loadable"]) and SaveSlots.describe(info).contains("looked around"),
		"an ended one-life world can be looked around but not loaded (question 1391)")
	var m := StartMenu.new()
	m.change_scene = false
	t.get_root().add_child(m)
	m.options.persist = false
	m.host_on = true
	m.show_page("load")
	var look := m._box.find_child("LookAround", true, false) as Button
	t.check(look != null and m._box.find_child("Load", true, false) == null, "its card has Look around instead of Load")
	if look != null:
		look.pressed.emit()
	t.check(bool(m.started.get("look", false)) and str(m.started.get("world", "")) == w["id"] and str(m.started.get("load", "")) != "",
		"Look around opens its last save to look around")
	t.check(NetSession.launch()["mode"] != "host" and m.host_on, "looking around never hosts it (the Host switch stays as it was)")
	m.free()
	SaveSlots.clear_launch()
	NetSession.set_launch({"mode": "", "address": "127.0.0.1", "port": NetSession.DEFAULT_PORT, "name": "Player"})
	_wipe(TEST_ROOT)
	Engine.remove_meta(SaveSlots.ROOT_META)


## Over real ENet on loopback: an out client's calls are refused, it can't
## join again, and the host's players carry "out" to the client.
static func _coop(t, stand: Vector3) -> void:
	var a: GameAuthority = t.authority
	OneLife.set_on(a, true)
	var hroot := Node.new()
	hroot.name = "OneLifeHost"
	t.get_root().add_child(hroot)
	var hapi := SceneMultiplayer.new()
	t.set_multiplayer(hapi, hroot.get_path())
	var hnet := NetSession.new()
	hnet.name = "Net"
	hroot.add_child(hnet)
	hnet.set_process(false)
	hnet.setup(t.world, t.entities, a, t.clock)
	hnet.spawn_point = stand
	var croot := Node.new()
	croot.name = "OneLifeClient"
	t.get_root().add_child(croot)
	var capi := SceneMultiplayer.new()
	t.set_multiplayer(capi, croot.get_path())
	var cworld := VoxelWorld.new()
	croot.add_child(cworld)
	cworld.generate(t.SEED, true)
	var cents := EntityManager.new()
	croot.add_child(cents)
	GeneratedEntities.spawn_all(cworld, cents)
	var cclock := GameClock.new()
	cclock.paused = true
	croot.add_child(cclock)
	var cauth := ReplicaAuthority.new()
	croot.add_child(cauth)
	cauth.setup(cworld, cents, cclock)
	cauth.add_player(1, stand)
	var cnet := NetSession.new()
	cnet.name = "Net"
	croot.add_child(cnet)
	cnet.set_process(false)
	cnet.setup(cworld, cents, cauth, cclock)
	var nets := [hnet, cnet]
	var apis := [hapi, capi]
	var got := {"pid": 0, "results": [], "left": ""}
	cnet.joined.connect(func(pid): got["pid"] = pid)
	cnet.result_arrived.connect(func(m, _a, r): (got["results"] as Array).append([m, r]))
	cnet.left.connect(func(why): got["left"] = why)
	t.check(hnet.host(PORT, "Block") == OK and cnet.join("127.0.0.1", PORT, "Ada") == OK, "one life co-op: host and client start")
	var ok: bool = t._coop_pump(nets, apis, func(): return int(got["pid"]) != 0, 8000)
	t.check(ok, "one life co-op: the client joins")
	if ok:
		var pid: int = got["pid"]
		a.players[pid]["pos"] = stand + Vector3(2, 0, 0)
		PlayerSurvival.die(a, pid, "thirst")
		t.check(OneLife.is_out(a, pid) and not OneLife.is_over(a), "one life co-op: the client's death puts only them out")
		t._coop_pump(nets, apis, func(): return OneLife.is_out(cauth, pid), 3000)
		t.check(OneLife.is_out(cauth, pid) and not OneLife.is_out(cauth, 1), "one life co-op: the client learns it is out (and the host isn't)")
		cnet._forward("request_select", [1])
		t._coop_pump(nets, apis, func(): return not (got["results"] as Array).is_empty(), 3000)
		var res: Array = got["results"]
		t.check(not res.is_empty() and str(res.back()[1].get("reason", "")) == "out", "one life co-op: the host refuses an out client's calls (%s)" % str(res))
		cnet.stop()
		t._coop_pump(nets, apis, func(): return a.away.has(pid), 4000)
		got["pid"] = 0
		got["left"] = ""
		cnet.join("127.0.0.1", PORT, "Ada")
		t._coop_pump(nets, apis, func(): return str(got["left"]) != "", 8000)
		t.check(int(got["pid"]) == 0 and str(got["left"]).contains("can't come back"), "one life co-op: an out player can't join again (%s)" % str(got["left"]))
		a.away.erase(pid)
	cnet.stop()
	hnet.stop()
	t._coop_settle(nets, apis, 3)
	t.set_multiplayer(null, hroot.get_path())
	t.set_multiplayer(null, croot.get_path())
	hroot.queue_free()
	croot.queue_free()
	OneLife.set_on(a, false)


static func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_wipe(dir + "/" + sub)
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(dir)
