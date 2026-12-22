class_name HomeCamp
## A camp you make yourself becomes where you wake after dying (asked for by
## Block, 2026-12-20: "a certain level of camp based on what you've built, a
## little more than just a firepit"). Block chose the needs on a card: a fire
## pit, a bedding piece and a roof over the bed, all close together.
##
## Hold E on the bedding makes camp there (`GameAuthority.request_make_camp`).
## Each player has one camp at a time (`players[pid]["camp"]`, saved with the
## player and sent to co-op clients like the rest of the player): making a new
## one replaces the old. At death the camp is checked again: if its bed, fire
## pit or roof is gone you wake at the world's start instead, and are told why.
## Abandoned camps in the world pass the same check, so you can claim one.
## Numbers in data/survival.json "respawn" (camp_*).


static func _cfg() -> Dictionary:
	return Survival.cfg("respawn")


## Metres across the ground from the bed that the fire pit may be.
static func radius_m() -> float:
	return float(_cfg().get("camp_radius_m", 6.0))


## What the camp at bedding block `b` still needs: an empty list when it is a
## camp. Each entry is a short line for the player ("a fire pit within 6 m").
## Runs on co-op clients too (the crosshair box), from what they can see.
static func missing(world: VoxelWorld, em: EntityManager, b: Vector3i) -> Array[String]:
	var out: Array[String] = []
	if not Shapes.is_bedding(world.get_block(b.x, b.y, b.z)):
		out.append("bedding to sleep on")
		return out
	if not has_fire_pit(world, em, b):
		out.append("a fire pit within %s" % Units.length(radius_m(), 0))
	if not has_cover(world, b):
		out.append("a roof over the bed")
	return out


## Any fire pit (laid, burning or gone out) near the bed counts: a camp is
## where you keep a fire, not only while it burns.
static func has_fire_pit(world: VoxelWorld, em: EntityManager, b: Vector3i) -> bool:
	var at := Shapes.lie_point(world, b)
	var up := float(_cfg().get("camp_fire_up_m", 3.0))
	for f in em.within_xz(at, radius_m(), ["fire"]):
		if absf((f["pos"] as Vector3).y - at.y) <= up:
			return true
	return false


## Something that covers (a roof, rafters, a lean-to, rock overhead) within
## camp_roof_m blocks above the bed, on either end of a bed-sized piece.
static func has_cover(world: VoxelWorld, b: Vector3i) -> bool:
	var up := int(_cfg().get("camp_roof_m", 3))
	if Shelters.roofed(world, b, up):
		return true
	var o := Shapes.partner_block(world, b, world.get_block(b.x, b.y, b.z))
	return o != b and Shelters.roofed(world, o, up)


## Hold E on bedding block `b`: make camp there for player pid.
static func make(a: GameAuthority, pid: int, b: Vector3i) -> Dictionary:
	if not a.players.has(pid):
		return a._fail(pid, "")
	if not Shapes.is_bedding(a.world.get_block(b.x, b.y, b.z)):
		return a._fail(pid, "Make camp on a bed: leaf litter, a mat or a bedroll.")
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.1, 0.5)):
		return a._fail(pid, "Too far away.")
	var need := missing(a.world, a.entities, b)
	if not need.is_empty():
		return a._fail(pid, "Not a camp yet: it needs %s." % _join(need))
	var p: Dictionary = a.players[pid]
	var old = p.get("camp")
	var camp := {"bed": b, "pos": Shapes.lie_point(a.world, b)}
	if a.clock != null:
		camp["made_h"] = a.clock.hours
	p["camp"] = camp
	# The map in the map slot marks the camp (asked for by Block, 2026-12-22).
	if Maps.mark_auto(a, pid, "camp", Vector3(b) + Vector3(0.5, 0.0, 0.5)):
		a.inventory_changed.emit(pid)
	if old is Dictionary and (old as Dictionary).get("bed") == b:
		a.feedback.emit(pid, "This is already your camp.")
	elif old is Dictionary:
		a.feedback.emit(pid, "You make camp here. This is where you'll wake now, not at your old camp.")
	else:
		a.feedback.emit(pid, "You make camp here. If you die, you'll wake on this bed.")
	return {"ok": true, "action": "make_camp", "bed": b}


## Where player pid wakes after dying: their camp's bed while it is still a
## camp, else their spawn point. A camp that no longer passes is forgotten,
## and `lost` in the result says why. {"pos", "camp": bool, "lost": String}
static func respawn_at(a: GameAuthority, pid: int) -> Dictionary:
	var p: Dictionary = a.players[pid]
	var spawn: Vector3 = p.get("spawn", p["pos"])
	var camp = p.get("camp")
	if not camp is Dictionary:
		return {"pos": spawn, "camp": false, "lost": ""}
	var b: Vector3i = (camp as Dictionary)["bed"]
	var need := missing(a.world, a.entities, b)
	if need.is_empty():
		var lie := Shapes.lie_point(a.world, b)
		if not VoxelDefs.solid(a.world.get_block(floori(lie.x), floori(lie.y) + 1, floori(lie.z))):
			return {"pos": lie, "camp": true, "lost": ""}
		need.append("room to lie on the bed")
	p.erase("camp")
	return {"pos": spawn, "camp": false, "lost": "Your camp is gone: it no longer has %s." % _join(need)}


## True when a player who wakes at `pos` wakes on their `camp` (the player's
## "camp" value, or null): for the death screen.
static func woke_at(camp, pos: Vector3) -> bool:
	return camp is Dictionary and ((camp as Dictionary)["pos"] as Vector3).distance_to(pos) < 0.5


## The Surroundings panel's camp line for player pid.
static func status_text(a: GameAuthority, pid: int) -> String:
	var camp = a.players.get(pid, {}).get("camp")
	if not camp is Dictionary:
		return "Camp: none. Hold E on a bed with a fire pit near and a roof over it to make camp."
	var b: Vector3i = (camp as Dictionary)["bed"]
	var at: Vector3 = (camp as Dictionary)["pos"]
	var here: Vector3 = a.players[pid]["pos"]
	var where := "%s away" % Units.length(Vector2(at.x - here.x, at.z - here.z).length(), 0)
	var need := missing(a.world, a.entities, b)
	if need.is_empty():
		return "Camp: %s. You wake there if you die." % where
	return "Camp: %s, but it needs %s, or you'll wake at the start." % [where, _join(need)]


## The crosshair box's hold-E line on bedding block `b`: [text, can do].
static func hint(world: VoxelWorld, em: EntityManager, b: Vector3i, camp) -> Array:
	if camp is Dictionary and (camp as Dictionary).get("bed") == b:
		return ["Your camp", false]
	var need := missing(world, em, b)
	if need.is_empty():
		return ["Make camp here (you wake here if you die)", true]
	return ["Make camp: needs %s" % _join(need), false]


static func _join(parts: Array[String]) -> String:
	if parts.size() <= 1:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " and " + parts[-1]
