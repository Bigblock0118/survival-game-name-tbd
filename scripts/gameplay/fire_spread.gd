class_name FireSpread
extends RefCounted
## Fire spread (asked for by Kyle, 2026-12-18; first draft). A spot already
## burning can set flammable things near it alight (a campfire in its pit
## never spreads: Kyle, question 521): tall grass, built pieces and roof coverings, bedding, woodpiles,
## dropped wood and fibre, and standing trees. Only what data/fire.json
## "spread" lists can ever burn (Kyle: only flammable things). Numbers live
## there; GameAuthority and Fires call in here, and every change goes through
## the authority it is given.
##
## A spot that has caught is a fire entity like a campfire (so it warms,
## lights, saves, reaches co-op clients and is put out by rain like one), on
## its fuel stage, with:
##   wild     "grass" | "block" | "woodpile" | "item" | "tree": what is burning
##   key      what it burns, as a string ("g:x,z", "b:x,y,z", "e:id"), so a
##            thing never catches twice
##   at       the block (grass, block) it burns, as Vector3i
##   target   the entity id it burns (woodpile, item, tree)
##   flame_m  how tall its flames are drawn
## When its wood is spent (burn_h runs out) the thing it was is gone
## (burn_out, when it reaches embers); put out first (rain, water: stage
## "out"), the thing is left as it was. Either way the entity goes next step.

const SOURCES := ["kindling", "fuel"]


static func cfg() -> Dictionary:
	return GameData.fire_cfg()["spread"]


static func is_wild(e: Dictionary) -> bool:
	return e.has("wild")


# --- what can burn ---------------------------------------------------------------

## The spread entry of a block type, or {} when it can't burn.
static func block_def(s: int) -> Dictionary:
	if s <= 0 or s == VoxelDefs.SUBDIV:
		return {}
	return (cfg()["blocks"] as Dictionary).get(BlockRegistry.type_name(s), {})


## Which block states can burn (block_def not empty), as a table by state:
## candidates reads it for every block near every burning spot, each game
## minute (code review, 2026-12-18: block_def by name cost ~2 us a block).
static func flammable_states() -> PackedByteArray:
	var n := VoxelDefs.state_count()
	var tbl: PackedByteArray = Engine.get_meta("fire_flammable_states", PackedByteArray())
	if tbl.size() != n:
		tbl = PackedByteArray()
		tbl.resize(n)
		for st in n:
			tbl[st] = 0 if block_def(st).is_empty() else 1
		Engine.set_meta("fire_flammable_states", tbl)
	return tbl


## Does a dropped item (stack) burn: its main material is wood or fibre?
## Returns its catch (0 = it never burns).
static func item_catch(st: Dictionary) -> float:
	var c: Dictionary = cfg()["items"]
	var parts: Array = st.get("state", {}).get("parts", [])
	var mat := ""
	var cond := ""
	if not parts.is_empty():
		mat = str(parts[0].get("material", ""))
		cond = str(parts[0].get("condition", ""))
	else:
		var defs: Array = GameData.item(str(st.get("item", ""))).get("parts", [])
		if defs.is_empty():
			return 0.0
		mat = str(defs[0].get("default", ""))
		cond = str(defs[0].get("default_condition", ""))
	var cat := str(GameData.material(mat).get("category", ""))
	if not (c["categories"] as Array).has(cat):
		return 0.0
	if Liquids.amount(st) > 0.0:
		return 0.0   # a container holding water won't burn
	var green := cond in ["green", "fresh", "wet"]
	return float(c["green_catch"] if green else c["catch"])


## Catch of a woodpile: dry wood catches well, green wood hardly. 0 for a
## charcoal clamp under its earth.
static func woodpile_catch(e: Dictionary) -> float:
	if Charcoal.has_cover(e) or (e.get("stacks", []) as Array).is_empty():
		return 0.0
	var c: Dictionary = cfg()["woodpile"]
	for st in e["stacks"]:
		if Fires.stack_dry(st):
			return float(c["catch"])
	return float(c["green_catch"])


static func tree_catch(e: Dictionary) -> float:
	var c: Dictionary = cfg()["tree"]
	return float(c["catch"]) * float((c["species"] as Dictionary).get(str(e.get("species", "")), 1.0))


# --- dryness -----------------------------------------------------------------------

