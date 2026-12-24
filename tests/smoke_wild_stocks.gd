extends RefCounted
## Smoke checks for game and fish stocks (Block, question 2210, 2026-12-22:
## game and fish both; WildStocks). Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Wild stocks: game and fish thin where taken and grow back")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the stock tests")
	if site == Vector3i(-1, -1, -1):
		return
	var had := {}   # what was there before: generated traps and others stay
	for typ in ["animal", "carcass", "trap"]:
		for e in a.entities.typed(typ):
			had[int(e["id"])] = true
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	a.survival_frozen = true
	a.stocks = {}
	t._clear_inv()
	var gy := w.surface_block_y(site.x + 2, site.z + 2) + 1
	var at := Vector3(site.x + 2.5, gy, site.z + 2.5)
	t._stand(at)
	_data(t)
	_levels(t, a, at)
	_kills(t, a, at)
	a.stocks = {}
	_traps(t, a, at)
	a.stocks = {}
	_spawning(t, a, at)
	a.stocks = {}
	_predators(t, a, at)
	a.stocks = {}
	_remarks_and_save(t, a, at)
	a.stocks = {}
	for typ in ["animal", "carcass", "trap"]:
		for e in a.entities.typed(typ):
			if not had.has(int(e["id"])):
				a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## Every species in at most one group; wolves and bears share the predators'.
static func _data(t) -> void:
	t.check(WildStocks.group_of("red_deer") == "deer" and WildStocks.group_of("roe_deer") == "deer", "red and roe deer share the deer stock")
	t.check(WildStocks.group_of("trout") == "fish" and WildStocks.group_of("eel") == "fish", "fish share one stock per stretch of water")
	t.check(WildStocks.group_of("hare") == "small_game" and WildStocks.group_of("boar") == "boar", "hares count as small game, boar on their own")
	t.check(WildStocks.group_of("wolf") == "predators" and WildStocks.group_of("bear") == "predators", "wolves and bears share the predator stock (question 2233)")
	t.check(WildStocks.max_near(4, 1.0) == 4 and WildStocks.max_near(4, 0.5) == 2 and WildStocks.max_near(4, 0.01) == 0,
		"how many may be kept near a player follows the stock, none when it is nearly gone")


## Taking lowers the level of its own square only, and it grows back over game weeks.
static func _levels(t, a: GameAuthority, at: Vector3) -> void:
	t.check(t._approx(WildStocks.level_for(a, "red_deer", at), 1.0, 0.0001), "an untouched square is full")
	var take := float(WildStocks.group_cfg("deer")["take"])
	var lv := WildStocks.take(a, "red_deer", at, 2)
	t.check(t._approx(lv, 1.0 - 2.0 * take, 0.0001), "two deer taken lower the deer stock by twice its take (%.2f)" % lv)
	t.check(t._approx(WildStocks.level_for(a, "roe_deer", at), lv, 0.0001), "a roe deer reads the same deer stock")
	t.check(t._approx(WildStocks.level_for(a, "hare", at), 1.0, 0.0001), "taking deer leaves the small game alone")
	var cell := float(WildStocks.cfg()["cell_m"])
	t.check(t._approx(WildStocks.level_for(a, "red_deer", at + Vector3(cell, 0, 0)), 1.0, 0.0001), "the next square's deer are untouched")
	var days := float(WildStocks.group_cfg("deer")["recover_days"])
	a.clock.hours += days * 24.0
	var back := WildStocks.level_for(a, "red_deer", at)
	t.check(t._approx(back, 1.0 - (1.0 - lv) / exp(1.0), 0.001), "after recover_days the gap to full has closed by 1 - 1/e (%.3f)" % back)
	a.clock.hours += days * 24.0 * 4.0
	t.check(WildStocks.level_for(a, "red_deer", at) > 0.98, "after five times that it is all but full again")
	var yl := WildStocks.take(a, "hare", at, 1, true)
	t.check(t._approx(yl, 1.0 - float(WildStocks.group_cfg("small_game")["take"]) * float(WildStocks.cfg()["young_mult"]), 0.0001),
		"a young one taken counts young_mult of a grown one")
	t.check(t._approx(WildStocks.take(a, "", at, 5), 1.0, 0.0001) and a.stocks.size() == 1, "a kind in no group changes no stock")


