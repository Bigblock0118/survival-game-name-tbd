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


## Why the player can't take hold of a ladder ("" when they can): a hauler
## hitched to them. Any load climbs, only slower the heavier it is
## (speed_factor; Block, question 1741).
static func refuse(a: GameAuthority, pid: int) -> String:
	if not a.players.has(pid):
		return ""
	if a.players[pid].has("hauling"):
		return "Unhitch the hauler before you climb."
	if Lifting.is_lifting(a, pid):
		return "Set the %s down before you climb." % Lifting.name_of(Lifting.held(a, pid))
	return ""


## How fast the player climbs, as a share of climb_mps: carried weight slows
## a climb far more than a walk (both hands are on the rungs), down from full
## speed at climb_easy_kg to climb_slowest at climb_heavy_kg and beyond
## (Block, question 1741: no limit, just slower).
static func speed_factor(a: GameAuthority, pid: int) -> float:
	if not a.players.has(pid):
		return 1.0
	return load_mult(a.carry_kg(pid))


## The climbing slowdown for `kg` carried (see speed_factor).
static func load_mult(kg: float) -> float:
	var c := cfg()
	var lo := float(c.get("climb_easy_kg", 10.0))
	var hi := float(c.get("climb_heavy_kg", 100.0))
	return lerpf(1.0, float(c.get("climb_slowest", 0.25)), clampf((kg - lo) / maxf(hi - lo, 0.001), 0.0, 1.0))


## The player took hold of a ladder or let go (sent by their own client, like
## sneaking): climbing counts as hard work for the meters, like sprinting
## (PlayerSurvival.move_activity; Block, question 1744), and other players
## see a climbing pose (PlayerRig "climb"; Block, question 1745).
static func set_climbing(a: GameAuthority, pid: int, on: bool) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	if on:
		a.players[pid]["climbing"] = true
	else:
		a.players[pid].erase("climbing")
	return {"ok": true, "action": "climb", "climbing": on}


## True while the player holds on to a ladder.
static func is_climbing(a: GameAuthority, pid: int) -> bool:
	return a.players.has(pid) and bool((a.players[pid] as Dictionary).get("climbing", false))


## The meters' exertion for a climb: as sprinting while the player moves on
## the ladder (moved faster than climb_moving_mps), else -1 (not climbing,
## or holding still: the walking rules apply).
static func activity(a: GameAuthority, pid: int, mps: float) -> float:
	if not is_climbing(a, pid) or mps <= float(cfg().get("climb_moving_mps", 0.1)):
		return -1.0
	return float(Survival.cfg("activity")[str(cfg().get("climb_activity", "sprint"))])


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
