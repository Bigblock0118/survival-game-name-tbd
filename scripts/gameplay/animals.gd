class_name Animals
extends RefCounted
## Animals (M4.1, first draft; the animal milestone decided by Block). Hares,
## grouse and trout keep their distance and run from a player who comes too
## close; wolves come at night, close in on a player and bite, keep away from
## a burning fire, and give up when hurt. Called through GameAuthority, so
## every change still goes through it. Numbers in data/animals.json.
##
## An animal is an entity {"type": "animal", "species", "pos", "hp", "yaw",
## "state" (idle, walk, flee, hunt, leave), "goal", "until_h", "hits",
## "bite_h"}. Animals are kept near each player (spawned out of sight, and
## removed once every player is far away); an animal's timers run on game
## time. Movement runs every frame on the frame's real time, capped, so it
## looks smooth; that is the only thing not on the game clock.
##
## Animal AI pass (first draft): animals steer round what blocks them and
## flee toward open ground or cover; prey notice a player by motion and
## cover (AnimalSenses: stalking), stop and watch before they bolt (state
## "alert"); herds and wolf packs move together (AnimalGroups, "herd" holds
## the leader's id); a wounded animal bleeds, slows and leaves a blood trail
## (Wounds). A scared animal keeps fleeing from "threat" until "scared_h".

const MAX_DT := 0.2
const SALT_SPAWN := 7711
const SALT_WANDER := 7712
const SALT_NIGHT := 7713
const SALT_LAY := 7714
## Turns (radians) tried, either way, when the straight step is blocked.
const STEER_ANGLES := [0.6, 1.2, 1.8]


static func cfg(section: String) -> Dictionary:
	return GameData.animals_cfg(section)


static func spec(species: String) -> Dictionary:
	return cfg("species").get(species, {})


static func make(species: String, pos: Vector3) -> Dictionary:
	return {"type": "animal", "species": species, "pos": pos, "hp": float(spec(species)["hp"]), "yaw": 0.0,
		"state": "idle", "goal": pos, "until_h": 0.0, "hits": 0, "bite_h": -1.0}


static func size_of(e: Dictionary) -> Vector3:
	var s: Array = spec(e["species"]).get("size", [0.4, 0.3, 0.2])
	return Vector3(float(s[0]), float(s[1]), float(s[2])) * Husbandry.scale_of(e)


static func aabb_of(e: Dictionary) -> AABB:
	var s := size_of(e)
	var r := maxf(s.x, s.z) * 0.5
	return AABB((e["pos"] as Vector3) + Vector3(-r, SeaWaves.lift_of(e), -r), Vector3(2.0 * r, s.y, 2.0 * r))


static func name_of(e: Dictionary) -> String:
	return str(spec(e["species"]).get("name", e["species"]))


## Is hour-of-day h inside [from, to) (wrapping past midnight)?
static func in_hours(h: float, from: float, to: float) -> bool:
	if from <= to:
		return h >= from and h < to
	return h >= from or h < to


static func active(species: String, hour: float) -> bool:
	var ac: Array = spec(species)["active"]
	return in_hours(hour, float(ac[0]), float(ac[1]))


## A species' number for the time of year: in winter its "winter" block's,
## when it has one (the hungry winter wolves; Kyle, 2026-12-28), else its own.
static func at_season(species: String, key: String, hours: float) -> Variant:
	var s := spec(species)
	if s.has("winter") and not Climate.is_fixed() and (s["winter"] as Dictionary).has(key) and Calendar.season(hours) == "winter":
		return s["winter"][key]
	return s.get(key)


## Is a night species out at this game time (its hours only, not its nights)?
static func out_at(species: String, hours: float) -> bool:
	return in_hours(fposmod(hours, 24.0), float(at_season(species, "night_from", hours)), float(at_season(species, "night_to", hours)))


## Wolves: is tonight a wolf night? Rolled once per night from the seed.
## A species with day_chance (the brown bear) is about only on game days
## that roll under it, from first_day, and not in its sleeps_in seasons.
static func night_on(a: GameAuthority, species: String) -> bool:
	var s := spec(species)
	if not night_on_day(a, species, a.clock.hours):
		return false
	if not bool(s.get("night", false)):
		return true
	var h := a.clock.hours
	if not out_at(species, h):
		return false
	var night := int(floor((h - float(at_season(species, "night_from", h))) / 24.0))
	if night + 2 < int(s.get("first_day", 1)):
		return false
	return WorldGenerator.hash3(night, 0, 0, SALT_NIGHT) < float(at_season(species, "night_chance", h))


## Is a species with day_chance, first_day or sleeps_in about on the game
## day of game hour `h` (the bear: some days only, not in its first days,
## asleep all winter)? Always true for other species.
static func night_on_day(_a: GameAuthority, species: String, h: float) -> bool:
	var s := spec(species)
	if s.has("sleeps_in") and Calendar.season(h) in (s["sleeps_in"] as Array):
		return false
	# Only some months of the year: a species of the sea alone (the basking
	# shark in summer) keeps to its "sea" months ({"sea": [from, to]}, the
	# river fish's form, FishWaters). Fish of both waters are FishWaters'.
	var ms: Dictionary = {}
	if s.get("months") is Dictionary:   # (the puffin's months are a plain list: its own season, not the sea's)
		ms = s["months"]
	if str(s.get("waters", "fresh")) == "sea" and ms.has("sea") and not FishWaters.in_months(ms["sea"], Calendar.month(h)):
		return false
	if not s.has("day_chance"):
		return true
	var day := int(floor(h / 24.0))
	if day + 1 < int(s.get("first_day", 1)):
		return false
	return WorldGenerator.hash3(day, species.hash(), 0, SALT_NIGHT + 7) < float(s["day_chance"])


## Which night of the game this is for a night species (1 = the first).
static func night_number(a: GameAuthority, species: String) -> int:
	var s := spec(species)
	return int(floor((a.clock.hours - float(s.get("night_from", 21))) / 24.0)) + 1


## Before its packs_from_night, a pack species comes singly (Block, question
## 218: lone wolves for the first few nights, packs of 2 to 3 later).
static func lone_night(a: GameAuthority, species: String) -> bool:
	var s := spec(species)
	return s.has("packs_from_night") and night_number(a, species) < int(s["packs_from_night"])


## How many of a species may be near a player now: one at a time on a lone night.
static func max_near_now(a: GameAuthority, species: String) -> int:
	if lone_night(a, species):
		return 1
	return roundi(int(at_season(species, "max_near", a.clock.hours)) * FishRuns.mult(species, a.clock.hours, "max_near_mult"))   # the eels' autumn run (FishRuns)


static func _rand(e: Dictionary, a: GameAuthority, salt: int) -> float:
	return WorldGenerator.hash3(int(e.get("id", 0)), int(a.clock.hours * 600.0), salt, 0)


# --- where an animal can be ----------------------------------------------

static func _water_at(a: GameAuthority, p: Vector3) -> bool:
	var mx := floori(p.x * 2.0)
	var my := floori(p.y * 2.0)
	var mz := floori(p.z * 2.0)
	# The sea's top cells that the tide has left are dry (Sea.water_left).
	return a.world.get_micro(mx, my, mz) == VoxelDefs.WATER and Sea.water_left(a.world, mx, my, mz)


## Water for a land animal's feet: the sea's blocks count whatever the tide,
## so land animals keep off the flats the tide leaves and aren't caught
## there under the water when it comes back in (Kyle, 2026-12-23: animals
## running under the water).
static func _wet_for_land(a: GameAuthority, p: Vector3) -> bool:
	return a.world.get_micro(floori(p.x * 2.0), floori(p.y * 2.0), floori(p.z * 2.0)) == VoxelDefs.WATER


static func _in_world(a: GameAuthority, p: Vector3) -> bool:
	return a.world.in_bounds_block(floori(p.x), 0, floori(p.z))


## Where a land animal at `from_y` would stand at (x, z), or null when it
## can't (a step over 1 m, or water).
static func land_spot(a: GameAuthority, x: float, z: float, from_y: float) -> Variant:
	var p := Vector3(x, 0, z)
	if not _in_world(a, p):
		return null
	var g := a.world.ground_height_at(x, z, from_y + 1.6)
	if absf(g - from_y) > 1.05:
		return null
	p.y = g
	if _wet_for_land(a, p + Vector3(0, 0.1, 0)):
		return null
	return p


