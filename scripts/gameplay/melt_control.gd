class_name MeltControl
extends RefCounted
## More controlled smelting (bronze step 7; Block, question 4411 (c),
## 2026-12-24: both). Numbers in data/metal.json "smelting" "pour_heat" and
## "dross".
## - Pour heat: a casting comes out best poured a good way above the bath's
##   melting point (Smelting.melt_point). Just molten it sets before it fills
##   the mould (a misrun); far too hot it comes out gassy and pitted. The
##   crucible's line and the pour say which (heat_text), and the bellows,
##   the fuel and waiting move it.
## - Dross: copper smelted from ore in the crucible carries dross on the
##   melt, kept as the crucible's "dross_kg" (the kilograms of metal it came
##   with). Its share of the metal costs a pour quality (q_loss); a stick
##   right-clicked onto the fire while the metal is molten rakes it off
##   (skim). Native copper, ingots, bars and the shaft's cakes are clean.
## Called from Smelting (step, pour, describe, use) and PlaceUses.


static func heat_cfg() -> Dictionary:
	return Smelting.cfg().get("pour_heat", {})


static func dross_cfg() -> Dictionary:
	return Smelting.cfg().get("dross", {})


## Degrees the bath stands above its melting point (negative when set).
static func over_c(cr: Dictionary) -> float:
	return float(cr.get("t", 0.0)) - Smelting.melt_point(cr)


## The casting's quality multiplier for a pour at this heat over the melt.
static func heat_q(over: float) -> float:
	var pts: Array = heat_cfg().get("q_by_over", [])
	if pts.is_empty():
		return 1.0
	if over <= float(pts[0][0]):
		return float(pts[0][1])
	for i in range(1, pts.size()):
		var lo: Array = pts[i - 1]
		var hi: Array = pts[i]
		if over <= float(hi[0]):
			return lerpf(float(lo[1]), float(hi[1]), (over - float(lo[0])) / maxf(float(hi[0]) - float(lo[0]), 0.0001))
	return float(pts[pts.size() - 1][1])


## How the pouring heat reads: "at a good pouring heat".
static func heat_text(over: float) -> String:
	for w in heat_cfg().get("words", []):
		if over <= float(w["max"]):
			return str(w["text"])
	return ""


## Whether this ore piece leaves dross on the melt when it smelts.
static func drossy(item_id: String) -> bool:
	return (dross_cfg().get("items", []) as Array).has(item_id)


## Note the copper an ore piece just smelted into the pool.
static func add_dross(cr: Dictionary, item_id: String, kg: float) -> void:
	if drossy(item_id) and kg > 0.0:
		cr["dross_kg"] = float(cr.get("dross_kg", 0.0)) + kg


## The share of the crucible's metal that still carries dross (0 to 1).
static func dross_share(cr: Dictionary) -> float:
	var d := float(cr.get("dross_kg", 0.0))
	if d <= 0.0001:
		return 0.0
	var kg := Smelting.bath_kg(cr) + float(cr.get("pool", 0.0))
	return 1.0 if kg <= 0.0001 else clampf(d / kg, 0.0, 1.0)


## The casting's quality multiplier for the dross left on the melt.
static func dross_q(cr: Dictionary) -> float:
	return 1.0 - float(dross_cfg().get("q_loss", 0.0)) * dross_share(cr)


## A pour of kg takes its share of the dross with it.
static func pour_took(cr: Dictionary, kg: float) -> void:
	var d := float(cr.get("dross_kg", 0.0))
	if d <= 0.0:
		return
	d = maxf(0.0, d - kg * dross_share(cr))
	if d < 0.001 or Smelting.bath_kg(cr) + float(cr.get("pool", 0.0)) <= 0.001:
		cr.erase("dross_kg")
	else:
		cr["dross_kg"] = d


## Whether a right-click of this item on this fire skims the melt.
static func wants_skim(item_id: String, e: Dictionary) -> bool:
	if not (dross_cfg().get("skim_with", []) as Array).has(item_id):
		return false
	var cr := Smelting.crucible_of(e)
	return Smelting.molten(cr) and dross_share(cr) > 0.0


## Rake the dross off the molten metal with a stick; the stick chars away.
static func skim(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var cr := Smelting.crucible_of(e)
	if not Smelting.molten(cr):
		return a._fail(pid, "Skim the dross off once the metal is molten.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, float(dross_cfg().get("skim_s", 1.0))):
		return {"ok": false, "reason": "rate"}
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	var name := ItemDefs.item_name(str(st["item"])).to_lower()
	Inventory.remove(inv, addr, 1)
	cr.erase("dross_kg")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You rake the dross off the %s with the %s and knock it into the ashes. The %s chars away; the melt shines clean." % [Smelting.metal_word(cr), name, name])
	return {"ok": true, "action": "skim", "id": id}


## The crucible's line on its heat and dross while molten ("" when set).
static func describe(cr: Dictionary) -> String:
	if not Smelting.molten(cr):
		return ""
	var s := "  The melt is %s." % heat_text(over_c(cr))
	if dross_share(cr) > 0.0:
		s += "  Dross from the ore floats on it: skim it off with a stick before you pour."
	return s