## 0-1 how ready the ground and what lies on it are to burn now at pos.
## A fixed climate (tests) uses fixed_dryness.
static func dryness(a: GameAuthority, pos: Vector3) -> float:
	var c := cfg()
	if a.clock == null or Climate.is_fixed():
		return float(c["fixed_dryness"])
	var h := a.clock.hours
	if float(Weather.report(h)["precip"]) > 0.0 and Weather.exposed(a.world, pos + Vector3(0, 1.0, 0)):
		return 0.0
	if Snow.lying_cm(a.world, pos, h) > 0.0:
		return 0.0
	var season := float((c["season_dryness"] as Dictionary).get(Calendar.season(h), 0.6))
	return season * (1.0 - Weather.ground_wet(h))


# --- stepping ---------------------------------------------------------------------

## Keys of everything burning now ("g:x,z", "b:x,y,z", "e:id").
static func burning_keys(a: GameAuthority) -> Dictionary:
	var out := {}
	for f in a.entities.typed("fire"):
		if is_wild(f) and SOURCES.has(str(f["stage"])):
			out[str(f["key"])] = true
	return out


## One game-minute step of spread from every burning fire: what it lights,
## wild fires that burned out or were put out, and players standing in them.
## Called from Fires.step_all after the fires have stepped.
## The spread rolls themselves run as a job over the next frames, a few fires
## a frame against BUDGET_US (Block, question 732: a 300-spot grass fire cost
## about 80 ms in one frame); work() rolls it from GameAuthority.tick, from
## the next frame on (this one already stepped every fire).
## Fires roll in the same order with the same seeded rolls, and the next
## minute (or a save) finishes what is left first, so the outcome is the same
## as rolling it all at once.
static func step_all(a: GameAuthority, dt: float) -> void:
	if not a.fire_spread:
		return
	finish(a)   # last minute's spread first, so the minutes stay in order
	var fires := a.entities.typed("fire")
	var c := cfg()
	# Spent or put-out wild fires first.
	var alive: Array[int] = []
	for f in fires:
		if not is_wild(f):
			continue   # a campfire in its pit never spreads (Kyle, question 521)
		if SOURCES.has(str(f["stage"])):
			alive.append(int(f["id"]))
			continue
		if str(f["stage"]) == "embers":   # its fuel is spent (rain or water leave it "out")
			burn_out(a, f)
		a.entities.remove(int(f["id"]))
	if alive.is_empty():
		return
	dt = minf(dt, 2.0 / 60.0)   # a debug time jump rolls as two minutes, not a blaze everywhere
	var burning := burning_keys(a)
	var hours := a.clock.hours if a.clock != null else 0.0
	var wind := Wind.at(hours)
	a.set_meta(JOB_META, {"ids": alive, "i": 0, "burning": burning, "count": burning.size(), "max": int(c["max_burning"]),
		"wdir": wind["dir"], "wstr": float(wind["strength"]), "dt": dt, "minute": int(floor(hours * 60.0 + 0.5)),
		"dry_cache": {}, "cols": {}})
	if budget_us(a) <= 0:
		finish(a)   # no budget (tests): roll it all now; otherwise the next frames' work() rolls it


const JOB_META := "fire_spread_job"
const BUDGET_META := "fire_spread_budget_us"
## Microseconds of spread rolls a frame (each burning spot costs about 0.26 ms
## on a 4-core cloud machine, so ~6 spots a frame: 300 take ~50 frames, well
## inside the 2 real seconds of a game minute at 30 fps).
const BUDGET_US := 1500


## The spread budget a frame in microseconds; 0 = no limit (the smoke test's
## shared setup, so checks see a minute's spread at once).
static func budget_us(a: GameAuthority) -> int:
	return int(a.get_meta(BUDGET_META)) if a.has_meta(BUDGET_META) else BUDGET_US


static func set_budget_us(a: GameAuthority, us: int) -> void:
	a.set_meta(BUDGET_META, us)


## Is a game minute's spread still being rolled?
static func pending(a: GameAuthority) -> bool:
	return a.has_meta(JOB_META)


## Carry on the current minute's spread rolls for up to the frame budget.
static func work(a: GameAuthority) -> void:
	_run(a, budget_us(a))


## Roll whatever is left of the current minute's spread now.
static func finish(a: GameAuthority) -> void:
	_run(a, 0)


