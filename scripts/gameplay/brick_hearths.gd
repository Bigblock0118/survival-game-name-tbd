class_name BrickHearths
extends RefCounted
## Fireclay brick hearths (asked for by Block, 2026-12-18, question 633).
## Fired fireclay bricks are laid flat as paving (FIRECLAY_PAVING, like shale
## paving). A fire laid on either is a hearth (Fires.on_hearth: longer embers,
## more warmth in a room, a paved floor keeps heat in); on fireclay bricks it
## is a brick hearth too ("brick_hearth" on the fire): the bricks give the
## heat back, so its embers last longer still and pots fired on it fire
## hotter (level_add) and crack less (crack_mult). The updraft kiln of
## question 331 is built from these bricks later. Numbers in data/fire.json
## "brick_hearth".


static func cfg() -> Dictionary:
	return Fires.cfg()["brick_hearth"]


static func is_brick(s: int) -> bool:
	return s == GameData.voxel_id("FIRECLAY_PAVING")


## Shale or slate paving, or fireclay bricks: a floor a fire laid on is a hearth.
static func is_paving(s: int) -> bool:
	return s == GameData.voxel_id("SHALE_PAVING") or s == GameData.voxel_id("SLATE_PAVING") or s == GameData.voxel_id("COBBLE_PAVING") or is_brick(s)


## How many times longer a fire's embers last: brick hearth, shale hearth, or 1.
static func embers_mult(e: Dictionary) -> float:
	if bool(e.get("brick_hearth", false)):
		return float(cfg()["embers_mult"])
	if bool(e.get("hearth", false)):
		return float(Fires.cfg().get("hearth_embers_mult", 1.0))
	return 1.0


## The firing heat level on this fire (Pottery.step).
static func firing_level(e: Dictionary, level: float) -> float:
	if not bool(e.get("brick_hearth", false)):
		return level
	return minf(level + float(cfg()["level_add"]), float(Pottery.cfg().get("heat", {}).get("max_level", 1.6)))


## Crack chance multiplier for a piece fired on a brick hearth.
static func crack_mult(p: Dictionary) -> float:
	return float(cfg()["crack_mult"]) if bool(p.get("brick", false)) else 1.0
