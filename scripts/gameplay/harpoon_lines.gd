class_name HarpoonLines
extends RefCounted
## The harpoon on a line (asked for by Kyle, 2026-12-24: "a bone harpoon on a
## line for seals and big fish"; Kyle's pick "play it and haul it in").
##
## A thrown harpoon_line (a tool whose throw has `line_m`) that strikes an
## animal and doesn't kill it stays fast in it: the hunter holds the line.
## The animal still flees, but never gets further than the line's length from
## the holder; at the end of the line it pulls, which tires it faster
## (AnimalStamina) and strains the line. Holding right click hauls it in a
## little each beat, more as it tires, taking in line so it can't run back
## out; once it is close and spent it is finished with a strike or thrust. A
## fresh, strong animal pulling hard, or hauled hard, can snap the line: the
## head and line are lost with it and the shaft (a pole) is left in the hand.
## Letting go (another hotbar slot, or walking off past the line) tears the
## head out and the harpoon is left lying where the animal was. A miss is
## hauled back on the line instead of left in the water.
##
## State: the player dict holds "line_to" (the animal's id) and "line_addr"
## (the slot of the harpoon), so clients see whose line runs where
## (HarpoonLineViews); the animal holds "line" {"pid", "len", "strain"}.
## Numbers in data/animals.json "harpoon_line".

static func cfg() -> Dictionary:
	return GameData.animals_cfg("harpoon_line")


## Does this tool throw on a line? Its line's length in metres, or 0.
static func line_m(tool_id: String) -> float:
	return float(ToolDefs.tool_data(tool_id).get("throw", {}).get("line_m", 0.0))


static func is_line_tool(tool_id: String) -> bool:
	return line_m(tool_id) > 0.0


## The animal on pid's line, or {}.
static func held_animal(a: GameAuthority, pid: int) -> Dictionary:
	if not a.players.has(pid) or not a.players[pid].has("line_to"):
		return {}
	return a.entities.get_entity(int(a.players[pid]["line_to"]))


static func holding(a: GameAuthority, pid: int) -> bool:
	return a.players.has(pid) and a.players[pid].has("line_to")


## How much strain the line holds before it snaps: the harpoon's quality
## moves it between snap_q0 and snap_q100 times snap_strain.
static func snap_at(q: float) -> float:
	var c := cfg()
	var qq := 50.0 if q < 0.0 else q
	return float(c.get("snap_strain", 10.0)) * lerpf(float(c.get("snap_q0", 0.7)), float(c.get("snap_q100", 1.3)), qq / 100.0)


## How hard this animal pulls: its full health over pull_hp, clamped.
static func pull_of(e: Dictionary) -> float:
	var c := cfg()
	var hp := float(Animals.spec(str(e["species"])).get("hp", 10.0))
	return clampf(hp / float(c.get("pull_hp", 40.0)), float(c.get("pull_min", 0.25)), float(c.get("pull_max", 4.0)))


## After a line harpoon's throw (Hunting.throw): fasten it in a struck
## animal that lived, or haul a miss (or a kill) back on the line. The
## harpoon stays in the hand either way.
static func after_throw(a: GameAuthority, pid: int, tool_id: String, addr: String, res: Dictionary) -> void:
	var target: Dictionary = {}
	if res.get("hit", false) and not res.get("killed", false) and res.has("target"):
		target = a.entities.get_entity(int(res["target"]))
	if not target.is_empty():
		fasten(a, pid, target, tool_id, addr)
		res["fast"] = int(target["id"])
		return
	if res.get("missed", false) or not res.get("hit", false):
		var back := float(cfg().get("haul_back_s", 1.2))
		a.players[pid]["last_swing"] = int(a.players[pid]["last_swing"]) + int(back * 1000.0)
		a.feedback.emit(pid, "You haul the harpoon back in on its line.")
	res["hauled_back"] = true
	# Show it: the head flies out to where it went and is hauled back over
	# haul_back_s (HarpoonLineViews; Kyle, 2026-12-26: "it won't throw" when
	# nothing could be seen). Kept as plain numbers so a save takes it.
	var end: Vector3 = res.get("fly_end", res.get("land", a.players[pid]["pos"]))
	a.players[pid]["line_cast"] = {"at": [end.x, end.y, end.z], "t": int(a.now_ms.call()), "s": float(cfg().get("haul_back_s", 1.2))}


