extends RefCounted
## Smoke checks for deer and boar raiding open fields at night (Block,
## 2026-12-28 and 2026-12-29; CropRaiders, CropDamage; docs/design/
## crop-raiders.md). Found by tests/step_finder.gd.

const R := 7   # the patch levelled for the field, blocks each way

static func run(t) -> void:
	print("-- Deer and boar in the fields at night")
	var a: GameAuthority = t.authority
	var site: Vector3i = t._find_flat_site(300, 330)
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the field")
	if site == Vector3i(-1, -1, -1):
		return
	var cfg := GameData.animals_cfg("crop_raiders")
	var saved := cfg.duplicate(true)
	var was := {"pos": a.players[1]["pos"], "h": a.clock.hours, "frozen": a.survival_frozen, "wild": a.wildlife, "blocks": _level(a, site)}
	a.survival_frozen = true
	a.wildlife = false
	a.clock.hours = floorf(a.clock.hours / 24.0) * 24.0 + 36.0   # noon
	t._put_player(Vector3(site.x + 60.5, site.y + 1, site.z + 0.5))
	var trees := []
	for i in 5:
		trees.append(a.entities.add({"type": "tree", "species": "birch", "pos": Vector3(site.x + 20.5 + i, site.y + 1, site.z + 14.5), "height": 9.0, "radius": 0.2, "yaw": 0.0, "hits": 0, "stage": 1.0}))
	_wants(t, a, site)
	_leaves(t, a, site)
	_fences(t, a, site)
	_guards(t, a, site)
	_nights(t, a, site, cfg)
	_walks_in(t, a, site, cfg)
	_clear(a, site)
	for id: int in trees:
		a.entities.remove(id)
	for k in saved:
		cfg[k] = saved[k]
	for b: Vector3i in was["blocks"]:
		a.world.set_block(b.x, b.y, b.z, was["blocks"][b])
	a.clock.hours = was["h"]
	a.survival_frozen = was["frozen"]
	a.wildlife = was["wild"]
	t._clear_inv()
	a.update_player_position(1, was["pos"])


static func _level(a: GameAuthority, s: Vector3i) -> Dictionary:
	var out := {}
	for x in range(-R, R + 1):
		for z in range(-R, R + 1):
			for y in range(-1, 5):
				var b := Vector3i(s.x + x, s.y + y, s.z + z)
				out[b] = a.world.get_block_raw(b.x, b.y, b.z)
				a.world.set_block(b.x, b.y, b.z, VoxelDefs.GRASS if y == 0 else (BlockRegistry.id("dirt") if y < 0 else VoxelDefs.AIR))
	for e: Dictionary in a.entities.within_xz(Vector3(s) + Vector3(0.5, 1, 0.5), R + 1.0, ["plant", "item", "log", "tree"]):
		a.entities.remove(int(e["id"]))
	return out


static func _clear(a: GameAuthority, s: Vector3i) -> void:
	for e: Dictionary in a.entities.within_xz(Vector3(s) + Vector3(0.5, 1, 0.5), R + 1.0, ["plant", "animal"]):
		a.entities.remove(int(e["id"]))


## A square of plots, `n` each way, sown with species and grown to g.
static func _field(a: GameAuthority, s: Vector3i, n: int, species: String, g: float) -> Array:
	_clear(a, s)
	var out := []
	for x in n:
		for z in n:
			var b := Vector3i(s.x + x, s.y, s.z + z)
			a.world.set_block(b.x, b.y, b.z, Farming.tilled_id())
			a.world.set_block_data(b, Farming.KEY, Farming.plot(a, b), a.clock.hours)
			var e := Gathering.make_plant(species, Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5))
			e.merge({"crop": true, "g": g, "g_h": a.clock.hours, "sown_h": a.clock.hours - 24.0, "fit_sum": g, "raid_h": a.clock.hours}, true)
			a.entities.add(e)
			out.append(e)
	return out