static func _run(a: GameAuthority, budget: int) -> void:
	if not a.has_meta(JOB_META):
		return
	var job: Dictionary = a.get_meta(JOB_META)
	var ids: Array[int] = job["ids"]
	var t0 := Time.get_ticks_usec()
	while int(job["i"]) < ids.size() and int(job["count"]) < int(job["max"]):
		if budget > 0 and Time.get_ticks_usec() - t0 >= budget:
			return
		var id := ids[int(job["i"])]
		job["i"] = int(job["i"]) + 1
		_spread_from(a, job, id)
	a.remove_meta(JOB_META)


## The spread rolls from one burning fire (by id) in the current job.
static func _spread_from(a: GameAuthority, job: Dictionary, id: int) -> void:
	var f := a.entities.get_entity(id)
	if f.is_empty() or not SOURCES.has(str(f["stage"])):
		return   # put out or gone since the minute began
	var c := cfg()
	var src := str(f.get("wild", "grass"))
	var sc: Dictionary = (c["sources"] as Dictionary).get(src, c["sources"]["grass"])
	var pos: Vector3 = f["pos"]
	var cell := Vector2i(floori(pos.x / 8.0), floori(pos.z / 8.0))
	var dry_cache: Dictionary = job["dry_cache"]
	if not dry_cache.has(cell):
		dry_cache[cell] = dryness(a, pos)
	var dry := float(dry_cache[cell])
	if dry <= 0.0:
		return
	var wstr := float(job["wstr"])
	var reach := float(sc["reach_m"])
	var far := reach * (1.0 + float(c["downwind_reach"]) * wstr)
	var ctx := {"src": f, "mult": float(sc["mult"]), "dry": dry, "reach": reach, "wdir": job["wdir"], "wstr": wstr,
		"dt": float(job["dt"]), "minute": int(job["minute"])}
	var burning: Dictionary = job["burning"]
	for cand in candidates(a, pos, far, src == "tree", job["cols"]):
		if burning.has(cand["key"]):
			continue
		if _rolls(a, ctx, cand):
			var nid := ignite(a, cand)
			if nid >= 0:
				burning[cand["key"]] = true
				job["count"] = int(job["count"]) + 1
	# In a strong wind a big fire throws embers downwind, past its reach (Block, question 1132).
	if int(job["count"]) < int(job["max"]) and FireEmbers.throw(a, f, job["wdir"], wstr, float(job["dt"]), int(job["minute"]),
			burning, dry_cache) >= 0:
		job["count"] = int(job["count"]) + 1


## Everything flammable within `far` metres (across the ground) of pos:
## [{"key", "kind", "pos", "catch", ...}]. Trees are always looked for;
## from a burning tree the reach is crown to crown.
static func candidates(a: GameAuthority, pos: Vector3, far: float, from_tree := false, cols := {}) -> Array:
	var out := []
	var c := cfg()
	var world := a.world
	var r := ceili(far)
	var bx := floori(pos.x)
	var by := floori(pos.y)
	var bz := floori(pos.z)
	var hours := a.clock.hours if a.clock != null else 0.0
	var gc: Dictionary = c["grass"]
	var dy_lo := -1
	var dy_hi := 6 if from_tree else 2
	var burns := flammable_states()
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x := bx + dx
			var z := bz + dz
			var d := Vector2(x + 0.5 - pos.x, z + 0.5 - pos.z).length()
			if d > far:
				continue
			# Tall grass on this column.
			var ck := Vector2i(x, z)
			if not cols.has(ck):
				cols[ck] = TallGrass.stand_y(world, x, z)
			var gy: int = cols[ck]
			if gy >= 0 and absi(gy - by) <= 2:
				var g := TallGrass.growth(a.grass, x, z, hours)
				if g >= float(TallGrass.cfg()["min_growth"]):
					out.append({"key": "g:%d,%d" % [x, z], "kind": "grass", "at": Vector3i(x, gy, z),
						"pos": Vector3(x + 0.5, TallGrass.stand_base(world, x, gy, z), z + 0.5), "catch": float(gc["catch"]) * g})
			# Flammable blocks.
			for dy in range(dy_lo, dy_hi + 1):
				var y := by + dy
				if not world.in_bounds_block(x, y, z):
					continue
				var st := world.get_block(x, y, z)
				if st < 0 or st >= burns.size() or burns[st] == 0:
					continue
				var bd := block_def(st)
				out.append({"key": "b:%d,%d,%d" % [x, y, z], "kind": "block", "at": Vector3i(x, y, z),
					"pos": Vector3(x + 0.5, y + 0.1, z + 0.5), "catch": float(bd["catch"])})
	for e in a.entities.within_xz(pos, far, ["woodpile", "item", "tree"]):
		var ep: Vector3 = e["pos"]
		if absf(ep.y - pos.y) > (8.0 if from_tree else 2.5):
			continue
		var k := 0.0
		match str(e["type"]):
			"woodpile":
				k = woodpile_catch(e)
			"item":
				k = item_catch(GameAuthority.entity_stack(e))
			"tree":
				k = tree_catch(e)
		if k > 0.0:
			out.append({"key": "e:%d" % int(e["id"]), "kind": str(e["type"]), "id": int(e["id"]), "pos": ep, "catch": k})
	return out


