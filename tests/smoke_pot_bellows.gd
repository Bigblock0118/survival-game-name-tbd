extends RefCounted
## Smoke checks for bronze step 5 (Block, 2026-12-24; questions 3970 to
## 3972; docs/roadmap/later-ages.md): paired pot bellows set down beside a
## fire, pumped by holding E for a steady blast that lapses a moment after,
## hotter than a hand bellows' and faster in a shaft furnace, with the hand
## bellows still working, and picked up again once the fire is out.
## Own file so parallel branches don't collide in smoke_test.gd.

const CT := preload("res://tests/smoke_copper_tools.gd")


static func run(t, site: Vector3i) -> void:
	print("-- Pot bellows: set down at a fire, pumped by holding E")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for pot bellows")
	if site == Vector3i(-1, -1, -1):
		return
	var a: GameAuthority = t.authority
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	_use(t, a, site)
	t._clear_inv()
	a.update_player_position(1, saved_pos)


static func _data(t) -> void:
	t.check(GameData.has_item("pot_bellows") and not GameData.recipe("pot_bellows").is_empty(), "pot bellows are an item with a recipe")
	var uses := {}
	for st in GameData.recipe("pot_bellows").get("stages", []):
		uses.merge(st.get("uses", {}))
	t.check(str(GameData.recipe("pot_bellows").get("input", "")) == "clay_pot" and uses.has("clay_pot") and uses.has("leather"),
		"they are made of two fired clay pots under leather (Q3970)")
	t.check(float(PotBellows.cfg()["keep_h"]) * GameClock.REAL_SECONDS_PER_DAY / 24.0 > PotBellows.stroke_s(),
		"one pump keeps the blast up longer than the time to the next (a steady blast, Q3971)")
	t.check(ReplicaAuthority.FORWARDED.has("request_hold_e"), "co-op clients can pump them too (request_hold_e is forwarded)")


