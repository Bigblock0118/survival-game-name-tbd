class_name Farming
extends RefCounted
## Stone Age farming (M5 leftovers, first draft; Block's "Farming and
## husbandry" section; crops chosen by Block, 2026-12-17: wild plants plus
## wild cereals). Numbers are in data/soil.json "farming"; each crop's needs
## are under "crop" in its data/plants.json species.
##
## - Tilling: right-click the top of grass or dirt with a digging stick or a
##   wooden hoe (a "till" tool action). Each stroke adds the tool's power,
##   less on hard ground; at 1.0 the block becomes tilled soil, a plot.
## - The plot: per-block data "plot" on the tilled block: three nutrients
##   "n", "p", "k" with their "base" and "nut_h" (SoilNutrients; Block,
##   question 2211), "fert", "fert_h" and "fert_half" (fertilizer added per
##   nutrient and when; it fades), "wet" and "wet_h" (water poured on and
##   when; it dries), "weed" (weeds left from the last crop, Weeds).
##   Moisture is the column's soil moisture plus what was poured and what
##   rain has left (RainWater); fertility
##   for a crop is mostly the nutrient it feeds on, plus fertilizer.
## - Sowing: right-click a seed (an item with "sow": species) onto a plot.
##   The crop is a plant entity with "crop": true over the plot. It grows by
##   game time scaled by how well the plot suits it (moisture near its
##   "water" need, fertility), worked out in step() with curing.
## - Harvest: E on a grown crop takes the whole stand: its gives scaled by
##   how well it grew, plus seed back, and the plot loses "draw" of the
##   nutrient the crop feeds on (less of the others); resting a plot or
##   rotating crops lets them come back. Weeds slow a growing crop until
##   pulled (E) or hoed (a till tool's right-click).
## - Watering: pour a water container onto a plot, or let rain do it
##   (RainWater; Block, 2026-12-28). Fertilizing: right-click
##   wood ash onto it. E on a plot reads its moisture and fertility.
## - Seasons: crops grow at the season's pace (none in winter); frost kills
##   them, except einkorn and barley, which overwinter (Block, question 205;
##   frost_kills, overwinter_growth).
## - Fallow: an unsown plot weeds over, and one nobody tends ("tend_h") for a
##   season with no crop standing goes back to grass (Block, question 2245;
##   Weeds.goes_wild, go_wild).

const KEY := "plot"


static func cfg() -> Dictionary:
	return GameData.soil_cfg().get("farming", {})


static func tilled_id() -> int:
	return BlockRegistry.id("tilled_soil")


static func is_tilled(s: int) -> bool:
	return s == tilled_id()


## Tilling power of a tool (0 = it can't till).
static func till_power(tool_id: String) -> float:
	return float((ToolDefs.tool_data(tool_id).get("till", {}) as Dictionary).get("power", 0.0))


static func crop_cfg(species: String) -> Dictionary:
	return GameData.plant(species).get("crop", {})


static func sows(item_id: String) -> String:
	return str(GameData.item(item_id).get("sow", ""))


static func is_fertilizer(item_id: String) -> bool:
	return (cfg().get("fertilizers", {}) as Dictionary).has(item_id)


## A fertilizer's {"add", "half_h"}: a plain number in the data adds that
## and fades at fert_half_h; {"add", "half_h"} gives its own fading time
## (manure and compost, Q128 and Q138).
static func fertilizer(item_id: String) -> Dictionary:
	var v = (cfg().get("fertilizers", {}) as Dictionary).get(item_id, 0.0)
	var half := float(cfg().get("fert_half_h", 480.0))
	if v is Dictionary:
		return {"add": float((v as Dictionary).get("add", 0.0)), "half_h": float((v as Dictionary).get("half_h", half))}
	return {"add": float(v), "half_h": half}


## The block a right-click aims at: a block (for a top face, the one below
## the face) or the block under an aimed crop. Vector3i(-1, -1, -1) if none.
static func aimed_block(a: GameAuthority, target: Dictionary) -> Vector3i:
	match target.get("kind", ""):
		"voxel":
			if target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
				return Vector3i(-1, -1, -1)
			return GameAuthority.block_of(target["micro"])
		"entity":
			var e := a.entities.get_entity(int(target["id"]))
			if bool(e.get("crop", false)):
				return plot_under(e)
	return Vector3i(-1, -1, -1)


