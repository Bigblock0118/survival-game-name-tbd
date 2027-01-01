class_name Villages
extends RefCounted
## Farming villages (Block, 2026-12-29 and 30; question 2260: they appear when
## a player first sows a field, away from players' camps; design in
## docs/design/villages.md). Where one can stand comes from world generation
## (VillageSites), its shape from the site (VillageLayout). Once farming has
## begun, a village is put up the first time a player comes within build_m,
## a little each frame, on ground no one has built on, and from then on it is
## part of the save.
##
## Stone villages (StoneVillageLayout, StoneVillages) are the same system with
## another shape, other numbers and a gate, and come with iron and machines.
##
## Each village keeps a record like a band's (`a.settlements["villages"][id]`),
## so the trade window, prices and standing are Settlements'. Its people are
## entities of type "person" with "village" set, drawn only near players.
## Taking its buildings, crops or animals is theft. Numbers in
## data/villages.json.

const FILE := "res://data/villages.json"
const META := "villages_data"
const SALT := 9272
const FARMING := "farming"   # settlements key: someone has sown a field
const BUILDING := "village_building"   # [village id, the ops left to do]
const CHECKED := "village_crops_checked"


static func data() -> Dictionary:
	if not Engine.has_meta(META):
		var f := FileAccess.get_file_as_string(FILE)
		var parsed = JSON.parse_string(f) if f != "" else null
		Engine.set_meta(META, parsed if parsed is Dictionary else {})
	return Engine.get_meta(META)


## The numbers of the timber villages, or with "stone" those of the stone ones:
## "stone_village" in the file, over what both share.
static func cfg(kind := "timber") -> Dictionary:
	if kind != "stone":
		return data().get("village", {})
	if not data().has("_stone"):
		data()["_stone"] = (data().get("village", {}) as Dictionary).merged(data().get("stone_village", {}), true)
	return data()["_stone"]


## The numbers for village `vid`.
static func cfg_of(vid: String) -> Dictionary:
	return cfg(VillageSites.kind_of(vid))


## Checked at startup (Settlements.validate).
static func validate(errors: Array[String]) -> void:
	if Engine.has_meta(META):
		Engine.remove_meta(META)
	var c := cfg()
	if c.is_empty() or VillageSites.cfg().is_empty():
		errors.append("villages.json: needs village and sites")
		return
	for g in (c.get("goods", []) as Array) + (cfg("stone").get("goods", []) as Array):
		var gid := str((g as Dictionary).get("item", ""))
		if Settlements.entry(gid).is_empty():
			errors.append("villages.json goods: '%s' has no worth in trade.json items" % gid)
		if ((g as Dictionary).get("count", []) as Array).size() != 2:
			errors.append("villages.json goods: '%s' count needs [lo, hi]" % gid)
	for crop in c.get("crops", []):
		if Farming.sows(str(crop)) == "":
			errors.append("villages.json crops: '%s' is no seed" % crop)
	if (c.get("people", []) as Array).size() != 2 or (c.get("roles", []) as Array).is_empty():
		errors.append("villages.json: village needs people [lo, hi] and roles")
	StoneVillages.validate(errors)


static func farming_known(settlements: Dictionary) -> bool:
	return bool(settlements.get(FARMING, false))


## Whether villages of site `s`'s kind have come: timber ones with farming, stone
## ones with iron and machines.
static func come(settlements: Dictionary, s: Dictionary) -> bool:
	return StoneVillages.known(settlements) if VillageSites.is_stone(s) else farming_known(settlements)


## A player has sown a field (Farming.sow): villages may appear.
static func sown(a: GameAuthority) -> void:
	a.settlements[FARMING] = true


## A save from before villages may already have fields: looked for once.
static func _check_old_fields(a: GameAuthority) -> void:
	if a.has_meta(CHECKED):
		return
	a.set_meta(CHECKED, true)
	for e in a.entities.typed("plant"):
		if bool(e.get("crop", false)) and not e.has("village"):
			sown(a)
			return


static func records(a: GameAuthority) -> Dictionary:
	if not a.settlements.has("villages"):
		a.settlements["villages"] = {}
	return a.settlements["villages"]


