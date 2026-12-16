class_name Resin
extends RefCounted
## Spruce resin and pitch glue (Milestone 4, decided by Block): resin is
## scraped off standing spruces with a sharp flake, then warmed with wood ash
## beside a fire's embers into pitch (a steps recipe whose stages need a fire,
## "fire": true). Pitch is an optional glue step in hafting that raises the
## tool's quality (a stage with "optional": true and "glue": its modifier).
## Called through the authority. Numbers in data/items.json (spruce_resin's
## "scrape").


static func scrape_cfg() -> Dictionary:
	return GameData.item("spruce_resin").get("scrape", {})


static func scrapes(e: Dictionary) -> bool:
	return e.get("type", "") == "tree" and e.get("species", "") == scrape_cfg().get("species", "")


## Resin on this tree now: it weeps back one lump per regrow_hours of game
## time since it was last scraped, up to per_tree.
static func left(a: GameAuthority, e: Dictionary) -> int:
	var c := scrape_cfg()
	var per := int(c["per_tree"])
	if not e.has("resin"):
		return per
	var back := floori((a.clock.hours - float(e.get("resin_h", a.clock.hours))) / float(c["regrow_hours"]))
	return mini(per, int(e["resin"]) + maxi(0, back))


## Hold LMB with a sharp flake on a standing spruce: scrape off a lump of resin.
static func scrape(a: GameAuthority, pid: int, id: int, e: Dictionary, tool_id: String, q: float) -> Dictionary:
	var n := left(a, e)
	if n <= 0:
		return a._fail(pid, "No resin left on it. Wounds weep more over a couple of days.")
	var why := a._room_for(pid, "spruce_resin")
	if why != "":
		return a._fail(pid, why)
	if not a._rate_ok(pid, Gathering.strip_seconds(tool_id, q)):
		return {"ok": false, "reason": "rate"}
	var need := int(scrape_cfg()["swings"])
	e["resin_work"] = int(e.get("resin_work", 0)) + 1
	var res := {"ok": true, "action": "scrape", "progress": float(e["resin_work"]) / need}
	if int(e["resin_work"]) >= need:
		e["resin_work"] = 0
		e["resin"] = n - 1
		e["resin_h"] = a.clock.hours
		a.give_stack(pid, Quality.make_stack("spruce_resin"))
		res["completed"] = true
		a.feedback.emit(pid, "Scraped a lump of spruce resin (%d left on it)." % (n - 1))
	a.entities.changed(id)
	a._wear_held(pid, tool_id, -1, res)
	return res


## A stage that needs a fire: is a burning or glowing one beside the workpiece?
static func fire_near(a: GameAuthority, pos: Vector3) -> bool:
	for f in a.entities.near(pos, float(GameData.fire_cfg()["work_fire_m"]), "fire"):
		if str(f["stage"]) in ["kindling", "fuel", "embers"]:
			return true
	return false