static func plot_under(e: Dictionary) -> Vector3i:
	var p: Vector3 = e["pos"]
	return Vector3i(floori(p.x), floori(p.y - 0.25), floori(p.z))


## Whether a right-click with `item` at `target` is farming.
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	var b := aimed_block(a, target)
	if b.y < 0:
		return false
	var s := a.world.get_block(b.x, b.y, b.z)
	if is_tilled(s):
		return sows(item) != "" or is_fertilizer(item) or WaterContainers.holds_water(item) and not HotStones.is_vessel_item(item) \
			or till_power(item) > 0.0
	# ground_block, so a half-height block reaches till() and hears why not.
	return till_power(item) > 0.0 and target.get("kind", "") == "voxel" and tillable(a.world.ground_block(b.x, b.y, b.z))


static func tillable(s: int) -> bool:
	return BlockRegistry.type_name(s) in (cfg().get("tills", ["grass", "dirt"]) as Array)


## Right-click: till, sow, water or fertilize.
static func use(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "")
	var item: String = st["item"]
	var b := aimed_block(a, target)
	var s := a.world.get_block(b.x, b.y, b.z)
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 1.0, 0.5)):
		return a._fail(pid, "Too far away.")
	if is_tilled(s):
		if sows(item) != "":
			return SeedCast.stroke(a, pid, target, false)   # one patch (held, FarmHands sweeps: Block, 2026-12-29)
		if is_fertilizer(item):
			return fertilize(a, pid, addr, b)
		if WaterContainers.holds_water(item):
			return water(a, pid, addr, b)
		if till_power(item) > 0.0 and Weeds.shows(Weeds.at(a, b)):
			return Weeds.pull(a, pid, b, item)
		return a._fail(pid, "It's tilled already. Sow seed in it, water it or spread ash, manure or compost on it.")
	return till(a, pid, item, b)


## One stroke of tilling.
static func till(a: GameAuthority, pid: int, tool_id: String, b: Vector3i) -> Dictionary:
	var w := a.world
	var s := w.ground_block(b.x, b.y, b.z)
	if not tillable(s):
		return a._fail(pid, "Only grass, dirt or subsoil can be tilled.")
	# A half-height block is refused until it is levelled (Block, question
	# 190): fill it up to a whole block or dig it down first.
	if w.is_half_block(b.x, b.y, b.z):
		return a._fail(pid, "The ground is uneven here. Fill it up or dig it down to level it first.")
	if w.get_block(b.x, b.y + 1, b.z) != VoxelDefs.AIR:
		return a._fail(pid, "Clear the ground above it first.")
	var top := Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5)
	for t in ["plant", "tree", "fire", "storage", "trap", "woodpile"]:
		if not a.entities.near(top, 0.7, t).is_empty():
			return a._fail(pid, "Something is growing or standing there.")
	var under := "subsoil" if BlockRegistry.type_name(s) == "subsoil" else ""   # bare subsoil has its own, poorer traits (question 98801)
	var t := Soil.traits(w, b.x, b.z, under)
	var hard := float(t.get("hardness", 0.35))
	var power := HoeEdge.power(a, pid, tool_id) * lerpf(1.3, 0.5, clampf(hard, 0.0, 1.0))   # a bronze hoe tills faster (question 4260)
	var key := GameAuthority.work_key("till", b)
	var done := float(a.work.get(key, 0.0)) + power
	a._wear_held(pid, tool_id, s, {"ok": true}, HoeEdge.wear(a, pid, tool_id))
	if done < 1.0 - 0.0001:
		a.work[key] = done
		return {"ok": true, "action": "till", "progress": done}
	a.work.erase(key)
	# Ground a pen stood on is richer (Q138): its dung goes into the nutrients.
	var dung := Husbandry.dung_at(a, b)
	var was: Dictionary = CropDamage.turned(a, b).get("plot", {})   # a plot boar rooted up keeps what it had
	w.set_block(b.x, b.y, b.z, tilled_id())
	var ash := FireSpread.ash_fert(a, b.x, b.z)   # recently burned ground is richer (Kyle, question 522)
	var p := SoilNutrients.start(w, b, dung, a.clock.hours, under)
	p["fert"] = SoilNutrients.fert_amounts("wood_ash", float(ash[0]))
	p["fert_h"] = ash[1]
	p["wet"] = 0.0
	p["wet_h"] = a.clock.hours
	p["weed"] = 0.0
	p["weed_h"] = a.clock.hours
	p["weed_p"] = Weeds.pressure(w, b)   # an unsown plot weeds over too (question 2245)
	p.merge(was, true)
	tend(p, a.clock.hours)
	w.set_block_data(b, KEY, p, a.clock.hours)
	PlantSpread.watch(a, b)
	a.feedback.emit(pid, "You break up the ground into a tilled plot. %s" % reading(a, b))
	return {"ok": true, "action": "till", "progress": 1.0, "completed": true}


