extends RefCounted
## Smoke checks for the first fix from the two audits (Block, 2026-12-28;
## docs/roadmap/code-review-fixes.md): what paces a player in the computer's
## running time starts again after a load and after coming back to a co-op
## game, a player who leaves sets down what is in both hands, and a load ends
## what the hands and the goals were in the middle of. Found by itself.

const LATER := 7200000   # the game had run two hours longer when this was stamped
const STAMPS := ["last_swing", "last_sip", "spin_ms", "wheel_ms"]


static func run(t) -> void:
	print("-- after a restart, a load and leaving a co-op game")
	_stamps(t)
	_spins(t)
	_leaves(t)
	_forgets(t)


static func _authority(t) -> GameAuthority:
	var a := GameAuthority.new()
	t.get_root().add_child(a)
	var filled: Callable = t.world.on_filled   # setup hooks this authority to the shared world, and it is freed here
	a.setup(t.world, t.entities, t.clock)
	t.world.on_filled = filled
	a.now_ms = t.authority.now_ms
	a.add_player(1, t.authority.players[1]["pos"])
	return a


static func _stamp(a: GameAuthority, p: Dictionary) -> void:
	for k in STAMPS:
		p[k] = int(a.now_ms.call()) + LATER
	p["line_cast"] = {"at": [0.0, 0.0, 0.0], "t": int(a.now_ms.call()) + LATER, "s": 1.2}


static func _ahead(a: GameAuthority, p: Dictionary) -> Array:
	return STAMPS.filter(func(k: String) -> bool: return int(p.get(k, -100000)) > int(a.now_ms.call())) + (["line_cast"] if p.has("line_cast") else [])


static func _stamps(t) -> void:
	var a := _authority(t)
	var at: Vector3 = a.players[1]["pos"]
	var pid := NetSync.join_player(a, "Ada", at)
	_stamp(a, a.players[1])
	_stamp(a, a.players[pid])
	NetSync.leave_player(a, pid)
	var d: Dictionary = bytes_to_var(var_to_bytes(a.to_save()))
	a.free()
	var b := _authority(t)
	b.from_save(d)
	t.check(_ahead(b, b.players[1]).is_empty(), "after a restart nothing waits for the time the game had run before (%s)" % str(_ahead(b, b.players[1])))
	t.check(b.away.has(pid) and NetSync.join_player(b, "Ada", at) == pid and _ahead(b, b.players[pid]).is_empty(),
		"nor for a friend who comes back to the co-op game (%s)" % str(_ahead(b, b.players.get(pid, {}))))
	b.free()


## The spindle turns again at once.
static func _spins(t) -> void:
	var a: GameAuthority = t.authority
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("drop_spindle"))
	t._select("drop_spindle")
	t._give_raw("nettle_stalks", "nettle", "retted", 4)
	t.tick(2000)
	a.players[1]["spin_ms"] = int(a.now_ms.call()) + LATER
	t.check(str(a.request_spin(1).get("reason", "")) == "rate", "a stamp from before the restart stops the spindle")
	LoadReset.restart_clocks(a.players[1])
	t.check(a.request_spin(1).get("ok", false), "with it dropped, the spindle turns at once")
	a.players[1].erase("spin_work")
	t._clear_inv()


static func _leaves(t) -> void:
	var a: GameAuthority = t.authority
	var at: Vector3 = a.players[1]["pos"]
	var pid := NetSync.join_player(a, "Ada", at)
	var box := {"item": Quality.make_stack("storage_basket" if not GameData.item("storage_basket").is_empty() else "basket", 1), "by": 1}
	(box["item"] as Dictionary)["contents"] = [Quality.make_stack("stick", 1)]
	var before: int = a.entities.of_type("storage").size()
	a.players[pid][Lifting.KEY] = box.duplicate(true)
	NetSync.leave_player(a, pid)
	var there: Array = a.entities.of_type("storage")
	t.check(there.size() == before + 1 and not (a.away[pid] as Dictionary).has(Lifting.KEY), "a friend who leaves with a basket in both hands sets it down")
	var e: Dictionary = there.filter(func(x: Dictionary) -> bool: return (x["pos"] as Vector3).distance_to(at) < 3.0 and int(x.get("by", 0)) == 1).back() if there.size() > before else {}
	t.check(not e.is_empty() and ((e["item"] as Dictionary)["contents"] as Array).size() == 1, "with what was in it, where they stood")
	if not e.is_empty():
		a.entities.remove(int(e["id"]))
	NetSync.join_player(a, "Ada", at)
	a.players[pid][Lifting.KEY] = box.duplicate(true)
	NetSync.park_absent(a, [1])
	t.check((a.away[pid] as Dictionary).has(Lifting.KEY) and a.entities.of_type("storage").size() == before, "a load keeps it with them: the land there isn't made yet")
	a.away.erase(pid)


static func _forgets(t) -> void:
	var p := Player.new()
	p._beam_start = {"block": Vector3i.ZERO, "level": 0, "item": "pole"}
	p._queued_work = {"id": 3, "cell": 1, "first": true}
	p.outline_preview = {"id": 3}
	p._beam_pitch = "1_1"
	p.forget()
	t.check(p._beam_start.is_empty() and p._queued_work.is_empty() and p.outline_preview.is_empty() and p._beam_pitch == "1_1",
		"a load ends a half-laid beam and a job half begun, and keeps the pitch chosen with C")
	p.free()
	var g := ProgressGoals.new()
	g.done["hafted"] = true
	g.forget()
	var h := ProgressHints.new(false)
	h.reached["fire"] = true
	h.dismissed["shelter"] = true
	h.forget()
	t.check(g.done.is_empty() and h.reached.is_empty() and h.dismissed.has("shelter"), "goals and hints start from the loaded world, and what was hidden stays hidden")
	var src := (load("res://scripts/main.gd") as GDScript).source_code.get_slice("func _load_save", 1).get_slice("\nfunc ", 0)
	t.check(src.contains("player.forget()") and src.contains("goals.forget()") and src.contains("hints.forget()"), "main does so after every load")
