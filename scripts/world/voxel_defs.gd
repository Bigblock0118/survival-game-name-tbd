class_name VoxelDefs
extends RefCounted
## Shared constants for the dual-resolution voxel world.
## A block is 1 m. A block can be "subdivided" into 2x2x2 cells of 0.5 m
## (8 per block, 4 per face). Materials are 16-bit block states from
## data/blocks.json (BlockRegistry). Chunks store them as 1-byte indices into
## a per-chunk palette; SUBDIV (255) marks a block whose cells live in
## ChunkData.micro.
##
## Harvested material is never the parent material: loosening natural dirt
## gives loose dirt, breaking stone gives rubble. Placing it back creates the loose /
## rubble / cut variant. Getting a "proper" block back needs crafting (later).

const MICRO := 2                 # cells per block edge
const MICRO_SHIFT := 1           # block = cell >> MICRO_SHIFT
const MICRO_MASK := 1            # local cell = cell & MICRO_MASK
const MICRO_SIZE := 0.5          # metres
const MICRO_CELLS := 8           # 2*2*2
const CELLS_PER_M := 2.0
const CHUNK := 16                # blocks per chunk edge
const CHUNK_VOLUME := 4096       # 16*16*16
const CHUNK_PAD := 18            # padded edge used by the mesher

# --- state ids of today's blocks (order kept in data/blocks.json) -------------
const AIR := 0
const BEDROCK := 1
const GRANITE := 2
const LIMESTONE := 3
const CHERT := 4
const DIRT := 5
const GRASS := 6
const SAND := 7
const GRAVEL := 8
const CLAY := 9
const WATER := 10
# harvested / placed variants
const LOOSE_DIRT := 11
const LOOSE_SAND := 12
const LOOSE_GRAVEL := 13
const LOOSE_CLAY := 14
const GRANITE_RUBBLE := 15
const LIMESTONE_RUBBLE := 16
const CHERT_RUBBLE := 17
const CUT_SOD := 18
const CUT_DIRT := 19
const SUBDIV := 255
## data/blocks.json names of the states above, in order (checked by GameData).
const BUILTIN := ["air", "bedrock", "granite", "limestone", "chert", "dirt", "grass", "sand", "gravel", "clay", "water",
	"loose_dirt", "loose_sand", "loose_gravel", "loose_clay", "granite_rubble", "limestone_rubble", "chert_rubble",
	"cut_sod", "cut_dirt"]

# --- harvest classes --------------------------------------------------------
## Digging is two stages. Compact ground (SOIL) is loosened in place and stone
## is broken into rubble in place; neither gives an item. Only LOOSE material
## (loosened soil, rubble, natural sand and gravel) is collected, by hand or
## with a spade.
const CLASS_NONE := 0
const CLASS_SOIL := 1          # compact: loosen first (digging stick, spade, hands)
const CLASS_STONE := 2         # break into rubble first (hammerstone)
const CLASS_UNBREAKABLE := 3
const CLASS_LOOSE := 4         # collect directly (hands, spade)

## Block properties come from data/blocks.json through BlockRegistry (state
## tables indexed by state id). The constants above are the state ids of
## today's blocks; GameData checks that blocks.json keeps them in this order.
## Hot loops should fetch a table once (solid_table() and friends) instead of
## calling these per lookup.

static func _t() -> Dictionary:
	return BlockRegistry.tables()


static func state_count() -> int:
	return int(_t()["count"])


static func solid_table() -> PackedByteArray:
	return _t()["solid"]


static func color_table() -> PackedColorArray:
	return _t()["colors"]


static func side_as_table() -> PackedInt32Array:
	return _t()["side_as"]


static func solid(m: int) -> bool:
	return m != SUBDIV and m >= 0 and m < state_count() and (_t()["solid"] as PackedByteArray)[m] == 1


static func is_solid(m: int) -> bool:
	return solid(m)


static func harvest_class(m: int) -> int:
	return (_t()["harvest"] as PackedByteArray)[m] if m >= 0 and m < state_count() else CLASS_NONE


static func is_loose(m: int) -> bool:
	return harvest_class(m) == CLASS_LOOSE


## What a SOIL or STONE cell turns into when its work is done (0 = n/a).
static func breaks_to(m: int) -> int:
	return (_t()["breaks_to"] as PackedInt32Array)[m] if m >= 0 and m < state_count() else 0