static func record(a: GameAuthority, vid: String) -> Dictionary:
	var all := records(a)
	if not all.has(vid):
		if VillageSites.site(a.world, vid).is_empty():
			return {}
		all[vid] = make_record(a.world.world_seed, vid)
	return all[vid]


static func make_record(world_seed: int, vid: String) -> Dictionary:
	var c := cfg_of(vid)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, vid, SALT])
	var pr: Array = c.get("people", [8, 10])
	var roles: Array = c.get("roles", ["farmer"])
	var people: Array = []
	for i in rng.randi_range(int(pr[0]), int(pr[1])):
		var body := "female" if rng.randf() < 0.5 else "male"
		var role := str(roles[i]) if i < roles.size() else str(roles[rng.randi_range(1, roles.size() - 1)])
		people.append({"name": Settlements._name(rng), "role": role, "body": body, "look": BandLooks.pick(rng, body)})
	var parts: Array = c.get("name_parts", [["Oak"], ["ham"]])
	var name := str(parts[0][rng.randi() % (parts[0] as Array).size()]) + str(parts[1][rng.randi() % (parts[1] as Array).size()])
	return {"sid": vid, "name": name, "people": people, "stores": [], "season": -1, "goodwill": {}, "met": {}, "built": false}


## Each season brings its goods; half of what players brought is kept, as at a
## band camp.
static func catch_up(a: GameAuthority, rec: Dictionary) -> void:
	var sn := Settlements.season_no(a.clock.hours)
	if int(rec.get("season", -1)) == sn:
		TradeWorth.age(a, rec)
		return
	TradeWorth.restart(a, rec)
	var kept := Settlements.kept_at_turn(rec)
	rec["season"] = sn
	rec["stores"] = Settlements.goods_from(cfg_of(str(rec["sid"])).get("goods", []), hash([a.world.world_seed, str(rec["sid"]), sn, SALT]), Calendar.season(a.clock.hours))
	var brought := {}
	for st in kept:
		Settlements._store_add(rec["stores"], st)
		brought[str(st["item"])] = int(brought.get(str(st["item"]), 0)) + int(st["count"])
	rec["brought"] = brought


# --- near players ----------------------------------------------------------------

## Once a second (host, from Settlements.step): a village near a player is put
## up, its people come out or go in. Returns village id -> its people out.
static func step(a: GameAuthority) -> Dictionary:
	_check_old_fields(a)
	StoneVillages.check_old_iron(a)
	var out := {}
	for e in a.entities.typed(Settlements.TYPE):
		if e.has("village"):
			var vid := str(e["village"])
			if not out.has(vid):
				out[vid] = []
			(out[vid] as Array).append(e)
	for s in VillageSites.sites_of(a.world):
		if not come(a.settlements, s):
			continue
		var vid := str(s["id"])
		var c := cfg_of(vid)
		var pos: Vector3 = s["pos"]
		var near := Settlements._nearest_player_m(a, pos)
		if near > float(c.get("despawn_m", 140.0)) and out.has(vid):
			for e in out[vid]:
				a.entities.remove(int(e["id"]))
			out.erase(vid)
			Settlements._let_out(a, fire(a, s))
		if near > float(c.get("build_m", 180.0)):
			continue
		var rec: Dictionary = records(a).get(vid, {})
		if not bool(rec.get("built", false)):
			if not bool(rec.get("refused", false)) and not a.has_meta(BUILDING) and land_ready(a.world, s) and not _camp_near(a, pos, float(c.get("clear_m", 90.0))):
				record(a, vid)
				a.set_meta(BUILDING, [vid, ops(s)])
			continue
		if VillageSites.is_stone(s) and land_ready(a.world, s):
			StoneVillages.work_gate(a, s, rec)
		var pid := Settlements._nearest_player(a, pos, float(c.get("spawn_m", 96.0)))
		if pid >= 0 and not out.has(vid) and land_ready(a.world, s):
			catch_up(a, rec)
			mend(a, s, rec)
			_tend(a, s)
			out[vid] = _come_out(a, s, rec)
			_greet(a, rec, pid)
		if out.has(vid):
			for e in out[vid]:
				if not Fighters.in_fight(e):
					Settlements._walk_on(a, s, e)
			Settlements._feed(a, fire(a, s))
	return out