## A swimming spot at (x, z): mid-water, at least min_depth deep, or null.
static func water_spot(a: GameAuthority, x: float, z: float, min_depth: float) -> Variant:
	var p := Vector3(x, 0, z)
	if not _in_world(a, p):
		return null
	var from_y := float(a.world.size_blocks.y) - 1.0
	# The sea's bed from the generator's height where it still lies so
	# (FishHabits.sea_bed), not by looking down through the whole sea.
	var bed := FishHabits.sea_bed(a.world, x, z, from_y) if Sea.at(a.world, floori(x), floori(z)) else -1.0
	if bed < 0.0:
		bed = a.world.ground_height_at(x, z, from_y)
	var top := bed
	while _water_at(a, Vector3(x, top + 0.25, z)) and top < bed + 8.0:
		top += 0.5
	if top - bed < min_depth:
		return null
	return Vector3(x, bed + (top - bed) * 0.5, z)


## Is (x, z) in a pond or the river rather than a stream? At least two thirds
## of the 5 x 5 points 2 m apart around it are water.
static func wide_water(a: GameAuthority, x: float, z: float) -> bool:
	var n := 0
	var miss := 0
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			if water_spot(a, x + dx * 2.0, z + dz * 2.0, 0.5) != null:
				n += 1
				if n >= 17:
					return true
			else:
				miss += 1
				if miss > 8:   # 17 of 25 can't be reached any more
					return false
	return n >= 17


## Metres from (x, z) to the nearest water (generation's distance field).
static func water_m(a: GameAuthority, x: float, z: float) -> float:
	var xi := floori(x)
	var zi := floori(z)
	return a.world.wdist(xi, zi)


## Does this ground suit the species' habitat? Returns its position or null.
## water: a swimming spot (wide_water species, pike and perch, only in the
## ponds and the river, not the narrow streams); shore: dry land within spawn.shore_m of water; open / forest by the
## trees within 6 m.
static func habitat_spot(a: GameAuthority, species: String, x: float, z: float) -> Variant:
	var s := spec(species)
	var hab: String = s["habitat"]
	if hab == "water":
		if not in_waters(a, species, x, z):
			return null   # sea fish at sea, lake and river fish inland (sea life)
		if bool(s.get("wide_water", false)) and not wide_water(a, x, z):
			return null
		var w = water_spot(a, x, z, float(cfg("spawn")["min_water_depth_m"]))
		if w != null:
			w = FishHabits.place(a, species, w)   # its depth, bed and height in the water (Kyle, 2026-12-24)
		if w != null and bool(s.get("bottom", false)):
			return bed_spot(a, species, w)
		return w
	var top := float(a.world.size_blocks.y) - 1.0
	var g := a.world.ground_height_at(x, z, top)
	var p = land_spot(a, x, z, g)
	if p == null or StoreRooms.indoors(a.world, p):
		return null   # never inside a closed room, a store room or cellar (Kyle, 2026-12-24)
	# A species kept to one biome (the aurochs in the wildwood: Block, question 2507),
	# or to a list of them (the elk in the northern mixed forest and the taiga).
	if s.has("biome") and not in_biome(s["biome"], Wind.biome_at(a.world, x, z)):
		return null
	if hab != "shore" and on_beach(a, x, z):
		return null   # (land animals come from inland: Kyle, 2026-12-23)
	if (cfg("spawn").get("no_island", []) as Array).has(species) and on_any_island(a, x, z):
		return null   # goats, sheep and beavers keep to the mainland (Kyle, 2026-12-24)
	if (cfg("spawn").get("big_island_only", []) as Array).has(species) and on_any_island(a, x, z):
		# Deer and boar keep herds only on the larger islands (Kyle, 2026-12-23).
		var isle := Basins.island_at(Basins.seas_for(Rect2(x, z, 0.0, 0.0), a.world.world_seed), x, z)
		if isle.z < float(cfg("spawn").get("big_island_r", 120.0)):
			return null
	# Far north only (the walrus, where the sea ice is: sea animals, Kyle).
	if s.has("lat_min") and Climate.latitude_at(a.world, p) < float(s["lat_min"]):
		return null
	if s.has("lat_max") and Climate.latitude_at(a.world, p) > float(s["lat_max"]):
		return null   # warm south only (the pond turtle)
	if hab == "coast":
		return p if HaulOuts.coast_ok(a, p) and HaulOuts.colony_here(species, p) else null   # hauled out by the sea, on its stretches of coast (HaulOuts)
	var trees := a.entities.near(p, 6.0, "tree").size()
	if hab == "shore":
		return p if water_m(a, x, z) <= float(cfg("spawn").get("shore_m", 4.0)) and shore_suits(a, s, x, z) else null
	if hab == "island":
		return p if on_island(a, x, z) else null
	if hab == "hills":
		return p if on_hills(a, x, z) else null
	if hab == "open" and trees > 0:
		return null
	if hab == "forest" and trees < 2:
		return null
	return p


## Does the water by this shore suit a species that asks for one kind
## ("by_water")? "wide": the sea, a lake or the river (the white-tailed eagle);
## "still": fresh water that doesn't run (the pond turtle). Others take any.
static func shore_suits(a: GameAuthority, s: Dictionary, x: float, z: float) -> bool:
	var want := str(s.get("by_water", ""))
	if want == "":
		return true
	if Basins.sea_dist_at(x, z, a.world.world_seed) < float(cfg("spawn").get("by_sea_m", 25.0)):
		return want == "wide"
	for r: float in [3.0, 6.0]:
		for k in 8:
			var wx := x + cos(k * TAU / 8.0) * r
			var wz := z + sin(k * TAU / 8.0) * r
			if water_spot(a, wx, wz, 0.5) == null:
				continue
			if want == "still":
				return FishWaters.current_fits("still", a.world.flow_at(floori(wx), floori(wz)).length())
			return wide_water(a, wx + cos(k * TAU / 8.0) * 3.0, wz + sin(k * TAU / 8.0) * 3.0)
	return false


## Is (x, z) a sand beach (the generator's sand top, by the sea or a lake)?
## Land animals don't spawn there, though they may wander down to it.
static func on_beach(a: GameAuthority, x: float, z: float) -> bool:
	return a.world.soil_at(floori(x), floori(z)).x == VoxelDefs.SAND


## Dry land on an island out at sea (seabirds, Kyle, question 3510): land
## by the sea's distance, sea by the mainland's alone (Basins), and not one
## of a shoal's small islets a wade from the beach (Basins.shoals_of);
## skerries and sea stacks count, as seabirds nest there (Kyle, 2026-12-23).
static func on_island(a: GameAuthority, x: float, z: float) -> bool:
	var s := a.world.world_seed
	var seas := Basins.seas_for(Rect2(x, z, 0.0, 0.0), s)
	if not (Basins.sea_dist(seas, x, z, s) > 0.0 and Basins.sea_dist(seas, x, z, s, false) < 0.0):
		return false
	var isle := Basins.island_at(seas, x, z)
	return isle.z >= Basins.ISLE_R_LO or isle.w >= Basins.SKERRY_W


## Dry land on any island, a shoal's islets too (deer and boar keep off them).
static func on_any_island(a: GameAuthority, x: float, z: float) -> bool:
	var s := a.world.world_seed
	return Basins.sea_dist_at(x, z, s) > 0.0 and Basins.sea_dist_at(x, z, s, false) < 0.0


## Is month m (0 early spring to 11 late winter) within [first, last], which
## may run over the year's end? True with no months given.
static func in_months(months: Variant, m: int) -> bool:
	if not (months is Array) or (months as Array).size() < 2:
		return true
	var lo := int(months[0])
	var hi := int(months[1])
	return (m >= lo and m <= hi) if lo <= hi else (m >= lo or m <= hi)
## Is `biome` one of a species' "biome" value: one name or a list of names?
static func in_biome(allowed: Variant, biome: String) -> bool:
	if allowed is Array:
		return biome in (allowed as Array)
	return str(allowed) == biome


