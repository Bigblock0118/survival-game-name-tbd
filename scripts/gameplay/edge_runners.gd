class_name EdgeRunners
extends RefCounted
## The edge runner mill (automation step 3, slice 4; Block, questions 100807,
## 101906, 101910 and 101911; docs/roadmap/automation.md, docs/design/edge-runner.md):
## an upright granite stone rolling round a stone bed, turned from a level
## drive shaft by a crown wheel under the bed. A Machines kind ("edge_runner")
## that the shared machine code steps, powers and draws; this helper holds
## what is its own:
## - what it works (`entry`): oak bark crushed to crushed bark (which steeps
##   to tan liquor in a fraction of the time: SoakingJars; Block, 2026-12-28,
##   "Crushed bark steeps faster"), oil seeds pressed to oil and seed cake,
##   and clay mixed with grog into fireclay;
## - its second slot: grog waits in its own side of the two-sided hopper
##   ("grog"), and each mixing takes it with the clay (question 101910: a
##   machine with more than one input takes only matching items into its
##   own slots, so one hopper or chute line can feed it both);
## - its catch pot ("pan", {"item": "edge_runner", "water_l", "liquid"}):
##   pressed oil runs from the spout into the pot under it, or into a vessel
##   set down right in front of the spout (question 101911); a container
##   right-clicked on the machine scoops the pot out. It stops pressing while
##   the pot is full.
## Numbers in data/survival.json "machines" "edge_runner". Host only.

const KIND := "edge_runner"
const ITEM := "edge_runner"


static func cfg() -> Dictionary:
	return Machines.cfg(KIND)


static func is_runner(e: Dictionary) -> bool:
	return str(e.get("type", "")) == Machines.TYPE and str(e.get("kind", "")) == KIND


static func grog_item() -> String:
	return str(cfg().get("grog", "grog"))


static func is_grog(item_id: String) -> bool:
	return item_id == grog_item()


## What it does to `item_id`: {"item", "count", "takes"} and, for clay,
## "grog" (how many grog each mixing takes), for oil seeds "oil" (the
## liquid) and "l" (litres a pressing: the screw press's times oil_share), "kj" (work a go, when not by weight).
## {} for what it can't work.
static func entry(item_id: String) -> Dictionary:
	var c := cfg()
	var crush: Dictionary = (c.get("crushes", {}) as Dictionary).get(item_id, {})
	if not crush.is_empty():
		return crush
	var mix: Dictionary = (c.get("mixes", {}) as Dictionary).get(item_id, {})
	if not mix.is_empty():
		return mix
	var si: Dictionary = GameData.item(item_id).get("strains_into", {})
	if bool(si.get("press_only", false)) and si.has("liquid"):
		return {"item": str(si.get("pulp", "")), "count": 1 if si.has("pulp") else 0, "takes": maxi(1, int(si.get("takes", 1))),
			"oil": str(si["liquid"]), "l": JuicePress.litres_of(item_id) * float(c.get("oil_share", 1.3)), "kj": float(c.get("press_kj", 3.0))}
	return {}


## Things it takes in: what it works, and grog for its other slot.
static func accepts(item_id: String) -> bool:
	return is_grog(item_id) or not entry(item_id).is_empty()


static func grog(e: Dictionary) -> Dictionary:
	return e.get("grog", {})


static func grog_count(e: Dictionary) -> int:
	return int(grog(e).get("count", 0))


## How much more grog its side of the hopper holds.
static func grog_room(e: Dictionary) -> int:
	return maxi(0, int(cfg().get("grog_slot", 32)) - grog_count(e))


## Put `piece` (grog, no more than grog_room) into its slot.
static func put_grog(e: Dictionary, piece: Dictionary) -> void:
	if grog(e).is_empty():
		e["grog"] = piece
	else:
		Inventory.merge_stack(e["grog"], piece, int(piece["count"]))


static func pan(e: Dictionary) -> Dictionary:
	if not e.has("pan"):
		e["pan"] = {"item": ITEM}
	return e["pan"]


static func pan_l() -> float:
	return float(cfg().get("pan_l", 2.0))


## Can it do a go of `en` (`takes` of the load) now: grog enough for a
## mixing, room in the catch pot for a pressing.
static func can_do(e: Dictionary, en: Dictionary) -> bool:
	if en.has("grog") and grog_count(e) < int(en["grog"]):
		return false
	if en.has("oil"):
		var p: Dictionary = e.get("pan", {})
		var k := Liquids.kind(p)
		if k != "" and k != str(en["oil"]):
			return false
		if Liquids.amount(p) + float(en["l"]) > pan_l() + 0.000001:
			return false
	return true


## Joules a go takes: by weight, or the press's own figure.
static func joules(en: Dictionary, kg: float) -> float:
	if en.has("kj"):
		return float(en["kj"]) * 1000.0
	return kg * float(cfg().get("kj_per_kg", 20.0)) * 1000.0


## A go done: the grog taken, the oil run into the pot, what it made put out.
static func made(e: Dictionary, en: Dictionary, sets: int) -> void:
	if en.has("grog"):
		var g := grog(e)
		g["count"] = int(g["count"]) - int(en["grog"]) * sets
		if int(g["count"]) <= 0:
			e["grog"] = {}
	if en.has("oil"):
		var p := pan(e)
		p["water_l"] = Liquids.amount(p) + float(en["l"]) * sets
		p["liquid"] = str(en["oil"])
	var n := int(en.get("count", 1)) * sets
	if str(en.get("item", "")) != "" and n > 0:
		Mortars._put_done(e, Quality.make_stack(str(en["item"]), n))