## A player's kill and a bleed-out take from the stock; a kept animal's doesn't.
static func _kills(t, a: GameAuthority, at: Vector3) -> void:
	a.stocks = {}
	var e := Animals.make("hare", at + Vector3(2, 0, 0))
	var id := a.entities.add(e)
	var res := {}
	Hunting._hit(a, 1, id, a.entities.get_entity(id), 1000.0, res)
	t.check(bool(res.get("killed", false)), "the test hare is killed")
	t.check(WildStocks.level_for(a, "hare", at) < 1.0, "killing a wild hare thins the small game here")
	var before := WildStocks.level_for(a, "boar", at)
	var k := Animals.make("boar", at + Vector3(3, 0, 0))
	k["kept"] = true
	k["owner"] = 1
	var kid := a.entities.add(k)
	var kres := {}
	Hunting._hit(a, 1, kid, a.entities.get_entity(kid), 1000.0, kres)
	t.check(t._approx(WildStocks.level_for(a, "boar", at), before, 0.0001), "slaughtering a kept animal takes nothing from the wild")
	var d := Animals.make("roe_deer", at + Vector3(4, 0, 0))
	d["wounded_by"] = 1
	a.entities.add(d)
	Wounds.bleed_out(a, d)
	t.check(WildStocks.level_for(a, "roe_deer", at) < 1.0, "a wounded deer that bleeds out counts as taken")
	for c in a.entities.within_xz(at, 8.0, ["carcass"]):
		a.entities.remove(int(c["id"]))


## A trap's catch takes from the stock (a net's whole count), and a thinned
## stock makes the catch chances smaller, none at all when it is gone.
static func _traps(t, a: GameAuthority, at: Vector3) -> void:
	var odds := {"trout": 0.2, "hare": 0.1, "wolf": 0.05}
	WildStocks.take(a, "trout", at, 10)
	var lv := WildStocks.level_for(a, "trout", at)
	var sc := WildStocks.scaled_odds(a, odds, at)
	t.check(t._approx(float(sc["trout"]), 0.2 * lv, 0.0001) and t._approx(float(sc["hare"]), 0.1, 0.0001) and t._approx(float(sc["wolf"]), 0.05, 0.0001),
		"catch chances are scaled by each kind's own stock (fish %.2f)" % lv)
	a.stocks = {}
	var tp := {"type": "trap", "kind": "fishing_net", "pos": at + Vector3(1, 0, 0), "stack": Quality.make_stack("fishing_net"),
		"catch": "trout", "caught_h": a.clock.hours, "rolled_h": a.clock.hours}
	var tid := a.entities.add(tp)
	var r := a.request_interact(1, {"kind": "entity", "id": tid})
	var n: int = (r.get("carcasses", []) as Array).size()
	t.check(r.get("action", "") == "take_catch" and n >= 1, "taking a net's catch works (%s)" % r.get("reason", ""))
	t.check(t._approx(WildStocks.level_for(a, "trout", at), 1.0 - float(WildStocks.group_cfg("fish")["take"]) * float(n), 0.0001),
		"every fish taken from the net counts (%d)" % n)
	for c in r.get("carcasses", []):
		a.entities.remove(int(c))
	a.entities.remove(tid)
	# A snare on trapped-out ground catches nothing however long it waits.
	var spos := at + Vector3(-2, 0, 0)
	WildStocks.take(a, "hare", spos, 100)
	WildStocks.take(a, "fox", spos, 100)
	var sn := {"type": "trap", "kind": "snare", "pos": spos, "stack": Quality.make_stack("snare"),
		"catch": "", "rolled_h": a.clock.hours}
	var sid := a.entities.add(sn)
	var s: Dictionary = a.entities.get_entity(sid)
	# grouse are in the same small game stock as hares
	t.check(WildStocks.level_for(a, "grouse", spos) < 0.01, "the snare's ground has no small game left")
	s["rolled_h"] = a.clock.hours - 240.0
	Traps.step(a, sid, s)
	t.check(str(s["catch"]) == "", "a snare on trapped-out ground catches nothing in ten days")
	a.entities.remove(sid)


## Nothing spawns where its stock is gone.
static func _spawning(t, a: GameAuthority, at: Vector3) -> void:
	var cell := float(WildStocks.cfg()["cell_m"])
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			WildStocks.take(a, "hare", at + Vector3(dx * cell, 0, dz * cell), 100)
	for e in a.entities.typed("animal"):
		if e["species"] == "hare" and (e["pos"] as Vector3).distance_to(at) <= float(Animals.cfg("spawn")["despawn_m"]):
			a.entities.remove(int(e["id"]))
	for i in 20:
		a.clock.hours += 0.05
		Animals._spawn_species(a, 1, "hare")
	var hares := 0
	for e in a.entities.typed("animal"):
		if e["species"] == "hare" and (e["pos"] as Vector3).distance_to(at) <= float(Animals.cfg("spawn")["despawn_m"]):
			hares += 1
	t.check(hares == 0, "no hares come near a player where they are hunted out (%d)" % hares)


