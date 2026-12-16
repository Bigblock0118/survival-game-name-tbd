class_name Shelters

## Structure status where a player stands (Block's shelter classes, Q51).
## FIRST DRAFT, display only: a quick scan of the blocks around the player
## for a roof and walls, so the HUD and the inventory's Surroundings panel
## can show a class and what the next tier needs. The real room evaluation
## (flood fill of a sealed room, doors and shutters, size and ceiling
## limits, insulation from material quality and condition, warmth) comes
## with M5 building; it should replace `evaluate` and keep its result keys.
## Nothing here changes warmth or wetness yet.

## Block's classes, lowest first (Q51).
const CLASSES := ["none", "covered", "partial", "shelter", "solid_shelter"]
const NAMES := {
	"none": "Open air",
	"covered": "Covered",
	"partial": "Partial shelter",
	"shelter": "Shelter",
	"solid_shelter": "Solid shelter",
}
const EFFECTS := {
	"none": "no protection",
	"covered": "keeps rain off",
	"partial": "keeps rain and some wind off",
	"shelter": "full weather protection, holds warmth",
	"solid_shelter": "stronger warmth buffering over a wider range",
}
## Block's limits (Q51), in blocks (1 m).
const SCAN_M := 12          # how far the scan looks for roof and walls (max ceiling)
const ROOM_MAX_M := 24      # largest sealed room
const HEAT_EASY_M := 8      # rooms up to this heat normally from one fire
const OPENINGS_MAX := 3     # 4+ unsealed openings drop out of Shelter
const CELLAR_DEPTH_M := 5   # below average ground within CELLAR_RADIUS_M
const CELLAR_RADIUS_M := 32
const CELLAR_DOORS_MAX := 3
const SMOKEHOUSE_MIN_M := 4
const SMOKEHOUSE_MAX_M := 12
const SMOKEHOUSE_CEILING_M := 8
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## {"class", "name", "effect", "roof_m" (-1 = none), "walls" (0-4),
##  "next": [String], "cellar": String, "smokehouse": String, "draft": true}
## pos: the player's feet. with_cellar: also measure the depth below the
## ground around (a few dozen column reads; the panel asks, the HUD doesn't).
static func evaluate(world: VoxelWorld, pos: Vector3, with_cellar := false) -> Dictionary:
	var bx := floori(pos.x)
	var bz := floori(pos.z)
	var feet := floori(pos.y + 0.05)
	var head := feet + 1
	var roof := -1
	for dy in range(1, SCAN_M + 1):
		if _solid(world, bx, head + dy, bz):
			roof = dy + 1
			break
	var walls := 0
	for d in DIRS:
		for r in range(1, SCAN_M + 1):
			var x: int = bx + int(d.x) * r
			var z: int = bz + int(d.y) * r
			if _solid(world, x, feet, z) or _solid(world, x, head, z):
				walls += 1
				break
	var cls := "none"
	if roof > 0:
		cls = "partial" if walls >= 3 else "covered"
	var out := {"class": cls, "name": NAMES[cls], "effect": EFFECTS[cls], "roof_m": roof, "walls": walls,
		"next": next_tier(cls, walls), "draft": true}
	if with_cellar:
		out["cellar"] = cellar_text(world, bx, feet, bz)
	out["smokehouse"] = smokehouse_text()
	return out


## What the next class up needs, as short lines.
static func next_tier(cls: String, walls: int) -> Array[String]:
	var out: Array[String] = []
	match cls:
		"none":
			out.append("Covered: a roof overhead, no more than %d m up" % SCAN_M)
		"covered":
			out.append("Partial shelter: walls on at least 3 sides (now %d)" % walls)
		"partial":
			out.append("Shelter: roof and all 4 walls, every doorway closed by a door and every window by a shutter (%d+ open gaps lose it)" % (OPENINGS_MAX + 1))
			out.append("Room at most %d x %d, ceiling at most %d m; up to %d x %d heats normally from one fire" % [ROOM_MAX_M, ROOM_MAX_M, SCAN_M, HEAT_EASY_M, HEAT_EASY_M])
			out.append("Sealed rooms, doors and shutters are worked out with M5 building")
		"shelter":
			out.append("Solid shelter: build it from better materials in good condition")
	return out


## Cellar requirements with the depth measured here.
static func cellar_text(world: VoxelWorld, bx: int, feet: int, bz: int) -> String:
	var depth := ground_avg(world, bx, bz) - float(feet)
	return "Cellar: %s below the ground around (needs %s), fully sealed, no windows, at most %d doors" % [
		Units.length(maxf(depth, 0.0)), Units.length(CELLAR_DEPTH_M), CELLAR_DOORS_MAX]


static func smokehouse_text() -> String:
	return "Smokehouse: room %d x %d to %d x %d, ceiling at most %s, a 3 x 3 x 4 firebox joined by a 1-block opening, a chimney on the far side; beams and cordage to hang food" % [
		SMOKEHOUSE_MIN_M, SMOKEHOUSE_MIN_M, SMOKEHOUSE_MAX_M, SMOKEHOUSE_MAX_M, Units.length(SMOKEHOUSE_CEILING_M)]


## Average surface height (top solid block + 1) on a coarse grid within
## CELLAR_RADIUS_M of a column.
static func ground_avg(world: VoxelWorld, bx: int, bz: int) -> float:
	var sum := 0.0
	var n := 0
	var step := 8
	for dz in range(-CELLAR_RADIUS_M, CELLAR_RADIUS_M + 1, step):
		for dx in range(-CELLAR_RADIUS_M, CELLAR_RADIUS_M + 1, step):
			if dx * dx + dz * dz > CELLAR_RADIUS_M * CELLAR_RADIUS_M:
				continue
			var x := bx + dx
			var z := bz + dz
			if not world.in_bounds_block(x, 0, z):
				continue
			sum += float(world.surface_block_y(x, z) + 1)
			n += 1
	return sum / float(n) if n > 0 else 0.0


static func _solid(world: VoxelWorld, x: int, y: int, z: int) -> bool:
	if not world.in_bounds_block(x, y, z):
		return false
	var m := world.get_block(x, y, z)
	if m != VoxelDefs.SUBDIV:
		return VoxelDefs.solid(m)
	# A block built from cells counts when at least half of it is solid.
	var n := 0
	for c in world.get_cells(x, y, z):
		if VoxelDefs.solid(c):
			n += 1
	return n >= 4