static func _ring(a: GameAuthority, s: Vector3i, r: int, block: String, gap := false) -> void:
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			if maxi(absi(x), absi(z)) == r and not (gap and x == 0 and z == -r):
				a.world.set_block(s.x + x, s.y + 1, s.z + z, BlockRegistry.state_of(block, {"facing": "north"}) if block != "" else VoxelDefs.AIR)


static func _wants(t, a: GameAuthority, s: Vector3i) -> void:
	var grain: Dictionary = _field(a, s, 1, "wild_einkorn", 0.5)[0]
	t.check(CropRaiders.eats("red_deer", grain) and CropRaiders.eats("roe_deer", grain) and not CropRaiders.eats("boar", grain), "deer eat green grain, boar don't")
	grain["g"] = 1.0
	t.check(CropRaiders.eats("boar", grain), "boar eat ripe grain")
	var leek: Dictionary = _field(a, s, 1, "ramps", 0.3)[0]
	t.check(CropRaiders.eats("boar", leek) and not CropRaiders.eats("red_deer", leek), "boar root up wild leeks, deer leave them")
	leek["crop"] = false
	t.check(not CropRaiders.eats("boar", leek) and not CropRaiders.eats("fox", grain), "wild plants and other animals don't count")
	for sp: String in GameData.plants_cfg("species"):
		if not Farming.crop_cfg(sp).is_empty():
			var c := GameData.animals_cfg("crop_raiders")
			t.check((c["browse"] as Dictionary).has(sp) or (c["root"] as Dictionary).has(sp), "%s is food for something" % sp)


static func _leaves(t, a: GameAuthority, s: Vector3i) -> void:
	var e: Dictionary = _field(a, s, 1, "emmer", 0.98)[0]
	var before := PlantGrowth.stage(e, a.clock.hours)
	CropDamage.eat(a, e, "red_deer", a.clock.hours - 8.0)
	t.check(before == "ripe" and PlantGrowth.stage(e, a.clock.hours) == "mature" and absf(Farming.mean_fit(e) - 0.7) < 0.02, "a browsed crop drops a step (%.2f grown)" % float(e["g"]))
	var regrown := {"g": 1.0, "fit_sum": float(e["fit_sum"]) + 1.0 - float(e["g"])}
	t.check(Farming.mean_fit(regrown) < 0.9 and Farming.mean_fit(regrown) > 0.75, "grown back in the same good soil it still gives less than one left alone (%.2f)" % Farming.mean_fit(regrown))
	t.check(CropDamage.crop_note(a, e).contains("red deer bit it back in the night"), "the box says what bit it: %s" % CropDamage.crop_note(a, e))
	t.check(CropDamage.raided(a, {"kind": "entity", "id": int(e["id"])}), "a bitten crop brings up the tip")
	e["browsed"]["h"] = a.clock.hours - 100.0
	t.check(CropDamage.crop_note(a, e) == "", "days later it no longer does")
	var b := Farming.plot_under(e)
	var p := Farming.plot(a, b)
	p["n"] = 0.21
	a.world.set_block_data(b, Farming.KEY, p, a.clock.hours)
	CropDamage.eat(a, e, "boar", a.clock.hours - 2.0)
	t.check(a.entities.get_entity(int(e["id"])).is_empty() and BlockRegistry.type_name(a.world.get_block(b.x, b.y, b.z)) == "dirt", "a boar leaves bare turned earth")
	t.check(CropDamage.turned_note(a, b).contains("wild boar rooted up the emmer"), "the box says so: %s" % CropDamage.turned_note(a, b))
	t._stand(Vector3(b.x + 0.5, b.y + 1, b.z + 2.0))
	a.inventory(1)["hotbar"][0] = Quality.make_stack("wooden_hoe")
	a.inventory(1)["sel"] = 0
	for i in 12:
		if Farming.is_tilled(a.world.get_block(b.x, b.y, b.z)):
			break
		Farming.till(a, 1, "wooden_hoe", b)
	t.check(Farming.is_tilled(a.world.get_block(b.x, b.y, b.z)) and absf(float(Farming.plot(a, b)["n"]) - 0.21) < 0.02 and CropDamage.turned(a, b).is_empty(), "tilled again, the plot has the strengths it had")
	t._put_player(Vector3(s.x + 60.5, s.y + 1, s.z + 0.5))


