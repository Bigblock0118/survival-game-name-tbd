class_name Spinning
extends RefCounted
## Spinning thread on the drop spindle (question 332, answered by Block
## 2026-12-18: spinning and weaving cloth "soon"; first draft, Block's choice of
## how it plays is question 570). Hold right click with a drop spindle in hand
## and carried fibre is drawn out and twisted into thread a turn at a time.
## You can walk while you spin, as people did. Spinning takes both hands, so
## the off-hand must be free.
##
## A fibre item's "spin" block in data/items.json says what it spins into:
##   per        fibre items used for one thread
##   material   the thread's material (nettle, willow_bast, wool)
##   condition  the thread's condition
##   needs      the fibre's own condition it must have first ("retted": nettle
##              stalks are left on the ground a day before they spin), with
##              "say" as the reason when it doesn't
## The spindle's "spindle" block: stroke_s (real seconds a turn), strokes (turns
## a thread at quality 50: a better spindle spins faster), wear (durability a
## thread). Thread quality comes from its material and condition (role "yarn")
## with the Spinning skill's quality bonus, and letting go for a moment as the
## thread fills keeps it even (SpinRhythm). Progress is kept in the player's
## "spin_work", saved with the player: a half-spun thread carries on after a
## load.

const KIND := "spin"


static func is_spindle(item_id: String) -> bool:
	return GameData.item(item_id).has("spindle")


