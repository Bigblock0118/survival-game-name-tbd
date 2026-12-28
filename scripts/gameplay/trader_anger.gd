class_name TraderAnger
extends RefCounted
## A band's anger at a player who takes its camp apart (Block, 2026-12-28:
## "taken down traders shacks should make them angry"). Theft already cost
## standing (Settlements.took_piece, question 3422); this adds the mood
## itself, on the band's record:
##  - `anger`: pid (as a string) -> game hour the mood passes. While it lasts
##    the band will not trade with that player, and its people stop their
##    rounds and turn to face them. It ends early when every lean-to piece
##    stands again (_look_over), and while it lasts the band does not mend.
##  - `charged`: "x,y,z" of each lean-to piece already held against someone, so
##    a piece that falls after its post was taken down is charged once, and
##    one the band puts back (Settlements.mend) can be charged again.
##  - `thief`: {pid, h} of the last theft, so pieces that fall a moment later
##    (settling) are held against the player who brought them down.
## Numbers in data/trade.json camp.anger. Host only; clients read the record.


static func cfg() -> Dictionary:
	return Settlements.cfg("camp").get("anger", {})


## Is the band angry with player pid?
static func is_angry(rec: Dictionary, pid: int) -> bool:
	return (rec.get("anger", {}) as Dictionary).has(str(pid))


static func words() -> String:
	return str(cfg().get("words", "They are furious: you tore down their camp."))


## Player pid took down piece(s) of band `rec`'s camp (called by
## Settlements.took_piece after it charged the piece itself): the band is
## angry, and every other lean-to piece now missing is held against them too.
static func provoke(a: GameAuthority, s: Dictionary, rec: Dictionary, pid: int, direct: Array) -> void:
	_charge(rec, direct)
	rec["thief"] = {"pid": pid, "h": a.clock.hours}
	var was := is_angry(rec, pid)
	if not rec.has("anger"):
		rec["anger"] = {}
	rec["anger"][str(pid)] = a.clock.hours + float(cfg().get("hours", 48.0))
	sweep(a, s, rec, pid)
	if not was:
		a.feedback.emit(pid, "%s's people shout at you to leave their camp alone. %s" % [_band(rec), "They will not trade with you while they are angry."])


## Pieces of the band's lean-tos that are gone and not yet held against anyone
## are charged to pid (the pieces that fell when a support was taken down).
## Returns the standing lost.
static func sweep(a: GameAuthority, s: Dictionary, rec: Dictionary, pid: int) -> float:
	var kinds: Dictionary = Camps.cfg().get("lean_to_pieces", {})
	var charged: Dictionary = rec.get("charged", {})
	var lost := 0.0
	var w := a.world
	for lean in SettlementSites.lean_tos(s):
		for piece in Camps.whole_blocks(lean):
			var b: Vector3i = piece[0]
			if charged.has(_key(b)) or not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) or not w.in_bounds_block(b.x, b.y, b.z):
				continue
			if w.get_block(b.x, b.y, b.z) != VoxelDefs.AIR:
				continue
			lost += _worth_of(kinds.get(str(piece[1]), {}))
			_charge(rec, [b])
	if lost > 0.0:
		Settlements._goodwill_change(a, rec, pid, -lost)
	return lost


## The band puts a piece back: it can be held against someone again.
static func mended(rec: Dictionary, b: Vector3i) -> void:
	(rec.get("charged", {}) as Dictionary).erase(_key(b))


