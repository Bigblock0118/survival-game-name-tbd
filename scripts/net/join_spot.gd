class_name JoinSpot
## Where someone joining a world for the first time starts: beside the host's
## camp when there is one, else the world's start as before (Block, question
## 116701, 2026-12-28). That spot is also where they wake after dying until
## they make a camp of their own (GameAuthority.add_player). Someone coming
## back stands where they left (Arrivals.join_spot), camp or no camp.

const RINGS_M: Array[float] = [1.5, 2.0, 2.5, 3.0]   # out from the bed's middle
const AROUND := 8      # spots tried on each ring
const LEVEL_M := 1.0   # no higher or lower than this from the bed
const FIRE_M := 1.0    # this far from a fire pit


## The host's camp as a first-time joiner called `player_name` would use it,
## or {} (they are coming back, or the host has none). Reads no land.
static func camp_for(a: GameAuthority, player_name: String) -> Dictionary:
	for pid in a.away:
		if str(a.away[pid].get("name", "")) == player_name:
			return {}
	var camp = (a.players.get(1, {}) as Dictionary).get("camp")
	return camp if camp is Dictionary else {}


## The place whose land must be made before the joiner is answered (Arrivals).
static func toward(a: GameAuthority, player_name: String, spawn: Vector3) -> Vector3:
	var camp := camp_for(a, player_name)
	return Arrivals.join_spot(a, player_name, spawn) if camp.is_empty() else camp["pos"] as Vector3


## Where a new player called `player_name` starts, once that land is made: a
## clear, dry spot round the host's bed, else the bed itself, else `spawn`.
## A camp that no longer passes (HomeCamp.missing) counts as none.
static func place(a: GameAuthority, player_name: String, spawn: Vector3) -> Vector3:
	var camp := camp_for(a, player_name)
	if camp.is_empty() or not HomeCamp.missing(a.world, a.entities, camp["bed"]).is_empty():
		return spawn
	var bed: Vector3 = camp["pos"]
	var mover := VoxelMover.new(a.world, a.entities)
	for r in RINGS_M:
		for i in AROUND:
			var turn := TAU * i / AROUND
			var at := bed + Vector3(cos(turn) * r, 0.0, sin(turn) * r)
			at.y = a.world.ground_height_at(at.x, at.z, bed.y + LEVEL_M)
			if fits(a, mover, at, bed):
				return at
	return bed if fits(a, mover, bed, bed) else spawn


## True when a player can stand at `at`: about level with the bed, out of the
## water and the fire, with room for their whole body.
static func fits(a: GameAuthority, mover: VoxelMover, at: Vector3, bed: Vector3) -> bool:
	if absf(at.y - bed.y) > LEVEL_M:
		return false
	var cell := Vector3i(floori(at.x * 2.0), floori((at.y + 0.05) * 2.0), floori(at.z * 2.0))
	if a.world.get_micro(cell.x, cell.y, cell.z) == VoxelDefs.WATER \
			or a.world.get_micro(cell.x, cell.y + 1, cell.z) == VoxelDefs.WATER:
		return false
	if not a.entities.within_xz(at, FIRE_M, ["fire"]).is_empty():
		return false
	return not mover.collides(at)
