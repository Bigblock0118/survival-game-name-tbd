class_name Hollowing
extends RefCounted
## Big troughs hollowed from a whole log where it lies (Block, questions 187
## and 252; first draft). Numbers live on the result item's `hollow` block in
## data/items.json (the dugout trough).
##
## - A felled log at least `min_radius_m` thick and `min_len_m` to `max_len_m`
##   long (buck a longer one down first) can be hollowed where it lies.
## - Right-click it with an adze: one stroke of hollowing. A log needs
##   `strokes_per_m` strokes a metre, more for a thicker one.
## - Or char and scrape (the other way, with no adze): right-click a
##   smouldering ember or a lit torch onto it to set the wood charring; after
##   `char_hours` game hours the charred layer scrapes out with a scraper, a
##   flake or a knife (right-click), `char_strokes` strokes a charring, each
##   as good as an adze stroke. Then char it again.
## - The last stroke turns the log into a set-down dugout trough (a vessel
##   entity, `HotStones`' tub rules), lying along the log.
## - A log longer than the trough's `max_len_m` is hollowed into a dugout
##   canoe instead (Canoes; Block, question 3531), by the canoe item's own
##   `hollow` block: thicker and up to its `max_len_m` long. It is left
##   lying along the log as placed storage, and floats where the water is
##   deep enough.
## Progress is kept on the log entity: `hollow` (0-1), `char_h` (when the
## charring was set) and `char_left` (strokes of charred wood left).

const ITEM := "dugout_trough"
const CANOE := Canoes.ITEM


static func cfg() -> Dictionary:
	return cfg_of(ITEM)


static func cfg_of(item: String) -> Dictionary:
	return GameData.item(item).get("hollow", {})


## What hollowing log `e` makes: the trough up to its longest, a canoe beyond.
static func result_of(e: Dictionary) -> String:
	return CANOE if float(e.get("length", 0.0)) > float(cfg().get("max_len_m", 3.0)) + 0.001 else ITEM


static func is_adze(item: String) -> bool:
	return ToolDefs.form_of(item) == "adze"


static func is_scraper(item: String) -> bool:
	var td := ToolDefs.tool_data(item)
	return td.has("scrape") or td.has("carve")


