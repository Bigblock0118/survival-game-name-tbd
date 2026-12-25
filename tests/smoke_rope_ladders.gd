extends RefCounted
## Smoke checks for rope ladders (RopeLadders, Climbing; Block, question
## 1560, 2026-12-21): the item and recipe, hanging one over an edge (and the
## refusals), climbing up and over the top, down again, letting go, the
## carried-weight slowdown (question 1741), climbing tiring like sprinting
## (1744), the climbing pose (1745), the hauler refusal, untying it at the
## top, the hint and the model.


static func run(t, site: Vector3i) -> void:
	print("-- Rope ladders: hang, climb, roll up")
	var a: GameAuthority = t.authority
	a.survival_frozen = true
	t._clear_inv()
	_data(t)
	# A stone ledge 3 m high: blocks x..x+1, z-1..z, standing on the flat site.
	var placed: Array[Vector3i] = []
	for by in range(site.y + 1, site.y + 4):
		for bx in range(site.x, site.x + 2):
			for bz in range(site.z - 1, site.z + 1):
				a.world.set_block(bx, by, bz, VoxelDefs.GRANITE)
				placed.append(Vector3i(bx, by, bz))
	var top_y := float(site.y + 4)
	var ground_y := float(site.y + 1)
	# The top cell on the ledge's +z edge, aimed at from a step back.
	var mc := Vector3i(site.x * 2, (site.y + 3) * 2 + 1, site.z * 2 + 1)
	var hit := Vector3(site.x + 0.25, top_y, site.z + 0.8)
	var tgt := {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0), "position": hit}
	t._stand(Vector3(site.x + 0.25, top_y, site.z - 0.4))
	var id := _hang(t, a, tgt, site, top_y)
	if id > 0:
		var e := a.entities.get_entity(id)
		_climb(t, a, e, site, top_y, ground_y)
		_refusals(t, a, e, site, top_y, ground_y)
		_hint_and_model(t, a, e, tgt)
		_untie(t, a, id, site, top_y, ground_y)
	_bad_spots(t, a, site, top_y)
	for p in placed:
		a.world.set_block(p.x, p.y, p.z, VoxelDefs.AIR)
	t._clear_inv()


static func _data(t) -> void:
	t.check(GameData.has_item(RopeLadders.ITEM) and RopeLadders.length_of(RopeLadders.ITEM) >= 4.0, "a rope ladder is an item reaching 4 m")
	var r: Dictionary = GameData.recipes().get("rope_ladder", {})
	var uses := {}
	for s in r.get("stages", []):
		for k in (s as Dictionary).get("uses", {}):
			uses[k] = int(uses.get(k, 0)) + int(s["uses"][k])
	t.check(str(r.get("input", "")) == "rope" and int(uses.get("rope", 0)) == 1 and int(uses.get("stick", 0)) == 10,
		"the rope ladder recipe takes two ropes and ten sticks")
	t.check(Systems.owns(RopeLadders.TYPE) and Systems.of(RopeLadders.TYPE).has("mesh"), "the ladder is a registered placed system with a model")
	t.check(VoxelItems.has_model(RopeLadders.ITEM), "the rolled ladder has a voxel ground model")


static func _hang(t, a: GameAuthority, tgt: Dictionary, site: Vector3i, top_y: float) -> int:
	t._clear_inv()
	a.give(1, RopeLadders.ITEM, 1)
	t._select(RopeLadders.ITEM)
	t.check(RightClick.sends(a, 1, RopeLadders.ITEM, tgt), "a carried ladder right-clicked onto the ground is sent to the authority")
	var r: Dictionary = a.request_place(1, "", tgt)
	t.check(r.get("action", "") == "hang_ladder", "right-clicking the ladder at the ledge's edge hangs it (%s)" % r.get("reason", r.get("action", "")))
	if r.get("action", "") != "hang_ladder":
		return -1
	var e := a.entities.get_entity(int(r["id"]))
	var p: Vector3 = e["pos"]
	t.check(p.distance_to(Vector3(site.x + 0.25, top_y, site.z + 1.0)) < 0.01 and RopeLadders.out_dir(e).distance_to(Vector3(0, 0, 1)) < 0.01,
		"it is pegged on the edge and hangs out over the drop (%s)" % p)
	t.check(absf(float(e["len"]) - 3.0) < 0.01, "it hangs down to the ground, 3 m (%.2f)" % float(e["len"]))
	t.check(a.count_item(1, RopeLadders.ITEM) == 0 and int(e.get("by", 0)) == 1, "the ladder leaves the hands and records who hung it")
	return int(r["id"])