## The seeded roll: does `cand` catch from ctx's source this step?
static func _rolls(a: GameAuthority, ctx: Dictionary, cand: Dictionary) -> bool:
	var c := cfg()
	var f: Dictionary = ctx["src"]
	var fp: Vector3 = f["pos"]
	var cp: Vector3 = cand["pos"]
	var v := Vector2(cp.x - fp.x, cp.z - fp.z)
	var d := v.length()
	var along := 0.0
	if d > 0.001:
		along = (ctx["wdir"] as Vector2).dot(v / d)
	var wstr := float(ctx["wstr"])
	var reach := float(ctx["reach"])
	if along > 0.0:
		reach *= 1.0 + float(c["downwind_reach"]) * wstr * along
	else:
		reach *= 1.0 - float(c["upwind_cut"]) * wstr * -along
	if d > reach:
		return false
	var falloff := 1.0 - d / (reach + 0.5)
	var rate := float(c["base_per_hour"]) * float(ctx["mult"]) * float(cand["catch"]) * float(ctx["dry"]) * falloff \
		* (1.0 + float(c["wind_rate"]) * wstr * maxf(0.0, along))
	var p := 1.0 - exp(-rate * float(ctx["dt"]))
	var rng := RandomNumberGenerator.new()
	# Seeded by the fire, the target and the fire's own age, so each step rolls afresh.
	rng.seed = hash([int(f.get("id", 0)), str(cand["key"]), int(ctx["minute"]), roundi(float(f.get("stage_h", 0.0)) * 600.0)])
	return rng.randf() < p


## Light `cand` (from candidates): a wild fire entity burning it. Returns its id.
static func ignite(a: GameAuthority, cand: Dictionary) -> int:
	var c := cfg()
	var kind := str(cand["kind"])
	var e := Fires.make_fire(cand["pos"])
	e["wild"] = kind
	e["key"] = cand["key"]
	e["stage"] = "fuel"
	var hours := 0.0
	var heat := 0.5
	var flame := 1.0
	match kind:
		"grass":
			hours = float(c["grass"]["hours"])
			heat = float(c["grass"]["heat"])
			flame = float(c["grass"]["flame_m"])
			e["at"] = cand["at"]
		"block":
			var bd := block_def(a.world.get_block(cand["at"].x, cand["at"].y, cand["at"].z))
			hours = float(bd.get("hours", 0.5))
			e["at"] = cand["at"]
		"woodpile":
			var pile := a.entities.get_entity(int(cand["id"]))
			for st in pile.get("stacks", []):
				var parts: Array = st.get("state", {}).get("parts", [])
				if parts.is_empty():
					continue
				var pc := {"item": st["item"], "material": parts[0]["material"], "condition": parts[0]["condition"]}
				hours += Fires.piece_hours(pc) * int(st["count"])
			hours = clampf(hours, 0.3, float(c["woodpile"]["max_hours"]))
			heat = 0.8
			e["target"] = int(cand["id"])
		"item":
			hours = float(c["items"]["hours"])
			flame = 0.5
			e["target"] = int(cand["id"])
		"tree":
			var t := a.entities.get_entity(int(cand["id"]))
			hours = float(c["tree"]["hours"]) * float(t.get("radius", 0.3)) / 0.3
			heat = 1.0
			flame = minf(float(c["tree"]["flame_m"]), float(t.get("height", 8.0)) * 0.5)
			e["target"] = int(cand["id"])
	e["burn_h"] = hours
	e["heat_v"] = heat * float(Fires.cfg()["ref_heat_value"])
	e["flame_m"] = flame
	return a.entities.add(e, true)


