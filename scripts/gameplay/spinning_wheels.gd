class_name SpinningWheels
extends RefCounted
## The great wheel (Block, 2026-12-21, question 1490: a hand-turned spinning
## wheel, built only with a copper adze or axe, like the mills). It is placed
## storage (`spinning_wheel`, container rack "wheel": its distaff keeps fibre
## to spin and spun thread to ply), drawn by SpinningWheelModel.
##
## Hold right click at the wheel with an empty hand: each turn of the wheel
## (`request_wheel_spin`) draws out the first fibre on its distaff, or the
## first fibre you carry, and every `strokes` turns finishes a thread, as the
## drop spindle does (Spinning) but with fewer, quicker turns and a better,
## more even thread (`q_mult`), let go for a moment part way (SpinRhythm). With no fibre to spin and two spun threads on
## the distaff (or carried), the wheel plies them into twine (`ply_strokes`
## turns, Twisting's twine without the clicking). You have to stand at it
## (within `reach_m`), with both hands free. Progress is the player's
## "wheel_work" ({id, item, n, ply}), saved with the player like "spin_work". The wheel
## entity counts its turns ("turns") so every player sees it go round.

const KIND := "spin"


static func is_wheel(e: Dictionary) -> bool:
	return e.get("type", "") == "storage" and Storage.rack_of(e) in ["wheel", "treadle_wheel"]


static func is_treadle(e: Dictionary) -> bool:
	return e.get("type", "") == "storage" and Storage.rack_of(e) == "treadle_wheel"


static func cfg(e: Dictionary) -> Dictionary:
	return GameData.item(str(e.get("item", {}).get("item", ""))).get("wheel", {})