## A frame loop like the player's: hold on while the ladder takes you, else
## fall. Returns {pos, on_floor, climbing}.
static func _walk(m: VoxelMover, a: GameAuthority, pos: Vector3, frames: int, fwd: float, wish: Vector3, let_go := false, stop_off := false) -> Dictionary:
	var on_floor := true
	var vel := Vector3.ZERO
	var climbing := false
	var dt := 1.0 / 60.0
	var let_t := 0.0
	for i in frames:
		let_t = maxf(let_t - dt, 0.0)
		var e := {} if let_t > 0.0 else RopeLadders.at(a.entities, pos)
		if not e.is_empty() and (climbing and not on_floor or Climbing.takes_hold(e, pos, on_floor, wish)) and Climbing.refuse(a, 1) == "":
			climbing = true
			var r := Climbing.step(m, e, pos, fwd, Vector3.ZERO, let_go, 1.0, dt)
			pos = r["pos"]
			vel = r["vel"]
			on_floor = r["on_floor"]
			if r["let_go"]:
				climbing = false
				let_t = 0.4
				let_go = false
		else:
			if climbing and stop_off:
				return {"pos": pos, "on_floor": on_floor, "climbing": false, "vel": vel}   # off the ladder: stop walking
			climbing = false
			vel.x = wish.x * 2.0
			vel.z = wish.z * 2.0
			vel.y -= Player.GRAVITY * dt
			var mr := m.move(pos, vel * dt, on_floor)
			pos = mr["pos"]
			on_floor = mr["on_floor"]
			if on_floor and vel.y < 0.0:
				vel.y = 0.0
	return {"pos": pos, "on_floor": on_floor, "climbing": climbing, "vel": vel}


static func _climb(t, a: GameAuthority, e: Dictionary, site: Vector3i, top_y: float, ground_y: float) -> void:
	var m := VoxelMover.new(a.world, a.entities)
	var foot := Vector3(site.x + 0.25, ground_y, site.z + 1.35)
	t.check(not RopeLadders.at(a.entities, foot).is_empty(), "standing at its foot, the ladder is in reach to hold")
	t.check(not Climbing.takes_hold(e, foot, true, Vector3(1, 0, 0)), "walking past along the face doesn't take hold")
	t.check(Climbing.takes_hold(e, foot, true, Vector3(0, 0, -1)), "walking into it takes hold")
	var up := _walk(m, a, foot, 60 * 7, 1.0, Vector3(0, 0, -1), false, true)
	up = _walk(m, a, up["pos"], 15, 1.0, Vector3(0, 0, -1), false, false)   # W still held: a step onto the ledge
	var p: Vector3 = up["pos"]
	t.check(absf(p.y - top_y) < 0.05 and p.z < site.z + 1.0 + 0.3 and up["on_floor"] and not up["climbing"],
		"W climbs up the ladder and over the edge onto the ledge (%s)" % p)
	# Climbing takes about the drop over climb_mps (no faster).
	var half := _walk(m, a, foot, 60, 1.0, Vector3(0, 0, -1))
	var rose := float(half["pos"].y) - ground_y
	t.check(rose > 0.4 and rose < float(RopeLadders.cfg()["climb_mps"]) + 0.1, "it climbs at about climb_mps (%.2f m in a second)" % rose)
	# Down: back over the edge from the top, then S to the ground.
	var top := Vector3(site.x + 0.25, top_y, site.z + 0.6)
	var over := _walk(m, a, top, 30, 0.0, Vector3(0, 0, 1))
	t.check(over["climbing"] and float(over["pos"].y) > top_y - 0.5, "stepping back over the edge, you grab the ladder instead of falling (%s)" % over["pos"])
	var down := _walk(m, a, over["pos"], 60 * 6, -1.0, Vector3(0, 0, 1))
	t.check(absf(float(down["pos"].y) - ground_y) < 0.05, "S climbs down to the ground (%s)" % down["pos"])
	# Hanging still: nothing pressed keeps you where you are.
	var mid := Vector3(site.x + 0.25, ground_y + 1.5, site.z + 1.32)
	var still := _walk(m, a, mid, 60, 0.0, Vector3.ZERO)
	t.check(absf(float(still["pos"].y) - mid.y) < 0.02 and still["climbing"], "holding on without climbing, you stay put")
	var off := _walk(m, a, mid, 6, 0.0, Vector3.ZERO, true)
	t.check(not off["climbing"] and float(off["pos"].z) > mid.z, "Space lets go and pushes off the face")