## A wild fire's fuel is spent: what it burned is gone.
static func burn_out(a: GameAuthority, f: Dictionary) -> void:
	match str(f["wild"]):
		"grass":
			var b: Vector3i = f["at"]
			var k := Vector2i(b.x, b.z)
			a.grass["cut"][k] = a.clock.hours if a.clock != null else 0.0
			mark_burned(a, k)
		"block":
			burn_block(a, f["at"])
		"woodpile", "item":
			a.entities.remove(int(f.get("target", -1)))
		"tree":
			var t := a.entities.get_entity(int(f.get("target", -1)))
			if not t.is_empty():
				SapTaps.on_felled(a, t)
				a.entities.remove(int(t["id"]))
				a.entities.add({"type": "stump", "species": t["species"], "pos": t["pos"], "radius": t["radius"],
					"height": 1.2, "burned": true}, false)
				var tp: Vector3 = t["pos"]
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						mark_burned(a, Vector2i(floori(tp.x) + dx, floori(tp.z) + dz))


## Burned ground (Kyle, question 522): the column (x, z) burned now. Its
## grass grows back faster (TallGrass.regrow_hours) and ground tilled there
## soon after starts with the ash's fertility (Farming.till, ash_fert).
## Kept in the grass state's "burned" (Vector2i -> game hour), forgotten
## after ground.ash_hours.
static func mark_burned(a: GameAuthority, k: Vector2i) -> void:
	var now := a.clock.hours if a.clock != null else 0.0
	var burned: Dictionary = a.grass.get("burned", {})
	a.grass["burned"] = burned
	burned[k] = now
	var keep := float(cfg()["ground"]["ash_hours"])
	if burned.size() % 64 == 0:   # now and then, forget old burns
		for o in burned.keys():
			if now - float(burned[o]) > keep:
				burned.erase(o)
	a.grass["version"] = int(a.grass["version"]) + 1


## Game hour column (x, z) last burned, or -1 (none within ground.ash_hours).
static func burned_at(state: Dictionary, x: int, z: int, now: float) -> float:
	var h = (state.get("burned", {}) as Dictionary).get(Vector2i(x, z))
	if h == null or now - float(h) > float(cfg()["ground"]["ash_hours"]):
		return -1.0
	return float(h)


## Fertility (and the hour it dates from) a plot tilled at (x, z) starts
## with: the ash of a recent burn, as much as a dressing of wood ash.
static func ash_fert(a: GameAuthority, x: int, z: int) -> Array:
	var now := a.clock.hours if a.clock != null else 0.0
	var h := burned_at(a.grass, x, z, now)
	if h < 0.0:
		return [0.0, now]
	return [float(cfg()["ground"]["fert"]), h]


## Animals run from a wild fire within animal_flee_m (Kyle, question 523):
## prey and predators alike. Returns true when this animal is fleeing it
## (Animals.step then does nothing else this frame).
static func animal_flees(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float) -> bool:
	var wild := wild_fires(a)
	if wild.is_empty():
		return false   # nothing burning wild anywhere: most frames, for every animal
	var pos: Vector3 = e["pos"]
	var r := float(cfg()["animal_flee_m"])
	var best := r + 1.0
	var at := Vector3.ZERO
	for f in wild:
		if not SOURCES.has(str(f["stage"])):
			continue
		var fp: Vector3 = f["pos"]
		if Vector2(fp.x - pos.x, fp.z - pos.z).length() > r:
			continue
		var d := fp.distance_to(pos)
		if d < best:
			best = d
			at = f["pos"]
	if best > r:
		return false
	if str(e.get("state", "")) != "flee":
		Animals.scare(a, e, at, Animals.scare_hours(e))
	else:
		e["threat"] = at
		e["scared_h"] = maxf(float(e.get("scared_h", 0.0)), a.clock.hours + Animals.scare_hours(e))
	Animals._flee(a, e, s, dt)
	return true