## The plot's record (made from the column's soil if missing).
static func plot(a: GameAuthority, b: Vector3i) -> Dictionary:
	var got := a.world.get_block_data(b, KEY)
	if not got.is_empty() and got[0] is Dictionary:
		return (got[0] as Dictionary).duplicate()
	var p := SoilNutrients.start(a.world, b, 0.0, a.clock.hours)
	p["fert"] = {}
	p["fert_h"] = a.clock.hours
	p["wet"] = 0.0
	p["wet_h"] = a.clock.hours
	return p


static func _save(a: GameAuthority, b: Vector3i, p: Dictionary) -> void:
	a.world.set_block_data(b, KEY, p, a.clock.hours)
	PlantSpread.watch(a, b)   # so an untended plot goes back to grass (question 2245)


## Someone worked plot record p now (tilled, sowed, harvested, weeded,
## watered or fed it): its season untended starts again.
static func tend(p: Dictionary, hours: float) -> void:
	p["tend_h"] = hours


## A plot nobody has tended for a season, with no crop standing, goes back
## to grass (Block, question 2245): its record goes with the tilled block,
## and the grass grows a stand in from nothing like grass creeping back.
## Asked by PlantSpread for each plot it watches. True if it turned.
static func go_wild(a: GameAuthority, b: Vector3i) -> bool:
	var w := a.world
	if not is_tilled(w.get_block(b.x, b.y, b.z)) or not Weeds.crop_on(a, b).is_empty():
		return false
	if not Weeds.goes_wild(plot(a, b), a.clock.hours):
		return false
	Trails.lay_generated(w, b.x, b.y, b.z, VoxelDefs.GRASS)
	var k := Vector2i(b.x, b.z)
	a.grass["cut"][k] = a.clock.hours
	a.grass["version"] = int(a.grass["version"]) + 1
	return true


## 0-1: the column's soil moisture plus water poured on, drying by half
## every wet_half_h game hours, plus what rain has left (RainWater). Now, or
## at the earlier game time `at_h` (for a crop catching up).
static func moisture(a: GameAuthority, b: Vector3i, at_h := -1.0) -> float:
	var t := a.clock.hours if at_h < 0.0 else at_h
	var held := _ground_and_poured(a, b, t)
	return clampf(held + RainWater.adds(a, b, held, t), 0.0, 1.0)


static func _ground_and_poured(a: GameAuthority, b: Vector3i, t: float) -> float:
	var p := plot(a, b)
	var base := float(Soil.traits(a.world, b.x, b.z).get("moisture", 0.45))
	var wet_h := float(p.get("wet_h", 0.0))
	if t < wet_h and t < a.clock.hours:
		return base   # before the last pour
	var left := pow(0.5, maxf(0.0, t - wet_h) / float(cfg().get("wet_half_h", 24.0)))
	return clampf(base + float(p.get("wet", 0.0)) * left, 0.0, 1.0)


## 0-1: nutrients left plus fertilizer still working (it fades by half
## every fert_half_h game hours: never a permanent upgrade). For a species,
## mostly the nutrient it feeds on (SoilNutrients.fertility); with none, the
## mean of the three.
static func fertility(a: GameAuthority, b: Vector3i, species := "") -> float:
	return SoilNutrients.fertility(plot(a, b), a.clock.hours, species)