static func _camp_near(a: GameAuthority, pos: Vector3, clear: float) -> bool:
	for pid in a.players:
		var camp: Variant = a.players[pid].get("camp")
		if camp is Dictionary and Vector2((camp as Dictionary)["pos"].x - pos.x, (camp as Dictionary)["pos"].z - pos.z).length() < clear:
			return true
	return false


static func land_ready(w: VoxelWorld, s: Dictionary) -> bool:
	var reach := VillageSites.reach(s) + 1
	var p: Vector3 = s["pos"]
	for cz in range((floori(p.z) - reach) >> 4, ((floori(p.z) + reach) >> 4) + 1):
		for cx in range((floori(p.x) - reach) >> 4, ((floori(p.x) + reach) >> 4) + 1):
			if not w.filled.has(Vector2i(cx, cz)):
				return false
	return true


# --- putting it up ---------------------------------------------------------------

## The work of building site `s`, in order: every column looked at, then
## levelled, then the floors, the pieces and at last what lives there.
static func ops(s: Dictionary) -> Array:
	var out: Array = []
	var plan = VillageSites.layout(s)
	var ground: Array = plan.ground()
	for q: Vector2i in ground:
		out.append(["look", VillageLayout.cell(s, q.x, q.y)])
	for q: Vector2i in ground:
		out.append(["level", VillageLayout.cell(s, q.x, q.y)])
	for q: Vector2i in plan.felled():
		out.append(["fell", VillageLayout.cell(s, q.x, q.y)])
	for f: Array in plan.floors(s):
		out.append(["floor", f[0], f[1]])
	for g in int(plan.GROUPS):
		out.append(["group", g])   # its pieces are made when the work gets there
	out.append(["hearth"])
	out.append(["beds"])
	for r in int(plan.strips()):
		out.append(["strip", r])
	out.append(["herd"])
	out.reverse()   # taken off the end
	return out


## Every frame (host, from Settlements.step): a little of the village being
## built.
static func build_some(a: GameAuthority, budget_us := -1) -> void:
	if not a.has_meta(BUILDING):
		return
	var job: Array = a.get_meta(BUILDING)
	var vid := str(job[0])
	var todo: Array = job[1]
	var s := VillageSites.site(a.world, vid)
	var rec := record(a, vid)
	if rec.is_empty() or not land_ready(a.world, s):
		a.remove_meta(BUILDING)   # the player left: started again when they come back
		return
	var budget := budget_us if budget_us >= 0 else int(cfg().get("build_budget_us", 1500))
	var t0 := Time.get_ticks_usec()
	while not todo.is_empty():
		var op: Array = todo.pop_back()
		if str(op[0]) == "group":
			var plan = VillageSites.layout(s)
			var made: Array = plan.pieces_of(s, int(op[1]), plan.loot_table())
			made.reverse()   # taken off the end
			for p: Array in made:
				todo.append(["piece", p[0], p[1], p[2]])
		elif not _do(a, s, rec, op):
			rec["refused"] = true   # someone has built here: the village goes elsewhere
			a.remove_meta(BUILDING)
			return
		if budget > 0 and Time.get_ticks_usec() - t0 >= budget:
			return
	rec["built"] = true
	a.remove_meta(BUILDING)


static func _do(a: GameAuthority, s: Dictionary, rec: Dictionary, op: Array) -> bool:
	var w := a.world
	match str(op[0]):
		"look":
			var b: Vector3i = op[1]
			for up in range(-1, int(VillageSites.layout(s).CLEAR_UP)):
				if VoxelDefs.is_shape(w.get_block(b.x, b.y + up, b.z)):
					return bool(rec.get("started", false))   # ours, from a build left half done
			if not bool(rec.get("started", false)) and not PlacedThings.is_free(a, Vector3(b) + Vector3(0.5, 0.0, 0.5), 0.5):
				return false
		"level":
			rec["started"] = true
			_level(a, op[1], int(VillageSites.layout(s).CLEAR_UP))
		"fell":
			var b: Vector3i = op[1]
			for e in a.entities.within_xz(Vector3(b) + Vector3(0.5, 0.0, 0.5), 0.71, ["tree", "stump"]):
				a.entities.remove(int(e["id"]))
		"floor":
			var b: Vector3i = op[1]
			w.set_block(b.x, b.y, b.z, BlockRegistry.state_of(str(op[2])))
		"piece":
			var b: Vector3i = op[1]
			if w.get_block(b.x, b.y, b.z) == VoxelDefs.AIR:
				w.set_block(b.x, b.y, b.z, int(op[2]))
				if op[3] != null:
					w.set_block_data(b, Shapes.DATA_KEY, (op[3] as Dictionary).duplicate(true), 0.0)
		"hearth":
			_light(a, s)
		"beds":
			_bed_down(a, s)
		"strip":
			_sow_strip(a, s, int(op[1]))
		"herd":
			_pen_up(a, s)
	return true


