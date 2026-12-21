class_name Stings
extends RefCounted
## Bee stings and what keeps them off (Block's 2026-12-16 beekeeping tie-ins:
## "sting protection from hide clothing, and a green-grass smudge as an
## alternative to the ember"; built 2026-12-21).
##
## Bees that aren't calm sting whoever takes their comb, cuts their hollow
## open or stands by a felled bee tree. Each worn garment's `sting_guard`
## (data/items.json, on the garment) takes its share off a sting, up to
## max_guard: a fur hat and mitts and leather over the arms and legs keep
## most of them off, but the face stays bare. Bees are calm while smoked
## with a smouldering ember (Bees.smoke), or while a smudge fire (green
## grass smouldering on it, Smudge) is within smudge_m of the nest.
## Numbers in data/items.json, honeycomb "stings". Called through the
## authority's helpers (Bees, BeeNests).


static func cfg() -> Dictionary:
	return GameData.item("honeycomb").get("stings", {})


## Share of a sting the player's worn clothes keep off (0 to max_guard).
static func guard(a: GameAuthority, pid: int) -> float:
	var g := 0.0
	for st in Inventory.worn_stacks(a.inventory(pid)):
		if st is Dictionary:
			g += float(GameData.item(str(st.get("item", ""))).get("sting_guard", 0.0))
	return clampf(g, 0.0, float(cfg().get("max_guard", 0.8)))


## A smudge fire close enough to the nest at `pos` to calm its bees.
static func smudge_near(a: GameAuthority, pos: Vector3) -> bool:
	var r := float(cfg().get("smudge_m", 4.0))
	for f in a.entities.near(pos, r, "fire"):
		if Smudge.active(f, a.clock.hours):
			return true
	return false


## The bees at `nest` (a tree, kept hive or felled log) are calm: smoked with
## an ember, or in a smudge fire's smoke.
static func calm(a: GameAuthority, nest: Dictionary, pos: Vector3) -> bool:
	return Bees.smoked(a, nest) or smudge_near(a, pos)


## Sting player `pid` for `base` health less what their clothes keep off.
## Returns the health lost.
static func sting(a: GameAuthority, pid: int, base: float) -> float:
	var v := a.vitals(pid)
	var dmg := base * (1.0 - guard(a, pid))
	if dmg <= 0.0:
		return 0.0
	if a._asleep(pid):
		PlayerSurvival.wake(a, pid)
	Survival.hurt(v, dmg)
	if Survival.health(v) <= 0.0:
		PlayerSurvival.die(a, pid, "bees")
	return dmg


## The line the player reads after being stung.
static func line(a: GameAuthority, pid: int, dmg: float) -> String:
	var g := guard(a, pid)
	var v := a.vitals(pid)
	if g >= 0.05:
		return "The bees swarm out and sting you (health %d); your clothes keep about %d%% of the stings off." % [roundi(Survival.health(v)), roundi(g * 100.0)]
	return "The bees swarm out and sting you (health %d). Smoke them first with a smouldering ember or a smudge fire, and cover up in hides." % roundi(Survival.health(v))
