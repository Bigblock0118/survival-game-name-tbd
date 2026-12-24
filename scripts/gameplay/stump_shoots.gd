class_name StumpShoots
extends RefCounted
## Stump coppice shoots (Block, question 3532, 2026-12-23: "after a few game
## seasons the stump sends up shoots that can be cut again, as coppice").
##
## A felled stump keeps the game hour it was felled ("felled_h", Felling).
## Once `after_seasons` seasons have passed (data/plants.json
## "stump_shoots"), the curing pass that already visits the stumps near a
## player adds a plant stand of that tree's shoots species on the stump's
## top, sown at the hour it was due, and links the two ("shoots" on the
## stump, "stump" on the stand). From then on the stand is a wild plant like
## a hazel thicket: it grows by the season (PlantGrowth), is cut with an axe
## or a sharp flake for poles and green sticks (Gathering.dig_plant), and
## grows back (Gathering.regrow). Nothing ticks far from players: a stump no
## one comes near sprouts when one does, already grown as far as the time
## since allows.
##
## Trees not named in "trees" (pine, spruce) never sprout from the stump,
## and neither does a stump a fire left ("burned"; question 3593). A stump
## from a save made before shoots counts as felled when the pass first sees
## it. If its stand is lost (burned off), the stump sprouts again after the
## same wait.


static func cfg() -> Dictionary:
	return GameData.plants_cfg("stump_shoots")


## The plant species a stump of tree `tree` sends up ("" when it doesn't).
static func species_for(tree: String) -> String:
	return str((cfg().get("trees", {}) as Dictionary).get(tree, ""))


## Whether this stump can ever send up shoots.
static func sprouts(e: Dictionary) -> bool:
	return str(e.get("type", "")) == "stump" and not bool(e.get("burned", false)) \
		and species_for(str(e.get("species", ""))) != ""


## Game hours from felling until the shoots come up.
static func wait_h() -> float:
	return float(cfg().get("after_seasons", 2.0)) * Calendar.season_days() * 24.0


## The game hour this stump's shoots come up (felled_h + the wait).
static func due_h(e: Dictionary) -> float:
	return float(e.get("felled_h", 0.0)) + wait_h()


## Its shoots stand, or {} when it has none (yet, or it was lost).
static func stand_of(a: GameAuthority, e: Dictionary) -> Dictionary:
	if not e.has("shoots"):
		return {}
	var p := a.entities.get_entity(int(e["shoots"]))
	return p if str(p.get("type", "")) == "plant" and int(p.get("stump", -1)) == int(e.get("id", -2)) else {}


## Does the curing pass need to visit this stump? Only one that can sprout
## and has no stand standing on it (Gathering.may_step).
static func may_step(a: GameAuthority, e: Dictionary) -> bool:
	return sprouts(e) and stand_of(a, e).is_empty()


## The curing pass's step for a stump (Gathering.cure_entity): note when an
## old stump was felled, and send up its shoots once they are due. True when
## the stump changed.
static func step(a: GameAuthority, id: int, e: Dictionary) -> bool:
	if not sprouts(e) or a.clock == null:
		return false
	if e.has("shoots") and stand_of(a, e).is_empty():
		# Its stand was lost (a fire took it): it sprouts again after the wait.
		e.erase("shoots")
		e["felled_h"] = a.clock.hours
		return true
	if e.has("shoots"):
		return false
	if not e.has("felled_h"):
		e["felled_h"] = a.clock.hours   # a stump from an older save: the wait starts now
		return true
	if a.clock.hours < due_h(e):
		return false
	var top: Vector3 = (e["pos"] as Vector3) + Vector3(0, float(e.get("height", 0.4)), 0)
	var stand := Gathering.make_plant(species_for(str(e["species"])), top)
	stand["sown_h"] = due_h(e)   # it has been growing since it was due, by the season
	stand["stump"] = id
	e["shoots"] = a.entities.add(stand, false)
	return true


## The stump's line about its shoots for the target box ("" when it has none
## to say): how long until they come up, or that pine never sprouts.
static func hint(a: GameAuthority, e: Dictionary) -> String:
	if bool(e.get("burned", false)):
		return "Burned: it won't sprout again"
	if not sprouts(e):
		return "%s never sprouts again from the stump" % TreeLogic.SPECIES[e["species"]]["name"]
	if a == null or a.clock == null or not stand_of(a, e).is_empty():
		return ""
	if not e.has("felled_h"):
		return "Shoots come up from it a few seasons after felling"
	return "Shoots come up from it in about %s" % Fires.game_time(maxf(0.0, due_h(e) - a.clock.hours))