static func _use(t, a: GameAuthority, site: Vector3i) -> void:
	var y := site.y
	t._stand(Vector3(site.x - 1.5, y + 1, site.z + 0.5))
	a.give(1, "pot_bellows", 1)
	t._select("pot_bellows")
	var at: Dictionary = t._top_target(Vector3i(site.x, y, site.z))
	var r := a.request_place(1, "", at)
	t.check(not bool(r.get("ok", false)) and a.count_item(1, "pot_bellows") == 1, "pot bellows need a fire beside them to be set down")
	var fid := CT._fire(t, site, "fuel")   # on the block east of the bellows' block
	var f := a.entities.get_entity(fid)
	r = a.request_place(1, "", at)
	t.check(bool(r.get("ok", false)) and a.count_item(1, "pot_bellows") == 0, "the pot bellows are set down beside the fire (%s)" % r.get("reason", ""))
	if not bool(r.get("ok", false)):
		a.entities.remove(fid)
		return
	var id := int(r["id"])
	var e := a.entities.get_entity(id)
	t.check(Machines.fire_in_front(a, e).get("id", -1) == fid and bool(e.get("lit", false)), "their pipes point into the fire")
	t.check(Systems.holds_e(e) and not TakeUp.holds(e), "while the fire burns, holding E pumps them instead of picking them up")
	var hand := Smelting.target_c(a, f)
	var tgt := {"kind": "entity", "id": id}
	f["blast_until"] = 0.0
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000   # long enough ago, also when this step runs alone (fake clock near 0)
	r = a.request_hold_e(1, tgt)
	t.check(bool(r.get("ok", false)) and Smelting.blasting(a, f) and PotBellows.hot(a, f), "a pump sets the fire blasting (%s)" % r.get("reason", ""))
	t.check(not bool(a.request_hold_e(1, tgt).get("ok", false)), "pumps are paced: one at once only")
	var pot := Smelting.target_c(a, f)
	# A steady pump: one beat each stroke, the clock moving on between beats.
	var lapsed := false
	for i in 20:
		a.clock.hours += PotBellows.stroke_s() * 24.0 / GameClock.REAL_SECONDS_PER_DAY
		if not Smelting.blasting(a, f):
			lapsed = true
		a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000   # long enough ago, also when this step runs alone (fake clock near 0)
		a.request_hold_e(1, tgt)
	t.check(not lapsed and PotBellows.hot(a, f), "a steady pump never lets the blast lapse (Q3971)")
	a.clock.hours += float(PotBellows.cfg()["keep_h"]) + 0.001
	t.check(not Smelting.blasting(a, f) and not PotBellows.hot(a, f), "the blast dies a moment after the pumping stops")
	# Hand bellows: still a blast, but not the pot bellows' heat.
	var hb := Quality.make_stack("leather_bellows")
	Durability.init(hb)
	a.give_stack(1, hb)
	t._select("leather_bellows")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000   # long enough ago, also when this step runs alone (fake clock near 0)
	Smelting.pump(a, 1, fid, f)
	var blown := Smelting.target_c(a, f)
	t.check(Smelting.blasting(a, f) and not PotBellows.hot(a, f), "the hand bellows still blow the fire (Q3972)")
	t.check(absf(pot - blown - PotBellows.hot_c()) < 0.5 and blown > hand,
		"the pot bellows' blast runs %s hotter than the hand bellows' (%.0f against %.0f; Q3972)" % [Units.temp_diff(PotBellows.hot_c()), pot, blown])
	f["blast_until"] = 0.0
	f["hot_until"] = a.clock.hours + 1.0
	t.check(PotBellows.smelt_mult(a, f) < 1.0, "a shaft furnace smelts faster under the pot bellows (Q3972)")
	t.check(PotBellows.describe(a, e).contains("hotter"), "the target box says the blast runs hotter")
	f["hot_until"] = 0.0
	# A bronze tool laid on the fire anneals like copper, and is called bronze (Block, question 4060 (a)).
	var bz := Quality.make_stack("copper_axe", 1, [{"material": "bronze", "condition": "work_hardened", "q": 60.0}])
	a.give_stack(1, bz)
	var bz_addr := ""
	for pair in Inventory.stacks(a.inventory(1)):
		if str((pair[1] as Dictionary).get("item", "")) == "copper_axe":
			bz_addr = str(pair[0])
	var said := [""]
	var listen := func(_p: int, m: String) -> void: said[0] = m
	a.feedback.connect(listen)
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000   # long enough ago, also when this step runs alone (fake clock near 0)
	var ar := ColdWork.anneal(a, 1, fid, f, bz_addr)
	a.feedback.disconnect(listen)
	var bz_now = Inventory.get_slot(a.inventory(1), bz_addr)
	t.check(bool(ar.get("ok", false)) and bz_now != null and str(ColdWork.metal_part(bz_now).get("condition", "")) == "annealed"
		and str(said[0]).contains("bronze flat axe") and str(said[0]).contains("bronze is soft") and not str(said[0]).contains("copper is soft"),
		"a bronze axe on the fire anneals like copper, and the message names bronze (Q4060): %s" % said[0])
	Inventory.remove(a.inventory(1), bz_addr, 1)
	# The fire out: the bellows stand, and hold E picks them up again.
	f["stage"] = "out"
	PotBellows.step(a, id, e, 0.1)
	t.check(not bool(e.get("lit", false)) and TakeUp.holds(e), "with the fire out, hold E picks the bellows up")
	a.players[1]["last_swing"] = int(a.now_ms.call()) - 60000   # long enough ago, also when this step runs alone (fake clock near 0)
	t.check(not bool(a.request_hold_e(1, tgt).get("ok", false)) and not Smelting.blasting(a, f), "with nothing burning, pumping does nothing")
	r = a.request_take_up(1, tgt)
	t.check(bool(r.get("ok", false)) and a.entities.get_entity(id).is_empty() and a.count_item(1, "pot_bellows") == 1,
		"the pot bellows come back whole, one for one (%s)" % r.get("reason", ""))
	a.entities.remove(fid)
