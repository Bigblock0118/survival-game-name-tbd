class_name FullingMills
extends RefCounted
## The fulling mill (automation slice 6; Block, questions 100807, 101906 and
## 101913, and the card of 2026-12-30: "Build it, water only";
## docs/roadmap/automation.md, docs/design/fulling-mill.md): two heavy oak
## stocks hang over a trough of water, and tappets on the level drive shaft
## lift each in turn so it falls on the wet cloth. A Machines kind
## ("fulling") that the shared machine code steps, powers and draws; this
## helper holds what is its own:
## - what it works (`entry`): woven cloth whose thread is wool only
##   (`is_wool`), `takes` at a time, felted into `makes` fulled wool cloth
##   (it shrinks as it felts), quality times q_mult;
## - its trough ("water_l"): set beside water or a dug channel with a
##   current or not (WaterPower.sample), it fills by itself and never runs
##   dry (`fill`); anywhere else water is poured in from a container by
##   right click (`pour_in`), up to trough_l. Each batch splashes splash_l
##   out, and it stops while the trough holds less than that.
## Numbers in data/survival.json "machines" "fulling". Host only.

const KIND := "fulling"
const ITEM := "fulling_mill"


static func cfg() -> Dictionary:
	return Machines.cfg(KIND)


static func is_fulling(e: Dictionary) -> bool:
	return str(e.get("type", "")) == Machines.TYPE and str(e.get("kind", "")) == KIND


## The cloth's thread (its first part's material: nettle, willow_bast, wool).
static func thread_of(st: Dictionary) -> String:
	return Machines._fibre(st)


## True for woven cloth whose thread is wool: the only cloth that felts.
static func is_wool(st: Dictionary) -> bool:
	return str(st.get("item", "")) == str(cfg().get("takes_item", "cloth")) and thread_of(st) == str(cfg().get("fibre", "wool"))


## What it does to `item_id` (by item: the wool is checked as it goes in).
static func entry(item_id: String) -> Dictionary:
	var c := cfg()
	if item_id != str(c.get("takes_item", "cloth")):
		return {}
	return {"item": str(c.get("makes_item", "fulled_cloth")), "count": int(c.get("makes", 3)), "takes": int(c.get("takes", 4))}


static func trough_l() -> float:
	return float(cfg().get("trough_l", 12.0))


static func splash_l() -> float:
	return float(cfg().get("splash_l", 2.0))


static func water(e: Dictionary) -> float:
	return float(e.get("water_l", 0.0))


## Enough water in the trough for a batch.
static func can_do(e: Dictionary) -> bool:
	return water(e) + 0.0001 >= splash_l()


## Joules a batch takes.
static func joules() -> float:
	return float(cfg().get("batch_kj", 40.0)) * 1000.0


## True when water or a dug channel lies beside it, its surface no more than
## below_m under the trough's foot and not over its rim: it runs in by itself.
static func beside_water(a: GameAuthority, e: Dictionary) -> bool:
	var p: Vector3 = e["pos"]
	var below := float(cfg().get("below_m", 1.5))
	for d: Vector2i in DriveTrain.DIRS:
		var s := WaterPower.sample(a.world, floori(p.x) + d.x, floori(p.z) + d.y, a.clock.hours)
		if bool(s["water"]) and float(s["surface_m"]) >= p.y - below and float(s["surface_m"]) <= p.y + 1.0:
			return true
	return false


## Water beside it tops the trough up. True when it changed.
static func fill(a: GameAuthority, e: Dictionary) -> bool:
	var fed := beside_water(a, e)
	var changed := fed != bool(e.get("fed", false))
	e["fed"] = fed
	if fed and water(e) < trough_l() - 0.0001:
		e["water_l"] = trough_l()
		changed = true
	return changed


## A batch done: the cloth felted and shrunk into fulled cloth of its
## thread, its quality times q_mult, its dye kept; the splash gone.
static func made(e: Dictionary, one: Dictionary, en: Dictionary) -> void:
	var q := clampf(float(one.get("q", 50.0)) * float(cfg().get("q_mult", 1.05)), 1.0, 100.0)
	var cond := Machines._fibre_condition(one)
	var out := Quality.make_stack(str(en["item"]), int(en.get("count", 1)), [{"material": thread_of(one), "condition": cond, "q": q}])
	for k in ["dye", "dye_how"]:
		if one.has(k):
			out[k] = one[k]
	e["water_l"] = maxf(0.0, water(e) - splash_l())
	Mortars._put_done(e, out)


## True when right-clicking `st` on it pours water into the trough.
static func pours(st: Dictionary) -> bool:
	return not st.is_empty() and WaterContainers.holds_water(str(st.get("item", ""))) and Liquids.kind(st) == Liquids.WATER


## Right-click a container of water on it: into the trough.
static func pour_in(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not WaterContainers.holds_water(str(st["item"])):
		return a._fail(pid, "")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	if Liquids.kind(st) != Liquids.WATER:
		return a._fail(pid, "The trough wants water." if Liquids.kind(st) == "" else "Only water goes in the trough, not %s." % Liquids.name_of(st))
	var room := trough_l() - water(e)
	if room <= 0.0001:
		return a._fail(pid, "The trough is full.")
	var moved := minf(Liquids.amount(st), room)
	st["water_l"] = Liquids.amount(st) - moved
	if Liquids.amount(st) <= 0.0001:
		Liquids.empty(st)
	e["water_l"] = water(e) + moved
	e["w"] = DriveTrain.share_now(a, id)
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You pour %s of water into the trough (%s of %s)." % [Units.volume(moved), Units.volume(water(e)), Units.volume(trough_l())])
	return {"ok": true, "action": "fill_fulling", "id": id, "moved_l": moved}


## Why `st` can't go in, for cloth that isn't wool ("" when it can).
static func refuse(st: Dictionary) -> String:
	if str(st.get("item", "")) == str(cfg().get("takes_item", "cloth")) and not is_wool(st):
		return "Only cloth woven from wool felts: this is woven from %s." % GameData.material(thread_of(st)).get("name", thread_of(st)).to_lower()
	return ""


## Its own lines for the crosshair, after the machine's.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if bool(e.get("fed", false)):
		out.append("trough: fed from the water beside it")
	else:
		out.append("trough: %s of %s of water" % [Units.volume(water(e)), Units.volume(trough_l())])
	if not (e.get("load", {}) as Dictionary).is_empty() and not can_do(e):
		out.append("too little water to work: pour some in")
	return out


## What the drawing shows in the trough ("w" water, then "+woven" cloth being
## beaten or "+felt" fulled cloth waiting), so the view is drawn again when it changes.
static func look(e: Dictionary) -> String:
	var k := "w" if water(e) > 0.5 else ""
	if not (e.get("load", {}) as Dictionary).is_empty():
		return k + "+woven"
	for d: Dictionary in e.get("done", []):
		if str(d.get("item", "")) == str(cfg().get("makes_item", "fulled_cloth")):
			return k + "+felt"
	return k