## Does a water species live in the water at (x, z)? Its "waters": fresh
## (the default: lakes, rivers and streams), sea (out at sea), both or
## lagoon (only there; others that live in lagoons too have "lagoon": true)
## (sea life, asked for by Kyle, 2026-12-23); and does that water suit it
## now: its current and the months it is found there (FishWaters: river
## and lake fish, Kyle, 2026-12-24).
static func in_waters(a: GameAuthority, species: String, x: float, z: float) -> bool:
	var ws := str(spec(species).get("waters", "fresh"))
	var at_sea := Sea.at(a.world, floori(x), floori(z))
	if not at_sea and SeaPlaces.in_lagoon(a.world, x, z):
		return ws == "lagoon" or bool(spec(species).get("lagoon", false))   # a lagoon has its own (SeaPlaces; Kyle, 2026-12-28)
	if ws == "lagoon":
		return false   # nowhere else, no river or lake either
	var pools := ShoreLife.pools(species)
	if not at_sea and ShoreLife.in_pool(a.world, floori(x), floori(z)):
		return pools != ""   # tide pools hold their own small life, no lake or river fish (Kyle, 2026-12-28)
	if pools == "only":
		return false
	if ws != "both" and at_sea != (ws == "sea"):
		return false
	return FishWaters.suits(a, species, x, z, at_sea)


## Where a bottom species (flounder, crabs, lobster) rests in the water over
## (w.x, w.z): a hand above the bed, still in the water, or null.
static func bed_spot(a: GameAuthority, species: String, w: Vector3) -> Variant:
	var bed := a.world.ground_height_at(w.x, w.z, w.y + 1.0)
	var p := Vector3(w.x, bed + maxf(float(spec(species).get("rest_m", 0.04)), float(spec(species)["size"][1]) * 0.5), w.z)
	return p if _water_at(a, p) else null


## Hill ground (the conifer hills biome, wild goats and sheep: Q333): the
## generator's hill share of the column is at least spawn.hill_share.
static func on_hills(a: GameAuthority, x: float, z: float) -> bool:
	var s := a.world.soil_at(floori(x), floori(z))
	if s.z >= 0 and float(s.z) / 255.0 >= float(cfg("spawn").get("hill_share", 0.5)):
		return true
	# The granite moor is open hill ground too (Kyle, question 3333).
	return Wind.biome_at(a.world, x, z) == "moor"


# --- population ------------------------------------------------------------

## Spawn animals near players up to each species' max_near, and remove those
## that every player has left far behind. All at once (tests, tools); the
## game's tick spreads the spawning over frames (`queue_population`).
static func keep_population(a: GameAuthority) -> void:
	_despawn_far(a)
	CarcassGulls.gather(a)
	WildFliers.gather(a)
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue   # nothing is made around a player who is out (one life)
		SeaPlaceLife.spawn_seals(a, pid, a.players[pid]["pos"])
		for sp in cfg("species"):
			_spawn_species(a, pid, sp)


const SPAWN_META := "animals_spawn_queue"


## The same, with the spawning left for `spawn_queued`, one species for one
## player a frame (the frame hitches pass, 2026-12-19: trying every species'
## spots in one frame held it 30-40 ms where many were short, as when
## walking into new land).
static func queue_population(a: GameAuthority) -> void:
	_despawn_far(a)
	CarcassGulls.gather(a)   # gulls at dead whales (Kyle, 2026-12-26)
	WildFliers.gather(a)   # ravens over carcasses (Kyle, 2026-12-28)
	var q: Array = []
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue
		SeaPlaceLife.spawn_seals(a, pid, a.players[pid]["pos"])   # over a fishing bank (Kyle, 2026-12-28)
		for sp in cfg("species"):
			q.append([pid, sp])
	a.set_meta(SPAWN_META, q)


## Spawn the next queued species for its player (called each frame).
static func spawn_queued(a: GameAuthority) -> void:
	if not a.has_meta(SPAWN_META):
		return
	var q: Array = a.get_meta(SPAWN_META)
	if q.is_empty():
		return
	var next: Array = q.pop_front()
	if a.players.has(next[0]):
		_spawn_species(a, next[0], next[1])


static func _despawn_far(a: GameAuthority) -> void:
	Wounds.fade(a)
	var far := float(cfg("spawn")["despawn_m"])
	for e in a.entities.typed_shared("animal"):
		if Husbandry.is_kept(e):
			continue
		var near_any := false
		for pid in a.players:
			if not OneLife.is_out(a, pid) and (a.players[pid]["pos"] as Vector3).distance_to(e["pos"]) <= ShoreLife.despawn_m(e["species"], far):
				near_any = true
		if not near_any:
			a.entities.remove(int(e["id"]))


## Bring species `sp` near player `pid` up to its max_near: one herd, pack
## or animal at the first spot of its habitat found.
static func _spawn_species(a: GameAuthority, pid: int, sp: String) -> void:
	var sc := cfg("spawn")
	var far := ShoreLife.despawn_m(sp, float(sc["despawn_m"]))
	var hour := a.clock.hour_of_day()
	var pp: Vector3 = a.players[pid]["pos"]
	if not bool(spec(sp).get("spawns", true)):
		return   # never spawned as an animal (the minke whale: Strandings, WhaleSightings)
	if not night_on(a, sp):
		return
	var n := 0
	for e in a.entities.typed_shared("animal"):
		if e["species"] == sp and not Husbandry.is_kept(e) and not Husbandry.is_young(e) and not CarcassGulls.is_carcass_gull(e) and not e.has("over") and (e["pos"] as Vector3).distance_to(pp) <= far:
			n += 1
	# Fewer where the species has been hunted or fished out (WildStocks,
	# Block, question 2210).
	var max_n := WildStocks.max_near(max_near_now(a, sp), WildStocks.level_for(a, sp, pp))
	if spec(sp)["habitat"] != "island" and on_island(a, pp.x, pp.z):
		# Untouched game (Kyle, question 3510): islands no one hunts teem.
		max_n = ceili(max_n * float(cfg("spawn").get("island_mult", 1.0)))
	max_n = ceili(max_n * Deltas.gather_mult(a.world, sp, pp))   # birds and fish gather in a river's delta
	# More of some on a fishing bank or a boulder reef (SeaPlaceLife; Kyle, 2026-12-28).
	var place := SeaPlaceLife.place_for(a, pid, sp, pp)
	var crowd := SeaPlaceLife.crowd(sp, place)
	max_n = ceili(max_n * crowd)
	if n >= max_n:
		return
	if not in_months(spec(sp).get("months"), Calendar.month(a.clock.hours)):
		return   # away for the season (the puffin, Kyle, question 3510)
	# A kind whose ground is a narrow band (the crab's sea bed off a shore)
	# may look harder and nearer, so a shore has some soon after the player
	# comes (spawn_tries, spawn_min_m; Kyle, 2026-12-28: no crabs found).
	var tries := int(spec(sp).get("spawn_tries", sc["tries"]))
	var rmin := float(spec(sp).get("spawn_min_m", sc["radius_min_m"]))
	for t in tries:
		var r1 := WorldGenerator.hash3(int(a.clock.hours * 60.0), t, sp.hash(), SALT_SPAWN)
		var r2 := WorldGenerator.hash3(int(a.clock.hours * 60.0), t, sp.hash(), SALT_SPAWN + 1)
		var ang := r1 * TAU
		var d := lerpf(rmin, float(sc["radius_max_m"]), r2)
		var cx := pp.x + cos(ang) * d
		var cz := pp.z + sin(ang) * d
		# Deer, goats and sheep near a salt spring often come for its salt
		# (SaltLicks): at the spring already, or on its side of the player.
		var lick = SaltLicks.spawn_spot(a, sp, pp, ang, d, t)
		if lick != null:
			cx = (lick as Vector3).x
			cz = (lick as Vector3).z
		if bool(spec(sp).get("near_lodge", false)):
			# Beavers keep to the ponds behind their dams (BeaverDams).
			var lodge = BeaverDams.lodge_near(a.world, pp, far)
			if lodge != null:
				var lm := float(BeaverDams.cfg().get("lodge_m", 10.0)) * r2
				cx = (lodge as Vector3).x + cos(ang) * lm
				cz = (lodge as Vector3).z + sin(ang) * lm
		var shore = ShoreLife.spawn_spot(a, sp, pp, t)   # small shore fish and hermit crabs (Kyle, 2026-12-28)
		if shore != null:
			if shore == Vector3.INF:
				continue   # no beach or tide pool there
			cx = (shore as Vector3).x
			cz = (shore as Vector3).z
		if not a.world.region_ready(Vector2i(floori(cx / VoxelDefs.CHUNK), floori(cz / VoxelDefs.CHUNK))):
			continue   # land still being made: looking at it would make its region in this frame (seconds)
		if place != "" and SeaPlaces.name_at(a.world, cx, cz) != place:
			continue   # they crowd on the bank or the reef itself
		var p = habitat_spot(a, sp, cx, cz)
		if p == null and lick != null:
			p = land_spot(a, cx, cz, a.world.ground_height_at(cx, cz, float(a.world.size_blocks.y) - 1.0))   # hill herds come down to the flat spring
		if p != null and WorldGenerator.hash3(int(a.clock.hours * 60.0), t, sp.hash(), SALT_SPAWN + 4) >= float(spec(sp).get("spawn_chance", 1.0)) * crowd:
			break   # a rare kind (the lobster) shows up only now and then
		if p != null and WorldGenerator.hash3(int(a.clock.hours * 60.0), t, sp.hash(), SALT_SPAWN + 3) >= WildStocks.level_for(a, sp, p):
			break   # a thinned stock spawns less often (WildStocks)
		if p != null:
			# Herds and packs spawn together (AnimalGroups), as many
			# as fit under max_near.
			var gr := AnimalGroups.group_range(sp)
			var hungry: Variant = at_season(sp, "group", a.clock.hours)
			if hungry is Array:
				gr = hungry   # bigger packs in winter
			if lone_night(a, sp):
				gr = [1, 1]   # the first nights' wolves come singly (Block, question 218)
			var size := 1
			if int(gr[1]) > 1:
				var r3 := WorldGenerator.hash3(int(a.clock.hours * 60.0), t, sp.hash(), SALT_SPAWN + 2)
				size = mini(int(gr[0]) + int(floor(r3 * float(int(gr[1]) - int(gr[0]) + 1))), max_n - n)
				if size < int(gr[0]):
					break
			var e := make(sp, p)
			e["until_h"] = hour
			if lick != null:
				SaltLicks.spawned(a, e, lick)
			var eid := add_wild(a, e, Vector3(cos(ang), 0, sin(ang)), size)
			Husbandry.spawn_young(a, eid, e)
			AnimalGroups.spawn_members(a, eid, e, size)
			break