## How well the plot suits the species now, 0-1 (1 = ideal): moisture near
## the crop's "water" need, and fertility.
static func suits(a: GameAuthority, b: Vector3i, species: String, at_h := -1.0) -> float:
	var c := cfg()
	var need := float(crop_cfg(species).get("water", 0.5))
	var wet_fit := 1.0 - absf(moisture(a, b, at_h) - need) * float(c.get("water_k", 2.0))
	var fert_fit := lerpf(float(c.get("poor_fit", 0.3)), 1.0, clampf(fertility(a, b, species) / float(c.get("rich", 0.7)), 0.0, 1.0))
	return clampf(minf(clampf(wet_fit, 0.0, 1.0), 1.0) * fert_fit, float(c.get("min_fit", 0.1)), 1.0)


## `suits` averaged over a span of game time, sampled every few hours, so a
## crop that catches up days at once (its land was left alone) gets the rain
## of those days, not only of this moment.
static func suits_over(a: GameAuthority, b: Vector3i, species: String, from_h: float, to_h: float) -> float:
	var n := clampi(ceili((to_h - from_h) / 6.0), 1, 40)
	var sum := 0.0
	for i in n:
		sum += suits(a, b, species, from_h + (to_h - from_h) * float(i + 1) / float(n))
	return sum / float(n)


## The seasons hook (Block): crops grow at the season's pace (Climate,
## data/climate.json "plants" growth; nothing grows in winter).
static func season_mult(a: GameAuthority, _species: String) -> float:
	if a != null and a.clock != null:
		return Climate.growth_mult(a.clock.hours)
	return 1.0


## `say`: tell the player how the plot suits the crop.
static func sow(a: GameAuthority, pid: int, addr: String, b: Vector3i, say := true) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	var species := sows(st["item"])
	if a.world.get_block(b.x, b.y + 1, b.z) != VoxelDefs.AIR:
		return a._fail(pid, "There's no room above the plot.")
	var top := Vector3(b.x + 0.5, b.y + 1.0, b.z + 0.5)
	for e in a.entities.near(top, 0.45, "plant"):
		return a._fail(pid, "Something is already growing in this plot.")
	var per := int(crop_cfg(species).get("seed_per_plot", 1))
	var seed_item := str(st["item"])
	if a.count_item(pid, seed_item) < per:
		return a._fail(pid, "Sowing a plot takes %d %s." % [per, ItemDefs.item_name(seed_item).to_lower()])
	var used_lines: Array[int] = []
	var left_need := per
	var take_first := Inventory.remove(inv, addr, left_need)
	if not take_first.is_empty():
		var cnt := int(take_first["count"])
		for _i in cnt:
			used_lines.append(Domestication.line_of(take_first))
		left_need -= cnt
	if left_need > 0:
		for extra in Inventory.take_item(inv, seed_item, left_need):
			var ec := int(extra["count"])
			for _i in ec:
				used_lines.append(Domestication.line_of(extra))
	var line_sum := 0
	for ln in used_lines:
		line_sum += ln
	var sown_line := floori(float(line_sum) / float(maxi(1, used_lines.size())))
	a.inventory_changed.emit(pid)
	var e := Gathering.make_plant(species, top)
	e["crop"] = true
	e["sown_h"] = a.clock.hours
	e["g"] = 0.0
	e["g_h"] = a.clock.hours
	e["raid_h"] = a.clock.hours   # deer and boar may come from now on (CropRaiders)
	e["fit_sum"] = 0.0
	Domestication.set_line(e, sown_line)
	# Nutrients come back more slowly under a crop; the plot's weeds go onto it.
	var p := plot(a, b)
	SoilNutrients.on_sow(p, a.clock.hours)
	Weeds.on_sow(a.world, b, p, e, a.clock.hours)
	tend(p, a.clock.hours)
	_save(a, b, p)
	var id := a.entities.add(e)
	Villages.sown(a)   # farming villages may appear from now on (question 2260)
	var name := str(GameData.plant(species).get("name", species)).to_lower()
	if say:
		a.feedback.emit(pid, "You sow %s. %s" % [name, reading(a, b, species)])
	return {"ok": true, "action": "sow", "id": id, "species": species}