static func spindle_cfg(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("spindle", {})


static func spin_def(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("spin", {})


static func can_spin(item_id: String) -> bool:
	return not spin_def(item_id).is_empty()


## The fibre a stack is made of now, in the condition a "needs" asks about.
static func _condition_of(st: Dictionary) -> String:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	return "" if parts.is_empty() else str(parts[0].get("condition", ""))


## The first carried fibre that can be spun now: {"addr", "item"}, or
## {"why"} with the reason none can (unretted nettle), or {} when there is none.
static func source(inv: Dictionary) -> Dictionary:
	var why := ""
	for addr in Inventory.addresses(inv):
		if addr.begins_with("store:"):
			continue
		var st = Inventory.get_slot(inv, addr)
		if st == null:
			continue
		var item := str(st["item"])
		var d := spin_def(item)
		if d.is_empty():
			continue
		if int(st["count"]) < int(d.get("per", 1)):
			if why == "":
				why = "You need %d %s to spin a thread." % [int(d.get("per", 1)), ItemDefs.item_name(item).to_lower()]
			continue
		if d.has("needs") and _condition_of(st) != str(d["needs"]):
			if why == "":
				why = str(d.get("say", "That fibre isn't ready to spin yet."))
			continue
		return {"addr": addr, "item": item}
	return {} if why == "" else {"why": why}


## Turns a thread takes with this spindle (fewer with a better one).
static func strokes_needed(st: Dictionary) -> int:
	var c := spindle_cfg(str(st["item"]))
	return maxi(2, ceili(float(c.get("strokes", 8)) / Quality.tool_speed(float(st.get("q", 50.0)))))


## Hold right click: one turn of the spindle. Every strokes_needed turns a
## thread is finished from the first carried fibre.
static func stroke(a: GameAuthority, pid: int) -> Dictionary:
	var inv := a.inventory(pid)
	var addr := Inventory.selected_addr(inv)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not is_spindle(str(st["item"])):
		return a._fail(pid, "Hold a drop spindle in your hand (select it on the hotbar) to spin.")
	var busy := Hands.busy_reason(a, pid, ToolDefs.HAND, "spinning")
	if busy != "":
		return a._fail(pid, busy)
	var src := source(inv)
	if src.has("why"):
		return a._fail(pid, str(src["why"]))
	if src.is_empty():
		return a._fail(pid, "Carry fibre to spin: retted nettle stalks, willow rods (for their inner bark) or raw wool.")
	var c := spindle_cfg(str(st["item"]))
	var p: Dictionary = a.players[pid]
	var now: int = a.now_ms.call()
	var gap := int(float(c.get("stroke_s", 0.7)) * 1000.0 * float(p.get("rate_slack", 0.9)))
	if now - int(p.get("spin_ms", -100000)) < gap:
		return {"ok": false, "reason": "rate"}
	var rested := now - int(p.get("spin_ms", now))
	p["spin_ms"] = now
	var w: Dictionary = p.get("spin_work", {})
	if w.is_empty() or str(w.get("item", "")) != str(src["item"]) or str(w.get("addr", "")) != addr:
		w = {"item": src["item"], "addr": addr, "n": 0}
	var need := strokes_needed(st)
	SpinRhythm.turn(w, need, a.skill_level(pid, KIND), rested, float(c.get("stroke_s", 0.7)))
	w["n"] = int(w["n"]) + 1
	p["spin_work"] = w
	if int(w["n"]) < need:
		return {"ok": true, "action": "spin", "progress": float(w["n"]) / float(need)}
	p.erase("spin_work")
	return _finish(a, pid, addr, st, src, w)


static func _finish(a: GameAuthority, pid: int, addr: String, spindle: Dictionary, src: Dictionary, w: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var d := spin_def(str(src["item"]))
	Inventory.remove(inv, str(src["addr"]), int(d.get("per", 1)))
	var lv := a.skill_level(pid, KIND)
	var thread := Quality.make_stack("thread", 1, [{"material": str(d["material"]), "condition": str(d.get("condition", "retted"))}],
		[Skills.quality_mod(lv)])
	SpinRhythm.finish(thread, w)
	Workpieces._practice(a, pid, KIND, float(Skills.cfg()["xp_per_finish"]))
	Workpieces._give_or_drop(a, pid, thread, a.players[pid]["pos"])
	var res := {"ok": true, "action": "spun", "material": str(d["material"]), "q": float(thread["q"]), "even": SpinRhythm.quality(w) >= 1.0}
	if Durability.wear(spindle, float(spindle_cfg(str(spindle["item"])).get("wear", 1.0))):
		var left := Salvage.broken_tool(a, spindle)
		Inventory._put(inv, addr, null if left.is_empty() else left)
		res["broke"] = spindle["item"]
		a.feedback.emit(pid, "Your drop spindle's shaft snapped%s." % ("" if left.is_empty() else ", but the whorl is whole"))
	else:
		a.feedback.emit(pid, "You spin a %s thread of %s.%s" % [Quality.tier(float(thread["q"])).to_lower(),
			str(GameData.material(str(d["material"])).get("name", d["material"])).to_lower(), SpinRhythm.said(w)])
	Journal.made(a, pid, "thread")
	a.inventory_changed.emit(pid)
	return res


## Show only the action under the held button. A different wheel or a
## different hotbar slot can have a suspended thread of its own.
static func held_progress(a: GameAuthority, pid: int, target: Dictionary) -> float:
	var inv := a.inventory(pid)
	var p: Dictionary = a.players[pid]
	if Inventory.held(inv) != null:
		if p.get("spin_work", {}).get("addr", "") == Inventory.selected_addr(inv) and RightClick.target_type(a, target) != "storage":
			return progress_of(a, pid)
	elif target.get("kind", "") == "entity" and int(target["id"]) == int(p.get("wheel_work", {}).get("id", -1)):
		return SpinningWheels.progress_of(a, pid)
	return -1.0


## Fraction of a thread on the spindle.
static func progress_of(a: GameAuthority, pid: int) -> float:
	var w: Dictionary = a.players.get(pid, {}).get("spin_work", {})
	if w.is_empty():
		return -1.0
	var st = Inventory.get_slot(a.inventory(pid), str(w.get("addr", "")))
	if st == null or not is_spindle(str(st["item"])):
		return -1.0
	return float(w["n"]) / float(strokes_needed(st))