## One column made level: air above, grass on top, earth filled in beneath.
static func _level(a: GameAuthority, b: Vector3i, clear_up: int) -> void:
	var w := a.world
	for e in a.entities.within_xz(Vector3(b) + Vector3(0.5, 0.0, 0.5), 0.71, ["tree", "stump", "boulder", "log", "plant"]):
		if not e.has("village"):
			a.entities.remove(int(e["id"]))
	for up in range(clear_up - 1, -1, -1):
		if w.get_block(b.x, b.y + up, b.z) != VoxelDefs.AIR:
			w.set_block(b.x, b.y + up, b.z, VoxelDefs.AIR)
	var earth := BlockRegistry.state_of("dirt")
	var y := b.y - 2
	while y > b.y - 6 and (w.get_block(b.x, y, b.z) == VoxelDefs.AIR or w.is_half_block(b.x, y, b.z)):
		w.set_block(b.x, y, b.z, earth)
		y -= 1
	w.set_block(b.x, b.y - 1, b.z, BlockRegistry.state_of("grass"))


## The well's water and the fire on the green.
static func _light(a: GameAuthority, s: Dictionary) -> void:
	var vid := str(s["id"])
	var well: Vector3i = VillageSites.layout(s).well(s)
	a.world.set_block(well.x, well.y, well.z, VoxelDefs.WATER)
	var fire_e := Fires.make_fire(s["pos"])
	fire_e["ash"] = 0.3
	fire_e["band"] = vid   # sat by and kept burning like a band's
	fire_e["village"] = vid
	a.entities.add(fire_e)


static func _bed_down(a: GameAuthority, s: Dictionary) -> void:
	var bed := str(((Camps.cfg().get("lean_to_pieces", {}) as Dictionary).get("bed", {}) as Dictionary).get("item", "leaf_litter"))
	for bd: Array in VillageSites.layout(s).beds(s):
		Shapes.stamp_generated(a.world, bd[0], bed, Vector3(bd[1]), [])


## One strip of the fields, each strip a crop.
static func _sow_strip(a: GameAuthority, s: Dictionary, strip: int) -> void:
	var crops: Array = cfg_of(str(s["id"])).get("crops", [])
	for plot: Array in VillageSites.layout(s).plots(s):
		if int(plot[1]) == strip:
			_sow(a, plot[0], str(crops[strip % crops.size()]), str(s["id"]))


static func _pen_up(a: GameAuthority, s: Dictionary) -> void:
	var i := 0
	for species in ["goat", "sheep"]:
		for n in int(cfg_of(str(s["id"])).get("goats" if species == "goat" else "sheep", 2)):
			var p: Vector3 = VillageSites.layout(s).pen_spot(s, i)
			var e := Animals.make(species, p)
			e["kept"] = true   # penned, and never a wild animal to hunt for stocks
			e["owner"] = 0
			e["village"] = str(s["id"])
			e["fed"] = 1.0
			e["health"] = 100.0
			e["need_h"] = a.clock.hours
			e["born_h"] = a.clock.hours - 2000.0
			a.entities.add(e)
			i += 1


static func _sow(a: GameAuthority, b: Vector3i, seed_item: String, vid: String) -> void:
	var species := Farming.sows(seed_item)
	var top := Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5)
	var e := Gathering.make_plant(species, top)
	e["crop"] = true
	e["village"] = vid
	e["sown_h"] = a.clock.hours - 72.0   # already up when it is found
	e["g"] = 0.0
	e["g_h"] = a.clock.hours - 72.0
	e["raid_h"] = a.clock.hours
	e["fit_sum"] = 0.0
	var p := Farming.plot(a, b)
	SoilNutrients.on_sow(p, a.clock.hours)
	Farming.tend(p, a.clock.hours)
	Farming._save(a, b, p)
	a.entities.add(e)


