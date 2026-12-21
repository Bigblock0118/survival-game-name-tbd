class_name Climbing
extends RefCounted
## Climbing a hung rope ladder (RopeLadders; Block, question 1560). Like
## swimming, this only moves the player and never changes the world, so it
## needs no authority request; every client runs it for its own player.
##
## Walk into a ladder (toward the face it hangs on) to take hold, or fall
## past it and you grab it. While holding on there is no gravity: W climbs,
## S climbs down, A and D shift across the rungs, nothing held keeps you
## where you are, and Space lets go (pushing off the face). Climbing up past
## the top steps you over the edge onto the ground the ladder is pegged to;
## climbing down onto the ground lets you walk away.
## Settings: data/survival.json "rope_works" "ladder".


static func cfg() -> Dictionary:
	return RopeLadders.cfg()


## Why the player can't take hold of a ladder ("" when they can): too much
## carried (both hands are needed, and a heavy load is hoisted instead), or a
## hauler hitched to them.
static func refuse(a: GameAuthority, pid: int) -> String:
	if not a.players.has(pid):
		return ""
	if a.players[pid].has("hauling"):
		return "Unhitch the hauler before you climb."
	var most := float(cfg().get("climb_max_kg", 25.0))
	var kg := a.carry_kg(pid)
	if kg > most:
		return "You carry too much to climb (%s, at most %s): leave some behind or hoist it up." % [Units.mass(kg), Units.mass(most)]
	return ""


## True when a body with its feet at `feet` takes hold of ladder `e`: always
## when off the ground; on the ground only when walking toward the face,
## and not when standing on top beside the peg.
static func takes_hold(e: Dictionary, feet: Vector3, on_floor: bool, wish: Vector3) -> bool:
	if not on_floor:
		return true
	if feet.y > (e["pos"] as Vector3).y - 0.1:
		return false   # standing on the top: walk over the edge to go down
	return wish.dot(-RopeLadders.out_dir(e)) > 0.3


## One movement step on ladder `e`. `fwd` is +1 for W (up), -1 for S (down);
## `strafe` the A/D direction in the world; `let_go` is Space. Returns
## {pos, vel, on_floor, let_go}.
static func step(mover: VoxelMover, e: Dictionary, pos: Vector3, fwd: float, strafe: Vector3,
		let_go: bool, speed_factor: float, delta: float) -> Dictionary:
	var c := cfg()
	var d := RopeLadders.out_dir(e)
	var across := Vector3(d.z, 0.0, -d.x)
	var rel := pos - (e["pos"] as Vector3)
	if let_go:
		var push := d * float(c.get("let_go_push_mps", 1.5)) + Vector3(0, 1.0, 0)
		var r0 := mover.move(pos, push * delta, false)
		return {"pos": r0["pos"], "vel": push, "on_floor": r0["on_floor"], "let_go": true}
	var climb := float(c.get("climb_mps", 0.75)) * speed_factor
	var vy := climb * signf(fwd)
	# Stay on the rungs: drawn toward the ladder's line, a body's width out
	# from the face; going up at the top, over the edge onto the ground.
	var want_out := 0.32
	if fwd > 0.0 and rel.y > -0.25:
		want_out = -0.4
	var vout := clampf((want_out - rel.dot(d)) * 6.0, -1.5, 1.5)
	var off := rel.dot(across)
	var vside := strafe.dot(across) * float(c.get("side_mps", 0.6)) * speed_factor
	if absf(off) > 0.25 and signf(vside) == signf(off):
		vside = 0.0   # the rungs end there
	elif is_zero_approx(vside):
		vside = clampf(-off * 3.0, -0.5, 0.5)
	var vel := d * vout + across * vside + Vector3(0, vy, 0)
	var r := mover.move(pos, vel * delta, false)
	return {"pos": r["pos"], "vel": vel, "on_floor": bool(r["on_floor"]), "let_go": false}