static func _fences(t, a: GameAuthority, s: Vector3i) -> void:
	var pos := Vector3(s) + Vector3(0.5, 1, 0.5)
	t.check(not CropRaiders.fenced(a, pos, true), "an open field isn't fenced")
	_ring(a, s, 4, "pen_hurdle")
	t.check(CropRaiders.fenced(a, pos, false), "hurdles all the way round close it")
	_ring(a, s, 4, "")
	_ring(a, s, 4, "pen_hurdle", true)
	t.check(not CropRaiders.fenced(a, pos, true), "one gap leaves it open")
	_ring(a, s, 4, "")
	_ring(a, s, 4, "drive_fence")
	t.check(CropRaiders.fenced(a, pos, true) and not CropRaiders.fenced(a, pos, false), "a brush fence counts as brush only")
	_ring(a, s, 4, "")


static func _guards(t, a: GameAuthority, s: Vector3i) -> void:
	var pos := Vector3(s) + Vector3(0.5, 1, 0.5)
	var now := a.clock.hours
	t.check(not CropRaiders.guarded(a, pos, now), "nobody guards an empty field")
	t._put_player(pos + Vector3(4, 0, 0))
	t.check(CropRaiders.guarded(a, pos, now) and not CropRaiders.guarded(a, pos, now - 5.0), "someone awake guards it now, not for hours that went by at once")
	a.vitals(1)["asleep"] = true
	t.check(not CropRaiders.guarded(a, pos, now), "someone asleep beside it doesn't")
	a.vitals(1)["asleep"] = false
	t._put_player(pos + Vector3(60, 0, 0))
	var dog := Animals.make("wolf", pos + Vector3(2, 0, 0))
	dog.merge({"kept": true, "tame": 1.0, "fed": 1.0, "owner": 1, "health": 100.0}, true)
	var id := a.entities.add(dog)
	t.check(CropRaiders.guarded(a, pos, now - 5.0), "a fed dog beside it guards it all night")
	a.entities.remove(id)
	t.check(is_equal_approx(float(CropRaiders.cover(a, pos)["mult"]), 1.0), "trees close by draw them in")
	var none: Dictionary = GameData.animals_cfg("crop_raiders")
	var keep: int = none["cover_trees"]
	none["cover_trees"] = 100000
	t.check(float(CropRaiders.cover(a, pos)["mult"]) == 0.0, "with no woods about nothing comes")
	none["cover_trees"] = keep


static func _hurt(a: GameAuthority, plots: Array) -> int:
	return plots.filter(func(e: Dictionary) -> bool: return a.entities.get_entity(int(e["id"])).is_empty() or e.has("browsed")).size()