static func _refusals(t, a: GameAuthority, _e: Dictionary, _site: Vector3i, _top_y: float, _ground_y: float) -> void:
	t._clear_inv()
	t.check(Climbing.refuse(a, 1) == "", "empty-handed, you can climb")
	# Any load climbs, only slower the heavier it is (Block, question 1741).
	t.check(is_equal_approx(Climbing.speed_factor(a, 1), 1.0), "empty-handed, you climb at full speed")
	var heavy := float(RopeLadders.cfg()["climb_heavy_kg"])
	var each := maxf(float(GameData.item("hewn_beam").get("weight", 6.0)), 0.1)
	a.give(1, "hewn_beam", ceili(heavy * 0.5 / each))
	var half := Climbing.speed_factor(a, 1)
	a.give(1, "hewn_beam", ceili(heavy * 0.7 / each))
	var full := Climbing.speed_factor(a, 1)
	t.check(Climbing.refuse(a, 1) == "", "carrying %s you can still take hold of a ladder" % Units.mass(a.carry_kg(1)))
	t.check(half < 1.0 and full < half and is_equal_approx(full, float(RopeLadders.cfg()["climb_slowest"])),
		"the heavier the load the slower the climb (%.2f at half the heavy load, %.2f past it)" % [half, full])
	t.check(full < a.load_speed_factor(1), "a load slows a climb more than a walk (%.2f vs %.2f)" % [full, a.load_speed_factor(1)])
	# Climbing tires you like sprinting (question 1744); the flag is the
	# client's own, like sneaking.
	t._clear_inv()
	var sprint := float(Survival.cfg("activity")["sprint"])
	a.players[1]["move_m"] = 0.75 * 10.0
	var walking := PlayerSurvival.move_activity(a, 1, 10.0)
	t.check(a.request_climb(1, true)["ok"] and Climbing.is_climbing(a, 1), "taking hold tells the authority you climb")
	a.players[1]["move_m"] = 0.75 * 10.0
	var climbing := PlayerSurvival.move_activity(a, 1, 10.0)
	a.players[1]["move_m"] = 0.0
	var holding := PlayerSurvival.move_activity(a, 1, 10.0)
	t.check(is_equal_approx(climbing, sprint) and walking < sprint and is_zero_approx(holding),
		"climbing counts as sprinting for the meters, hanging still as resting (%.2f, walk pace on the ground %.2f, still %.2f)" % [climbing, walking, holding])
	# Others see a climbing pose: hands up on the rungs, moving as you climb
	# (question 1745).
	var st := PlayerRig.new_state()
	var p0 := Vector3(_site.x + 0.25, _ground_y + 1.0, _site.z + 1.32)
	var r0 := PlayerRig.step(st, p0, 1.0 / 60.0, false, false, false, true)
	var r1 := PlayerRig.step(st, p0 + Vector3(0, 0.15, 0), 1.0 / 60.0, false, false, false, true)
	var sh0: Vector3 = (r0["pose"] as Dictionary).get("shoulder_l", Vector3.ZERO)
	var sh1: Vector3 = (r1["pose"] as Dictionary).get("shoulder_l", Vector3.ZERO)
	t.check(str(st["stance"]) == "climb" and sh0.x < -100.0 and absf(sh1.x - sh0.x) > 5.0,
		"a climbing player's body reaches up for the rungs, hand over hand as they climb (%.0f then %.0f degrees)" % [sh0.x, sh1.x])
	t.check(a.request_climb(1, false)["ok"] and not Climbing.is_climbing(a, 1) and not a.players[1].has("climbing"), "letting go clears it")
	t.check(ReplicaAuthority.FORWARDED.has("request_climb"), "co-op clients can say they climb")
	t._clear_inv()
	a.players[1]["hauling"] = 999999
	t.check(Climbing.refuse(a, 1).contains("hauler"), "with a hauler hitched, you can't climb")
	a.players[1].erase("hauling")