## Work per cell, used against the tool's damage per swing. For SOIL/STONE it
## is the work to loosen/break the cell; for LOOSE it is the work to collect it.
static func toughness(m: int) -> float:
	return (_t()["toughness"] as PackedFloat32Array)[m] if m >= 0 and m < state_count() else 1.0


## Item produced by collecting one LOOSE cell ("" = none).
static func cell_yield(m: int) -> String:
	return (_t()["yields"] as PackedStringArray)[m] if m >= 0 and m < state_count() else ""


## Granular: falls when unsupported and slumps off steep edges once disturbed.
static func falls(m: int) -> bool:
	return m >= 0 and m < state_count() and (_t()["falls"] as PackedByteArray)[m] == 1


## Angle of repose, as the drop (in 0.5 m cells) beside a granular cell that
## makes it slide off.
static func repose(m: int) -> int:
	return (_t()["repose"] as PackedByteArray)[m] if m >= 0 and m < state_count() else 1


static func color(m: int) -> Color:
	return (_t()["colors"] as PackedColorArray)[m] if m >= 0 and m < state_count() else Color(1, 0, 1)


## True when block state m is a shape (post, bedding...): not a full cube,
## never solid, placed and taken down as a whole 1 m block.
static func is_shape(m: int) -> bool:
	return m >= 0 and m < state_count() and (_t()["shape"] as PackedInt32Array)[m] > 0


## Item a shape comes back as ("" for other blocks).
static func drops(m: int) -> String:
	return (_t()["drops"] as PackedStringArray)[m] if m >= 0 and m < state_count() else ""


## A shape that holds up a shape placed on it (a post).
## A shape held up by the solid block above it (a stalactite), not below.
static func hangs(m: int) -> bool:
	return m >= 0 and m < state_count() and (_t()["hangs"] as PackedByteArray)[m] == 1


static func carries(m: int) -> bool:
	return m >= 0 and m < state_count() and (_t()["carries"] as PackedByteArray)[m] == 1


## A carrying shape that holds only light things (a pole upright, Block, question 1143):
## walls and light roofs, not hewn beams or sod roofs.
static func light_only(m: int) -> bool:
	return m >= 0 and m < state_count() and (_t()["light_only"] as PackedByteArray)[m] == 1


## Does state m stop air and heat at its block (room checks)? Full solid
## blocks do; shapes do when their type seals and they are not open.
static func seals(m: int) -> bool:
	return m >= 0 and m < state_count() and (_t()["seals"] as PackedByteArray)[m] == 1


## Does state m keep rain off what is under it?
static func covers(m: int) -> bool:
	return m >= 0 and m < state_count() and (_t()["covers"] as PackedByteArray)[m] == 1


## How well state m keeps heat in when it walls or roofs a room (0-1),
## before the quality and condition of what it was built from.
static func insulation(m: int) -> float:
	return (_t()["insulation"] as PackedFloat32Array)[m] if m >= 0 and m < state_count() else 0.0


## The boxes of shape state m, as AABBs inside a block at the origin.
static func shape_boxes(m: int) -> Array[AABB]:
	var out: Array[AABB] = []
	if not is_shape(m):
		return out
	var t := _t()
	var bx: PackedFloat32Array = t["boxes"]
	var f: int = (t["box_first"] as PackedInt32Array)[m]
	for k in (t["box_count"] as PackedInt32Array)[m]:
		var i := (f + k) * 6
		out.append(AABB(Vector3(bx[i], bx[i + 1], bx[i + 2]), Vector3(bx[i + 3] - bx[i], bx[i + 4] - bx[i + 1], bx[i + 5] - bx[i + 2])))
	return out


static func material_name(m: int) -> String:
	return (_t()["labels"] as PackedStringArray)[m] if m >= 0 and m < state_count() else "?"


static func block_index(x: int, y: int, z: int) -> int:
	return x + z * CHUNK + y * CHUNK * CHUNK


static func cell_index(x: int, y: int, z: int) -> int:
	return x + z * MICRO + y * MICRO * MICRO


static func cell_coords(ci: int) -> Vector3i:
	return Vector3i(ci & MICRO_MASK, ci >> 2, (ci >> 1) & MICRO_MASK)


## Cells (block states) used when a full block is first subdivided. Grass
## and cut sod keep their green top layer; underneath is dirt (blocks.json
## "subdivides").
static func make_cells(m: int) -> PackedInt32Array:
	var cells: PackedInt32Array = (_t()["cells"] as PackedInt32Array).slice(m * 8, m * 8 + 8)
	return cells