## What the wheel spins next: {"from": "wheel" or "carried", "at": slot index
## or inventory address, "item", "ply": bool}, {"why": reason} or {}.
static func source(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	var why := ""
	var slots := Storage.contents(e)
	for i in slots.size():
		var st = slots[i]
		if st == null:
			continue
		var r := _fibre_ok(st)
		if r == "":
			return {"from": "wheel", "at": i, "item": str(st["item"]), "ply": false}
		if why == "" and r != "-":
			why = r
	var inv := a.inventory(pid)
	var carried := Spinning.source(inv)
	if carried.has("addr"):
		return {"from": "carried", "at": str(carried["addr"]), "item": str(carried["item"]), "ply": false}
	if why == "" and carried.has("why"):
		why = str(carried["why"])
	# Nothing to spin: ply two threads into twine.
	for i in slots.size():
		var st = slots[i]
		if st != null and str(st["item"]) == "thread" and int(st["count"]) >= 2:
			return {"from": "wheel", "at": i, "item": "thread", "ply": true}
	for addr in Inventory.addresses(inv):
		if addr.begins_with("store:"):
			continue
		var st = Inventory.get_slot(inv, addr)
		if st != null and str(st["item"]) == "thread" and int(st["count"]) >= 2:
			return {"from": "carried", "at": addr, "item": "thread", "ply": true}
	return {} if why == "" else {"why": why}


## "" when the stack can be spun now, "-" when it isn't fibre, else why not.
static func _fibre_ok(st: Dictionary) -> String:
	var d := Spinning.spin_def(str(st["item"]))
	if d.is_empty():
		return "-"
	if int(st["count"]) < int(d.get("per", 1)):
		return "You need %d %s to spin a thread." % [int(d.get("per", 1)), ItemDefs.item_name(str(st["item"])).to_lower()]
	if d.has("needs") and Spinning._condition_of(st) != str(d["needs"]):
		return str(d.get("say", "That fibre isn't ready to spin yet."))
	return ""


static func strokes_needed(e: Dictionary, ply: bool) -> int:
	var c := cfg(e)
	var n := float(c.get("ply_strokes", 3)) if ply else float(c.get("strokes", 4))
	return maxi(2, ceili(n / Quality.tool_speed(float(e["item"].get("q", 50.0)))))


## Hold right click at a wheel: one turn of it.
static func turn(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var e := a.entities.get_entity(id)
	if e.is_empty() or not is_wheel(e):
		return a._fail(pid, "That isn't a spinning wheel.")
	var c := cfg(e)
	if a._eye(pid).distance_to(e["pos"]) > float(c.get("reach_m", 2.2)) + 0.75:
		return a._fail(pid, "Stand at the wheel to spin.")
	if Inventory.held(a.inventory(pid)) != null:
		return a._fail(pid, "Spinning at the wheel takes both hands: one turns the wheel, the other draws out the fibre. Select an empty hotbar slot.")
	var busy := Hands.busy_reason(a, pid, ToolDefs.HAND, "spinning")
	if busy != "":
		return a._fail(pid, busy)
	var src := source(a, pid, e)
	if src.has("why"):
		return a._fail(pid, str(src["why"]))
	if src.is_empty():
		return a._fail(pid, "Put fibre on the wheel (right-click it onto the wheel) or carry some: retted nettle, flax or milkweed stalks, willow rods or raw wool. Two spun threads twist together into twine.")
	var p: Dictionary = a.players[pid]
	var now: int = a.now_ms.call()
	var gap := int(float(c.get("stroke_s", 0.45)) * 1000.0 * float(p.get("rate_slack", 0.9)))
	if now - int(p.get("wheel_ms", -100000)) < gap:
		return {"ok": false, "reason": "rate"}
	var rested := now - int(p.get("wheel_ms", now))
	p["wheel_ms"] = now
	var w: Dictionary = p.get("wheel_work", {})
	if w.is_empty() or int(w.get("id", -1)) != id or str(w.get("item", "")) != str(src["item"]) or bool(w.get("ply", false)) != bool(src["ply"]):
		w = {"id": id, "item": src["item"], "ply": src["ply"], "n": 0}
	var need := strokes_needed(e, bool(src["ply"]))
	if not bool(src["ply"]):
		SpinRhythm.turn(w, need, a.skill_level(pid, KIND), rested, float(c.get("stroke_s", 0.45)))
	w["n"] = int(w["n"]) + 1
	p["wheel_work"] = w
	e["turns"] = int(e.get("turns", 0)) + 1   # the wheel goes round for everyone
	a.entities.changed(id)
	if int(w["n"]) < need:
		return {"ok": true, "action": "wheel_spin", "progress": float(w["n"]) / float(need)}
	p.erase("wheel_work")
	return _finish(a, pid, id, e, src, w)


static func _take(a: GameAuthority, pid: int, id: int, e: Dictionary, src: Dictionary, n: int) -> Dictionary:
	if str(src["from"]) == "wheel":
		var slots := Storage.contents(e)
		var st: Dictionary = (slots[int(src["at"])] as Dictionary).duplicate(true)
		var left := int(slots[int(src["at"])]["count"]) - n
		if left <= 0:
			slots[int(src["at"])] = null
		else:
			slots[int(src["at"])]["count"] = left
		a.entities.changed(id)
		return st
	var inv := a.inventory(pid)
	var st2: Dictionary = (Inventory.get_slot(inv, str(src["at"])) as Dictionary).duplicate(true)
	Inventory.remove(inv, str(src["at"]), n)
	return st2


static func _finish(a: GameAuthority, pid: int, id: int, e: Dictionary, src: Dictionary, w: Dictionary) -> Dictionary:
	var c := cfg(e)
	var lv := a.skill_level(pid, KIND)
	var mods := [Skills.quality_mod(lv), float(c.get("q_mult", 1.08))]
	var out: Dictionary
	if bool(src["ply"]):
		var th := _take(a, pid, id, e, src, 2)
		var parts: Array = th.get("state", {}).get("parts", [])
		var mat := str(parts[0]["material"]) if not parts.is_empty() else "nettle"
		out = Quality.make_stack("twine", 1, [{"material": mat, "condition": "retted", "q": float(th.get("q", 50.0))}], mods)
	else:
		var d := Spinning.spin_def(str(src["item"]))
		_take(a, pid, id, e, src, int(d.get("per", 1)))
		out = Quality.make_stack("thread", 1, [{"material": str(d["material"]), "condition": str(d.get("condition", "retted"))}], mods)
	SpinRhythm.finish(out, w)
	Workpieces._practice(a, pid, KIND, float(Skills.cfg()["xp_per_finish"]))
	Workpieces._give_or_drop(a, pid, out, a.players[pid]["pos"])
	var fibre_name := str(GameData.material(Cords.fibre(out)).get("name", Cords.fibre(out))).to_lower()
	var wheel_name := "The treadle wheel" if is_treadle(e) else "The wheel"
	a.feedback.emit(pid, "%s %s a %s %s of %s.%s" % [wheel_name, "twists" if bool(src["ply"]) else "spins", Quality.tier(float(out["q"])).to_lower(),
		"twine" if bool(src["ply"]) else "thread", fibre_name, SpinRhythm.said(w)])
	Journal.made(a, pid, str(out["item"]))
	a.inventory_changed.emit(pid)
	return {"ok": true, "action": "wheel_spun", "item": out["item"], "material": Cords.fibre(out), "q": float(out["q"]), "even": SpinRhythm.quality(w) >= 1.0}


## 0-1 through the thread being spun at a wheel, or -1.
static func progress_of(a: GameAuthority, pid: int) -> float:
	var w: Dictionary = a.players.get(pid, {}).get("wheel_work", {})
	if w.is_empty():
		return -1.0
	var e := a.entities.get_entity(int(w.get("id", -1)))
	if e.is_empty():
		return -1.0
	return float(w["n"]) / float(strokes_needed(e, bool(w.get("ply", false))))
