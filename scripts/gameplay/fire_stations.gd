class_name FireStations
extends RefCounted
## What stands round a fire pit or lies in it, asked in one place (Block,
## 2026-12-28, from Gemini's review). Kilns, clay ovens, bloomeries, forges and
## furnace linings are all kept on the fire itself, so whatever takes the fire
## away takes them with it, and each used to check only some of the others: a
## wooden spade on a cold pit with no ash removed a whole bloomery, and an oven
## could be built round a crucible.


## The station built round this pit, as the start of a sentence, or "".
static func standing(e: Dictionary) -> String:
	if Kiln.built(e):
		return "An updraft kiln"
	if Oven.built(e):
		return "A clay oven"
	if Bloomery.built(e):
		return "A bloomery"
	if Forge.built(e):
		return "A forge"
	return ""


## Whether anything a player put there lies in the pit: pots to fire, a pot on
## the coals, a crucible, stones, stakes, ore, or food.
static func holds_something(e: Dictionary) -> bool:
	return not (Pottery.pieces(e).is_empty() and Smelting.crucible_of(e).is_empty() and (e.get("stones", []) as Array).is_empty()
		and HeatTreating.buried(e).is_empty() and FireHardening.list(e).is_empty() and OreRoasting.pieces(e).is_empty()
		and (e.get("cook", []) as Array).is_empty()) or Boiling.has_pot(e)


## Why nothing new can be built round this pit because of what is there
## already, or "". A station asks it before its first course.
static func build_refusal(e: Dictionary) -> String:
	var there := standing(e)
	if there != "":
		return "%s stands round this pit already." % there
	if Furnace.lined(e) or holds_something(e):
		return "Clear the pit first: take out what is in it (E)."
	return ""


## Why this pit can't be filled in, or "": that would take what is there with it.
static func fill_refusal(e: Dictionary) -> String:
	var there := standing(e)
	if there != "":
		return "%s stands round this pit: take it down first (hold E)." % there
	if Furnace.lined(e):
		return "A furnace lining is set in this pit: lift it out first (E)."
	if holds_something(e):
		return "Take out what is in the pit first (E)."
	return ""