## Every wild fire entity (any stage), kept until a fire is added or removed
## (`EntityManager.type_version`): animals ask every frame whether one is near (code review,
## 2026-12-18; a ground search cost ~25 us per animal per frame).
static func wild_fires(a: GameAuthority) -> Array:
	var em := a.entities
	# get_meta(key, null) still errors on a missing key: a null default
	# counts as no default, so ask has_meta first.
	var c = a.get_meta("wild_fires") if a.has_meta("wild_fires") else null
	if c != null and int(c[0]) == em.type_version(["fire"]) and c[2] == em:
		return c[1]
	var out := []
	var ids := em.ids_of_type("fire")
	ids.sort()   # id order, like the ground search it replaces
	for id in ids:
		var f: Dictionary = em.entities[id]
		if is_wild(f):
			out.append(f)
	a.set_meta("wild_fires", [em.type_version(["fire"]), out, em])
	return out


## Burn away the flammable block at b: roof coverings go back to their bare
## rafter or beam (which can burn next), a beam or rafter run goes whole,
## anything else is taken out (both halves of a door). Nothing is dropped.
static func burn_block(a: GameAuthority, b: Vector3i) -> void:
	var world := a.world
	var s := world.get_block(b.x, b.y, b.z)
	if block_def(s).is_empty():
		return
	var tn := BlockRegistry.type_name(s)
	if Roofs.is_roof_state(s):
		world.set_block_data(b, Roofs.LAYERS_KEY, null, a.clock.hours if a.clock != null else 0.0)
		if tn.ends_with("_cap"):
			Roofs._swap(a, b, BlockRegistry.state_of("beam", {"axis": BlockRegistry.property(s, "axis"),
				"level": BlockRegistry.property(s, "level")}), [Shapes.DATA_KEY, Roofs.SOD_KEY, Roofs.LAYERS_KEY])
		elif BlockRegistry.property(s, "frame") == "rafter":
			var g := Roofs._geometry(s, "")
			g.erase("frame")
			Roofs._swap(a, b, BlockRegistry.state_of("rafter", g), [Shapes.DATA_KEY, Roofs.SOD_KEY, Roofs.LAYERS_KEY])
		else:
			Shapes._remove_one(a, b)
	elif Beams.is_run_state(s):
		BeamBrackets.after_burn(a, b, Beams._remove_run(a, b, Beams.id_at(world, b)))
	else:
		Shapes._remove(a, b)


## Players standing in a fire get burned: FireBurns does it for every fire,
## wild or not (Kyle, 2026-12-20), from Fires.step_all.
static func hurt_players(a: GameAuthority, dt: float) -> void:
	FireBurns.hurt_players(a, dt)


# --- setting it alight ------------------------------------------------------------

## What a lit torch right-clicked at `target` would set alight (Kyle,
## question 521: fires spread only once started on purpose), as a candidate
## for ignite, or {}. Tall grass only with Shift (target "lay"), so a plain
## right-click still pushes the torch into the ground.
static func torch_target(a: GameAuthority, st, target: Dictionary) -> Dictionary:
	if st == null or not Lights.is_torch(str(st["item"])) or not Lights.is_lit(a, st):
		return {}
	match str(target.get("kind", "")):
		"entity":
			var e := a.entities.get_entity(int(target.get("id", -1)))
			var t := str(e.get("type", ""))
			if not t in ["tree", "woodpile", "item"]:
				return {}
			var k := 0.0
			match t:
				"tree":
					k = tree_catch(e)
				"woodpile":
					k = woodpile_catch(e)
				"item":
					k = item_catch(GameAuthority.entity_stack(e))
			if k <= 0.0:
				return {}
			return {"key": "e:%d" % int(e["id"]), "kind": t, "id": int(e["id"]), "pos": e["pos"], "catch": k}
		"voxel":
			if not target.has("micro"):
				return {}
			var b := GameAuthority.block_of(target["micro"])
			var bd := block_def(a.world.get_block(b.x, b.y, b.z))
			if not bd.is_empty():
				return {"key": "b:%d,%d,%d" % [b.x, b.y, b.z], "kind": "block", "at": b,
					"pos": Vector3(b.x + 0.5, b.y + 0.1, b.z + 0.5), "catch": float(bd["catch"])}
			if bool(target.get("lay", false)) and TallGrass.at_block(a, b) >= float(TallGrass.cfg()["min_growth"]):
				return {"key": "g:%d,%d" % [b.x, b.z], "kind": "grass", "at": b,
					"pos": Vector3(b.x + 0.5, TallGrass.stand_base(a.world, b.x, b.y, b.z), b.z + 0.5), "catch": 1.0}
	return {}


static func wants_torch(a: GameAuthority, st, target: Dictionary) -> bool:
	return not torch_target(a, st, target).is_empty()