static func _hint_and_model(t, a: GameAuthority, e: Dictionary, tgt: Dictionary) -> void:
	var c := HintCtx.new()
	c.bind(a, a.entities, a.world, a.clock, 1)
	c.look(tgt, a.players[1]["pos"], false)
	var st := Quality.make_stack(RopeLadders.ITEM)
	var line = LadderHints.rmb(c, tgt, st, RopeLadders.ITEM, "rope ladder")
	t.check(line is Array and str(line[1]).contains("hangs here") and not bool(line[2]), "a second ladder can't go where one hangs (%s)" % [line])
	var mesh := LadderVoxels.mesh(e)
	t.check(mesh != null and mesh.get_surface_count() > 0 and LadderVoxels.mesh(e) == mesh, "the hung ladder has a voxel model, shared per length")
	var box := RopeLadders.aabb(e)
	t.check(box.size.y >= float(e["len"]) and box.size.x <= 0.6 and box.size.z <= 0.6, "its aiming box is a thin slab down the face")


static func _untie(t, a: GameAuthority, id: int, site: Vector3i, top_y: float, ground_y: float) -> void:
	t._clear_inv()
	t._stand(Vector3(site.x + 0.25, ground_y, site.z + 1.6))
	var r: Dictionary = a.request_interact(1, {"kind": "entity", "id": id})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("top"), "from the foot, E says to untie it at the top (%s)" % [r])
	t._stand(Vector3(site.x + 0.25, top_y, site.z + 0.2))
	var recovery = load("res://tests/smoke_no_free_items.gd")
	var prior: Dictionary = recovery.snapshot(a)
	r = a.request_interact(1, {"kind": "entity", "id": id})
	recovery.returned(t, a, prior, {RopeLadders.ITEM: 1}, "rope_ladders")
	t.check(r.get("action", "") == "take_ladder" and a.entities.get_entity(id).is_empty() and a.count_item(1, RopeLadders.ITEM) == 1,
		"E at the top rolls the ladder up and gives it back (%s)" % [r])


static func _bad_spots(t, a: GameAuthority, site: Vector3i, top_y: float) -> void:
	t._clear_inv()
	a.give(1, RopeLadders.ITEM, 1)
	t._select(RopeLadders.ITEM)
	t._stand(Vector3(site.x + 0.25, top_y, site.z + 0.3))
	# Facing inland: no drop that way (the ledge goes on a block further).
	var mc := Vector3i(site.x * 2, (site.y + 3) * 2 + 1, site.z * 2 - 1)
	var r: Dictionary = a.request_place(1, "", {"kind": "voxel", "micro": mc, "normal": Vector3i(0, 1, 0), "position": Vector3(site.x + 0.25, top_y, site.z - 0.25)})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("edge"), "facing inland, it says there's no edge (%s)" % r.get("reason", ""))
	# On flat ground: only a step down at most.
	var g := Vector3i((site.x + 4) * 2, site.y * 2 + 1, site.z * 2)
	t._stand(Vector3(site.x + 4.25, site.y + 1, site.z - 0.6))
	r = a.request_place(1, "", {"kind": "voxel", "micro": g, "normal": Vector3i(0, 1, 0), "position": Vector3(site.x + 4.25, site.y + 1, site.z + 0.4)})
	t.check(not r.get("ok", true), "on flat ground there's nothing to hang it over (%s)" % r.get("reason", ""))
	# A loose heap won't hold the peg.
	var was := a.world.get_micro(g.x, g.y, g.z)
	a.world.set_micro(g.x, g.y, g.z, VoxelDefs.LOOSE_DIRT)
	r = a.request_place(1, "", {"kind": "voxel", "micro": g, "normal": Vector3i(0, 1, 0), "position": Vector3(site.x + 4.25, site.y + 1, site.z + 0.4)})
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("loose"), "a loose heap won't hold the peg (%s)" % r.get("reason", ""))
	a.world.set_micro(g.x, g.y, g.z, was)
	t.check(a.count_item(1, RopeLadders.ITEM) == 1, "a refused ladder stays in the hands")
