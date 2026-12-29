class_name SeaBiomes
extends RefCounted

## Sea biomes (asked for by Kyle, 2026-12-24: "can we add dif sea biomes lie
## kelp forests in deep water"): where on the sea bed a kelp forest grows on
## a rocky reef, and where a seagrass meadow covers sheltered sand.
## Mussel beds need no zone of their own: they take the rock and gravel of
## the low-water line (`GenPlacement.SEA_WHERE` "sea_rocks").
##
## Pure maths on the seed (a smoothed value noise from `WorldGenerator.hash3`),
## so the generator's column workers and the placement code can both call it
## and agree (CLAUDE.md, worker threads: static functions and locals only).

## Rocky reefs: the bed is bare rock in patches about REEF_CELL across.
const REEF_CELL := 44.0
const REEF_FROM := 0.6      # zone value above this is reef
const REEF_OUT := [12.0, 600.0]   # metres out from the shore
const REEF_DEEP := 2.0      # no reef in water shallower than this (m, the generator's depth)

## Seagrass meadows: sand in patches about MEADOW_CELL across.
const MEADOW_CELL := 36.0
const MEADOW_FROM := 0.5
const MEADOW_OUT := [3.0, 140.0]

## Boulder reefs (asked for by Kyle, 2026-12-28: "big rocks covered in
## anemones, sponges and sea fans, with lobsters and conger eels"): bare rock
## heaped with boulders, out past the kelp shallows but still within a dive.
const BOULDER_ZONE := 90.0
const BOULDER_FROM := 0.85
const BOULDER_OUT := [130.0, 350.0]   # metres out from the shore
const BOULDER_DEEP := 3.5            # the least water over the bed they lie on
const BOULDER_CELL := 7.0            # one boulder, or none, in a cell this wide
const BOULDER_CHANCE := 0.8
const BOULDER_R := [1.8, 3.8]        # a boulder's radius
const BOULDER_H := [1.8, 6.0]        # and its height over the bed
const BOULDER_UNDER := 3.5           # its top stays this far under high water: at the lowest tide (2 m down) what grows on it is still covered


## A smooth value noise in 0..1 on a grid of `cell` metres.
static func zone(x: float, z: float, cell: float, salt: int, sd: int) -> float:
	var fx := x / cell
	var fz := z / cell
	var ix := floori(fx)
	var iz := floori(fz)
	var tx := fx - ix
	var tz := fz - iz
	tx = tx * tx * (3.0 - 2.0 * tx)
	tz = tz * tz * (3.0 - 2.0 * tz)
	var a := WorldGenerator.hash3(ix, salt, iz, sd)
	var b := WorldGenerator.hash3(ix + 1, salt, iz, sd)
	var c := WorldGenerator.hash3(ix, salt, iz + 1, sd)
	var d := WorldGenerator.hash3(ix + 1, salt, iz + 1, sd)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


## Is the sea bed at (x, z) a rocky reef? out_m: metres out from the shore,
## depth: the generator's depth of water there.
static func is_reef(x: float, z: float, out_m: float, depth: float, sd: int) -> bool:
	if out_m < float(REEF_OUT[0]) or out_m > float(REEF_OUT[1]) or depth < REEF_DEEP:
		return false
	# Ragged edges: a second, finer noise wobbles the line.
	var v := zone(x, z, REEF_CELL, 9301, sd) + 0.12 * (zone(x, z, 9.0, 9303, sd) - 0.5)
	return v > REEF_FROM


## Is (x, z) inside a seagrass meadow (on sand; the caller checks the bed)?
static func in_meadow(x: float, z: float, out_m: float, sd: int) -> bool:
	if out_m < float(MEADOW_OUT[0]) or out_m > float(MEADOW_OUT[1]):
		return false
	var v := zone(x, z, MEADOW_CELL, 9311, sd) + 0.1 * (zone(x, z, 8.0, 9313, sd) - 0.5)
	return v > MEADOW_FROM


## Is (x, z) in a boulder reef, out_m metres out from the shore? The
## generator also asks for BOULDER_DEEP of water there.
static func in_boulders(x: float, z: float, out_m: float, sd: int) -> bool:
	if out_m < float(BOULDER_OUT[0]) or out_m > float(BOULDER_OUT[1]):
		return false
	var v := zone(x, z, BOULDER_ZONE, 9321, sd) + 0.1 * (zone(x, z, 8.0, 9323, sd) - 0.5)
	return v > BOULDER_FROM


## Could a boulder reef lie within 6 m of (x, z), by its patch alone (a quick
## first look for the generator)?
static func boulders_near(x: float, z: float, sd: int) -> bool:
	return zone(x, z, BOULDER_ZONE, 9321, sd) > BOULDER_FROM - 0.25


## How far a boulder rises over the bed at (x, z), 0 between boulders;
## `depth`: the water over the bed there.
static func boulder_rise(x: float, z: float, depth: float, sd: int) -> float:
	var cx := floori(x / BOULDER_CELL)
	var cz := floori(z / BOULDER_CELL)
	var rise := 0.0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var kx := cx + dx
			var kz := cz + dz
			if WorldGenerator.hash3(kx, 9331, kz, sd) > BOULDER_CHANCE:
				continue
			var px := (kx + 0.2 + 0.6 * WorldGenerator.hash3(kx, 9332, kz, sd)) * BOULDER_CELL
			var pz := (kz + 0.2 + 0.6 * WorldGenerator.hash3(kx, 9333, kz, sd)) * BOULDER_CELL
			var size := WorldGenerator.hash3(kx, 9334, kz, sd)
			var r := lerpf(float(BOULDER_R[0]), float(BOULDER_R[1]), size)
			var q := Vector2(x - px, z - pz).length() / r
			if q < 1.0:
				rise = maxf(rise, lerpf(float(BOULDER_H[0]), float(BOULDER_H[1]), size) * sqrt(1.0 - q * q))
	return clampf(rise, 0.0, maxf(0.0, depth - BOULDER_UNDER))


## The biome a player would name at (x, z): "kelp forest", "seagrass
## meadow", "boulder reef" or "" (the field guide and the target box can use it).
static func name_at(x: float, z: float, out_m: float, depth: float, sd: int) -> String:
	if depth >= BOULDER_DEEP and in_boulders(x, z, out_m, sd):
		return "boulder reef"
	if is_reef(x, z, out_m, depth, sd):
		return "kelp forest"
	if in_meadow(x, z, out_m, sd):
		return "seagrass meadow"
	return ""
