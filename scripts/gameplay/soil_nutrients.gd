class_name SoilNutrients
extends RefCounted
## Three soil nutrients on a farm plot (Block, question 2211, 2026-12-22:
## "three nutrients plus weeds", after Vintage Story). Numbers in
## data/soil.json "nutrients"; each crop names the one it feeds on mostly
## ("feeds" in its data/plants.json crop).
##
## The plot record (Farming.KEY per-block data) keeps, besides moisture and
## fertilizer:
## - "n", "p", "k": each nutrient as last worked out, 0-1, at "nut_h";
## - "base": {"n", "p", "k"}: the soil's own level, which every nutrient
##   creeps back toward (fallow), halving the gap every recover_half_h game
##   hours while nothing is sown, crop_recover times as fast under a crop;
## - "sown": true while a crop stands in it (set by sowing, cleared by the
##   harvest or a crop's death), which picks the pace;
## - "fert": {"n", "p", "k"}: fertilizer worked in, fading together by
##   "fert_h" and "fert_half" (Farming.fertilize).
## A record from before the split (one "nut") reads as that for all three.


static func cfg() -> Dictionary:
	return GameData.soil_cfg().get("nutrients", {})


static func keys() -> Array:
	return cfg().get("keys", ["n", "p", "k"])


static func nutrient_name(key: String) -> String:
	return str((cfg().get("names", {}) as Dictionary).get(key, key))


## The nutrient a species feeds on mostly ("feeds" in its crop).
static func feeds(species: String) -> String:
	return str(Farming.crop_cfg(species).get("feeds", "n"))


## The soil's own level of each nutrient at block b: Soil.traits' nutrients,
## tilted by ground (ground_tilt) and varied by a smooth field of its own.
static func soil_levels(world: VoxelWorld, b: Vector3i, ground := "") -> Dictionary:
	var c := cfg()
	var t := Soil.traits(world, b.x, b.z, ground)
	var total := float(t.get("nutrients", 0.5))
	var tilt: Dictionary = (c.get("ground_tilt", {}) as Dictionary).get(str(t.get("ground", "")), {})
	var v := float(c.get("variation", 0.0))
	var out := {}
	var i := 0
	for k in keys():
		var lv := total + float(tilt.get(k, 0.0))
		if v > 0.0 and world != null:
			var f := PlantPlacement.field(b.x, b.z, float(c.get("variation_m", 24.0)), 61 + i * 7, world.world_seed)
			lv += (f * 2.0 - 1.0) * v
		out[k] = clampf(lv, 0.0, 1.0)
		i += 1
	return out


## A new plot record's nutrients: the soil's levels plus extra (a pen's
## dung, question 138) on each. base stays the soil's own.
static func start(world: VoxelWorld, b: Vector3i, extra: float, hours: float, ground := "") -> Dictionary:
	var base := soil_levels(world, b, ground)
	var p := {"base": base, "nut_h": hours, "sown": false}
	for k in keys():
		p[k] = minf(1.0, float(base[k]) + extra)
	return p


static func _base(p: Dictionary, key: String) -> float:
	var base: Dictionary = p.get("base", {})
	if base.has(key):
		return float(base[key])
	return float(p.get("nut", 0.5))


static func _stored(p: Dictionary, key: String) -> float:
	if p.has(key):
		return float(p[key])
	return float(p.get("nut", 0.5))   # a record from before the split


## One nutrient now, 0-1, with the recovery toward the soil's level since
## nut_h worked in (fallow pace, or crop_recover times it under a crop).
static func level(p: Dictionary, key: String, hours: float) -> float:
	var c := cfg()
	var base := _base(p, key)
	var v := _stored(p, key)
	if v >= base:
		return v   # richer than the soil (dung): it stays until drawn
	var dt := maxf(0.0, hours - float(p.get("nut_h", hours)))
	var pace := float(c.get("crop_recover", 0.25)) if bool(p.get("sown", false)) else 1.0
	var gone := pow(0.5, dt * pace / maxf(1.0, float(c.get("recover_half_h", 480.0))))
	return clampf(base - (base - v) * gone, 0.0, 1.0)


static func levels(p: Dictionary, hours: float) -> Dictionary:
	var out := {}
	for k in keys():
		out[k] = level(p, k, hours)
	return out


## Write the recovery so far into the record (before a change of pace or a
## draw), so level() goes on from now.
static func settle(p: Dictionary, hours: float) -> void:
	for k in keys():
		p[k] = level(p, k, hours)
	p["nut_h"] = hours
	p.erase("nut")


## Fertilizer still working on one nutrient.
static func fert_on(p: Dictionary, key: String, hours: float) -> float:
	var f = p.get("fert", 0.0)
	var amount := 0.0
	if f is Dictionary:
		amount = float((f as Dictionary).get(key, 0.0))
	else:
		amount = float(f)   # a single number from before the split: on all three
	var half := float(p.get("fert_half", Farming.cfg().get("fert_half_h", 480.0)))
	return amount * pow(0.5, maxf(0.0, hours - float(p.get("fert_h", hours))) / maxf(1.0, half))