## The villagers weed their plots whenever they come out.
static func _tend(a: GameAuthority, s: Dictionary) -> void:
	for plot: Array in VillageSites.layout(s).plots(s):
		var b: Vector3i = plot[0]
		if BlockRegistry.type_name(a.world.get_block(b.x, b.y, b.z)) == "tilled_soil":
			var p := Farming.plot(a, b)
			Farming.tend(p, a.clock.hours)
			Farming._save(a, b, p)


static func fire(a: GameAuthority, s: Dictionary) -> Dictionary:
	for e in a.entities.within_xz(s["pos"], 1.5, ["fire"]):
		if str(e.get("village", "")) == str(s["id"]):
			return e
	return {}


static func wear(pd: Dictionary, cold: bool) -> Dictionary:
	var out := Settlements.wear(pd, false)
	var mine: Dictionary = cfg().get("wear", {})
	for part in (["all", "cold"] if cold else ["all"]):
		for slot in (mine.get(part, {}) as Dictionary):
			out[slot] = mine[part][slot]
			(out["mats"] as Dictionary).erase(slot)
	return out


static func _come_out(a: GameAuthority, s: Dictionary, rec: Dictionary) -> Array:
	var out: Array = []
	var spots: Array = VillageSites.layout(s).spots(s)
	var people: Array = rec["people"]
	var cold := Calendar.season(a.clock.hours) in ["autumn", "winter"]
	var h := a.clock.hours
	for i in people.size():
		var pd: Dictionary = people[i]
		if out.size() >= int(cfg_of(str(s["id"])).get("max_near", 9)):
			break
		if bool(pd.get("dead", false)):
			continue
		var sp: Vector3 = spots[i % spots.size()][0]
		var g = Animals.land_spot(a, sp.x, sp.z, (s["pos"] as Vector3).y)
		var stand: Vector3 = g if g != null else sp
		var yaw := Settlements._face(stand, s["pos"])
		var id := a.entities.add({"type": Settlements.TYPE, "sid": str(s["id"]), "village": str(s["id"]), "n": i,
			"name": str(pd["name"]), "role": str(pd["role"]), "body": str(pd["body"]), "look": (pd["look"] as Dictionary).duplicate(),
			"worn": wear(pd, cold), "spots": spots, "pos": stand, "to": stand, "t0": h, "t1": h,
			"rest_h": h + Settlements._rest_h(a, SALT + i), "yaw": yaw, "face": yaw, "fire": s["pos"]})
		out.append(a.entities.get_entity(id))
	return out


static func _greet(a: GameAuthority, rec: Dictionary, pid: int) -> void:
	if (rec["met"] as Dictionary).has(str(pid)):
		return
	rec["met"][str(pid)] = true
	if VillageSites.kind_of(str(rec["sid"])) == "stone":
		StoneVillages.greet(a, rec, pid)
		return
	Journal.note(a, pid, "village")
	a.feedback.emit(pid, "Thatched roofs, fields and goat voices: this is %s. Press E by one of its people to trade." % str(rec["name"]))


## E on a villager (host): the trade window.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var rec := record(a, str(e["village"]))
	if rec.is_empty():
		return a._fail(pid, "")
	if Fighters.in_fight(e):
		return a._fail(pid, "%s won't trade with you now." % str(e.get("name", "They")))
	catch_up(a, rec)
	a.feedback.emit(pid, "%s, %s of %s. %s" % [str(e.get("name", "")), str(e.get("role", "")), str(rec["name"]), Settlements.standing_words(rec, pid)])
	return {"ok": true, "action": "open_trade", "id": id}


