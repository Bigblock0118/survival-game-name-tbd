class_name LayerMoveModels
extends RefCounted
## Sheets worked in layers (HideMoveModels asks here; last small crafts, plan
## approved by Block, 2026-12-29): a quilted coat, plates laced on in rows,
## bark sheets sewn on tier by tier, a paunch scraped clean, bark pressed
## flat. Looks only.

## Looks whose spots cover the whole face, in rows back and forth.
const FACE := ["clean", "flatten", "tiers", "quilt", "lace_plates"]
## Looks that cut a shape out of their sheet; "cut_plates" out of its own.
const CUT := ["cut_plates"]
const LOOKS := FACE + CUT
const THREAD := Color8(236, 224, 196)
const PLATE_W := 3
const PLATE_H := 3
const TIER := 3            # squares from one tier's lower edge to the next


## A sheet laid out larger than the stock's own model (a small roll of bark, a
## folded paunch), in its colours.
static func sheet(item: String) -> Dictionary:
	var pal: Array = SoftMoveModels.palette(item).duplicate()
	pal.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	var mid := (pal[pal.size() / 2] as Color).get_luminance()
	pal = pal.filter(func(c: Color) -> bool: return absf(c.get_luminance() - mid) < 0.22)   # a pale throat isn't the fur's colour
	var cells := {}
	for x in range(-13, 13):
		for z in range(-11, 11):
			cells[Vector2i(x, z)] = SoftMoveModels.tone(pal, floori(x / 3.0), z)
	return {"v": 0.04, "cells": cells}


## A square still to be worked: a paunch's slime, bark that curls up at its
## ends. `ext` is half the pattern's size in squares.
static func before(sq: Array, look: String, c: Vector2i, h: float, ext: Vector2) -> void:
	var r := absi(hash(c))
	match look:
		"clean":
			sq[0] = HideMoveModels.FAT if r % 4 == 0 else (sq[0] as Color).lerp(HideMoveModels.FLESH, 0.55).darkened(0.08 * (r % 3))
			sq[1] = h * (1.3 if r % 4 == 0 else 1.0)
		"flatten":
			var u := absf(c.x + 0.5) / maxf(1.0, ext.x)
			sq[1] = h + 0.07 * u * u * u


## What one done place does to a square.
static func after(shown: Dictionary, look: String, c: Vector2i, used: Color, h: float, slack: bool) -> void:
	var r := absi(hash(c))
	match look:
		"quilt":   # rows of stitches, the stuffing standing up between them
			if posmod(c.y, 3) == 0:
				shown[c] = [THREAD if c.x % 2 == 0 else (shown[c][0] as Color).darkened(0.3), h * (1.5 if slack else 0.8), Vector2.ZERO]
			else:
				shown[c][1] = h * 1.7
		"lace_plates":
			var row := floori(c.y / float(PLATE_H))
			var x := posmod(c.x + (row % 2) * 2, PLATE_W + 1)
			var z := posmod(c.y, PLATE_H)
			var y := h * (1.25 + 0.3 * z) + (0.014 if slack and z == PLATE_H - 1 else 0.0)
			if x == PLATE_W:
				shown[c] = [Color8(92, 66, 44), h * 1.05, Vector2.ZERO]
			elif z == 0 and x == 1:
				shown[c] = [used, y + 0.006, Vector2.ZERO]
			else:
				shown[c] = [Color8(214, 178, 122).darkened(0.07 * (absi(hash(Vector2i(floori((c.x + (row % 2) * 2) / float(PLATE_W + 1)), row))) % 3)), y, Vector2.ZERO]
		"tiers":
			var z := posmod(c.y, TIER)
			var was: Color = shown[c][0]
			var y := h * (1.2 + 0.35 * z) + (0.016 if slack and z == TIER - 1 else 0.0)
			if z == 0:   # the root it hangs by
				shown[c] = [used.lerp(was, 0.3).darkened(0.15) if posmod(c.x, 2) == 0 else was.darkened(0.25), y + 0.004, Vector2.ZERO]
			else:
				shown[c] = [was.darkened(0.03 * (r % 3)), y, Vector2.ZERO]
		"flatten":
			shown[c][0] = (shown[c][0] as Color).lightened(0.12)
