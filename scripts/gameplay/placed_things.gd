class_name PlacedThings
extends RefCounted
## One list of what counts as "something there already" when a thing is set
## down (Block, question 1651, 2026-12-21: one shared list). Each placed
## system used to list its own neighbours that block it, so what could stand
## next to what was uneven: a mill was blocked by a beehive or a sluice, a
## mortar by neither; a juice press by a mill, a mill not by a press.
##
## Now every set-down asks `taken(a, pos, r)` with the same list: the core
## placed things below and every registered system's type (`Systems`), unless
## its hooks say `"spot": false` (rope ladders, bridges and hoists hang from
## edges, posts and beams and take no spot on the ground). Each caller keeps
## its own radius, which goes with the size of what it sets down.
##
## (Named `is_free`, not `free`: that is Object.free.)
##
## Not here, on purpose: a woodpile or a fire laid by another one adds to it
## (checked before this), a workpiece is set on things to work them (a loom,
## a slab) and keeps its own gap, and a trap goes on a log, in water or over
## a pit by its own rules.

## The placed things no system has registered yet (question 1650: each moves
## into the registry when a branch next changes it).
const CORE := ["fire", "workpiece", "woodpile", "vessel", "rack", "mortar", "storage", "trap", "beehive", Lights.PLACED]
const META := "placed_things_types"


## Every placed type that takes a spot: the core ones, then the registered.
static func types() -> Array:
	if Engine.has_meta(META):
		return Engine.get_meta(META)
	var out: Array = CORE.duplicate()
	for t in Systems.types():
		if bool(Systems.of(t).get("spot", true)) and not t in out:
			out.append(t)
	Engine.set_meta(META, out)
	return out


## The first placed thing within `r` of `pos` (by the list's order, then id),
## leaving out the entity `skip` (a hide a threshing floor is spread on), or {}.
static func taken(a: GameAuthority, pos: Vector3, r: float, skip := -1) -> Dictionary:
	for t in types():
		for e in a.entities.near(pos, r, t):
			if int(e["id"]) != skip:
				return e
	return {}


## True when nothing placed stands within `r` of `pos`.
static func is_free(a: GameAuthority, pos: Vector3, r: float, skip := -1) -> bool:
	return taken(a, pos, r, skip).is_empty()
