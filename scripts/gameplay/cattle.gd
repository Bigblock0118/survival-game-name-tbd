class_name Cattle
extends RefCounted
## Cattle bred from kept aurochs over generations (Block, question 333; the
## first animals that will carry and pull, Block, 2026-12-28; first draft).
## Numbers in data/animals.json "husbandry" "cattle"; design in
## docs/design/cattle.md. Called from Husbandry (feed, _breed, milk, describe).
##
## A kept aurochs has two numbers on its entity, both 0 to 1:
## - "bred": what it was born with. 0 for one from the wild.
## - "tame": how used to people it is now. Food given by hand raises it, but
##   never past bred + reach: a wild one only gets so far.
## A calf born in the pen starts at the mean of its parents' "tame", so each
## well kept generation goes further than the last. One born with cattle_bred
## or more is cattle, and is called so.


static func cfg() -> Dictionary:
	return Husbandry.cfg().get("cattle", {})


## Is this a species cattle come from, kept or wild?
static func is_line(e: Dictionary) -> bool:
	return (cfg().get("species", []) as Array).has(str(e.get("species", "")))


static func tame(e: Dictionary) -> float:
	return float(e.get("tame", 0.0))


static func bred(e: Dictionary) -> float:
	return float(e.get("bred", 0.0))


## Its tameness as shown to the player.
static func percent(e: Dictionary) -> int:
	return roundi(100.0 * tame(e))


## The tamest this one can get by feeding.
static func most(e: Dictionary) -> float:
	return minf(1.0, bred(e) + float(cfg().get("reach", 0.35)))


## Born tame enough to be cattle rather than aurochs?
static func is_cattle(e: Dictionary) -> bool:
	return is_line(e) and bred(e) >= float(cfg().get("cattle_bred", 0.6))


static func name_of(e: Dictionary) -> String:
	var n: Dictionary = cfg().get("names", {})
	return str(n.get("young", "Calf")) if Husbandry.is_young(e) else str(n.get("grown", "Cow"))


## How much of a portion of food fills it (1 for other animals).
static func portion_mult(e: Dictionary) -> float:
	return float(cfg().get("portion_mult", 1.0)) if is_line(e) else 1.0


## Pen cells each one needs before the pen breeds more.
static func space_per(e: Dictionary, other: int) -> int:
	return int(cfg().get("space_per", other)) if is_line(e) else other


## Fed `ate` (share of a full belly) by hand: it grows tamer. Returns the line
## to add to the feeding message, "" for other animals.
static func on_fed(e: Dictionary, ate: float) -> String:
	if not is_line(e):
		return ""
	var top := most(e)
	var gain := float(cfg().get("tame_per_fed", 0.09)) * ate
	if Husbandry.is_young(e):
		gain *= float(cfg().get("young_mult", 1.0))
	e["tame"] = maxf(tame(e), minf(top, tame(e) + gain))
	if tame(e) >= 1.0:
		return "  It is as tame as can be."
	if tame(e) >= top:
		return "  It is %d%% tame, as far as this one will go. Its calves will start from there." % percent(e)
	return "  It is getting used to you (%d%% tame)." % percent(e)


## A calf `y` born to `mother` with these fed mates in the pen: it takes after
## her and the tamest of them. Returns the owner's message, "" for others.
static func on_born(y: Dictionary, mother: Dictionary, mates: Array) -> String:
	if not is_line(y):
		return ""
	var best := 0.0
	for m: Dictionary in mates:
		best = maxf(best, tame(m))
	y["bred"] = clampf((tame(mother) + best) * 0.5, 0.0, 1.0)
	y["tame"] = y["bred"]
	if is_cattle(y):
		# Its coat is one of its parents' where they have one, else a new one.
		var from: Array = [mother] + mates
		var pick := absi(hash([mother.get("id", 0), y.get("born_h", 0.0)]))
		var p: Dictionary = from[pick % from.size()]
		y["coat"] = coat_of(p) if is_cattle(p) else (pick / 7) % CattleModels.COATS.size()
	if is_cattle(y) and not is_cattle(mother):
		return "A calf was born in your pen, %d%% tame from birth: these are cattle now, not wild aurochs." % percent(y)
	return "A calf was born in your pen, %d%% tame from birth." % percent(y)


## Will it stand still to be milked? Other animals always do.
static func stands_for_milking(e: Dictionary) -> bool:
	return not is_line(e) or tame(e) >= float(cfg().get("milk_tame", 0.5))


## The target panel's part for a kept one.
static func describe(e: Dictionary) -> String:
	if not is_line(e):
		return ""
	return ", %d%% tame" % percent(e)


## Which of CattleModels.COATS one that is cattle wears.
static func coat_of(e: Dictionary) -> int:
	return posmod(int(e.get("coat", int(e.get("id", 0)) * 7 + 3)), CattleModels.COATS.size())


## The gear on it, for its model: {"halter", "yoke", "pulling",
## "saddle", "cargo" (the stacks it carries)}.
static func gear_of(e: Dictionary) -> Dictionary:
	return {"halter": e.has("halter"), "yoke": e.has("yoke"), "pulling": e.has("pulls") and not e.has("shafts"), "saddle": e.has("saddle"),
		"cargo": Lifting.cargo_of(e).map(func(c: Dictionary) -> Dictionary: return c["item"])}
