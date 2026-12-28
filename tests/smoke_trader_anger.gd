extends RefCounted
## Smoke checks for a band's anger at a taken-down camp (TraderAnger; Block,
## 2026-12-28: "taken down traders shacks should make them angry").


static func run(t) -> void:
	print("-- Traders: anger at a taken-down camp")
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_hours := a.clock.hours
	var saved_set: Dictionary = a.settlements.duplicate(true)
	a.survival_frozen = true
	a.settlements = {}
	var s: Dictionary = {}
	for site in SettlementSites.sites_of(a.world):
		if site.get("first", false):
			s = site
	t.check(not s.is_empty(), "the first band camp is there")
	if not s.is_empty():
		_anger(t, a, s)
	for e in a.entities.typed(Settlements.TYPE):
		a.entities.remove(int(e["id"]))
	t._clear_inv()
	a.settlements = saved_set
	a.clock.hours = saved_hours
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


static func _anger(t, a: GameAuthority, s: Dictionary) -> void:
	var rec := Settlements.record(a, str(s["id"]))
	rec["goodwill"] = {}
	# Make the camp's land first: a step run before this one in the same
	# process (smoke_world_fill's unload_far) can have dropped it, and a band
	# only comes out once its land is made (Settlements.step).
	var sp: Vector3 = s["pos"]
	a.world.get_block(floori(sp.x), floori(sp.y), floori(sp.z))
	for l in SettlementSites.lean_tos(s):
		for piece in Camps.whole_blocks(l):
			var pb: Vector3i = piece[0]
			a.world.get_block(pb.x, pb.y, pb.z)
	var lean: Dictionary = SettlementSites.lean_tos(s)[0]
	var post: Array = []
	for piece in Camps.whole_blocks(lean):
		if str(piece[1]) == "post" and str(piece[3]).begins_with("post_lo"):
			post = piece
			break
	var b: Vector3i = post[0]
	t.check(not TraderAnger.is_angry(rec, 1), "a band that has seen no harm is not angry")
	# Bring people out, then take a post down.
	t._stand(Vector3(b) + Vector3(0.5, 0, 0.5) - Vector3((lean["fwd"] as Vector3i)) * 1.6)
	Settlements.step(a, 2.0)
	var people := a.entities.typed(Settlements.TYPE)
	t.check(not people.is_empty(), "the band's people are out")
	a.players[1]["last_swing"] = -100000
	var r := a.request_swing(1, {"kind": "voxel", "micro": b * 2, "normal": Vector3i(0, 1, 0)})
	t.check(r.get("ok", false), "a player can take a post down (%s)" % str(r))
	t.check(TraderAnger.is_angry(rec, 1), "the band is angry with them")
	t.check(Settlements.standing_words(rec, 1) == TraderAnger.words(), "and says so in its standing words")
	t.check(not TraderAnger.is_angry(rec, 2), "other players are not angry-at")
	# Anything that fell a moment after is charged once.
	for _i in 4:
		a.clock.hours += 0.01
		Settlements.step(a, 2.0)
	var after_swing := Settlements.goodwill(rec, 1)
	t.check(after_swing <= -float(Settlements.cfg("camp")["theft_min_h"]) + 0.0001, "standing fell (%.2f h)" % after_swing)
	var charged_n := (rec.get("charged", {}) as Dictionary).size()
	var lost_again := TraderAnger.sweep(a, s, rec, 1)
	t.check(lost_again == 0.0 and (rec["charged"] as Dictionary).size() == charged_n, "a piece is held against them only once")
	# A second piece swept: an unrelated gap in the camp is charged as theft too.
	var wall: Array = []
	for piece in Camps.whole_blocks(lean):
		if str(piece[1]) == "wall":
			wall = piece
			break
	var wb: Vector3i = wall[0]
	a.world.set_block(wb.x, wb.y, wb.z, VoxelDefs.AIR)
	var lost := TraderAnger.sweep(a, s, rec, 1)
	t.check(lost >= float(Settlements.cfg("camp")["theft_min_h"]) - 0.0001, "a wall that is gone is held against them too (%.2f h)" % lost)
	# No trade while angry.
	var p: Dictionary = people[0]
	var open := Settlements.interact(a, 1, int(p["id"]), p)
	t.check(not bool(open.get("ok", true)), "they will not open a trade while angry")
	var tr := Settlements.trade(a, 1, int(p["id"]), [], [])
	t.check(not bool(tr.get("ok", true)), "nor take one")
	# They stand and face the player.
	p["rest_h"] = a.clock.hours - 0.01
	p["t1"] = a.clock.hours - 0.01
	p["to"] = p["pos"]
	p["yaw"] = 0.0
	p["face"] = 0.0
	a.players[1]["pos"] = (p["pos"] as Vector3) + Vector3(0, 0, -5)
	var held := TraderAnger.watch(a, rec, p)
	t.check(held and absf(angle_difference(float(p["yaw"]), PI)) < 0.01, "an angry person stands and turns to face the player")
	# Putting the pieces back calms them at once (question 103502).
	a.clock.hours += float(TraderAnger.cfg()["settle_h"]) + 0.05
	Settlements.step(a, 2.0)
	t.check(TraderAnger.is_angry(rec, 1), "while the camp is still down they stay angry")
	for l in SettlementSites.lean_tos(s):
		for piece in Camps.whole_blocks(l):
			var pb: Vector3i = piece[0]
			if a.world.get_block(pb.x, pb.y, pb.z) == VoxelDefs.AIR and int(piece[2]) >= 0:
				a.world.set_block(pb.x, pb.y, pb.z, int(piece[2]))
	Settlements.step(a, 2.0)
	t.check(not TraderAnger.is_angry(rec, 1), "the camp standing whole again ends the anger")
	t.check(not rec.has("charged"), "and the pieces can be held against someone again")
	# It passes.
	TraderAnger.provoke(a, s, rec, 1, [])
	t.check(TraderAnger.is_angry(rec, 1), "angry again")
	a.clock.hours += float(TraderAnger.cfg()["hours"]) + 1.0
	TraderAnger.expire(a, rec)
	t.check(not TraderAnger.is_angry(rec, 1) and not rec.has("anger"), "after its time the anger passes")
	var again := Settlements.interact(a, 1, int(p["id"]), p)
	t.check(bool(again.get("ok", false)), "and they will talk again")
	# Mending lets a piece be charged again.
	a.world.set_block(wb.x, wb.y, wb.z, VoxelDefs.AIR)
	rec.erase("mend_season")
	rec.erase("mends")
	Settlements.mend(a, s, rec)
	t.check(a.world.get_block(wb.x, wb.y, wb.z) == int(wall[2]), "a calm band puts its camp right on its own")