static func water(a: GameAuthority, pid: int, addr: String, b: Vector3i) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	var l := minf(WaterContainers.water_l(st), float(cfg().get("pour_l", 1.0)))
	if l <= 0.0001:
		return a._fail(pid, "It's empty: fill it at water first.")
	st["water_l"] = WaterContainers.water_l(st) - l
	var p := plot(a, b)
	var left := pow(0.5, maxf(0.0, a.clock.hours - float(p.get("wet_h", 0.0))) / float(cfg().get("wet_half_h", 24.0)))
	p["wet"] = minf(float(p.get("wet", 0.0)) * left + l * float(cfg().get("wet_per_l", 0.25)), float(cfg().get("wet_max", 0.6)))
	p["wet_h"] = a.clock.hours
	tend(p, a.clock.hours)
	_save(a, b, p)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You water the plot (%s). %s" % [Units.volume(l), reading(a, b)])
	return {"ok": true, "action": "water", "moisture": moisture(a, b)}


static func fertilize(a: GameAuthority, pid: int, addr: String, b: Vector3i) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	var item: String = st["item"]
	var fz := fertilizer(item)
	var p := plot(a, b)
	# Each fertilizer feeds the three nutrients in its own mix (wood ash
	# mostly potassium, manure nitrogen, bone meal phosphorus; question
	# 2211), and manure and compost fade more slowly than ash (Q138).
	SoilNutrients.add_fert(p, item, float(fz["add"]), float(fz["half_h"]), a.clock.hours)
	tend(p, a.clock.hours)
	_save(a, b, p)
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You work the %s into the plot. %s" % [ItemDefs.item_name(item).to_lower(), reading(a, b)])
	return {"ok": true, "action": "fertilize", "fertility": fertility(a, b)}


## Grow a crop from its last step to now at the rate the plot allows, and
## keep sown_h so PlantGrowth's stages and size read the right growth.
## Called with curing. A crop whose plot is gone dies. Returns true if
## the entity changed or was removed.
static func step(a: GameAuthority, id: int, e: Dictionary) -> bool:
	var b := plot_under(e)
	if not is_tilled(a.world.get_block(b.x, b.y, b.z)):
		a.entities.remove(id)
		return true
	if e.has("picked_h"):
		# Trampled (Trails): it starts again from the ground.
		e.erase("picked_h")
		e["g"] = 0.0
		e["fit_sum"] = 0.0
	var dt := a.clock.hours - float(e.get("g_h", a.clock.hours))
	if dt < float(cfg().get("step_h", 1.0)):
		return false
	var d := GameData.plant(e["species"])
	if frost_kills(a, e, a.clock.hours - dt, a.clock.hours):
		_crop_lost(a, b, e)
		a.entities.remove(id)
		return true
	var grow_h := maxf(1.0, float(crop_cfg(e["species"]).get("grow_days", d.get("regrow_days", 3.0))) * 24.0)
	var fit := suits_over(a, b, e["species"], a.clock.hours - dt, a.clock.hours) * Weeds.slow(float(e.get("weed", 0.0)))
	var g := float(e.get("g", 0.0))
	# By season (Climate.growing_hours: nothing grows in winter); a crop's
	# own season_mult is the hook for species that differ later.
	var grow_dt := Climate.growing_hours(a.clock.hours - dt, a.clock.hours)
	if g < 1.0:
		Weeds.grow(e, grow_dt)   # seeded from wild ground nearby (question 2211)
	var dg := grow_dt / grow_h * fit
	dg = overwinter_growth(a, e, g, dg, grow_dt, fit)
	# The fit while growing counts toward the yield (up to grown).
	var grow_part := clampf(1.0 - g, 0.0, dg)
	e["fit_sum"] = float(e.get("fit_sum", 0.0)) + grow_part * fit
	g += dg
	e["g"] = g
	e["g_h"] = a.clock.hours
	e["sown_h"] = a.clock.hours - g * PlantGrowth._grow_h(d)
	a.entities.changed(id)
	return true