## A lit torch held to something flammable: it catches at once.
static func torch(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	var cand := torch_target(a, st, target)
	if cand.is_empty():
		return a._fail(pid, "")
	if not a._in_reach(pid, cand["pos"]):
		return a._fail(pid, "Too far away.")
	if burning_keys(a).has(str(cand["key"])):
		return a._fail(pid, "It's already burning.")
	if dryness(a, cand["pos"]) <= 0.0:
		return a._fail(pid, "It's too wet to catch.")
	var id := ignite(a, cand)
	a.feedback.emit(pid, "You hold the torch to it and it catches. Fire spreads to dry grass, wood and thatch nearby, fastest downwind: keep clear.")
	return {"ok": true, "action": "set_alight", "fire": id, "position": cand["pos"]}


# --- putting it out ---------------------------------------------------------------

## A water container right-clicked onto a burning wild fire.
static func wants_douse(fe: Dictionary, st) -> bool:
	return is_wild(fe) and SOURCES.has(str(fe.get("stage", ""))) and st != null \
		and WaterContainers.holds_water(str(st["item"])) and Liquids.amount(st) > 0.0 and Liquids.kind(st) == "water"


static func douse(a: GameAuthority, pid: int, fe: Dictionary, addr: String) -> Dictionary:
	var c := cfg()
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if not a._in_reach(pid, fe["pos"]):
		return a._fail(pid, "Too far away.")
	var use := minf(float(c["douse_l"]), Liquids.amount(st))
	st["water_l"] = Liquids.amount(st) - use
	if Liquids.amount(st) <= 0.0001:
		Liquids.empty(st)
	a.inventory_changed.emit(pid)
	var n := 0
	for f in a.entities.within_xz(fe["pos"], float(c["douse_m"]), ["fire"]):
		if is_wild(f) and SOURCES.has(str(f["stage"])):
			put_out(a, f)
			n += 1
	a.feedback.emit(pid, "You pour %s of water on the flames: %s." % [Units.volume(use),
		"that patch is out" if n <= 1 else "%d burning patches are out" % n])
	return {"ok": true, "action": "douse", "doused": n, "position": fe["pos"]}


## Put a wild fire out: what it was burning stays (removed next step).
static func put_out(a: GameAuthority, f: Dictionary) -> void:
	f["stage"] = "out"
	f["burn_h"] = 0.0
	a.entities.changed(int(f["id"]))


## Laying a fire on a tall grass stand flattens it (a cleared pit under it).
static func clear_under(a: GameAuthority, pos: Vector3) -> void:
	var x := floori(pos.x)
	var z := floori(pos.z)
	var gy := TallGrass.stand_y(a.world, x, z)
	if gy < 0 or absf(TallGrass.stand_base(a.world, x, gy, z) - pos.y) > 0.6:
		return
	if a.grass["cut"].has(Vector2i(x, z)):
		return
	a.grass["cut"][Vector2i(x, z)] = a.clock.hours if a.clock != null else 0.0
	a.grass["version"] = int(a.grass["version"]) + 1


## A player-facing line for a wild fire.
static func describe(f: Dictionary) -> String:
	var what := {"grass": "Burning grass", "block": "A burning building piece", "woodpile": "A burning woodpile",
		"item": "Something burning on the ground", "tree": "A burning tree"}.get(str(f["wild"]), "A fire") as String
	return "%s: it will spread to dry grass, wood and thatch near it. Pour water on it to put it out." % what


# --- right click (RmbTable) ----------------------------------------------


static func rmb_torch() -> RmbRow:
	# A lit torch sets it alight (Kyle, question 521).
	return RmbRow.make("fire.torch",
		func(c: RmbClick) -> bool: return FireSpread.wants_torch(c.a, c.st, c.target),
		func(c: RmbClick) -> Dictionary: return FireSpread.torch(c.a, c.pid, c.addr, c.target)).sent_when(func(c: RmbClick) -> bool: return Lights.is_torch(c.item) and FireSpread.wants_torch(c.a, c.st, c.target))


static func rmb_douse() -> RmbRow:
	return RmbRow.make("fire.douse",
		func(c: RmbClick) -> bool: return FireSpread.wants_douse(c.e, c.st),
		func(c: RmbClick) -> Dictionary: return FireSpread.douse(c.a, c.pid, c.e, c.addr)).at("fire")