static func _nights(t, a: GameAuthority, s: Vector3i, cfg: Dictionary) -> void:
	var plots := _field(a, s, 3, "pea", 0.6)
	t.check(CropRaiders.field(a, plots[4]).size() == 9, "nine plots side by side are one field")
	var hits := 0
	for n in 400:
		hits += CropRaiders.nights(plots, 24.0 * n + 12.0, 24.0 * n + 36.0).size()
	t.check(absf(hits / 400.0 - float(cfg["night_chance"])) < 0.07, "a field's luck runs out about one night in four (%d of 400)" % hits)
	t.check(CropRaiders.nights(plots, 0.0, 24.0 * 50).size() == int(cfg["away_max"]), "fifty nights away leave two raids at the most")

	cfg["night_chance"] = 1.0
	cfg["second_plot"] = 1.0
	a.clock.hours += 24.0
	CropRaiders.step(a, plots[0])
	var one := _hurt(a, plots)
	t.check(one == 2, "one night costs two plots of nine here (%d)" % one)
	var edge := 0
	for e: Dictionary in plots:
		edge += int(plots.find(e) == 4 and (e.has("browsed") or a.entities.get_entity(int(e["id"])).is_empty()))
	t.check(edge == 0, "they take the field's edge, not its middle")
	var prints := 0
	for k: Vector2i in Footprints.all(a):
		if absi(k.x - s.x) < 14 and absi(k.y - s.z) < 14 and str(Footprints.all(a)[k][0]) in ["red_deer", "roe_deer", "boar"]:
			prints += 1
	t.check(prints > 0, "tracks lead over the plots (%d)" % prints)
	var laid := str(Footprints.all(a))
	CropDamage.tracks(a, "boar", plots[0]["pos"], (plots[0]["pos"] as Vector3) + Vector3(9, 0, 0), Snow.anchor_hour(a.clock.hours) - 1.0)
	t.check(str(Footprints.all(a)) == laid, "a raid of last winter leaves no tracks to look back for")
	CropRaiders.step(a, plots.filter(func(e: Dictionary) -> bool: return not a.entities.get_entity(int(e["id"])).is_empty())[0])
	t.check(_hurt(a, plots) == one, "the same night isn't rolled again")

	plots = _field(a, s, 3, "pea", 0.6)
	a.clock.hours += 24.0 * 9
	CropRaiders.step(a, plots[0])
	t.check(_hurt(a, plots) in range(2, 5), "nine nights away cost no more than two raids (%d plots)" % _hurt(a, plots))

	plots = _field(a, s, 2, "pea", 0.6)
	for e: Dictionary in plots.slice(1):
		a.entities.remove(int(e["id"]))
	var spot := Farming.plot_under(plots[1])
	a.world.set_block(spot.x, spot.y, spot.z, BlockRegistry.id("dirt"))
	for n in 30:   # the plots an earlier night rooted up are nothing to eat
		CropRaiders._night(a, plots, a.clock.hours - 24.0 * (n + 40))
	t.check(CropDamage.turned(a, spot).is_empty() and not plots.slice(1).any(func(e: Dictionary) -> bool: return e.has("browsed")), "a later night doesn't go for crops that are already gone")

	_sown_since(t, a, s)
	_big_field(t, a, s, cfg)
	_other_side(t, a, s)

	plots = _field(a, s, 2, "pea", 0.6)
	_ring(a, s, 4, "pen_hurdle")
	a.clock.hours += 24.0 * 4
	CropRaiders.step(a, plots[0])
	t.check(_hurt(a, plots) == 0, "a closed fence keeps the field whole")
	_ring(a, s, 4, "")

	plots = _field(a, s, 2, "pea", 0.6)
	var key := WildStocks.cell_key(plots[0]["pos"])
	var had: Variant = a.stocks.get(key)
	a.clock.hours += 24.0
	a.stocks[key] = {"deer": [0.0, a.clock.hours], "boar": [0.0, a.clock.hours]}
	CropRaiders.step(a, plots[0])
	t.check(_hurt(a, plots) == 0, "with the deer and boar hunted out nothing comes")
	if had == null:
		a.stocks.erase(key)
	else:
		a.stocks[key] = had