## A crop died before its harvest (frost): its weeds stay on the plot and
## the nutrients come back at the fallow pace again.
static func _crop_lost(a: GameAuthority, b: Vector3i, e: Dictionary) -> void:
	var p := plot(a, b)
	SoilNutrients.on_lost(p, a.clock.hours)
	Weeds.on_gone(p, e, a.clock.hours)
	_save(a, b, p)


## Frost (Block, question 205): does the air at the crop's plot fall below
## frost_kill_c between two game times? Hardy crops (an overwinter block)
## never die of it. Checked an hour at a time (at most 240 hours back).
static func frost_kills(a: GameAuthority, e: Dictionary, from_h: float, to_h: float) -> bool:
	if Climate.is_fixed() or not (crop_cfg(e["species"]).get("overwinter", {}) as Dictionary).is_empty():
		return false
	var kill := float(cfg().get("frost_kill_c", -1.0))
	var lat := Climate.latitude_at(a.world, e["pos"])
	var cool := Climate.cool_at(a.world, e["pos"])   # frost comes sooner up high (question 3225)
	var t := maxf(from_h, to_h - 240.0)
	while t < to_h:
		t = minf(t + 1.0, to_h)
		if Climate.air_c(t, lat, cool) < kill:
			return true
	return false


## Winter grains (Block, question 205): sown in autumn or winter, an
## overwintering crop grows only to its cap and waits (`wintering`); from
## spring the rest takes `spring_days` of growing time, so it ripens early
## the next summer. Returns the growth step to use.
static func overwinter_growth(a: GameAuthority, e: Dictionary, g: float, dg: float, grow_dt: float, fit: float) -> float:
	var oc: Dictionary = crop_cfg(e["species"]).get("overwinter", {})
	if oc.is_empty() or Climate.is_fixed() or g >= 1.0:
		return dg
	var cap := float(oc.get("cap", 0.4))
	var season := Calendar.season(a.clock.hours)
	if season == "autumn" or season == "winter":
		if g + dg > cap:
			e["wintering"] = true
		return clampf(cap - g, 0.0, dg) if bool(e.get("wintering", false)) or g + dg > cap else dg
	if bool(e.get("wintering", false)):
		return grow_dt / maxf(1.0, Calendar.year_day(float(oc.get("spring_days", 28.0))) * 24.0) * (1.0 - cap) * fit
	return dg


## Seed a wild patch gives when gathered at one of its seed stages
## ("seeds" in its species), or {}.
static func wild_seeds(e: Dictionary, hours: float) -> Dictionary:
	var sd: Dictionary = GameData.plant(e["species"]).get("seeds", {})
	if sd.is_empty() or Gathering.plant_picked(e):
		return {}
	if not (sd.get("stages", []) as Array).has(PlantGrowth.stage(e, hours)):
		return {}
	return {"item": sd["item"], "count": int(sd.get("count", 1))}


## Mean fit over the crop's growth so far (0-1).
static func mean_fit(e: Dictionary) -> float:
	var g := minf(float(e.get("g", 0.0)), 1.0)
	return clampf(float(e.get("fit_sum", 0.0)) / maxf(g, 0.0001), 0.0, 1.0) if g > 0.0 else 0.0


