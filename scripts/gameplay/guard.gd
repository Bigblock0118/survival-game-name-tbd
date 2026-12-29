class_name Guard
extends RefCounted
## Shields and armour (asked for by Kyle, 2026-12-28; first draft;
## docs/design/weapons.md).
##
## A shield is held in the off-hand (Hands), so it goes with a one-handed
## weapon and never with a spear, an axe or a bow. Holding right click raises
## it: a blow, bite, arrow or thrown thing from within its arc in front of the
## player then loses the shield's "stop" share, and the shield wears for what
## it stopped. Striking opens the guard for a moment (guard.open_s), and
## walking behind it is slow. Worn armour ("armour" on a garment) takes its
## share of what gets past, from any side, and wears too.
##
## The host decides: players[pid]["guard"] is what the player asks for
## (request_guard), `is_up` whether it counts now. Every blow that hurts a
## player by a hit goes through `take`; cold, falls, fire and stings don't.
## Numbers: data/survival.json "guard", and "guard" / "armour" on the items.


static func cfg() -> Dictionary:
	return Survival.cfg("guard")


static func is_shield(item_id: String) -> bool:
	return GameData.item(item_id).has("guard")


## The shield in player `pid`'s off-hand, or null.
static func shield(a: GameAuthority, pid: int) -> Variant:
	var off = Hands.offhand(a, pid)
	return off if off != null and is_shield(str(off["item"])) else null


## Whether the player could raise a shield now: one in the off-hand, and
## nothing in the main hand that takes both.
static func able(a: GameAuthority, pid: int) -> bool:
	if not a.players.has(pid) or shield(a, pid) == null or a._asleep(pid) or Lifting.is_lifting(a, pid):
		return false
	var st = Inventory.held(a.inventory(pid))
	return st == null or not Hands.two_handed(str(st["item"]))


## Whether a right click raises the shield instead of its usual work: with an
## empty hand or a weapon that isn't thrown or shot, and not aimed at
## something that takes what is held or at a thing lying on the ground.
## Shift+right click keeps the old right click.
static func wants(a: GameAuthority, pid: int, target: Dictionary, shift: bool) -> bool:
	if shift or not able(a, pid) or RightClick.picks_up(a, target, false):
		return false
	var st = Inventory.held(a.inventory(pid))
	if st == null:
		return not RightClick.target_takes(a, target)
	var item := str(st["item"])
	return Hunting.can_strike(item) and not Hunting.can_throw(item) and not Hunting.can_shoot(item) and not RightClick.target_takes(a, target)


static func set_up(a: GameAuthority, pid: int, on: bool) -> Dictionary:
	if not a.players.has(pid):
		return {"ok": false}
	a.players[pid]["guard"] = on and able(a, pid)
	return {"ok": true, "action": "guard", "guard": a.players[pid]["guard"]}


## Whether the shield is up and counts: asked for, still possible, and not
## opened by the player's own last blow.
static func is_up(a: GameAuthority, pid: int) -> bool:
	if not a.players.has(pid) or not bool((a.players[pid] as Dictionary).get("guard", false)) or not able(a, pid):
		return false
	return int(a.now_ms.call()) - int(a.players[pid]["last_swing"]) >= int(float(cfg()["open_s"]) * 1000.0)


static func walk_mult(a: GameAuthority, pid: int) -> float:
	return float(cfg()["walk"]) if bool((a.players[pid] as Dictionary).get("guard", false)) and able(a, pid) else 1.0


## Whether `from` lies within `arc_deg` of the way player `pid` faces.
static func in_front(a: GameAuthority, pid: int, from: Vector3, arc_deg: float) -> bool:
	var p: Dictionary = a.players[pid]
	var to := from - (p["pos"] as Vector3)
	to.y = 0.0
	if to.length() < 0.05:
		return true
	var facing := Basis(Vector3.UP, float(p.get("yaw", 0.0))) * Vector3.FORWARD
	return facing.angle_to(to.normalized()) <= deg_to_rad(arc_deg) * 0.5


