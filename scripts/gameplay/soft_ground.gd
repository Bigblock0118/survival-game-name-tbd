class_name SoftGround
extends RefCounted
## Soft bog ground (decided by Block, 2026-12-23, question 2504 (a)): it
## slows you, tires you and refuses buildings; there is no sinking. Which
## blocks are soft and by how much is data (data/survival.json
## "soft_ground"), so the fen and bog's ground can change without code.
##
## Not built yet: the trackway of hurdles or planks that makes it walk like
## firm ground (question 3108 asks which pieces count), and whether frozen
## bog walks firm in winter.


static func cfg() -> Dictionary:
	return Survival.cfg("soft_ground")


## Is the block under these feet soft ground? Anything laid or standing on
## it (a whole block, a half step of other ground) is what the feet are on,
## so that is asked, not the bog under it.
static func is_soft_at(world: VoxelWorld, feet: Vector3) -> bool:
	var blocks: Array = cfg().get("blocks", [])
	if blocks.is_empty():
		return false
	var m := world.get_micro(floori(feet.x * 2.0), floori((feet.y - 0.05) * 2.0), floori(feet.z * 2.0))
	return m > 0 and BlockRegistry.type_name(m) in blocks


## Walking speed multiplier for the ground at a player's feet
## (GameAuthority.speed_factor).
static func walk_mult(world: VoxelWorld, feet: Vector3) -> float:
	return float(cfg().get("walk_mult", 1.0)) if is_soft_at(world, feet) else 1.0


## How hard moving over soft ground is (PlayerSurvival.move_activity), or -1
## when the player isn't moving over it. Slowed walking would otherwise read
## as standing still, so any real movement there counts as "activity".
static func activity(a: GameAuthority, pid: int, mps: float) -> float:
	var c := cfg()
	if c.is_empty() or mps <= float(c.get("move_above_mps", 0.3)):
		return -1.0
	return float(c.get("activity", 0.8)) if is_soft_at(a.world, a.players[pid]["pos"]) else -1.0


## Would placing `item` at `target` put a building on soft ground? Building
## pieces, whole blocks, dry stone and placed systems' kits are refused;
## loose material, fires, traps and things set down are not buildings.
static func placing_blocked(a: GameAuthority, item: String, target: Dictionary) -> bool:
	var blocks: Array = cfg().get("blocks", [])
	if blocks.is_empty() or target.get("kind", "") != "voxel" or not target.has("micro"):
		return false
	if not (Shapes.is_shape_item(item) or ItemDefs.places_block(item) >= 0 or Systems.is_kit(item) or DryStone.wants(item, target)):
		return false
	var n: Vector3i = target.get("normal", Vector3i(0, 1, 0))
	var g := GameAuthority.block_of(target["micro"])
	if n != Vector3i(0, 1, 0):
		g = g + n + Vector3i(0, -1, 0)   # set against a side: the ground under where it goes
	var m := a.world.get_micro(g.x * 2, g.y * 2 + 1, g.z * 2)
	if m <= 0:
		m = a.world.get_micro(g.x * 2, g.y * 2, g.z * 2)   # a half-height block
	return m > 0 and BlockRegistry.type_name(m) in blocks


# --- right click (RmbTable) ----------------------------------------------


static func rmb_blocked() -> RmbRow:
	# Block, question 2504.
	return RmbRow.make("ground.too_soft",
		func(c: RmbClick) -> bool: return SoftGround.placing_blocked(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return c.a._fail(c.pid, "The ground is too soft to build on (bog or mud)."))