## E on a grown crop: the whole stand, scaled by how well it grew, plus
## seed back; the plot gives up "draw" nutrients. Cereal ears shatter by
## hand or flake and the sickle saves them (Reaping.keep, question 2041).
## quiet: no message on success (a sickle's sweep).
static func harvest(a: GameAuthority, pid: int, id: int, e: Dictionary, quiet := false) -> Dictionary:
	var d := GameData.plant(e["species"])
	var name := str(d.get("name", e["species"]))
	if float(e.get("g", 0.0)) < 1.0 - 0.0001:
		var b0 := plot_under(e)
		if Weeds.shows(float(e.get("weed", 0.0))):
			return Weeds.pull(a, pid, b0, "")   # E on a weedy growing crop pulls weeds (question 2211)
		return a._fail(pid, "%s: still growing (%d%%). %s" % [name, roundi(100.0 * float(e.get("g", 0.0))), reading(a, b0, e["species"])])
	var cc := crop_cfg(e["species"])
	var sp := str(e["species"])
	var fit := mean_fit(e)
	var sown_line := Domestication.line_of(e)
	var dom := Domestication.next_harvest(sp, sown_line, fit)
	var mult := lerpf(float(cfg().get("yield_low", 0.5)), float(cfg().get("yield_high", 1.5)), fit) * Domestication.yield_mult(sp, sown_line) * SeedCast.yield_mult(e)
	var got := PackedStringArray()
	var all: Array = []
	var keep := Reaping.keep(sp, str(a.held_tool(pid)[0]), sown_line)
	var lost := 0
	for g in d.get("gives", []):
		var gg := (g as Dictionary).duplicate()
		var whole := maxi(1, roundi(float(gg["count"]) * mult))
		gg["count"] = maxi(1, roundi(float(gg["count"]) * mult * keep))
		lost += whole - int(gg["count"])
		if not bool(dom["on_seed"]):   # the gives are the seed (grain, peas, lentils)
			if bool(dom["became_domestic"]):
				gg["item"] = str(dom["domestic_ears"])
			elif int(dom["line"]) > 0:
				gg[Domestication.KEY] = int(dom["line"])
		all.append(gg)
	var seed: String = str(cc.get("seed", ""))
	if seed != "" and int(cc.get("seed_back", 0)) > 0:
		var back := {"item": seed, "count": maxi(1, roundi(float(cc["seed_back"]) * mult))}
		if bool(dom["on_seed"]):   # flax: the line is on the seed, not the stalks
			if bool(dom["became_domestic"]):
				back["item"] = str(dom["domestic_seed"])
			elif int(dom["line"]) > 0:
				back[Domestication.KEY] = int(dom["line"])
		all.append(back)
	for gg in all:
		var stk := Gathering._give_stack(gg)
		if (gg as Dictionary).has(Domestication.KEY):
			Domestication.set_line(stk, int(gg[Domestication.KEY]))
		var n := a.give_stack(pid, stk)
		if n < int(gg["count"]):
			var rest := stk.duplicate(true)
			rest["count"] = int(gg["count"]) - n
			a._spawn_item(rest, e["pos"])
		got.append("%d %s" % [int(gg["count"]), ItemDefs.item_name(gg["item"]).to_lower()])
	var b := plot_under(e)
	var p := plot(a, b)
	var drawn := SoilNutrients.on_harvest(p, sp, a.clock.hours)
	Weeds.on_gone(p, e, a.clock.hours)
	tend(p, a.clock.hours)
	_save(a, b, p)
	Villages.took(a, pid, e, "crop")   # a village's harvest is theirs
	a.entities.remove(id)
	var dom_note := ""
	if bool(dom["became_domestic"]):
		var dname := str(GameData.plant(str(dom["domestic_species"])).get("name", str(dom["domestic_species"]))).to_lower()
		dom_note = "  The seed line has crossed into %s!" % dname
	elif bool(dom["advanced"]):
		dom_note = "  Saved seed from this plot improves the line (%d/%d)." % [int(dom["line"]), Domestication.threshold()]
	if not quiet:
		a.feedback.emit(pid, "You harvest the %s: %s (it grew %s). It drew most on the soil's %s%s.%s%s" % [name.to_lower(), ", ".join(got), fit_word(fit),
			SoilNutrients.nutrient_name(drawn), SoilNutrients.fixes_note(sp), Reaping.lost_note(lost), dom_note])
	return {"ok": true, "action": "harvest", "count": got.size(), "mult": mult, "lost": lost, "drawn": drawn,
		"line": int(dom["line"]), "became_domestic": bool(dom["became_domestic"])}