static func _walks_in(t, a: GameAuthority, s: Vector3i, cfg: Dictionary) -> void:
	var plots := _field(a, s, 2, "pea", 0.6)
	var e := Animals.make("roe_deer", Vector3(s) + Vector3(5.5, 1, 0.5))
	a.entities.add(e)
	a.clock.hours = floorf(a.clock.hours / 24.0) * 24.0 + 12.0
	t.check(CropRaiders.pick(a, e, 0.0).is_empty(), "by day a deer near by leaves the field alone")
	a.clock.hours += 11.0
	var p := CropRaiders.pick(a, e, 0.0)
	t.check(not p.is_empty() and CropRaiders.pick(a, e, 0.99).is_empty(), "at night it may walk in")
	if p.is_empty():
		return
	var at: Vector3 = p["pos"]
	e["goal"] = WalkIns.go(a, e, p, "crop")
	e["state"] = "walk"
	e["pos"] = at + Vector3(CropRaiders.reach(e) - 0.05, 0, 0)
	t.check(WalkIns.step(a, e) and FeedPose.eating(e) and not p.has("browsed"), "at the crop's edge it stops and lowers its head")
	# Watched from across the field it walks and eats with its own legs and neck (Block, 2026-12-29).
	var seen := Node3D.new()
	var grazing := Node3D.new()
	t.check(AnimalFar.parts_m(seen, e, false) >= float(CropRaiders.cfg()["seen_m"]) and AnimalFar.parts_m(grazing, {"id": 9}, false) == AnimalFar.FAR_M,
		"a raider keeps its moving parts as far off as raids are walked in, other animals to 30 m")
	t.check(AnimalFar.parts_m(seen, {"id": 9}, false) == AnimalFar.WATCHED_M, "and on its way back to the trees")
	t.check(AnimalFar.parts_m(seen, e, true) < AnimalFar.WATCHED_M, "with some metres between losing them and getting them back")
	seen.free()
	grazing.free()
	var secs := GameClock.REAL_SECONDS_PER_DAY / 24.0
	a.clock.hours += 2.0 / secs
	e["pos"] = at + Vector3(6, 0, 0)
	t.check(not WalkIns.step(a, e) and not e.has("walk_in") and not p.has("browsed"), "driven off in time, it leaves the crop whole")
	e["pos"] = at + Vector3(CropRaiders.reach(e) - 0.05, 0, 0)
	WalkIns.go(a, e, p, "crop")
	WalkIns.step(a, e)
	a.clock.hours += (float(cfg["eat_s"]) + 0.5) / secs
	WalkIns.step(a, e)
	_head_down(t, e)
	_head_down(t, Animals.make("boar", at))
	t.check(p.has("browsed") and CropRaiders.visits(plots, CropRaiders.night_of(a.clock.hours)) == 1, "it eats when it gets there, and that counts for the night")
	_ring(a, s, 4, "drive_fence")
	t.check(CropRaiders.pick(a, e, 0.0).is_empty(), "it doesn't set out for a field with a fence round it")
	_through_brush(t, a, s, plots[0])
	_ring(a, s, 4, "")
	_dares(t, a, s, cfg)
	a.wildlife = true
	a.clock.hours = floorf(a.clock.hours / 24.0) * 24.0 + 43.0
	plots = _field(a, s, 2, "pea", 0.6)
	t._put_player(Vector3(s) + Vector3(-22.5, 1, 0.5))
	cfg["night_chance"] = 1.0
	for h in 11:   # through one night, awake a way off
		a.clock.hours += 1.0
		CropRaiders.step(a, plots[0])
	t.check(_hurt(a, plots) == 0, "with someone awake in sight nothing is eaten unseen")
	var came: Array = a.entities.typed_shared("animal").filter(func(x: Dictionary) -> bool: return str((x.get("walk_in", {}) as Dictionary).get("kind", "")) == "crop")
	t.check(came.size() == 1 and (came[0]["pos"] as Vector3).distance_to(plots[0]["pos"]) > 8.0, "it comes out of the trees and walks in instead (%d)" % came.size())
	if not came.is_empty():   # near enough to get there before it gives up
		var walk := float(Animals.spec(str(came[0]["species"]))["walk"])
		t.check((came[0]["pos"] as Vector3).distance_to(plots[0]["pos"]) / walk < float(WalkIns.cfg().get("give_up_s", 40.0)), "it has the time to reach the field")
	for x: Dictionary in came:
		a.entities.remove(int(x["id"]))
	a.wildlife = false