## What a band's people say of the nearest village of each kind, or "".
static func news(a: GameAuthority, sid: String) -> String:
	var band := SettlementSites.site(a.world, sid)
	if band.is_empty():
		return ""
	var from: Vector3 = band["pos"]
	var lines := PackedStringArray()
	if farming_known(a.settlements):
		var to := nearest_site(a, from, "timber")
		if not to.is_empty():
			lines.append("People who grow grain live %s of here: watch for their smoke." % ProgressHints.direction_word(from, Vector2(to["pos"].x, to["pos"].z)))
	var stone := StoneVillages.news(a, from)
	if stone != "":
		lines.append(stone)
	return " ".join(lines)


## The nearest place of that kind within its news_m that isn't refused, or {}.
static func nearest_site(a: GameAuthority, from: Vector3, kind: String) -> Dictionary:
	var best := {}
	var least := float(cfg(kind).get("news_m", 1500.0))
	var all: Dictionary = a.settlements.get("villages", {})
	for s in VillageSites.sites_of(a.world):
		if VillageSites.kind_of(str(s["id"])) != kind:
			continue
		var p: Vector3 = s["pos"]
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d < least and not bool((all.get(str(s["id"]), {}) as Dictionary).get("refused", false)):
			least = d
			best = s
	return best


## Village sites that show a column of smoke (BandSmoke), for any machine. A
## stone village's has "show_m": its forges send up a tall dark one.
static func smoke_sites(world: VoxelWorld, settlements: Dictionary) -> Array:
	var all: Dictionary = settlements.get("villages", {})
	return VillageSites.sites_of(world).filter(func(s): return come(settlements, s) and not bool((all.get(str(s["id"]), {}) as Dictionary).get("refused", false)))


# --- theft and mending -------------------------------------------------------------

## The built village within reach of `p`: [site, record], or [].
static func _at(a: GameAuthority, p: Vector3) -> Array:
	for s in VillageSites.sites_of(a.world):
		var q: Vector3 = s["pos"]
		if Vector2(q.x - p.x, q.z - p.z).length() <= float(VillageSites.reach(s)) * 1.5:
			var rec: Dictionary = records(a).get(str(s["id"]), {})
			if bool(rec.get("built", false)):
				return [s, rec]
	return []


static func _theft(a: GameAuthority, pid: int, rec: Dictionary, worth: float, what: String) -> void:
	Settlements._goodwill_change(a, rec, pid, -maxf(worth, float(Settlements.cfg("camp").get("theft_min_h", 1.0))))
	a.feedback.emit(pid, "That was %s's %s: they will hold it against you. %s" % [str(rec["name"]), what, Settlements.standing_words(rec, pid)])


## A piece taken down (Settlements.took_piece): theft when it was a village's.
static func took_piece(a: GameAuthority, pid: int, b: Vector3i, res: Dictionary) -> Dictionary:
	var found := _at(a, Vector3(b) + Vector3(0.5, 0, 0.5))
	if found.is_empty() or not VillageSites.is_piece(found[0], [b, res.get("block", b)]):
		return {}
	var item := str(res.get("item", ""))
	var worth := 0.0
	if GameData.has_item(item):
		worth = Settlements.unit_worth(Quality.make_stack(item, 1)) * maxi(1, int(res.get("count", 1)))
	_theft(a, pid, found[1], worth, "building")
	return found[1]


## A crop picked or an animal harmed: `e` is the village's.
static func took(a: GameAuthority, pid: int, e: Dictionary, what: String) -> void:
	if not e.has("village"):
		return
	var rec: Dictionary = records(a).get(str(e["village"]), {})
	if not rec.is_empty():
		_theft(a, pid, rec, float(cfg().get("%s_h" % what, 3.0)), what)


## Missing pieces are put back when the people come out, at most once a season,
## as at a band camp.
static func mend(a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	var sn := Settlements.season_no(a.clock.hours)
	if int(rec.get("mend_season", -1)) == sn:
		return
	var n := 0
	for p: Array in VillageSites.layout(s).pieces(s):
		var b: Vector3i = p[0]
		if a.world.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
			continue
		a.world.set_block(b.x, b.y, b.z, int(p[1]))
		if p[2] != null:
			a.world.set_block_data(b, Shapes.DATA_KEY, (p[2] as Dictionary).duplicate(true), 0.0)
		n += 1
	if VillageSites.is_stone(s):
		n += StoneVillages.mend_gate(a, s, rec)
	if n > 0:
		rec["mend_season"] = sn