## The harpoon is fast in `e`: the line runs from pid to it.
static func fasten(a: GameAuthority, pid: int, e: Dictionary, tool_id: String, addr: String) -> void:
	e["line"] = {"pid": pid, "len": line_m(tool_id), "strain": 0.0}
	a.players[pid]["line_to"] = int(e["id"])
	a.players[pid]["line_addr"] = addr
	a.entities.changed(int(e["id"]))
	a.feedback.emit(pid, "The harpoon is fast in the %s. Hold right click to haul it in; strike it once it tires." % Animals.name_of(e).to_lower())


## Clear pid's line. how: "" (the animal is dead and the head is taken back),
## "let_go" (the head tears out: the harpoon is left where the animal is) or
## "snap" (the line breaks: head and line are gone, a pole is left).
static func release(a: GameAuthority, pid: int, how: String) -> void:
	if not a.players.has(pid):
		return
	var p: Dictionary = a.players[pid]
	var e := a.entities.get_entity(int(p.get("line_to", -1)))
	var addr := str(p.get("line_addr", ""))
	p.erase("line_to")
	p.erase("line_addr")
	if not e.is_empty() and e.has("line"):
		e.erase("line")
		a.entities.changed(int(e["id"]))
	if how == "":
		return
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr) if Inventory.valid_address(inv, addr) else null
	if st == null or not is_line_tool(str(st["item"])):
		return
	var nm := Animals.name_of(e).to_lower() if not e.is_empty() else "animal"
	var one := Inventory.remove(inv, addr, 1)
	if how == "snap":
		Inventory.add(inv, Quality.make_stack(str(cfg().get("snap_leaves", "pole")), 1))
		a.feedback.emit(pid, "The line snaps! The %s is gone with the harpoon head; you keep the shaft." % nm)
	else:
		var at: Vector3 = e["pos"] if not e.is_empty() else a.players[pid]["pos"]
		a._spawn_item(one, at)
		a.feedback.emit(pid, "You let go of the line; the harpoon tears out of the %s." % nm)
	a.inventory_changed.emit(pid)


## Each tick: lines whose animal died come home, lines let go are dropped.
static func tick(a: GameAuthority) -> void:
	for pid in a.players:
		var lc = a.players[pid].get("line_cast")
		if lc is Dictionary and int(a.now_ms.call()) - int(lc.get("t", 0)) > 5000:
			a.players[pid].erase("line_cast")   # the cast has been drawn: drop it
		if not a.players[pid].has("line_to"):
			continue
		var e := held_animal(a, int(pid))
		if e.is_empty() or not e.has("line"):
			release(a, int(pid), "")   # killed (a carcass now) or gone: the head comes back with the line
			continue
		var inv := a.inventory(int(pid))
		var st = Inventory.held(inv)
		if st == null or not is_line_tool(str(st["item"])) or Inventory.selected_addr(inv) != str(a.players[pid].get("line_addr", "")):
			release(a, int(pid), "let_go")


