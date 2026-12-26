class_name AnimalBeds
extends RefCounted
## Bedding down (animal AI pass G; Block chose D, F and G together, question
## 220). Outside its active hours an animal of a species listed in
## data/animals.json "beds" walks to the best cover near it (trees, or tall
## grass for the hare) and lies there (state "bed", the spot in "bed_at")
## until its hours come round. Bedded, it holds tight and lets a player come
## closer; when it does go it flushes: a burst of speed and a longer scare,
## setting off its herd. Called from Animals.step; numbers in "beds".

const SALT := 7731


static func cfg() -> Dictionary:
	return GameData.animals_cfg("beds")


## "grass", "forest" or "" (this species doesn't bed down).
static func kind_of(species: String) -> String:
	return str((cfg().get("species", {}) as Dictionary).get(species, ""))


static func bedded(e: Dictionary) -> bool:
	return str(e.get("state", "")) == "bed"


## How good cover a spot is for this kind of bed.
static func cover_score(a: GameAuthority, kind: String, p: Vector3) -> float:
	var c := cfg()
	var trees := a.entities.near(p, float(c.get("tree_r_m", 4.0)), "tree").size()
	var grass := maxf(0.0, TallGrass.at_block(a, Vector3i(floori(p.x), floori(p.y - 0.05), floori(p.z))))
	var tw := float(c.get("tree_weight", 1.0))
	var gw := float(c.get("grass_weight", 2.0))
	if kind == "grass":
		return grass * gw * 2.0 + minf(trees, 2) * tw * 0.25
	return minf(trees, 5) * tw + grass * gw * 0.5


## The best bed spot within search_m of where the animal stands (its own spot
## counts too), or its own spot when nothing nearby is better.
static func pick_spot(a: GameAuthority, e: Dictionary) -> Vector3:
	var c := cfg()
	var kind := kind_of(e["species"])
	var pos: Vector3 = e["pos"]
	var best := pos
	var best_score := cover_score(a, kind, pos)
	var r := float(c.get("search_m", 16.0))
	var id := int(e.get("id", 0))
	var day := int(floor(a.clock.hours / 24.0))
	for t in int(c.get("tries", 12)):
		var ang := WorldGenerator.hash3(id, day, t, SALT) * TAU
		var d := r * (0.25 + 0.75 * WorldGenerator.hash3(id, day, t, SALT + 1))
		var p = Animals.land_spot(a, pos.x + cos(ang) * d, pos.z + sin(ang) * d, pos.y)
		if p == null or Animals.fenced_off(a, e["species"], p) or StoreRooms.indoors(a.world, p):
			continue   # wild animals don't bed down in your rooms (Kyle, 2026-12-24)
		var s := cover_score(a, kind, p)
		if s > best_score + 0.01:
			best_score = s
			best = p
	return best


## Step an animal outside its active hours: get up when its hours have come
## (false: the normal step goes on), else walk to its bed and lie there.
## True when handled.
static func step(a: GameAuthority, e: Dictionary, s: Dictionary, dt: float) -> bool:
	if kind_of(e["species"]) == "" or Husbandry.is_kept(e) or Husbandry.is_young(e):
		return false
	if Animals.active(e["species"], a.clock.hour_of_day()):
		if bedded(e) or e.has("bed_at"):
			get_up(a, e)
		return false
	if bedded(e):
		return true
	if not str(e.get("state", "")) in ["idle", "walk"]:
		return false
	if not e.has("bed_at"):
		e["bed_at"] = pick_spot(a, e)
	var bed: Vector3 = e["bed_at"]
	var pos: Vector3 = e["pos"]
	if Vector2(pos.x - bed.x, pos.z - bed.z).length() < 0.4:
		lie_down(a, e)
		return true
	e["goal"] = bed
	e["state"] = "walk"
	if not Animals._move(a, e, float(s["walk"]), dt):
		lie_down(a, e)   # can't get there: lie where it is
	return true


static func lie_down(a: GameAuthority, e: Dictionary) -> void:
	e["state"] = "bed"
	e["bed_at"] = e["pos"]
	e["goal"] = e["pos"]
	a.entities.moved(int(e["id"]))


static func get_up(a: GameAuthority, e: Dictionary) -> void:
	e.erase("bed_at")
	if bedded(e):
		e["state"] = "idle"
		e["until_h"] = a.clock.hours
		a.entities.moved(int(e["id"]))


## The alarm distance of a bedded animal: it holds tight.
static func lie_mult(e: Dictionary) -> float:
	return float(cfg().get("lie_mult", 0.8)) if bedded(e) else 1.0


## It bolts from its bed: a burst of speed and a longer scare.
static func flush(a: GameAuthority, e: Dictionary) -> void:
	var c := cfg()
	e.erase("bed_at")
	e["flush_h"] = a.clock.hours + float(c.get("flush_s", 2.0)) * 24.0 / GameClock.REAL_SECONDS_PER_DAY


static func scare_mult(was_bedded: bool) -> float:
	return float(cfg().get("flush_scare_mult", 1.5)) if was_bedded else 1.0


## Speed multiplier while flushing.
static func burst(a: GameAuthority, e: Dictionary) -> float:
	if a.clock.hours < float(e.get("flush_h", -1.0)):
		return float(cfg().get("flush_burst", 1.25))
	return 1.0
