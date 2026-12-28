class_name TimberHouse
extends RefCounted
## A timber house, the copper age's building landmark (Block, 2026-12-28:
## "pegged frames, plank floors and hinged doors, cut with copper tools";
## docs/design/timber-house.md). No blueprint: any closed room with enough
## framed wall round it, a plank floor under it and a door hung on metal strap
## hinges is one, whatever its shape or size. Read only; numbers in
## data/survival.json "shelter" "timber_house".

const WALLS := ["framed_wall", "framed_braced_wall", "framed_plank_wall"]
const FLOORS := ["plank_floor", "plank_block"]
const HINGED := "metal_hung"   # set on a plank door hung on strap hinges (data/recipes.json)
const SIDES := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


static func cfg() -> Dictionary:
	return GameData.survival_cfg("shelter")["timber_house"]


static func is_frame(world: VoxelWorld, b: Vector3i) -> bool:
	return WALLS.has(BlockRegistry.type_name(world.get_block(b.x, b.y, b.z)))


static func _is_floor(world: VoxelWorld, b: Vector3i) -> bool:
	return FLOORS.has(BlockRegistry.type_name(world.get_block(b.x, b.y, b.z)))


## What a closed room has of a timber house: {"frames": framed wall blocks
## round it, "floor": the share of its floor that is planked, "door": a door
## on metal hinges, "done"}. `interior` is the room's cells and `doors` its
## doorways' base blocks (Shelters.room_at).
static func check(world: VoxelWorld, interior: Dictionary, doors: Array) -> Dictionary:
	var frames := {}
	var lowest := {}   # column -> the lowest room cell in it
	for p: Vector3i in interior:
		var col := Vector2i(p.x, p.z)
		lowest[col] = mini(p.y, int(lowest.get(col, p.y)))
		for d: Vector3i in SIDES:
			var n := p + d
			if not interior.has(n) and is_frame(world, n):
				frames[n] = true
	var planked := 0
	for col: Vector2i in lowest:
		var b := Vector3i(col.x, lowest[col], col.y)
		# A floor slab lies in the room's own cell, a plank block under it.
		if _is_floor(world, b) or _is_floor(world, b + Vector3i.DOWN):
			planked += 1
	var hung := false
	for base: Vector3i in doors:
		if _hung(world, base):
			hung = true
			break
	var share := float(planked) / float(maxi(1, lowest.size()))
	var c := cfg()
	return {"frames": frames.size(), "floor": share, "door": hung,
		"done": frames.size() >= int(c["frames_min"]) and share >= float(c["floor_share"]) and hung}


## Is either leaf of the doorway at `base` hung on metal hinges?
static func _hung(world: VoxelWorld, base: Vector3i) -> bool:
	var s := world.get_block(base.x, base.y, base.z)
	for b: Vector3i in [base, Doors.pair_of(world, base, s)]:
		var d := world.get_block_data(b, Shapes.DATA_KEY)
		if not d.is_empty() and typeof(d[0]) == TYPE_DICTIONARY and bool((d[0] as Dictionary).get(HINGED, false)):
			return true
	return false


## The Surroundings lines for a room that has some framed wall but isn't a
## timber house yet: what it still needs.
static func missing(found: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if bool(found.get("done", false)) or int(found.get("frames", 0)) < 1:
		return out
	var c := cfg()
	var needs := PackedStringArray()
	if int(found["frames"]) < int(c["frames_min"]):
		needs.append("%d framed wall blocks (now %d)" % [int(c["frames_min"]), int(found["frames"])])
	if float(found["floor"]) < float(c["floor_share"]):
		needs.append("a plank floor under %d%% of it (now %d%%)" % [roundi(float(c["floor_share"]) * 100.0), floori(float(found["floor"]) * 100.0)])
	if not bool(found["door"]):
		needs.append("a plank door hung on strap hinges")
	out.append("Timber house: needs " + ", ".join(needs))
	return out
