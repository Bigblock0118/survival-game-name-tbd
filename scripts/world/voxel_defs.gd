class_name VoxelDefs
extends RefCounted
## Shared constants for the dual-resolution voxel world.
## A block is 1 m. A block can be "subdivided" into 2x2x2 cells of 0.5 m
## (8 per block, 4 per face). Materials are byte ids. SUBDIV marks a block
## whose cells live in ChunkData.micro.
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

# --- material ids -----------------------------------------------------------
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
const MATERIAL_COUNT := 20
const SUBDIV := 255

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

const NAMES := ["Air", "Bedrock", "Granite", "Limestone", "Chert", "Dirt", "Grass", "Sand", "Gravel", "Clay", "Water",
	"Loose dirt", "Loose sand", "Loose gravel", "Loose clay", "Granite rubble", "Limestone rubble", "Chert rubble",
	"Cut sod", "Cut dirt"]

const HARVEST_CLASS := [CLASS_NONE, CLASS_UNBREAKABLE, CLASS_STONE, CLASS_STONE, CLASS_STONE,
	CLASS_SOIL, CLASS_SOIL, CLASS_LOOSE, CLASS_LOOSE, CLASS_SOIL, CLASS_NONE,
	CLASS_LOOSE, CLASS_LOOSE, CLASS_LOOSE, CLASS_LOOSE, CLASS_LOOSE, CLASS_LOOSE, CLASS_LOOSE,
	CLASS_SOIL, CLASS_SOIL]

## What a SOIL or STONE cell turns into when its work is done (0 = n/a).
const BREAKS_TO := [0, 0, 15, 16, 17, 11, 11, 0, 0, 14, 0,
	0, 0, 0, 0, 0, 0, 0,
	11, 11]

## Work per cell, used against the tool's damage per swing. For SOIL/STONE it
## is the work to loosen/break the cell; for LOOSE it is the work to collect it.
const TOUGHNESS := [1.0, 1.0, 6.0, 4.0, 5.0, 1.0, 1.2, 1.0, 1.5, 1.3, 1.0,
	1.0, 1.0, 1.5, 1.5, 1.0, 1.0, 1.0,
	1.0, 0.9]

## Item produced by collecting one LOOSE cell.
const CELL_YIELD := ["", "", "", "", "", "", "", "sand", "gravel", "", "",
	"dirt", "sand", "gravel", "clay", "granite_rubble", "limestone_rubble", "chert",
	"", ""]

## 1 = opaque solid (occludes faces, blocks movement). Water and air are not solid.
const SOLID := [0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0,
	1, 1, 1, 1, 1, 1, 1,
	1, 1]

## 1 = granular: falls when unsupported and slumps off steep edges once
## disturbed. Natural sand and gravel are granular; compact dirt, clay, sod
## and rock hold their shape.
const FALLS := [0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0,
	1, 1, 1, 1, 1, 1, 1,
	0, 0]

## Angle of repose, as the drop (in 0.5 m cells) beside a granular cell that
## makes it slide off: 1 = it cannot sit on a 2-cell (1 m) step, so piles keep
## to about 45 degrees. Loose clay is cohesive and holds a 1 m step.
const REPOSE := [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 2, 1, 1, 1,
	1, 1]

## Faces other than the top use this material's colour (grass shows dirt sides).
const SIDE_AS := [0, 1, 2, 3, 4, 5, 5, 7, 8, 9, 10,
	11, 12, 13, 14, 15, 16, 17,
	19, 19]

const COLORS := [
	Color(0, 0, 0, 0),            # air
	Color(0.20, 0.20, 0.22),      # bedrock
	Color(0.58, 0.55, 0.54),      # granite (pinkish grey)
	Color(0.74, 0.72, 0.64),      # limestone (pale buff)
	Color(0.30, 0.29, 0.33),      # chert (dark nodules)
	Color(0.40, 0.29, 0.19),      # dirt
	Color(0.44, 0.50, 0.27),      # grass (early-spring, yellowish green)
	Color(0.80, 0.72, 0.52),      # sand
	Color(0.50, 0.48, 0.45),      # gravel
	Color(0.63, 0.45, 0.36),      # clay
	Color(0.22, 0.40, 0.50, 0.72),# water
	Color(0.47, 0.35, 0.24),      # loose dirt (lighter, crumbly)
	Color(0.84, 0.77, 0.58),      # loose sand
	Color(0.56, 0.54, 0.50),      # loose gravel
	Color(0.68, 0.50, 0.40),      # loose clay
	Color(0.66, 0.63, 0.61),      # granite rubble
	Color(0.80, 0.78, 0.71),      # limestone rubble
	Color(0.40, 0.39, 0.43),      # chert rubble
	Color(0.40, 0.46, 0.25),      # cut sod (top)
	Color(0.44, 0.33, 0.22),      # cut dirt
]


static func is_solid(m: int) -> bool:
	return m != SUBDIV and m < MATERIAL_COUNT and SOLID[m] == 1


static func is_loose(m: int) -> bool:
	return m >= 0 and m < MATERIAL_COUNT and HARVEST_CLASS[m] == CLASS_LOOSE


static func material_name(m: int) -> String:
	return NAMES[m] if m >= 0 and m < MATERIAL_COUNT else "?"


static func block_index(x: int, y: int, z: int) -> int:
	return x + z * CHUNK + y * CHUNK * CHUNK


static func cell_index(x: int, y: int, z: int) -> int:
	return x + z * MICRO + y * MICRO * MICRO


static func cell_coords(ci: int) -> Vector3i:
	return Vector3i(ci & MICRO_MASK, ci >> 2, (ci >> 1) & MICRO_MASK)


## Cells used when a full block is first subdivided. Grass and cut sod keep
## their green top layer; underneath is dirt.
static func make_cells(m: int) -> PackedByteArray:
	var cells := PackedByteArray()
	cells.resize(MICRO_CELLS)
	if m == GRASS:
		cells.fill(DIRT)
		for i in range(4, 8):
			cells[i] = GRASS
	elif m == CUT_SOD:
		cells.fill(CUT_DIRT)
		for i in range(4, 8):
			cells[i] = CUT_SOD
	else:
		cells.fill(m)
	return cells
