class_name CraftKeys
extends RefCounted
## Marks which of the target box's action rows are craft keys, so the HUD
## shows them in the strip above the hotbar (CraftKeyStrip; Block,
## 2026-12-28) and not in the box under the crosshair.
##
## An action row is [key, text, possible]; a craft key has a fourth element,
## a Dictionary that may hold:
## - "dot": a Color shown beside the words (the weft's gold and blue),
## - "no_pad": true to leave the key off while a gamepad is in use.


## One craft key row.
static func row(key: String, text: String, possible: bool, extra := {}) -> Array:
	return [key, text, possible, extra]


## Marks every row in `rows` (in place) as a craft key.
static func tag(rows: Array) -> Array:
	for i in rows.size():
		if (rows[i] as Array).size() < 4:
			(rows[i] as Array).append({})
	return rows


static func is_craft(r: Array) -> bool:
	return r.size() > 3


## The rows split into [craft keys, the rest], each in its old order.
static func split(rows: Array) -> Array:
	var craft := []
	var rest := []
	for r in rows:
		(craft if is_craft(r) else rest).append(r)
	return [craft, rest]