## After the animal's own step (Animals.step_all): keep it on the line,
## strain the line and tire it while it pulls at the end.
static func after_step(a: GameAuthority, e: Dictionary, prev: Vector3, dt: float) -> void:
	var ln: Dictionary = e["line"]
	var pid := int(ln["pid"])
	if not a.players.has(pid) or int(a.players[pid].get("line_to", -1)) != int(e["id"]):
		e.erase("line")
		return
	var c := cfg()
	var holder: Vector3 = a.players[pid]["pos"]
	var length := float(ln["len"])
	var now: Vector3 = e["pos"]
	var d := now.distance_to(holder)
	if prev.distance_to(holder) > length + float(c.get("tear_slack_m", 3.0)):
		release(a, pid, "let_go")   # the hunter walked off: the head tears out
		return
	var at_end := d >= length - 0.3
	if d > length and d > prev.distance_to(holder):
		e["pos"] = prev   # the line holds it
		a.entities.moved(int(e["id"]))
	var strain := float(ln["strain"])
	if at_end and str(e.get("state", "")) == "flee":
		var lvl := AnimalStamina.level(e)
		strain += dt * float(c.get("pull_strain_s", 0.6)) * lvl * pull_of(e)
		var extra := dt / AnimalStamina.run_s(str(e["species"])) * float(c.get("struggle_drain", 1.0))
		e["stam"] = clampf(lvl - extra, 0.0, 1.0)
		e["stam_h"] = a.clock.hours
	else:
		strain = maxf(0.0, strain - dt * float(c.get("slack_ease_s", 0.8)))
	ln["strain"] = strain
	if strain >= snap_at(_q(a, pid)):
		release(a, pid, "snap")


## The held line harpoon's quality, or -1.
static func _q(a: GameAuthority, pid: int) -> float:
	var st = Inventory.get_slot(a.inventory(pid), str(a.players[pid].get("line_addr", "")))
	return float(st.get("q", -1.0)) if st != null else -1.0


## Hold right click with the line out: haul the animal in a beat. It comes
## haul_fresh_m when fresh to haul_spent_m when spent, the line taken in
## behind it; hauling a fresh, strong one strains the line.
static func haul(a: GameAuthority, pid: int) -> Dictionary:
	var e := held_animal(a, pid)
	if e.is_empty() or not e.has("line"):
		release(a, pid, "")
		return a._fail(pid, "")
	var c := cfg()
	if not a._rate_ok(pid, float(c.get("haul_s", 0.35))):
		return {"ok": false, "reason": "rate"}
	var holder: Vector3 = a.players[pid]["pos"]
	var pos: Vector3 = e["pos"]
	var to := holder - pos
	var d := to.length()
	var ln: Dictionary = e["line"]
	var res := {"ok": true, "action": "haul", "target": int(e["id"])}
	var near_m := float(c.get("close_m", 1.6))
	if d <= near_m:
		ln["len"] = near_m
		res["close"] = true
		a.feedback.emit(pid, "The %s is at your feet: strike it." % Animals.name_of(e).to_lower())
		return res
	var spent := AnimalStamina.spent(e)
	var m := minf(lerpf(float(c.get("haul_fresh_m", 0.25)), float(c.get("haul_spent_m", 1.2)), spent), d - near_m)
	var flat := Vector3(to.x, 0.0, to.z)
	var step := flat.normalized() * m if flat.length() > 0.01 else Vector3.ZERO
	var nxt := pos + step
	if Animals._water_at(a, nxt):
		# In the water it comes up toward the surface as it comes in.
		nxt.y = minf(pos.y + 0.2, maxf(pos.y, holder.y - 0.6))
	else:
		var gy := a.world.ground_height_at(nxt.x, nxt.z, pos.y + 1.6)
		if gy > pos.y + float(c.get("bank_m", 1.1)):
			res["caught"] = true
			a.feedback.emit(pid, "The %s is caught against the bank." % Animals.name_of(e).to_lower())
			return res
		nxt.y = gy   # dragged out onto the shore
	e["pos"] = nxt
	a.entities.moved(int(e["id"]))
	ln["len"] = maxf(near_m, minf(float(ln["len"]), nxt.distance_to(holder) + 0.2))
	ln["strain"] = float(ln["strain"]) + float(c.get("haul_strain", 0.5)) * AnimalStamina.level(e) * pull_of(e)
	res["moved_m"] = m
	if float(ln["strain"]) >= snap_at(_q(a, pid)):
		release(a, pid, "snap")
		res["snapped"] = true
	return res