## The right-click hint for the target panel: ["RMB", text, can].
static func hint(a: GameAuthority, item: String, target: Dictionary) -> Array:
	var b := aimed_block(a, target)
	var name := ItemDefs.item_name(item).to_lower()
	if not is_tilled(a.world.get_block(b.x, b.y, b.z)):
		var done := float(a.work.get(GameAuthority.work_key("till", b), 0.0))
		return ["RMB", "Till the ground into a plot (%d%%)" % roundi(done * 100.0), true]
	var crop: bool = target.get("kind", "") == "entity"
	if sows(item) != "":
		if not SeedCast.open(a, b, item).is_empty():
			return ["Hold RMB", "Cast the %s over the bare patches" % name if crop else "Sow the %s: sweep over the plot, and on to the next" % name, true]
		return ["RMB", "This plot is sown" if SeedCast.unsprouted(SeedCast.crop_at(a, b)) else "Something is already growing here", false]
	if is_fertilizer(item):
		return ["RMB", "Work the %s into the plot" % name, true]
	if WaterContainers.holds_water(item):
		return ["RMB", "Water the plot", true]
	var weed := Weeds.at(a, b)
	if till_power(item) > 0.0 and Weeds.shows(weed):
		return ["RMB", "Hoe the weeds (%d%%)" % roundi(weed * 100.0), true]
	return ["RMB", "It's tilled already", false]


## The target panel's line for a sown crop.
static func crop_info(a: GameAuthority, e: Dictionary) -> String:
	var t := "Sown in a plot, %d%% grown. %s" % [roundi(100.0 * minf(1.0, float(e.get("g", 0.0)))), reading(a, plot_under(e), e["species"])]
	if bool(e.get("wintering", false)) and float(e.get("g", 0.0)) < 1.0:
		t += " A green tuft: it waits out the winter and ripens early next summer."
	t += Domestication.crop_note(e) + SeedCast.crop_note(a, e) + CropDamage.crop_note(a, e)
	return t


## The reading's line for an unsown plot left untended for over a third of
## its time to grass, or "".
static func fallow_text(a: GameAuthority, b: Vector3i, p: Dictionary) -> String:
	var idle := Weeds.untended_h(p, a.clock.hours)
	var whole := Weeds.wild_h()
	if idle < whole / 3.0 or not Weeds.crop_on(a, b).is_empty():
		return ""
	var left := maxi(1, ceili((whole - idle) / 24.0))
	return "Left untended %d days: it goes back to grass in about %d more unless it is worked." % [floori(idle / 24.0), left]


static func fit_word(f: float) -> String:
	if f >= 0.8:
		return "well"
	if f >= 0.5:
		return "fairly"
	return "poorly"


static func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


## What inspecting a plot shows (Block: every hidden value can be read).
static func reading(a: GameAuthority, b: Vector3i, species := "") -> String:
	var m := moisture(a, b)
	var p := plot(a, b)
	var out := "Moisture %s. %s." % [_pct(m), SoilNutrients.text(p, a.clock.hours)]
	var rain := RainWater.note(a, b, _ground_and_poured(a, b, a.clock.hours))
	if rain != "":
		out += " " + rain
	var weeds := Weeds.text(Weeds.at(a, b))
	if weeds != "":
		out += " " + weeds
	var wild := fallow_text(a, b, p)
	if wild != "":
		out += " " + wild
	if species != "":
		var need := float(crop_cfg(species).get("water", 0.5))
		var word := "suits it"
		if m < need - 0.15:
			word = "too dry for it: water it"
		elif m > need + 0.15:
			word = "too wet for it"
		out += " %s likes moisture near %s: this %s." % [str(GameData.plant(species).get("name", species)), _pct(need), word]
		var main := SoilNutrients.feeds(species)
		var nname := SoilNutrients.nutrient_name(main)
		out += " It feeds mostly on %s." % nname
		if SoilNutrients.with_fert(p, main, a.clock.hours) < float(SoilNutrients.cfg().get("low", 0.35)):
			var best := SoilNutrients.best_fertilizer(main)
			var fix := "spread %s on it" % ItemDefs.item_name(best).to_lower() if best != "" else "spread manure or compost on it"
			out += " Low in %s: %s, rest the plot or sow a crop that feeds on another." % [nname, fix]
	return out


# --- right click (RmbTable) ----------------------------------------------


static func rmb_work() -> RmbRow:
	return RmbRow.make("farm.work",
		func(c: RmbClick) -> bool: return Farming.wants(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Farming.use(c.a, c.pid, c.addr, c.target)).sent()