## The share of a blow the worn armour stops, all pieces together.
static func armour_share(a: GameAuthority, pid: int) -> float:
	var s := 0.0
	for st in a.inventory(pid).get("worn", []):
		if st != null:
			s += float((GameData.item(str(st["item"])).get("armour", {}) as Dictionary).get("stop", 0.0))
	return minf(s, float(cfg()["armour_most"]))


## A blow of `dmg` from `from` reaches player `pid`: what is left of it after
## the raised shield and the armour, which wear for what they stopped.
## Returns {"dmg", "shield": the shield took part of it, "note": words to add
## to what the player is told, starting with a space, or ""}.
static func take(a: GameAuthority, pid: int, dmg: float, from: Vector3) -> Dictionary:
	var out := {"dmg": dmg, "shield": false, "note": ""}
	if dmg <= 0.0 or not a.players.has(pid):
		return out
	if is_up(a, pid):
		var st: Dictionary = shield(a, pid)
		var g: Dictionary = GameData.item(str(st["item"]))["guard"]
		if in_front(a, pid, from, float(g["arc_deg"])):
			var stopped := dmg * float(g["stop"])
			out["dmg"] = dmg - stopped
			out["shield"] = true
			var nm := ItemDefs.item_name(str(st["item"])).to_lower()
			out["note"] = " Your %s took most of it." % nm
			_ensure_dur(st)
			if Durability.wear(st, stopped * float(g["wear_per_damage"])):
				a.inventory(pid)["offhand"][0] = null
				a.players[pid]["guard"] = false
				out["note"] = " Your %s broke under the blow." % nm
			a.inventory_changed.emit(pid)
	var share := armour_share(a, pid)
	if share > 0.0:
		_wear_armour(a, pid, float(out["dmg"]))
		out["dmg"] = float(out["dmg"]) * (1.0 - share)
	return out


static func _ensure_dur(st: Dictionary) -> void:
	if not st.has("dur"):
		Durability.init(st)


static func _wear_armour(a: GameAuthority, pid: int, dmg: float) -> void:
	var worn: Array = a.inventory(pid).get("worn", [])
	for i in worn.size():
		var st = worn[i]
		if st == null:
			continue
		var ar: Dictionary = GameData.item(str(st["item"])).get("armour", {})
		if ar.is_empty():
			continue
		_ensure_dur(st)
		if Durability.wear(st, dmg * float(ar["stop"]) * float(ar["wear_per_damage"])):
			worn[i] = null
			a.feedback.emit(pid, "Your %s is cut to pieces and falls off." % ItemDefs.item_name(str(st["item"])).to_lower())
	a.inventory_changed.emit(pid)


## What an item's description says about a shield or armour (item details).
static func describe(item_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := GameData.item(item_id)
	if d.has("guard"):
		out.append("Held in your off-hand (F) and raised with right click: stops %s of a blow from the front" % Percent.of(float(d["guard"]["stop"])))
	if d.has("armour"):
		out.append("Armour: stops %s of every blow" % Percent.of(float(d["armour"]["stop"])))
	return out


## GameData's check of the numbers.
static func validate(db: Dictionary, errors: Array[String]) -> void:
	var c: Dictionary = (db["survival"] as Dictionary).get("guard", {})
	for k in ["open_s", "walk", "armour_most"]:
		if not c.has(k):
			errors.append("survival.json guard: missing '%s'" % k)
	for iid in db["items"]:
		var d: Dictionary = db["items"][iid]
		if d.has("guard"):
			var g: Dictionary = d["guard"]
			if not _share(g.get("stop", -1.0)) or float(g.get("arc_deg", 0.0)) <= 0.0 or float(g.get("arc_deg", 0.0)) > 360.0 or float(g.get("wear_per_damage", -1.0)) < 0.0 or bool(d.get("two_handed", false)):
				errors.append("item %s: guard needs stop 0 to 1, arc_deg up to 360, wear_per_damage, and a one-handed item" % iid)
		if d.has("armour"):
			var ar: Dictionary = d["armour"]
			if not _share(ar.get("stop", -1.0)) or float(ar.get("wear_per_damage", -1.0)) < 0.0 or not d.has("wear"):
				errors.append("item %s: armour needs stop 0 to 1, wear_per_damage, and a wear slot" % iid)


static func _share(v) -> bool:
	return float(v) >= 0.0 and float(v) <= 1.0
