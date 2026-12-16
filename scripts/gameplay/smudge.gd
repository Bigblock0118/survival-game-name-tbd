class_name Smudge
extends RefCounted
## Smudge fires (M4.1 grass uses, decided by Block: "green grass on a fire as a
## smudge, to smoke hides and fish and keep insects off"). Fresh cut grass
## right-clicked onto a burning or glowing fire smoulders: the fire records
## "smudge_until" (game hours). While it lasts, drying racks in that fire's
## smoke (Smoking) smoke faster and at a clean, steady quality. Biting insects
## don't exist yet; when they come, they should keep away from a smudge.
## Numbers in data/fire.json smoke.smudge. Called through GameAuthority.


static func cfg() -> Dictionary:
	return Smoking.cfg().get("smudge", {})


static func _condition(st: Dictionary) -> String:
	var parts: Array = st.get("state", {}).get("parts", [])
	if not parts.is_empty():
		return str(parts[0].get("condition", ""))
	var dp: Array = GameData.item(st["item"]).get("parts", [])
	return "" if dp.is_empty() else str(dp[0].get("default_condition", ""))


## Green (fresh) cut grass onto a fire that is going.
static func wants(e: Dictionary, st: Dictionary) -> bool:
	return st.get("item", "") == "cut_grass" and _condition(st) == "fresh" and e.get("stage", "") in ["kindling", "fuel", "embers"]


static func active(f: Dictionary, now_h: float) -> bool:
	return not f.is_empty() and float(f.get("smudge_until", -1.0)) > now_h


static func rate_mult() -> float:
	return float(cfg().get("rate_mult", 1.0))


static func quality() -> float:
	return float(cfg().get("quality", 80.0))


## Right-click green grass onto the fire: one bundle smoulders.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var now := a.clock.hours
	var c := cfg()
	var until := maxf(float(e.get("smudge_until", now)), now)
	if until - now >= float(c["max_h"]):
		return a._fail(pid, "The fire is already smothered in green grass; more would put it out.")
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	e["smudge_until"] = until + float(c["hours_per_grass"])
	a.entities.changed(id)
	a.feedback.emit(pid, "The green grass smoulders into thick white smoke (about %d game minutes of smudge). Hides and fish on a rack beside it smoke faster." % roundi((float(e["smudge_until"]) - now) * 60.0))
	return {"ok": true, "action": "smudge", "id": id, "until": e["smudge_until"]}


static func describe(f: Dictionary, now_h: float) -> String:
	if not active(f, now_h):
		return ""
	return "Smudging: thick smoke for about %d more game minutes." % ceili((float(f["smudge_until"]) - now_h) * 60.0)