## Its head goes down over the crop and comes up again, with a neck or without.
static func _head_down(t, e: Dictionary) -> void:
	var body := AnimalModels.build(e)
	t.check(body != null, "a %s has its model" % e["species"])
	var rigs := [body] if body is AnimalRig else body.find_children("*", "AnimalRig", true, false)
	if not rigs.is_empty():
		var rig := rigs[0] as AnimalRig
		var high := rig.head.position.y
		rig.feeding = true
		for i in 20:
			FeedPose.apply(rig, 0.05)
		t.check(rig.head.position.y < high - 0.1, "a %s lowers its head to eat (%.2f to %.2f m)" % [e["species"], high, rig.head.position.y])
		rig.feeding = false
		for i in 20:
			FeedPose.apply(rig, 0.05)
		t.check(absf(rig.head.position.y - high) < 0.001, "and comes up again")
	body.free()


## One that comes in spite of a brush fence pushes through it; others don't, and
## a hurdle stops it too.
static func _through_brush(t, a: GameAuthority, s: Vector3i, plot: Dictionary) -> void:
	var at := Vector3(s) + Vector3(5.5, 1, 0.5)
	var e := Animals.make("boar", at)
	var v := Vector3(-1, 0, 0)
	t.check(Animals._step_spot(a, e, at, v) == null, "a brush fence turns a boar")
	e["pushes"] = a.clock.hours + 1.0
	t.check(Animals._step_spot(a, e, at, v) != null, "one bent on the field pushes through it")
	e["pushes"] = a.clock.hours - 0.1
	t.check(Animals._step_spot(a, e, at, v) == null, "later on brush turns that one too")
	e["pushes"] = a.clock.hours + 1.0
	var had := a.wildlife
	a.wildlife = true
	CropRaiders._come_out(a, "boar", plot, plot["pos"] + Vector3(-20, 0, 0))
	a.wildlife = had
	var came: Array = a.entities.typed_shared("animal").filter(func(x: Dictionary) -> bool: return x.has("pushes"))
	t.check(came.size() == 1 and (came[0]["pos"] as Vector3).distance_to(plot["pos"]) >= 8.0, "with someone watching it comes out beyond the brush")
	t.check(came.size() == 1 and CropRaiders.pushing(a, came[0]) and float(came[0]["pushes"]) - a.clock.hours <= 2.01, "and pushes through brush only for its visit")
	for x: Dictionary in came:
		a.entities.remove(int(x["id"]))
	_ring(a, s, 4, "")
	_ring(a, s, 4, "pen_hurdle")
	t.check(Animals._step_spot(a, e, at, v) == null, "a hurdle stops it")
	_ring(a, s, 4, "")
	_ring(a, s, 4, "drive_fence")


## A live one near by dares as seldom as one nobody sees: by a fire, far from
## the trees.
static func _dares(t, a: GameAuthority, s: Vector3i, cfg: Dictionary) -> void:
	_field(a, s, 2, "pea", 0.6)
	var e := Animals.make("roe_deer", Vector3(s) + Vector3(5.5, 1, 0.5))
	var roll := float(cfg["walk_chance"]) * 0.6
	t.check(not CropRaiders.pick(a, e, roll).is_empty(), "a deer near by turns to an open field")
	_field(a, s, 3, "pea", 0.6)
	var to: Vector3 = CropRaiders.pick(a, e, roll).get("pos", Vector3.ZERO)
	t.check(floori(to.x) == s.x + 2 and floori(to.z) == s.z, "it goes for the nearest crop, not the oldest")
	var fire := Fires.make_fire(Vector3(s) + Vector3(-3.5, 1, 0.5))
	fire["stage"] = "fuel"
	var id := a.entities.add(fire)
	t.check(CropRaiders.pick(a, e, roll).is_empty(), "a lit fire keeps most away")
	a.entities.remove(id)
	var keep: int = cfg["cover_trees"]
	cfg["cover_trees"] = 100000
	t.check(CropRaiders.pick(a, e, 0.0).is_empty(), "far from any trees none dares")
	cfg["cover_trees"] = keep


