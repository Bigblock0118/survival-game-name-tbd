class_name Knockback
extends RefCounted
## Getting hurt throws you a little away from what hurt you (asked for by
## Kyle, 2026-12-20; first draft): a bite or goring pushes you back from the
## animal, a burn pushes you out of the fire. The authority works out the push
## and says so with `player_pushed`; the player's own body takes it (main on
## the host's player, NetSession `_h_pushed` on a client's), like a respawn.
## Harm with no side to it (hunger, a cave-in from above, a sting) doesn't push.
## Numbers: data/survival.json "hurt_look" push_*.


## The push, in m/s, for a player at `pos` losing `lost` health to something at
## `from`: flat away from it, harder for a bigger hit, with a small hop.
## Straight above or below (no side): directly away from where they face is
## unknown, so no push.
static func push_for(pos: Vector3, from: Vector3, lost: float) -> Vector3:
	var c := HurtEffects.cfg()
	var flat := Vector3(pos.x - from.x, 0.0, pos.z - from.z)
	if flat.length() < 0.05 or lost <= 0.0:
		return Vector3.ZERO
	var speed := minf(float(c["push_max"]), float(c["push_min"]) + float(c["push_per_health"]) * lost)
	return flat.normalized() * speed + Vector3(0, float(c["push_up"]), 0)


## Push player `pid` away from `from` for a hit of `lost` health.
static func push_from(a: GameAuthority, pid: int, from: Vector3, lost: float) -> void:
	if not a.players.has(pid):
		return
	var p := push_for(a.players[pid]["pos"], from, lost)
	if p != Vector3.ZERO:
		a.player_pushed.emit(pid, p)