## The way its spout faces as a block step: its model's +z turned as the
## machine is drawn (DriveViews.turn_of).
static func spout_dir(e: Dictionary) -> Vector2i:
	var t := DriveViews.turn_of(e)
	return Vector2i(roundi(sin(t)), roundi(cos(t)))


## A vessel set down right in front of the spout, or {}.
static func vessel_at_spout(a: GameAuthority, e: Dictionary) -> Dictionary:
	var d := spout_dir(e)
	var p: Vector3 = e["pos"]
	var at := Vector3(floorf(p.x) + d.x + 0.5, p.y, floorf(p.z) + d.y + 0.5)
	for v in a.entities.near(at, 0.75, "vessel"):
		var vp: Vector3 = v["pos"]
		if floori(vp.x) == floori(at.x) and floori(vp.z) == floori(at.z) and absf(vp.y - p.y) < 0.6:
			return v
	return {}


## Oil in the catch pot runs on into a vessel in front of the spout. True when any moved.
static func pour(a: GameAuthority, e: Dictionary) -> bool:
	var p: Dictionary = e.get("pan", {})
	if Liquids.amount(p) <= 0.0001:
		return false
	var v := vessel_at_spout(a, e)
	if v.is_empty() or SoakingJars.lidded(v):
		return false
	var moved := Liquids.transfer(p, v["stack"])
	if moved <= 0.0001:
		return false
	if Liquids.amount(p) <= 0.0001:
		e["pan"] = {"item": ITEM}
	a.entities.changed(int(v["id"]))
	return true


## Why the held container can't scoop the catch pot ("" when it can).
static func refuse_draw(e: Dictionary, st: Dictionary) -> String:
	if JarLids.has_lid(st):
		return JarLids.refuse(st)
	var p: Dictionary = e.get("pan", {})
	if Liquids.amount(p) <= 0.0001:
		return "There's no oil in the catch pot yet: press oil seeds on the bed first."
	if Liquids.room(st) <= 0.0001:
		return "Yours is full."
	if not Liquids.can_mix(p, st):
		return "Yours holds %s: empty it first (Shift+right-click)." % Liquids.name_of(st)
	return ""


## True when right-clicking `st` on it scoops its catch pot: a container that
## holds liquids and can take this oil, while there is oil in the pot. Comes
## before greasing, so a pot already holding some oil tops up instead of
## greasing the machine.
static func scoops(e: Dictionary, st: Dictionary) -> bool:
	if st.is_empty() or not WaterContainers.holds_water(str(st.get("item", ""))) or accepts(str(st["item"])):
		return false
	return Liquids.amount(e.get("pan", {})) > 0.0001 and refuse_draw(e, st) == ""


## Right-click a container on the edge runner: scoop the oil out of its catch pot.
static func draw(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not WaterContainers.holds_water(str(st["item"])):
		return a._fail(pid, "")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var why := refuse_draw(e, st)
	if why != "":
		return a._fail(pid, why)
	var p := pan(e)
	var liquid := Liquids.name_of(p)
	var moved := Liquids.transfer(p, st)
	if Liquids.amount(p) <= 0.0001:
		e["pan"] = {"item": ITEM}
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You scoop %s of %s out of the catch pot." % [Units.volume(moved), liquid])
	return {"ok": true, "action": "draw_edge_runner", "id": id, "moved_l": moved}


## Right-click grog onto it: into its side of the hopper.
static func add_grog(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var room := grog_room(e)
	if room <= 0:
		return a._fail(pid, "Its grog side is full.")
	var piece := Inventory.remove(inv, addr, mini(room, int(st["count"])))
	a.inventory_changed.emit(pid)
	put_grog(e, piece)
	e["w"] = DriveTrain.share_now(a, id)
	a.entities.changed(id)
	var load: Dictionary = e.get("load", {})
	var then := "Put clay in the other side and it mixes them into fireclay." if load.is_empty() or str(load["item"]) != "clay" else "It mixes it into the clay as fireclay."
	a.feedback.emit(pid, "You put %d %s in its grog side (%d there). %s" % [int(piece["count"]), ItemDefs.item_name(str(piece["item"])).to_lower(), grog_count(e), then])
	return {"ok": true, "action": "fill_grog", "id": id, "count": int(piece["count"])}


## Why it can't be taken up yet ("" when it can): oil still in its pot.
static func refuse_take(e: Dictionary) -> String:
	if Liquids.amount(e.get("pan", {})) > 0.0001:
		return "Scoop the oil out of the catch pot first (right-click a container on it)."
	return ""


## Its own lines for the crosshair, after the machine's.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if grog_count(e) > 0:
		out.append("grog side: %d" % grog_count(e))
	var p: Dictionary = e.get("pan", {})
	if Liquids.amount(p) > 0.0001:
		out.append("catch pot: %s of %s" % [Units.volume(Liquids.amount(p)), Liquids.name_of(p)])
	var load: Dictionary = e.get("load", {})
	if not load.is_empty():
		var en := entry(str(load["item"]))
		if en.has("grog") and grog_count(e) < int(en["grog"]):
			out.append("waiting for grog in its other side")
		elif en.has("oil") and not can_do(e, en):
			out.append("its catch pot is full: scoop the oil out")
	return out


## What the drawing shows on the bed and in the pot ("bark", "seed" or
## "clay", then "+oil"), so the view is drawn again when it changes.
static func look(e: Dictionary) -> String:
	var load: Dictionary = e.get("load", {})
	var k := ""
	if not load.is_empty():
		var en := entry(str(load["item"]))
		k = "clay" if en.has("grog") else ("seed" if en.has("oil") else "bark")
	if Liquids.amount(e.get("pan", {})) > 0.0001:
		k += "+oil"
	return k