## A nutrient plus the fertilizer on it, 0-1.
static func with_fert(p: Dictionary, key: String, hours: float) -> float:
	return clampf(level(p, key, hours) + fert_on(p, key, hours), 0.0, 1.0)


## Fertility for a species: main_share of the nutrient it feeds on, the
## rest from the mean of the other two. With no species, the mean of all.
static func fertility(p: Dictionary, hours: float, species := "") -> float:
	var ks := keys()
	if species == "":
		var sum := 0.0
		for k in ks:
			sum += with_fert(p, k, hours)
		return sum / maxf(1.0, float(ks.size()))
	var main := feeds(species)
	var others := 0.0
	var n := 0
	for k in ks:
		if k != main:
			others += with_fert(p, k, hours)
			n += 1
	var share := float(cfg().get("main_share", 0.7))
	return clampf(with_fert(p, main, hours) * share + (others / maxf(1.0, float(n))) * (1.0 - share), 0.0, 1.0)


## How a fertilizer item splits over the nutrients ("mix" in its farming
## fertilizers entry; all 1 if none).
static func mix(item_id: String) -> Dictionary:
	var v = (Farming.cfg().get("fertilizers", {}) as Dictionary).get(item_id, {})
	var m: Dictionary = (v as Dictionary).get("mix", {}) if v is Dictionary else {}
	var out := {}
	for k in keys():
		out[k] = float(m.get(k, 1.0))
	return out


## Fertilizer amounts per nutrient for `add` of item_id.
static func fert_amounts(item_id: String, add: float) -> Dictionary:
	var m := mix(item_id)
	var out := {}
	for k in keys():
		out[k] = add * float(m[k])
	return out


## Work `add` of a fertilizer into the record: what is still working is
## kept, the new adds on, each nutrient capped at fert_max, and the fading
## time is the mix of both by amount (Q138).
static func add_fert(p: Dictionary, item_id: String, add: float, half_h: float, hours: float) -> void:
	var old_half := float(p.get("fert_half", Farming.cfg().get("fert_half_h", 480.0)))
	var cap := float(Farming.cfg().get("fert_max", 0.5))
	var amounts := fert_amounts(item_id, add)
	var f := {}
	var kept_sum := 0.0
	var add_sum := 0.0
	for k in keys():
		var kept := fert_on(p, k, hours)
		kept_sum += kept
		add_sum += float(amounts[k])
		f[k] = minf(kept + float(amounts[k]), cap)
	p["fert"] = f
	p["fert_half"] = (kept_sum * old_half + add_sum * half_h) / maxf(kept_sum + add_sum, 0.0001)
	p["fert_h"] = hours


## A plot's crop starts: recovery so far at the fallow pace, then the
## slower pace under the crop.
static func on_sow(p: Dictionary, hours: float) -> void:
	settle(p, hours)
	p["sown"] = true


## The crop is gone without a harvest (frost): back to the fallow pace.
static func on_lost(p: Dictionary, hours: float) -> void:
	settle(p, hours)
	p["sown"] = false


## The harvest takes the crop's draw from the nutrient it feeds on and
## draw x minor_draw from each other one; a legume gives back its fixes.
## Returns the nutrient drawn on most.
static func on_harvest(p: Dictionary, species: String, hours: float) -> String:
	settle(p, hours)
	var cc := Farming.crop_cfg(species)
	var draw := float(cc.get("draw", 0.05))
	var main := feeds(species)
	var minor := float(cfg().get("minor_draw", 0.25))
	for k in keys():
		p[k] = maxf(0.0, float(p[k]) - (draw if k == main else draw * minor))
	var fixes: Dictionary = cc.get("fixes", {})
	for k in fixes:
		if p.has(k):
			p[k] = minf(1.0, float(p[k]) + float(fixes[k]))
	p["sown"] = false
	return main


## " and gave back leaf strength" for a legume's harvest, "" for other crops.
static func fixes_note(species: String) -> String:
	var names := PackedStringArray()
	for k in (Farming.crop_cfg(species).get("fixes", {}) as Dictionary):
		names.append(nutrient_name(k))
	return "" if names.is_empty() else " and gave back %s" % " and ".join(names)


## The fertilizer that helps a nutrient most (for the reading's advice).
static func best_fertilizer(key: String) -> String:
	var best := ""
	var most := 0.0
	for it in (Farming.cfg().get("fertilizers", {}) as Dictionary):
		var m := float(mix(str(it))[key])
		if m > most:
			most = m
			best = str(it)
	return best


## "Nitrogen 60%, phosphorus 40%, potassium 55%"
static func text(p: Dictionary, hours: float) -> String:
	var parts := PackedStringArray()
	for k in keys():
		parts.append("%s %d%%" % [nutrient_name(k), roundi(with_fert(p, k, hours) * 100.0)])
	var t := ", ".join(parts)
	return t.substr(0, 1).to_upper() + t.substr(1)