## Nights before a crop was sown are not its nights, and those from then on are.
static func _sown_since(t, a: GameAuthority, s: Vector3i) -> void:
	var plots := _field(a, s, 1, "wild_einkorn", 0.0)
	a.clock.hours += 24.0 * 9
	var b := Vector3i(s.x + 1, s.y, s.z)
	a.world.set_block(b.x, b.y, b.z, Farming.tilled_id())
	a.world.set_block_data(b, Farming.KEY, Farming.plot(a, b), a.clock.hours)
	t._clear_inv()
	a.inventory(1)["hotbar"][0] = Quality.make_stack("ramps", 20)
	var res := Farming.sow(a, 1, "hotbar:0", b)
	t.check(res.get("ok", false), "wild leeks are sown beside an old field")
	if not res.get("ok", false):
		return
	var e := a.entities.get_entity(int(res["id"]))
	t.check(is_equal_approx(float(e.get("raid_h", -1.0)), a.clock.hours), "a crop just sown counts from now, also when its sower leaves at once")
	for n in 12:   # whatever the nights bring, no night before the sowing takes it
		plots[0]["raid_h"] = a.clock.hours - 24.0 * (9 + n)
		e["raid_h"] = a.clock.hours - 0.5
		CropRaiders.step(a, plots[0])
	t.check(not a.entities.get_entity(int(res["id"])).is_empty(), "boar of nights before it was sown leave it")
	t._clear_inv()


## A field past field_max is taken in parts, and no plot answers twice for an absence.
static func _big_field(t, a: GameAuthority, s: Vector3i, cfg: Dictionary) -> void:
	var plots := _field(a, s, 4, "pea", 0.6)
	var keep: int = cfg["field_max"]
	cfg["field_max"] = 6
	a.clock.hours += 24.0 * 9
	var asked := 0
	for e: Dictionary in plots:
		if float(e["raid_h"]) != a.clock.hours:
			asked += CropRaiders.field(a, e, a.clock.hours).size()
			CropRaiders.step(a, e)
	t.check(asked == plots.size(), "each plot of a big field is asked for once (%d of %d)" % [asked, plots.size()])
	cfg["field_max"] = keep


## The second plot of a night lies on the same side of a fence as the first.
static func _other_side(t, a: GameAuthority, s: Vector3i) -> void:
	var plots := _field(a, s, 1, "pea", 0.6)
	_ring(a, s, 1, "pen_hurdle")
	var b := Vector3i(s.x + 2, s.y, s.z)
	a.world.set_block(b.x, b.y, b.z, Farming.tilled_id())
	var out := Gathering.make_plant("pea", Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5))
	out.merge({"crop": true, "g": 0.6, "g_h": a.clock.hours, "sown_h": a.clock.hours - 24.0, "fit_sum": 0.6, "raid_h": a.clock.hours}, true)
	a.entities.add(out)
	plots.append(out)
	t.check(CropRaiders.field(a, out).size() == 2, "a field reaches over a fence")
	for n in 30:
		out["g"] = 0.6
		if a.entities.get_entity(int(out["id"])).is_empty():
			break
		CropRaiders._night(a, plots, a.clock.hours - 24.0 * (n + 40))
	t.check((out.has("browsed") or a.entities.get_entity(int(out["id"])).is_empty()) and _hurt(a, [plots[0]]) == 0, "the plot outside is eaten, the one shut in beside it isn't")
	_ring(a, s, 1, "")