## Once a second per band that is out (Settlements.step): moods pass, pieces
## that fell a moment after a theft are charged, and the thief is faced.
static func tick(a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	expire(a, rec)
	var th: Dictionary = rec.get("thief", {})
	if not th.is_empty():
		if a.clock.hours - float(th.get("h", 0.0)) <= float(cfg().get("settle_h", 0.1)):
			sweep(a, s, rec, int(th.get("pid", -1)))
		else:
			rec.erase("thief")
	if rec.has("charged") or rec.has("anger"):
		_look_over(a, s, rec)


## The band looks over its camp: a piece that stands again (put back by a
## player) can be held against someone again, and when every piece stands
## the anger is over (question 103502, Block, 2026-12-28: "Put the pieces
## back"). Only land already made counts, and a piece must be a shape.
static func _look_over(a: GameAuthority, s: Dictionary, rec: Dictionary) -> void:
	var w := a.world
	var charged: Dictionary = rec.get("charged", {})
	var whole := true
	for lean in SettlementSites.lean_tos(s):
		for piece in Camps.whole_blocks(lean):
			var b: Vector3i = piece[0]
			if not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)) or not w.in_bounds_block(b.x, b.y, b.z):
				continue
			if VoxelDefs.is_shape(w.get_block(b.x, b.y, b.z)):
				charged.erase(_key(b))
			else:
				whole = false
	if charged.is_empty():
		rec.erase("charged")
	var th: Dictionary = rec.get("thief", {})
	if whole and rec.has("anger") and th.is_empty():
		for k in (rec["anger"] as Dictionary):
			if a.players.has(int(k)):
				a.feedback.emit(int(k), "%s's people see their camp standing again and calm down." % _band(rec))
		rec.erase("anger")


## Moods that have passed are dropped.
static func expire(a: GameAuthority, rec: Dictionary) -> void:
	var an: Dictionary = rec.get("anger", {})
	for k in an.keys():
		if a.clock.hours >= float(an[k]):
			an.erase(k)
	if an.is_empty():
		rec.erase("anger")


## Person e of an angry band: while a player they are angry with is within
## spawn range they stand where they are and turn to face them. True when
## the person was held (so Settlements skips their next walk).
static func watch(a: GameAuthority, rec: Dictionary, e: Dictionary) -> bool:
	if not rec.has("anger") or Settlements.walking(e, a.clock.hours):
		return false
	var pos: Vector3 = e["pos"]
	var best := -1
	var bd := float(Settlements.cfg("people").get("spawn_m", 96.0))
	for k in (rec["anger"] as Dictionary):
		var pid := int(k)
		if not a.players.has(pid):
			continue
		var d := Vector2((a.players[pid]["pos"] as Vector3).x - pos.x, (a.players[pid]["pos"] as Vector3).z - pos.z).length()
		if d <= bd:
			bd = d
			best = pid
	if best < 0:
		return false
	var yaw := Settlements._face(pos, a.players[best]["pos"])
	if absf(angle_difference(float(e.get("yaw", 0.0)), yaw)) > 0.25 or absf(angle_difference(float(e.get("face", 0.0)), yaw)) > 0.25:
		e["yaw"] = yaw
		e["face"] = yaw
		a.entities.changed(int(e["id"]))
	return true


## The line a player gets when they try to trade with an angry band, or "".
static func refusal(rec: Dictionary, pid: int, e: Dictionary) -> String:
	if not is_angry(rec, pid):
		return ""
	return "%s glares at you and turns away. %s" % [str(e.get("name", "They")), words()]


static func _charge(rec: Dictionary, blocks: Array) -> void:
	if not rec.has("charged"):
		rec["charged"] = {}
	for b in blocks:
		rec["charged"][_key(b)] = true


static func _key(b: Vector3i) -> String:
	return "%d,%d,%d" % [b.x, b.y, b.z]


static func _worth_of(kind: Dictionary) -> float:
	var worth := 0.0
	var item := str(kind.get("item", ""))
	if GameData.has_item(item):
		worth = Settlements.unit_worth(Quality.make_stack(item, 1)) * maxi(1, int(kind.get("count", 1)))
	return maxf(worth, float(Settlements.cfg("camp").get("theft_min_h", 1.0)))


static func _band(rec: Dictionary) -> String:
	return str(rec.get("name", "The band")).trim_suffix("'s band")