## The mountain hare is white in the "winter_coat" months: "white" on the
## animal, and on its carcass (LandModels draws the coat).
static func winter_coat(a: GameAuthority, e: Dictionary) -> void:
	var months: Variant = spec(str(e["species"])).get("winter_coat")
	if months != null and in_months(months, Calendar.month(a.clock.hours)):
		e["white"] = true


## Only the host population pass adds a wild leader. Births, group
## members and animals released from captivity have no approach of their own.
## Debug (the F6 crab button): one `species` at the nearest spot its habitat
## allows, out to 60 m from the player. Returns its id, or -1 if none fits.
static func debug_spawn_near(a: GameAuthority, pid: int, species: String) -> int:
	if not a.players.has(pid):
		return -1
	var pp: Vector3 = a.players[pid]["pos"]
	for r in range(2, 62, 2):
		for k in 16:
			var ang := TAU * float(k) / 16.0
			var p = habitat_spot(a, species, pp.x + cos(ang) * r, pp.z + sin(ang) * r)
			if p != null:
				return add_wild(a, make(species, p), Vector3(cos(ang), 0, sin(ang)))
	return -1


static func add_wild(a: GameAuthority, e: Dictionary, outward: Vector3, group_size := 1) -> int:
	winter_coat(a, e)
	var id := a.entities.add(e)
	Footprints.arrival(a, e.species, e.pos, outward, group_size)
	return id


# --- stepping --------------------------------------------------------------

## Kept animals further than this from every player step only every
## FAR_STEP_S (Block, question 733: about 27 us each a frame, wherever the pen).
const FAR_KEPT_M := 64.0
## A far kept animal's step: never longer than a slow frame's (MAX_DT), so it
## can't carry an animal through a pen hurdle a frame step wouldn't.
const FAR_STEP_S := MAX_DT
const FAR_META := "animals_far_kept"
## Wild animals further than this from every player step every
## FAR_WILD_STEP_S (the performance patch, asked for by Kyle, 2026-12-20: a
## step is 30 to 150 us, about 3 ms a frame for the 25 to 50 animals around a
## player, most of them further off than any animal's alarm distance). Ten
## steps a second keeps their walk smooth under EntityViews' easing.
const FAR_WILD_M := 40.0
const FAR_WILD_STEP_S := 0.1
## Time a frame spends on far and calm steps. They are staggered over their
## tenth of a second, but after a slow frame every one is due at once: 23 to
## 47 ms in single frames of Block's F10 runs (the spike pass, 2026-12-23).
## Those past the budget wait for the next frame, keeping their banked time
## (up to two steps' worth).
const FAR_BUDGET_US := 2000


## The F10 report's "animals" line in parts (Block, question 1920): the
## benchmark's FrameTimes, recording only during its sweep. The "in the
## steps" parts are inside the near and far steps' time, not added to it.
const FT_SPAWN := "tick: animals: spawning (population checks)"
const FT_TRACK := "tick: animals: players' speed and sneaking"
const FT_NEAR := "tick: animals: near steps (every frame)"
const FT_FAR := "tick: animals: far and calm steps (10 a second)"
const FT_SENSES := "tick: animals: in the steps: senses (alarm distance, cover)"
const FT_HERDS := "tick: animals: in the steps: herds"
const FT_WOLVES := "tick: animals: in the steps: wolves and packs"
const FT_PREDATORS := "tick: animals: in the steps: predators stalking"


## Step every animal by `dt` real seconds (capped). Called each frame.
## Animals far from every player (kept ones past FAR_KEPT_M, wild ones past
## FAR_WILD_M) bank the time and step FAR_STEP_S or FAR_WILD_STEP_S at a
## time, staggered by id so they don't all step at once.
static func step_all(a: GameAuthority, dt: float) -> void:
	dt = minf(dt, MAX_DT)
	var t := Time.get_ticks_usec()
	AnimalSenses.track(a, dt)
	t = FrameTimes.lap(FT_TRACK, t)
	var far: Dictionary = a.get_meta(FAR_META) if a.has_meta(FAR_META) else {}
	var animals := a.entities.typed_shared("animal")
	var timed := FrameTimes.recording()   # the F10 benchmark splits the steps by kind (question 1920)
	var far_us := 0
	for e in animals:
		var id := int(e["id"])
		if a.entities.get_entity(id).is_empty():
			continue   # bled out earlier this frame (a herd member's alarm can't revive it)
		var kept := Husbandry.is_kept(e)
		var base_s := FAR_STEP_S if kept else FAR_WILD_STEP_S
		# A frame as long as a far step or longer makes every far and calm
		# animal due at once: each steps the frame's whole time, within
		# FAR_BUDGET_US like any far step. Stepped as near ones, unbudgeted,
		# they cost 20 to 30 ms on a slow machine, so the frame after a slow
		# frame was slow too (the walk check's runs of slow frames, 2026-12-29).
		var step_s := maxf(base_s, dt)
		if not e.has("line") and (far_from_players(a, e["pos"], FAR_KEPT_M if kept else FAR_WILD_M) or (not kept and calm_unseen(a, e))):
			var acc: float = float(far.get(id, fposmod(float(id) * 0.618, 1.0) * base_s)) + dt
			if acc < step_s or far_us >= FAR_BUDGET_US:
				far[id] = minf(acc, step_s * 2.0)
				continue
			far[id] = acc - step_s
			t = Time.get_ticks_usec()
			step(a, e, step_s)
			far_us += Time.get_ticks_usec() - t
			if timed:
				FrameTimes.add(FT_FAR, t)
			continue
		far.erase(id)
		if timed:
			t = Time.get_ticks_usec()
		var prev: Vector3 = e["pos"]
		step(a, e, dt)
		if e.has("line") and not a.entities.get_entity(id).is_empty():
			HarpoonLines.after_step(a, e, prev, dt)   # held on a harpoon line (Kyle, 2026-12-24)
		if timed:
			FrameTimes.add(FT_NEAR, t)
	if far.size() > 64 and far.size() > animals.size():
		for id in far.keys():
			if a.entities.get_entity(int(id)).is_empty():
				far.erase(id)
	a.set_meta(FAR_META, far)


## States in which a wild animal is only going about its day (CALM_STATES):
## nothing it does then needs a step every frame.
const CALM_STATES := ["idle", "walk", "bed", "hide"]
## A calm wild animal further than this from every player steps every
## FAR_WILD_STEP_S, like a far one (the trim pass, asked for by Block,
## 2026-12-20: the 10 to 15 animals within FAR_WILD_M of a player cost 1 to
## 1.5 ms a frame, most of them grazing). It still notices a player within a
## tenth of a second, and EntityViews' easing keeps its walk smooth; closer
## than this it steps every frame, so an animal right in front of the player
## moves as finely as before.
const CALM_NEAR_M := 15.0


