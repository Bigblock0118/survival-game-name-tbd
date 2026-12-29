class_name Wounds
extends RefCounted
## Wounds (animal AI pass, first draft). A hit that doesn't kill makes the
## animal bleed: it loses health over game time (the bleeding eases as it
## clots), slows as it weakens, and a land animal leaves a trail of blood
## drops (entity type "blood", fading after a game day) that the hunter can
## follow. If it bleeds out it drops dead where it is, as a carcass. Numbers
## in data/animals.json "wounds".
##
## On the animal: "bleed" (health per game hour), "bleed_h" (game hour the
## bleeding was last worked out), "drop_at" (where the last drop fell),
## "wounded_by" (the player who hit it, for the journal).


static func cfg() -> Dictionary:
	return GameData.animals_cfg("wounds")


## A hit of `dmg` from player `pid` (-1: unknown) that didn't kill. Returns
## the new bleed rate.
static func on_hit(a: GameAuthority, e: Dictionary, dmg: float, pid: int = -1) -> float:
	var c := cfg()
	if dmg < float(c.get("min_dmg", 2.0)):
		return float(e.get("bleed", 0.0))
	settle(a, e)
	e["bleed"] = float(e.get("bleed", 0.0)) + dmg * float(c.get("bleed_per_dmg", 0.6))
	e["bleed_h"] = a.clock.hours
	e["hurt_h"] = a.clock.hours
	if pid >= 0:
		e["wounded_by"] = pid
	if not _in_water(e):
		drop(a, e["pos"], float(e["bleed"]))
		e["drop_at"] = e["pos"]
	return float(e["bleed"])


static func bleeding(e: Dictionary) -> bool:
	return float(e.get("bleed", 0.0)) > 0.05


## Bring the bleeding up to now: health lost since bleed_h, the rate halving
## every clot_h. Returns the health lost.
static func settle(a: GameAuthority, e: Dictionary) -> float:
	if not bleeding(e):
		return 0.0
	var dh := a.clock.hours - float(e.get("bleed_h", a.clock.hours))
	if dh <= 0.0:
		return 0.0
	var b0 := float(e["bleed"])
	var clot := maxf(0.01, float(cfg().get("clot_h", 1.5)))
	var b1 := b0 * pow(0.5, dh / clot)
	var lost := (b0 - b1) * clot / log(2.0)   # the integral of the halving rate
	e["bleed"] = b1 if b1 > 0.05 else 0.0
	e["bleed_h"] = a.clock.hours
	e["hp"] = float(e["hp"]) - lost
	return lost


## Speed multiplier for a hurt animal: down to slow_mult as health runs out,
## and bleeding_mult more while it is still bleeding (Block, 2026-12-18:
## animals slow while bleeding).
static func speed_mult(e: Dictionary) -> float:
	var full := float(Animals.spec(e["species"]).get("hp", 1.0))
	var hp := clampf(float(e.get("hp", full)) / maxf(0.01, full), 0.0, 1.0)
	var m := lerpf(float(cfg().get("slow_mult", 0.55)), 1.0, hp)
	if bleeding(e):
		m *= float(cfg().get("bleeding_mult", 0.85))
	return m


## Step one bleeding animal (each frame): settle its bleeding, drop blood as
## it goes, and turn it into a carcass when it bleeds out. True when it died
## (the animal entity is gone).
static func step(a: GameAuthority, e: Dictionary) -> bool:
	var c := cfg()
	# Badly hurt, it keeps dripping for a while after the bleeding eases, and
	# more often, so it can still be followed (Block, 2026-12-28).
	var bad := limping(e) and a.clock.hours - float(e["hurt_h"]) < float(c.get("trail_h", 6.0))
	if not bleeding(e):
		if bad:
			_trail(a, e, float(c.get("limp_drop_m", 1.5)), float(c.get("drop_min", 1.5)))
		return false
	settle(a, e)
	if float(e["hp"]) <= 0.0:
		bleed_out(a, e)
		return true
	if bad:
		_trail(a, e, float(c.get("limp_drop_m", 1.5)), maxf(float(e["bleed"]), float(c.get("drop_min", 1.5))))
	elif float(e["bleed"]) >= float(c.get("drop_min", 1.5)):
		_trail(a, e, float(c.get("drop_m", 2.5)), float(e["bleed"]))
	return false


## A drop once it has gone `gap_m` from the last one (none in water).
static func _trail(a: GameAuthority, e: Dictionary, gap_m: float, rate: float) -> void:
	if _in_water(e):
		return
	var last: Vector3 = e.get("drop_at", e["pos"])
	if last.distance_to(e["pos"]) >= gap_m:
		drop(a, WildFliers.foot(e), rate)   # under a bird in the air or a climber
		e["drop_at"] = e["pos"]


## Badly hurt: struck, and under limp_share of its full health. It limps
## (WoundLook) and leaves a closer trail.
static func limping(e: Dictionary) -> bool:
	if not e.has("hurt_h"):
		return false
	var full := float(Animals.spec(e["species"]).get("hp", 1.0))
	return float(e.get("hp", full)) < full * float(cfg().get("limp_share", 0.4))


## The animal bleeds out: a carcass where it fell. Counts as a kill for the
## player who wounded it.
static func bleed_out(a: GameAuthority, e: Dictionary) -> int:
	var id := int(e["id"])
	var carc := Butchery.make(e)
	a.entities.remove(id)
	var cid := a.entities.add(carc)
	if e.has("wounded_by") and a.players.has(int(e["wounded_by"])):
		Journal.note(a, int(e["wounded_by"]), "kill:" + str(e["species"]))
	if not Husbandry.is_kept(e):
		WildStocks.take(a, str(e["species"]), e["pos"], 1, Husbandry.is_young(e), int(e.get("wounded_by", -1)))   # question 2210
	return cid


## Lay a blood drop on the ground at `pos`. Returns its entity id.
static func drop(a: GameAuthority, pos: Vector3, rate: float) -> int:
	return a.entities.add({"type": "blood", "pos": pos, "h": a.clock.hours, "amount": clampf(rate / 20.0, 0.2, 1.0)})


## Blood drops older than fade_h are gone. Returns how many were removed.
static func fade(a: GameAuthority) -> int:
	var fade_h := float(cfg().get("fade_h", 24.0))
	var gone := []
	for b in a.entities.typed("blood"):
		if a.clock.hours - float(b.get("h", 0.0)) >= fade_h:
			gone.append(int(b["id"]))
	for id in gone:
		a.entities.remove(id)
	return gone.size()


## How fresh a drop is, 1 new to 0 gone (for its look).
static func freshness(a: GameAuthority, b: Dictionary) -> float:
	return clampf(1.0 - (a.clock.hours - float(b.get("h", 0.0))) / maxf(0.01, float(cfg().get("fade_h", 24.0))), 0.0, 1.0)


static func _in_water(e: Dictionary) -> bool:
	return str(Animals.spec(e["species"]).get("habitat", "")) == "water"