## Wolves and bears share one predator stock (Block, question 2233,
## 2026-12-24): killing either thins it, fewer wolves may come near and a
## night's wolves stay away where they have been hunted out.
static func _predators(t, a: GameAuthority, at: Vector3) -> void:
	var e := Animals.make("wolf", at + Vector3(2, 0, 0))
	var id := a.entities.add(e)
	var res := {}
	Hunting._hit(a, 1, id, a.entities.get_entity(id), 1000.0, res)
	t.check(bool(res.get("killed", false)), "the test wolf is killed")
	var take := float(WildStocks.group_cfg("predators")["take"])
	var lv := WildStocks.level_for(a, "wolf", at)
	t.check(t._approx(lv, 1.0 - take, 0.0001), "killing a wild wolf thins the predator stock by its take (%.2f)" % lv)
	t.check(t._approx(WildStocks.level_for(a, "bear", at), lv, 0.0001), "a bear reads the same predator stock")
	t.check(t._approx(WildStocks.level_for(a, "red_deer", at), 1.0, 0.0001), "killing a wolf leaves the deer alone")
	WildStocks.take(a, "bear", at, 2)
	var wmax := int(Animals.spec("wolf")["max_near"])
	var after := WildStocks.level_for(a, "wolf", at)
	t.check(WildStocks.max_near(wmax, after) < wmax, "fewer wolves may come near once a wolf and two bears are killed (%d of %d)" % [WildStocks.max_near(wmax, after), wmax])
	for c in a.entities.within_xz(at, 8.0, ["carcass"]):
		a.entities.remove(int(c["id"]))
	# On a night wolves are out, none come where they are hunted out.
	a.stocks = {}
	var cell := float(WildStocks.cfg()["cell_m"])
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			WildStocks.take(a, "wolf", at + Vector3(dx * cell, 0, dz * cell), 100)
	var start := a.clock.hours
	var night := -1.0
	for d in 60:
		var h: float = floor(start / 24.0) * 24.0 + 24.0 * float(d) + 23.0
		a.clock.hours = h
		if Animals.night_on(a, "wolf"):
			night = h
			break
	t.check(night >= 0.0, "found a night the wolves are out")
	if night < 0.0:
		a.clock.hours = start
		return
	var far := float(Animals.cfg("spawn")["despawn_m"])
	for w in a.entities.typed("animal"):
		if w["species"] == "wolf" and (w["pos"] as Vector3).distance_to(at) <= far:
			a.entities.remove(int(w["id"]))
	for i in 20:
		a.clock.hours = night + 0.05 * float(i)
		Animals._spawn_species(a, 1, "wolf")
	var wolves := 0
	for w in a.entities.typed("animal"):
		if w["species"] == "wolf" and (w["pos"] as Vector3).distance_to(at) <= far:
			wolves += 1
			a.entities.remove(int(w["id"]))
	t.check(wolves == 0, "no wolves come near a player where they are hunted out, even on a wolf night (%d)" % wolves)
	a.clock.hours = start


## Remarks (I), the message on a thin catch, the save and co-op's copy.
static func _remarks_and_save(t, a: GameAuthority, at: Vector3) -> void:
	t.check(WildStocks.remark(a, 1, {"kind": "water"}) == "", "no remark about plentiful water")
	WildStocks.take(a, "trout", at, 12)
	var thin := WildStocks.remark(a, 1, {"kind": "water"})
	t.check(thin != "" and thin == WildStocks.band_text("fish", WildStocks.level_for(a, "trout", at)), "inspecting fished water remarks on it (%s)" % thin)
	t.check(Thoughts.quoted(Thoughts.remark(a, 1, {"kind": "water"})).contains(thin), "the inspect thought carries the remark")
	t.check(WildStocks.remark(a, 1, {"kind": "voxel"}) == "", "the land's game is still plentiful")
	WildStocks.take(a, "boar", at, 3)
	t.check(WildStocks.remark(a, 1, {"kind": "voxel"}).contains("boar"), "on land the thinnest game is remarked on")
	var said := []
	var cb := func(pid: int, msg: String) -> void:
		if pid == 1:
			said.append(msg)
	a.feedback.connect(cb)
	WildStocks.take(a, "red_deer", at, 3, false, 1)
	a.feedback.disconnect(cb)
	t.check(said.size() == 1 and str(said[0]) == str(WildStocks.group_cfg("deer")["few_text"]), "the player is told when a place's deer grow few")
	var saved := WildStocks.to_save(a)
	t.check(saved.has(WildStocks.cell_key(at)), "the stocks are saved by square")
	var keep: Dictionary = a.stocks.duplicate(true)
	WildStocks.from_save(a, JSON.parse_string(JSON.stringify(saved)))
	t.check(t._approx(WildStocks.level_for(a, "trout", at), WildStocks.grown(keep[WildStocks.cell_key(at)]["fish"], a.clock.hours, 8.0), 0.0001),
		"a loaded stock reads the same level")
	var whole := WildStocks.to_save(a)
	a.clock.hours += 24.0 * 400.0
	t.check(WildStocks.to_save(a).is_empty(), "squares grown back to full are left out of the save")
	a.clock.hours -= 24.0 * 400.0
	t.check(not whole.is_empty(), "the save before regrowth held them")
	var full_save := a.to_save()
	t.check(full_save.has("stocks"), "the authority's save carries the stocks")
	t.check(NetSync.STATE_EVERY_MS.has("stocks"), "co-op clients are sent the stocks")