## Is this wild animal calm (CALM_STATES, not bleeding) and further than
## CALM_NEAR_M from every player? Predators always step every frame (they
## stalk and rush), and a charger (the boar) also within 1.5 x its charge_m.
static func calm_unseen(a: GameAuthority, e: Dictionary) -> bool:
	if not (str(e.get("state", "")) in CALM_STATES) or Wounds.bleeding(e):
		return false
	var sp := str(e["species"])
	if sp == "wolf" or Predators.is_predator(sp):
		return false
	var s := spec(sp)
	var near_m := float(s.get("calm_m", CALM_NEAR_M))
	if bool(s.get("charge", false)):
		near_m = maxf(near_m, float(s.get("charge_m", 0.0)) * 1.5)
	return far_from_players(a, e["pos"], near_m)


## Is pos further than `m` metres (FAR_KEPT_M) from every player?
static func far_from_players(a: GameAuthority, pos: Vector3, m: float = FAR_KEPT_M) -> bool:
	for pid in a.players:
		if not OneLife.is_out(a, pid) and (a.players[pid]["pos"] as Vector3).distance_squared_to(pos) < m * m:
			return false
	return true


static func _nearest_player(a: GameAuthority, p: Vector3) -> Array:
	var best := -1
	var bd := INF
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue   # animals don't see a player who is out (one life)
		if CampWelcome.safe(a, pid):
			continue   # asleep in a camp's bed, with its people on watch
		var d := (a.players[pid]["pos"] as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = pid
	return [best, bd]


static func flee_distance(a: GameAuthority, e: Dictionary) -> float:
	var s := spec(e["species"])
	var d := float(s["flee_m"])
	if not active(e["species"], a.clock.hour_of_day()):
		d *= float(s["rest_flee_mult"])
	return d


static func step(a: GameAuthority, e: Dictionary, dt: float) -> void:
	if Wounds.step(a, e):
		return   # bled out: a carcass now
	if AnimalFalls.step(a, e, dt):
		return   # falling off an edge, or swimming out after (question 3293)
	if ShoreLife.step(a, e):
		return   # drawn into its shell, or buried in the sand (ShoreLife)
	if TideStrand.step(a, e, dt):
		return   # left by the tide: back to the water (TideStrand)
	FishHabits.sink_with_tide(a, e)   # swimmers stay under the falling tide's surface
	if Weapons.staggered(a, e):
		return   # reeling from a war club's blow (Weapons)
	SeaSurfacing.step(a, e)   # porpoises and dolphins rise to breathe (sea animals)
	if HaulOuts.step(a, e, dt):
		return   # seals, walrus and otters: hauled out, or off to sea (HaulOuts)
	SeaDangers.touch(a, e)   # jellyfish, stingrays and congers hurt who comes too close (and the adder)
	if WildFliers.step(a, e, dt) or Climbers.step(a, e, dt) or Baskers.step(a, e, dt):
		return   # raven and eagle in the air, squirrel and marten up a tree, turtle slipping under (Kyle, 2026-12-28)
	var lay_s := spec(e["species"])
	if lay_s.has("lays") and Husbandry.can_lay(e):
		lay(a, e, lay_s["lays"])
	if Husbandry.step_move(a, e, dt):
		return
	if Herding.pen_wild(a, int(e.get("id", 0)), e, dt):
		return   # driven into a closed pen: kept now (Block, question 421)
	if Husbandry.is_young(e) and str(lay_s.get("habitat", "")) != "water" and _step_young(a, e, dt):   # fry swim like the grown fish (FishPonds)
		return
	if FireSpread.animal_flees(a, e, spec(e["species"]), dt):
		return   # run from a spreading fire (Kyle, question 523)
	if e["species"] == "wolf":
		var tw := Time.get_ticks_usec()
		_step_wolf(a, e, dt)
		FrameTimes.add(FT_WOLVES, tw)
		return
	var s := spec(e["species"])
	if bool(s.get("charge", false)) and _step_charge(a, e, s, dt):
		return
	var pos: Vector3 = e["pos"]
	var np := _nearest_player(a, pos)
	var base := flee_distance(a, e) * AnimalBeds.lie_mult(e)
	var ts := Time.get_ticks_usec()
	var fd := AnimalSenses.alarm_distance(a, e, np[0], base) if np[0] >= 0 else 0.0
	FrameTimes.add(FT_SENSES, ts)
	var fleeing: bool = e["state"] == "flee"
	if np[0] >= 0 and (float(np[1]) < fd or (fleeing and float(np[1]) < base * 1.8)):
		var pp: Vector3 = a.players[np[0]]["pos"]
		var hours := scare_hours(e)
		if not fleeing:
			scare(a, e, pp, hours)
			var th := Time.get_ticks_usec()
			AnimalGroups.alarm(a, e, pp, hours)
			FrameTimes.add(FT_HERDS, th)
		else:
			e["threat"] = pp
			e["scared_h"] = maxf(float(e.get("scared_h", 0.0)), a.clock.hours + hours)
		_flee(a, e, s, dt)
		return
	if fleeing and a.clock.hours < float(e.get("scared_h", 0.0)):
		_flee(a, e, s, dt)   # set off by its herd, or still scared
		return
	if fleeing:
		e["state"] = "idle"
		e["until_h"] = a.clock.hours
		e.erase("flush_h")
	# Outside its hours it beds down in cover (AnimalBeds); a fox out hunting
	# stalks and rushes its prey (Predators).
	if Predators.hunting(e) and not active(e["species"], a.clock.hour_of_day()):
		Predators._stop(a, e, 0.0)   # its hours are over: no more hunting tonight
	if AnimalBeds.step(a, e, s, dt):
		return
	var tp := Time.get_ticks_usec()
	var hunted := active(e["species"], a.clock.hour_of_day()) and Predators.step(a, e, dt)
	FrameTimes.add(FT_PREDATORS, tp)
	if hunted:
		return
	# Between the alarm distance and alert_mult times it, an active animal on
	# land stops and watches the player: the hunter's cue to freeze.
	var on_land: bool = str(s.get("habitat", "")) != "water"
	if on_land and np[0] >= 0 and float(np[1]) < fd * float(AnimalSenses.cfg().get("alert_mult", 1.5)) \
			and active(e["species"], a.clock.hour_of_day()) and e["state"] in ["idle", "walk", "alert"]:
		var pp: Vector3 = a.players[np[0]]["pos"]
		e["state"] = "alert"
		e["goal"] = pos
		e["yaw"] = atan2(pp.x - pos.x, pp.z - pos.z)
		return
	if e["state"] == "alert":
		e["state"] = "idle"
		e["until_h"] = a.clock.hours + 0.02
	match e["state"]:
		"idle":
			if active(e["species"], a.clock.hour_of_day()) and a.clock.hours >= float(e["until_h"]):
				var th := Time.get_ticks_usec()
				var leads := AnimalGroups.leader_of(a, e).is_empty()
				var back = AnimalGroups.herd_goal(a, e)
				FrameTimes.add(FT_HERDS, th)
				var route = null
				var walk_in = WalkIns.pick(a, e) if back == null else null
				if walk_in != null:
					back = walk_in   # a trap or a food store draws it in (WalkIns)
				if back == null:
					back = CarcassGulls.goal(a, e)   # gulls stay round a dead whale (Kyle)
				if back == null and leads:
					route = SaltLicks.goal(a, e)   # off to lick salt at a spring (Block, question 2015 (b))
				if route == null and back == null and leads and _rand(e, a, SALT_WANDER + 3) < float(cfg("routes").get("chance", 0.0)):
					route = route_goal(a, e)
				if back != null:
					e["goal"] = back
				elif route != null:
					e["goal"] = route
				else:
					var ang := _rand(e, a, SALT_WANDER) * TAU
					var d := 2.0 + _rand(e, a, SALT_WANDER + 1) * 5.0
					var leg := SeaSurfacing.cruise_leg(e["species"])
					if leg.y > 0.0:
						d = lerpf(leg.x, leg.y, _rand(e, a, SALT_WANDER + 1))   # a slow cruise on (basking shark)
					th = Time.get_ticks_usec()
					var want := AnimalGroups.clamp_to_herd(a, e, pos + Vector3(cos(ang) * d, 0, sin(ang) * d))
					FrameTimes.add(FT_HERDS, th)
					# Only as far as it can really walk that way (no goals up a cliff).
					var end = path_end(a, e, pos, want - pos)
					e["goal"] = end if end != null else pos
				e["state"] = "walk"
		"walk":
			if WalkIns.step(a, e):
				return   # walked into a trap: caught
			if not _move(a, e, float(s["walk"]), dt) or Vector2(pos.x, pos.z).distance_to(Vector2((e["goal"] as Vector3).x, (e["goal"] as Vector3).z)) < 0.3:
				e["state"] = "idle"
				e["until_h"] = a.clock.hours + 0.02 + _rand(e, a, SALT_WANDER + 2) * 0.1
				if spec(e["species"]).has("cruises"):
					e["until_h"] = a.clock.hours   # never stops: it swims on (basking shark)


## How long a scare lasts, in game hours (twice as long while bleeding).
static func scare_hours(e: Dictionary) -> float:
	var h := float(AnimalSenses.cfg().get("scare_s", 20.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	return h * (2.0 if Wounds.bleeding(e) else 1.0)


## Set an animal fleeing from `threat` for `hours` game hours.
static func scare(a: GameAuthority, e: Dictionary, threat: Vector3, hours: float) -> void:
	if AnimalFalls.falling(e):
		e["scared_h"] = maxf(float(e.get("scared_h", 0.0)), a.clock.hours + hours)
		return   # in the air: it runs on once it lands
	if ShoreLife.scared(a, e):
		return   # hides instead of fleeing (hermit crab, buried sand eel)
	if AnimalBeds.bedded(e):
		AnimalBeds.flush(a, e)   # bursts from its bed, scared for longer
		hours *= AnimalBeds.scare_mult(true)
	e.erase("walk_in")
	e["state"] = "flee"
	e["threat"] = threat
	e["scared_h"] = maxf(float(e.get("scared_h", 0.0)), a.clock.hours + hours)
	e["flee_pick_h"] = -1.0


## Run from e["threat"], picking a new flight goal about once a second or
## when the last one is reached.
static func _flee(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float) -> void:
	var pos: Vector3 = e["pos"]
	var g: Vector3 = e["goal"]
	if a.clock.hours >= float(e.get("flee_pick_h", -1.0)) or Vector2(pos.x - g.x, pos.z - g.z).length() < 1.5:
		e["goal"] = flee_goal(a, e, e.get("threat", pos))
		e["flee_pick_h"] = a.clock.hours + 24.0 / GameClock.REAL_SECONDS_PER_DAY
	var speed := float(s["run"]) * AnimalBeds.burst(a, e)
	if AnimalFalls.try_over(a, e, speed, dt):
		return   # ran over an edge (question 3293)
	if not _move(a, e, speed, dt):
		e["flee_pick_h"] = -1.0   # blocked: pick another way next step


## Where to run from `threat`: of the directions within about 125 degrees of
## straight away, the most direct one whose ground can be reached (not into
## water, up a cliff or down a drop), forest animals preferring trees.
static func flee_goal(a: GameAuthority, e: Dictionary, threat: Vector3) -> Vector3:
	var pos: Vector3 = e["pos"]
	var away := pos - threat
	away.y = 0.0
	if away.length() < 0.01:
		away = Vector3(1, 0, 0).rotated(Vector3.UP, _rand(e, a, SALT_WANDER + 5) * TAU)
	away = away.normalized()
	if spec(e["species"]).has("shore"):
		return ShoreLife.dart_goal(a, e, away)   # a whole shoal bolts in one frame
	var step_m := float(AnimalSenses.cfg().get("flee_step_m", 8.0))
	var forest: bool = str(spec(e["species"]).get("habitat", "")) == "forest"
	var was := Vector3.ZERO
	if e["state"] == "flee" and e.has("goal"):
		was = (e["goal"] as Vector3) - pos
		was.y = 0.0
		was = was.normalized() if was.length() > 0.5 else Vector3.ZERO
	var best := pos + away * step_m
	var best_score := -INF
	# Panic (its threat close behind, or its herd going over) takes it over
	# an edge it would otherwise turn from (AnimalFalls; question 3293).
	var over_ok := AnimalFalls.may_go_over(a, e)
	for ang in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2, 2.7, -2.7, PI]:
		if best_score > -INF and absf(float(ang)) > 2.3:
			break   # cornered only: then even back past the threat
		var dir := away.rotated(Vector3.UP, ang)
		# Even a clear run this way couldn't beat the best so far: don't walk
		# it (a whole shoal or herd bolts in one frame).
		if dir.dot(away) + 0.25 + (dir.dot(was) * 0.4 if was != Vector3.ZERO else 0.0) + (0.35 if forest else 0.0) <= best_score:
			continue
		# Walk the way out in small steps (as _move will), so a cliff, a
		# bank or a wall partway along isn't taken for open ground.
		var end = path_end(a, e, pos, dir * step_m)
		var frac := 0.0
		if end != null:
			frac = Vector2((end as Vector3).x - pos.x, (end as Vector3).z - pos.z).length() / step_m
		if over_ok and frac < 0.99:
			var edge_from: Vector3 = end if end != null else pos
			if AnimalFalls.goes_over(a, e, AnimalFalls.edge_drop(a, e, edge_from, dir * 0.5)):
				frac = 1.0   # it doesn't see the edge in time: runs straight on
				end = Vector3(pos.x + dir.x * step_m, edge_from.y, pos.z + dir.z * step_m)
		if end == null or frac < 0.4:
			continue
		# Prefer a clear run, and keep to the way it was already going rather
		# than turning back and forth as the threat moves.
		var score := dir.dot(away) + frac * 0.25 + (dir.dot(was) * 0.4 if was != Vector3.ZERO else 0.0)
		if forest and a.entities.near(end, 4.0, "tree").size() >= 2:
			score += 0.35
		if score > best_score:
			best_score = score
			best = end
	return best


## The spot `v` away from `pos` if this animal could get there (a rough test
## for flight goals: water for fish; for land animals dry ground whose height
## differs by no more than half the distance).
static func _reach_spot(a: GameAuthority, e: Dictionary, pos: Vector3, v: Vector3) -> Variant:
	var x := pos.x + v.x
	var z := pos.z + v.z
	if not _in_world(a, Vector3(x, 0, z)):
		return null
	if str(spec(e["species"]).get("habitat", "")) == "water":
		var w := Vector3(x, pos.y, z)
		return w if _water_at(a, w) else null
	var reach := maxf(1.05, v.length() * 0.5)
	var g := a.world.ground_height_at(x, z, pos.y + reach + 0.6)
	if absf(g - pos.y) > reach:
		return null
	var p := Vector3(x, g, z)
	if _wet_for_land(a, p + Vector3(0, 0.1, 0)):
		return null
	return p


## How far this animal can really get along `v` from `pos`, stepping 0.5 m
## at a time the way _move does (each step a _step_spot from the last).
## Returns the last spot reached, or null when the first step is blocked.
static func path_end(a: GameAuthority, e: Dictionary, pos: Vector3, v: Vector3) -> Variant:
	var flat := Vector3(v.x, 0, v.z)
	var length := flat.length()
	if length < 0.01:
		return null
	var dir := flat / length
	var at := pos
	var got = null
	var n := int(ceil(length / 0.5))
	for i in n:
		var stepv := dir * minf(0.5, length - i * 0.5)
		var nxt = _step_spot(a, e, at, stepv)
		if nxt == null:
			break
		at = nxt
		got = nxt
	return got


## A wild young one: it runs from a close player (slower than its mother)
## and otherwise keeps beside its mother. True when handled; never bites or
## charges.
static func _step_young(a: GameAuthority, e: Dictionary, dt: float) -> bool:
	var s := spec(e["species"])
	var pos: Vector3 = e["pos"]
	var mult := float(Husbandry.young_cfg(e["species"]).get("run_mult", 0.5))
	var np := _nearest_player(a, pos)
	if np[0] >= 0 and float(np[1]) < float(s["flee_m"]) * 0.6:
		var away := pos - (a.players[np[0]]["pos"] as Vector3)
		away.y = 0.0
		if away.length() < 0.01:
			away = Vector3(1, 0, 0)
		e["state"] = "flee"
		e["goal"] = pos + away.normalized() * 6.0
		_move(a, e, float(s["run"]) * mult, dt)
		return true
	var g = Husbandry.follow_mother(a, e)
	e["state"] = "idle"
	if g != null:
		e["goal"] = g
		e["state"] = "walk"
		_move(a, e, float(s["run"]) * mult * 0.6, dt)
	return true


## Habitual routes (Block, Q76): a land animal goes back and forth between
## water and cover ("route": "water" or "cover"), each leg a few metres at a
## time, and prefers ground that is already worn into a trail. Because every
## animal picks the same best step from the same place, their walks fall into
## the same lines and wear game trails. Returns the next goal, or null (wander).
static func route_goal(a: GameAuthority, e: Dictionary) -> Variant:
	var s := spec(e["species"])
	var hab := str(s.get("habitat", ""))
	if hab == "water" or e["species"] == "wolf" or not a.world.has_column_data():
		return null
	var rc := cfg("routes")
	var pos: Vector3 = e["pos"]
	var here := water_m(a, pos.x, pos.z)
	var to := str(e.get("route", "water"))
	if to == "water" and here <= float(rc.get("at_water_m", 5.0)):
		to = "cover"
	elif to == "cover" and (here >= float(rc.get("cover_m", 25.0)) or (hab != "open" and a.entities.near(pos, 6.0, "tree").size() >= 3)):
		to = "water"
	e["route"] = to
	var step_m := float(rc.get("step_m", 6.0))
	var best = null
	var best_score := -INF
	for i in 12:
		var ang := TAU * i / 12.0
		var x := pos.x + cos(ang) * step_m
		var z := pos.z + sin(ang) * step_m
		var p = land_spot(a, x, z, pos.y)
		if p == null or path_end(a, e, pos, (p as Vector3) - pos) == null \
				or ((path_end(a, e, pos, (p as Vector3) - pos) as Vector3) - (p as Vector3)).length() > 0.8:
			continue   # not walkable straight there
		var wd := water_m(a, x, z)
		var score := (here - wd) if to == "water" else (wd - here)
		score += minf(Trails.wear_at(a, Vector2i(floori(x), floori(z))), 60.0) / 60.0 * float(rc.get("trail_pull_m", 3.0))
		if score > best_score:
			best_score = score
			best = p
	return best


## Move toward e["goal"] at `speed` m/s. False when blocked (it then idles).
static func _move(a: GameAuthority, e: Dictionary, speed: float, dt: float) -> bool:
	var pos: Vector3 = e["pos"]
	var to: Vector3 = e["goal"] - pos
	to.y = 0.0
	var len := to.length()
	if len < 0.05:
		return false
	if not _progressing(a, e, len):
		e["goal"] = pos   # no nearer for a while (stuck on something): give up this goal
		return false
	AnimalStamina.step(a, e, speed, dt)   # running tires it (Block, 2026-12-18)
	speed *= Wounds.speed_mult(e) * AnimalStamina.speed_mult(e)
	var dir := to / len
	var stepl := minf(len, speed * dt)
	var stepv := dir * stepl
	var nxt = _step_spot(a, e, pos, stepv)
	if nxt != null:
		e.erase("steer")
	else:
		# Blocked (a step too high, water, a fence): follow the obstacle
		# round, keeping the heading it steered on last time ("steer") and
		# hugging the edge, until the straight way is open again.
		var side := 1.0 if float(e.get("side", 1.0)) >= 0.0 else -1.0
		var tries := []
		if e.has("steer"):
			var h: Vector3 = e["steer"]
			for ang in [-0.6, 0.0, 0.6, 1.2]:
				tries.append([h.rotated(Vector3.UP, float(ang) * side), side])
		for sgn in [side, -side]:
			for ang in STEER_ANGLES:
				tries.append([dir.rotated(Vector3.UP, float(ang) * sgn), sgn])
		for tr in tries:
			var v: Vector3 = (tr[0] as Vector3) * stepl
			nxt = _step_spot(a, e, pos, v)
			if nxt != null:
				stepv = v
				e["side"] = float(tr[1])
				e["steer"] = (tr[0] as Vector3).normalized()
				break
	if nxt == null:
		e["goal"] = pos
		return false
	e["pos"] = nxt
	e["yaw"] = atan2(stepv.x, stepv.z)
	Trails.step(a, e["species"], pos, nxt, true, 0, int(e.get("id", 0)))
	a.entities.moved(int(e["id"]))
	return true


## Is the animal still getting nearer its goal? It must gain stuck_gain_m on
## its best distance within stuck_s seconds of game time (steering round an
## obstacle that it can't get past shuffles it to and fro without that).
## "prog" keeps [goal, best distance, game hour of the best].
static func _progressing(a: GameAuthority, e: Dictionary, dist: float) -> bool:
	var g: Vector3 = e["goal"]
	var pr: Array = e.get("prog", [])
	if pr.size() != 3 or (pr[0] as Vector3).distance_to(g) > 0.3 or dist < float(pr[1]) - 0.3:
		e["prog"] = [g, dist, a.clock.hours]
		return true
	if a.clock.hours - float(pr[2]) > 3.0 * 24.0 / GameClock.REAL_SECONDS_PER_DAY:
		e.erase("prog")
		return false
	return true


## Where one small step `v` from `pos` takes this animal, or null: water for
## fish; for land animals a land_spot that no fence stops (deer and boar
## won't push through a drive fence, no land animal through a pen hurdle).
static func _step_spot(a: GameAuthority, e: Dictionary, pos: Vector3, v: Vector3) -> Variant:
	if v.length() < 0.0001:
		return null
	if spec(e["species"])["habitat"] == "water":
		var w := Vector3(pos.x + v.x, pos.y, pos.z + v.z)
		if not _in_world(a, w):
			return null
		if not FishHabits.step_ok(a, e["species"], pos, w):
			return null   # too shallow, too deep or off its bed (FishHabits)
		if bool(spec(e["species"]).get("bottom", false)):
			return bed_spot(a, e["species"], w)   # it follows the bed up and down
		return w if _water_at(a, w) else null
	var p = land_spot(a, pos.x + v.x, pos.z + v.z, pos.y)
	if p != null and fenced_off(a, e["species"], p) and not (CropRaiders.pushing(a, e) and fence_at(a, p)):
		return null   # a raider through a brush fence (CropRaiders)
	return p


# --- eggs from live birds (M4.1 leftovers) ------------------------------------------

## A live bird lays an egg where it stands every so often ("lays" on its
## species): the first one comes 0.5-1.5 x every_h after it is first seen,
## the next 0.75-1.25 x every_h later. Not while it flees, and not where
## 3 eggs already lie within 4 m. Returns the egg item's entity id or -1.
static func lay(a: GameAuthority, e: Dictionary, cfg_lay: Dictionary) -> int:
	var every := float(cfg_lay.get("every_h", 36.0))
	if not e.has("lay_h"):
		e["lay_h"] = a.clock.hours + every * (0.5 + _rand(e, a, SALT_LAY))
		return -1
	if a.clock.hours < float(e["lay_h"]) or e["state"] == "flee":
		return -1
	if not in_months(cfg_lay.get("months"), Calendar.month(a.clock.hours)):
		return -1   # lays only in its nesting season (seabirds)
	e["lay_h"] = a.clock.hours + every * (0.75 + 0.5 * _rand(e, a, SALT_LAY + 1))
	var item := str(cfg_lay.get("item", "bird_egg"))
	var pos: Vector3 = e["pos"]
	var lying := 0
	for it in a.entities.near(pos, 4.0, "item"):
		if str(it.get("item", "")) == item:
			lying += 1
	if lying >= 3:
		return -1
	# More left in the nest beside the egg: an eider lines it with down.
	for w in cfg_lay.get("with", []):
		a._spawn_item(Quality.make_stack(str(w[0]), int(w[1])), pos + Vector3(0.12, 0.0, 0.08))
	return a._spawn_item(Quality.make_stack(item, 1), pos)


# --- drive fences (M4.1 leftovers, decided by Block 2026-12-17) -----------------

static func turned_by_fence(species: String) -> bool:
	return (GameData.animals_cfg("drive_fences").get("turns", []) as Array).has(species)


## Does a fence stop this species stepping to p? Drive fences turn the
## species listed in "drive_fences" "turns"; pen hurdles and iron bars
## stop every land animal.
static func fenced_off(a: GameAuthority, species: String, p: Vector3) -> bool:
	var s := a.world.get_block(floori(p.x), floori(p.y + 0.1), floori(p.z))
	if not VoxelDefs.is_shape(s):
		return false
	match BlockRegistry.type_name(s):
		"pen_hurdle", "iron_bars":
			return true
		"drive_fence":
			return turned_by_fence(species)
	return false


## Is there a drive fence piece in the block an animal standing at p is in?
static func fence_at(a: GameAuthority, p: Vector3) -> bool:
	var s := a.world.get_block(floori(p.x), floori(p.y + 0.1), floori(p.z))
	return VoxelDefs.is_shape(s) and BlockRegistry.type_name(s) == "drive_fence"


# --- wolves ----------------------------------------------------------------

static func _burning_fire_near(a: GameAuthority, p: Vector3, r: float) -> Dictionary:
	return Fires.fire_near(a.entities, p, r, Fires.LIT)


static func bite_hours(s: Dictionary) -> float:
	return float(s["bite_s"]) * 24.0 / GameClock.REAL_SECONDS_PER_DAY


static func _step_wolf(a: GameAuthority, e: Dictionary, dt: float) -> void:
	var s := spec(e["species"])
	var pos: Vector3 = e["pos"]
	var np := _nearest_player(a, pos)
	if e["state"] != "leave" and not out_at(e["species"], a.clock.hours):
		e["state"] = "leave"
	if np[0] < 0:
		return
	var pp: Vector3 = a.players[np[0]]["pos"]
	if e["state"] == "leave" or e["state"] == "flee":
		var away := pos - pp
		away.y = 0.0
		if away.length() < 0.01:
			away = Vector3(1, 0, 0)
		e["goal"] = pos + away.normalized() * 12.0
		_move(a, e, float(s["run"]), dt)
		return
	if float(np[1]) > float(s["sense_m"]):
		# No player to hunt: it hunts deer and hares instead (Predators).
		if not Predators.step(a, e, dt) and not Predators.hunting(e):
			e["state"] = "idle"
		return
	if Predators.hunting(e):
		Predators._stop(a, e, 0.0)   # a player close by: it turns on them
	e["state"] = "hunt"
	WolfPacks.hunt(a, e, np, dt)   # follow, surround, strike, back off (Kyle, 2026-12-28)


static func bite(a: GameAuthority, pid: int, e: Dictionary) -> void:
	var s := spec(e["species"])
	var v := a.vitals(pid)
	if a._asleep(pid):
		PlayerSurvival.wake(a, pid)
	var g := Guard.take(a, pid, float(s["bite_damage"]), e["pos"])   # a raised shield and armour (Kyle, 2026-12-28)
	Survival.hurt(v, float(g["dmg"]))
	Knockback.push_from(a, pid, e["pos"], float(g["dmg"]))   # thrown back from the animal (Kyle)
	if Survival.health(v) <= 0.0:
		PlayerSurvival.die(a, pid, str(e["species"]))
		e["state"] = "leave" if e["species"] == "wolf" else "flee"
		return
	if bool(s.get("charge", false)):
		a.feedback.emit(pid, "The %s gores you (health %d). Strike it hard or get clear.%s" % [name_of(e).to_lower(), roundi(Survival.health(v)), g["note"]])
		return
	a.feedback.emit(pid, "The %s bites you (health %d). Fight it off, or get to a fire.%s" % [name_of(e).to_lower(), roundi(Survival.health(v)), g["note"]])


# --- chargers (the boar) ---------------------------------------------------

## A charging species turns on a player who hurt it, or who comes within
## charge_m: it runs at them and gores every bite_s within bite_m. True while
## it is charging (the normal prey step is skipped).
static func _step_charge(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float) -> bool:
	var pos: Vector3 = e["pos"]
	var np := _nearest_player(a, pos)
	if np[0] < 0:
		return false
	if e["state"] == "flee" and float(np[1]) >= float(s.get("corner_m", 0.0)):
		return false   # beaten off: it runs like other prey until it calms down (one with corner_m turns when caught up with: the wolverine)
	if e["state"] != "charge":
		if float(np[1]) >= float(s["charge_m"]):
			return false
		if charge_stopped_by_fire(a, e, s, a.players[np[0]]["pos"]):
			return false
		e["state"] = "charge"
	elif charge_stopped_by_fire(a, e, s, a.players[np[0]]["pos"]):
		e["state"] = "idle"   # the bear breaks off at the firelight and backs away like other prey
		e["until_h"] = a.clock.hours
		return false
	if float(np[1]) > float(s["flee_m"]) * 2.0:
		e["state"] = "idle"
		e["until_h"] = a.clock.hours
		return true
	var pp: Vector3 = a.players[np[0]]["pos"]
	if float(np[1]) > float(s["bite_m"]):
		e["goal"] = pp
		_move(a, e, float(s["run"]), dt)
		return true
	if a.clock.hours - float(e["bite_h"]) >= bite_hours(s):
		e["bite_h"] = a.clock.hours
		bite(a, np[0], e)
	return true


## A charging species with "fire_fear_m" (the brown bear, Block's answer to
## question 1331, 2026-12-21) won't charge, or breaks off a charge, when a lit
## fire burns within that distance of the player or of itself: a camp's fire
## keeps bears off, as it keeps wolves. Boar have no fire_fear_m and charge on.
static func charge_stopped_by_fire(a: GameAuthority, e: Dictionary, s: Dictionary, player_pos: Vector3) -> bool:
	var fear := float(s.get("fire_fear_m", 0.0))
	if fear <= 0.0:
		return false
	return not _burning_fire_near(a, player_pos, fear).is_empty() or not _burning_fire_near(a, e["pos"], fear).is_empty()


## Hurt by player `pid` (-1: unknown): a wound that doesn't kill bleeds
## (Wounds); wolves give up after enough hits or wounds (and a beaten pack
## leader takes the pack with it); others run, setting off their herd.
static func hurt(a: GameAuthority, e: Dictionary, dmg: float, pid: int = -1) -> bool:
	Wounds.settle(a, e)
	e["hp"] = float(e["hp"]) - dmg
	e["hits"] = int(e.get("hits", 0)) + 1
	if float(e["hp"]) <= 0.0:
		return true
	Wounds.on_hit(a, e, dmg, pid)
	var threat: Vector3 = a.players[pid]["pos"] if a.players.has(pid) else e["pos"]
	var s := spec(e["species"])
	if e["species"] == "wolf" or bool(s.get("charge", false)):
		e["bite_h"] = a.clock.hours   # knocked back: no bite straight away
		if int(e["hits"]) >= int(s["flee_after_hits"]) or float(e["hp"]) < float(s["hp"]) * float(s["flee_hp"]):
			e["state"] = "flee"
			if e["species"] == "wolf":
				AnimalGroups.pack_breaks(a, e)
		elif e["species"] == "wolf":
			WolfPacks.back_off(a, e)
		elif bool(s.get("charge", false)):
			e["state"] = "charge"
	else:
		var was: bool = e["state"] == "flee"
		scare(a, e, threat, scare_hours(e))
		if not was:
			AnimalGroups.alarm(a, e, threat, scare_hours(e))
	return false


static func describe(a: GameAuthority, e: Dictionary) -> String:
	var s := spec(e["species"])
	var t := name_of(e)
	if Wounds.limping(e):
		t += " (limping, bleeding)" if Wounds.bleeding(e) else " (limping)"
	elif Wounds.bleeding(e):
		t += " (bleeding)"
	elif float(e["hp"]) < float(s["hp"]):
		t += " (wounded)"
	t += AnimalStamina.describe(e)
	if e.has("line"):
		t += ", on a harpoon line"   # HarpoonLines
	match str(e["state"]):
		"alert":
			t += ", watching you"
		"flee":
			t += ", running"
		"hunt":
			t += ", " + WolfPacks.describe(e)
		"charge":
			t += ", charging"
		"leave":
			t += ", slinking off"
		"bed":
			t += ", bedded down"
		"hide":
			t += ShoreLife.describe(e)
		"stalk":
			t += ", stalking"
		"chase":
			t += ", chasing"
		"feed":
			t += ", feeding" if e.has("over") or e.has("fish") else ", feeding on a kill"
		"fly":
			t += WildFliers.says(e)
		"climb":
			t += ", clinging to the trunk"
		"dive":
			t += ", slipping into the water"
		_:
			if not active(e["species"], a.clock.hour_of_day()):
				t += ", resting"
	return t
