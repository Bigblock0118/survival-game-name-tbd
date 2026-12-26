class_name FireClear
extends RefCounted
## Items never come to lie on a lit fire (Block, 2026-12-24, the Stone Age
## playtest's finding 26: a fire hidden under dropped items burned the player
## who couldn't see it). A dropped or spawned item that would land on a lit
## campfire slides off to just past its edge (data/fire.json "drop_clear_m"),
## and a tidy ground spot on a lit fire isn't offered (GroundSpots._fit).
## Wild fires (FireSpread) are left alone: what lies in a grass fire burns.


static func clear_m() -> float:
	return float(GameData.fire_cfg().get("drop_clear_m", 0.8))


## The lit campfire `pos` would lie on, or {} (at about the fire's height).
static func fire_under(em: EntityManager, pos: Vector3) -> Dictionary:
	var r := clear_m()
	for f in Fires.fires_near(em, pos, r + 1.5, Fires.LIT):
		if FireSpread.is_wild(f):
			continue
		var p: Vector3 = f["pos"]
		if absf(pos.y - p.y) <= 1.0 and Vector2(pos.x - p.x, pos.z - p.z).length() < r:
			return f
	return {}


## `pos` moved off any lit campfire, out to just past its edge on the side it
## landed (or toward `toward`, a player, when it landed in the very middle),
## on the ground there. Unchanged when no fire is under it. `extra` pushes it
## further out (GroundSpots: so the ground spot it falls in is clear too).
static func off_fire(a: GameAuthority, pos: Vector3, toward := Vector3.INF, extra := 0.0) -> Vector3:
	var out := pos
	for _i in 3:   # two fires side by side: off one may be onto the other
		var f := fire_under(a.entities, out)
		if f.is_empty():
			return out
		var p: Vector3 = f["pos"]
		var d := Vector2(out.x - p.x, out.z - p.z)
		if d.length() < 0.05 and toward != Vector3.INF:
			d = Vector2(toward.x - p.x, toward.z - p.z)
		if d.length() < 0.05:
			d = Vector2(1.0, 0.0)
		d = d.normalized() * (clear_m() + 0.05 + extra)
		out = Vector3(p.x + d.x, out.y, p.z + d.y)
		out.y = a.world.ground_height_at(out.x, out.z, p.y + 1.0)
	return out
