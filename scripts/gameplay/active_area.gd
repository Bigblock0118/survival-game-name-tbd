class_name ActiveArea
extends RefCounted
## The part of the world the authority steps (chunk streaming, world
## generation phase 2): square CELLs within RADIUS_M of any player. Curing,
## spoilage, traps, racks and the rest of the curing pass (Gathering.cure_all)
## run only there; a cell that falls out of range keeps the curing clock it
## was last stepped at (`cell_cured` in the authority, saved, read against
## `cure_total`, the game hours every pass so far has covered), and catches
## up on every hour it missed when a player comes near it again. A cell never
## stepped before (only untouched generated things lie there) starts from
## the current pass.

const CELL := 64.0
const RADIUS_M := 192.0


## Cells within RADIUS_M of any player, nearest-first order not promised.
static func cells(a: GameAuthority) -> Array[Vector2i]:
	var seen := {}
	var out: Array[Vector2i] = []
	var r := ceili(RADIUS_M / CELL) + 1
	for pid in a.players:
		if OneLife.is_out(a, pid):
			continue   # the world stands still round a player who is out (one life)
		var p: Vector3 = a.players[pid]["pos"]
		var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var k := c + Vector2i(dx, dz)
				if seen.has(k) or square_dist(k, p) > RADIUS_M:
					continue
				seen[k] = true
				out.append(k)
	return out


## Horizontal distance from p to the nearest point of cell k.
static func square_dist(k: Vector2i, p: Vector3) -> float:
	var dx := maxf(0.0, maxf(k.x * CELL - p.x, p.x - (k.x + 1) * CELL))
	var dz := maxf(0.0, maxf(k.y * CELL - p.z, p.z - (k.y + 1) * CELL))
	return sqrt(dx * dx + dz * dz)


## True if position p is in the active area.
static func is_active(a: GameAuthority, p: Vector3) -> bool:
	var k := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for pid in a.players:
		if not OneLife.is_out(a, pid) and square_dist(k, a.players[pid]["pos"]) <= RADIUS_M:
			return true
	return false


## Game hours cell k is due in this pass (call after adding the pass to
## `a.cure_total`): every pass since it was last stepped, or just this one.
static func hours_due(a: GameAuthority, k: Vector2i, pass_hours: float) -> float:
	if not a.cell_cured.has(k):
		return pass_hours
	return maxf(pass_hours, a.cure_total - float(a.cell_cured[k]))


static func mark(a: GameAuthority, k: Vector2i) -> void:
	a.cell_cured[k] = a.cure_total