static func _log_at(a: GameAuthority, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "entity":
		return {}
	var e := a.entities.get_entity(int(target["id"]))
	return e if str(e.get("type", "")) == "log" else {}


## Does right-clicking `item` at `target` hollow, char or scrape a log?
static func wants(a: GameAuthority, item: String, target: Dictionary) -> bool:
	var e := _log_at(a, target)
	if e.is_empty():
		return false
	# A scraper only once the wood has been charred.
	return is_adze(item) or Embers.is_ember(item) or Lights.is_torch(item) or is_scraper(item) and e.has("char_h")


## Strokes the whole log takes.
static func strokes_needed(e: Dictionary) -> int:
	var c := cfg_of(result_of(e))
	return maxi(1, ceili(float(c.get("strokes_per_m", 14)) * float(e["length"]) * float(e["radius"]) / 0.3))


## Why this log can't be hollowed ("" when it can).
static func why_not(e: Dictionary) -> String:
	var canoe := result_of(e) == CANOE
	var c := cfg_of(result_of(e))
	if float(e.get("radius", 0.0)) < float(c.get("min_radius_m", 0.22)):
		if canoe:
			return "This log is too thin for a canoe (it needs to be at least %s across). Cut a section of at most %s for a trough instead." % [
				Units.length(float(c.get("min_radius_m", 0.25)) * 2.0), Units.length(float(cfg().get("max_len_m", 3.0)), 0)]
		return "This log is too thin to hollow into a trough (it needs to be at least %s across)." % Units.length(float(c.get("min_radius_m", 0.22)) * 2.0)
	if str(e.get("condition", "")) == "punky":
		return "This log is too rotten to hold water."
	var length := float(e.get("length", 0.0))
	if length > float(c.get("max_len_m", 3.0)):
		return "Cut it down to a section of at most %s first (swing an axe at it): up to %s for a trough, longer for a canoe." % [
			Units.length(float(c.get("max_len_m", 5.0)), 0), Units.length(float(cfg().get("max_len_m", 3.0)), 0)]
	if length < float(c.get("min_len_m", 1.5)):
		return "Too short a piece for a trough (at least %s)." % Units.length(float(c.get("min_len_m", 1.5)))
	return ""


## Charred wood ready to scrape: true once char_hours have passed since it was set.
static func charred(a: GameAuthority, e: Dictionary) -> bool:
	return e.has("char_h") and a.clock.hours >= float(e["char_h"]) + float(cfg_of(result_of(e)).get("char_hours", 2.0)) and int(e.get("char_left", 0)) > 0


static func use(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var id := int(target["id"])
	var e := a.entities.get_entity(id)
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if e.is_empty() or st == null:
		return a._fail(pid, "")
	var item: String = st["item"]
	var mid: Vector3 = (e["pos"] as Vector3) + (e["dir"] as Vector3) * float(e["length"]) * 0.5
	if not a._in_reach(pid, mid) and not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var why := why_not(e)
	if why != "":
		return a._fail(pid, why)
	if Embers.is_ember(item) or Lights.is_torch(item):
		return _char(a, pid, id, e, addr, st)
	var adze := is_adze(item)
	if not adze:
		if not e.has("char_h"):
			return a._fail(pid, "Hollow it with an adze, or char the wood first: lay a smouldering ember or a lit torch on it.")
		if not charred(a, e):
			return a._fail(pid, "The wood is still charring. Scrape it out when it has burned in (about %d game hours)." % roundi(float(cfg_of(result_of(e)).get("char_hours", 2.0))))
	var secs := 1.0 / maxf(0.2, float(ToolDefs.tool_data(item).get("hew", {}).get("speed", 1.0))) if adze else 0.8
	if not a._rate_ok(pid, secs):
		return {"ok": false, "reason": "rate"}
	var need := strokes_needed(e)
	e["hollow"] = minf(1.0, float(e.get("hollow", 0.0)) + 1.0 / need)
	if not adze:
		e["char_left"] = int(e["char_left"]) - 1
		if int(e["char_left"]) <= 0:
			e.erase("char_h")
			e.erase("char_left")
	var res := {"ok": true, "action": "hollow", "progress": float(e["hollow"])}
	a._wear_held(pid, item, -1, res)
	if float(e["hollow"]) >= 1.0 - 0.0001:
		return _finish(a, pid, id, e, res)
	if not adze and not e.has("char_h"):
		a.feedback.emit(pid, "You've scraped out the charred wood. Char it again to go on (%d%% hollowed)." % roundi(float(e["hollow"]) * 100.0))
	a.entities.changed(id)
	return res


static func _char(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, st: Dictionary) -> Dictionary:
	if Lights.is_torch(str(st["item"])) and not Lights.is_lit(a, st):
		return a._fail(pid, "Light the torch first.")
	if e.has("char_h") and int(e.get("char_left", 0)) > 0:
		return a._fail(pid, "It's charred already: scrape the charred wood out with a scraper, flake or knife.")
	if Embers.is_ember(str(st["item"])):
		Inventory.remove(a.inventory(pid), addr, 1)
		a.inventory_changed.emit(pid)
	e["char_h"] = a.clock.hours
	e["char_left"] = int(cfg_of(result_of(e)).get("char_strokes", 6))
	a.entities.changed(id)
	a.feedback.emit(pid, "You set the top of the log smouldering. In about %d game hours the charred wood will scrape out easily." % roundi(float(cfg_of(result_of(e)).get("char_hours", 2.0))))
	return {"ok": true, "action": "char", "id": id}


static func _finish(a: GameAuthority, pid: int, id: int, e: Dictionary, res: Dictionary) -> Dictionary:
	if result_of(e) == CANOE:
		return _finish_canoe(a, pid, id, e, res)
	var length := float(e["length"])
	var dir: Vector3 = e["dir"]
	var mid: Vector3 = (e["pos"] as Vector3) + dir * length * 0.5
	mid.y = a.world.ground_height_at(mid.x, mid.z, mid.y + 0.5)
	var st := Gathering.stack_of(ITEM, str(e["species"]), str(e.get("condition", "green")))
	a.entities.remove(id)
	var vid := a.entities.add({"type": "vessel", "pos": mid, "stack": st, "heat": 0.0, "boil_h": 0.0, "food": [], "stones": [],
		"dir": Vector3(dir.x, 0.0, dir.z).normalized(), "length": length, "radius": float(e["radius"])}, true)
	a.feedback.emit(pid, "The log is hollowed into a trough that holds %s." % Units.volume(WaterContainers.capacity(ITEM)))
	res["completed"] = true
	res["id"] = vid
	res["position"] = mid
	return res


## The last stroke on a canoe-length log: a dugout canoe lying along it, as
## placed storage with its small grid empty (Canoes).
static func _finish_canoe(a: GameAuthority, pid: int, id: int, e: Dictionary, res: Dictionary) -> Dictionary:
	var length := float(e["length"])
	var dir: Vector3 = e["dir"]
	var mid: Vector3 = (e["pos"] as Vector3) + dir * length * 0.5
	var st := Gathering.stack_of(CANOE, str(e["species"]), str(e.get("condition", "green")))
	var slots := []
	slots.resize(Canoes.load_slots_for_length(length))
	st["contents"] = slots
	a.entities.remove(id)
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	var cid := a.entities.add({"type": "storage", "pos": mid, "item": st, "by": pid, "yaw": atan2(flat.x, flat.z),
		"length": length, "radius": float(e["radius"]), "load_slots": Canoes.load_slots_for_length(length),
		"max_load_kg": Canoes.load_kg_for_length(length)}, true)
	var ce := a.entities.get_entity(cid)
	ce["pos"] = Vector3(mid.x, Canoes.rest_y(a.world, mid), mid.z)
	a.feedback.emit(pid, "The log is hollowed into a dugout canoe. Open it (E) to load it, Hitch up to drag it to deep water, then Get in to paddle.")
	res["completed"] = true
	res["id"] = cid
	res["position"] = ce["pos"]
	return res


## Bees still angry about a felled bee tree's log: an ember is for them, not the wood.
static func bees_first(a: GameAuthority, item: String, e: Dictionary) -> bool:
	return Embers.is_ember(item) and BeeNests.angry(a, e) and not Bees.smoked(a, e)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_work() -> RmbRow:
	return RmbRow.make("log.hollow",
		# An ember at a bee tree's log smokes the bees first (bees.smoke, later in the table).
		func(c: RmbClick) -> bool: return Hollowing.wants(c.a, c.item, c.target) and not Hollowing.bees_first(c.a, c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Hollowing.use(c.a, c.pid, c.addr, c.target)).sent()
