class_name LineFishing
extends RefCounted
## Fishing with a line from the bank or a canoe (Block, 2026-12-29: "Bait,
## throw, time the strike, then give and pull line or the cord snaps"; docs/
## design/line-fishing.md). Hold left click with a hook line, or with a fishing
## pole and a hook line carried, to draw back, let go to throw; the float dips,
## then goes under: left click strikes. Then LineFight: hold left click to pull,
## let go when it runs. Right click brings the line in. From a canoe the line
## goes straight down. Set lines (Traps) are as they were.
##
## The host keeps the line in its meta, not saved: a line that is out when the
## game is saved is in the hand again after loading. What others see of it is
## players[pid]["fishing"]: {"at" [x, y, z] of the float, "ph" the phase,
## "strain", "run", "pole"}, sent on when it changes.

const META := "line_fishing"
const POLE := "fishing_pole"
const SKILL := "fish"
const NIBBLE_S := 0.45      # how long a dip lasts
const SHOW_S := 0.15        # how often what others see is brought up to date
const WAIT := "wait"        # nothing at the bait
const NIBBLE := "nibble"    # a dip of the float
const UNDER := "under"      # it has it: strike
const FIGHT := "fight"


static func _lines(a: GameAuthority) -> Dictionary:
	if not a.has_meta(META):
		a.set_meta(META, {})
	return a.get_meta(META)


## The line player `pid` has out, or {} (the host's).
static func line_of(a: GameAuthority, pid: int) -> Dictionary:
	return (a.get_meta(META) as Dictionary).get(pid, {}) if a.has_meta(META) else {}


## What every player's game knows of it, or {}.
static func shown(a: GameAuthority, pid: int) -> Dictionary:
	return (a.players[pid] as Dictionary).get("fishing", {}) if a.players.has(pid) else {}


## The address of the hook line fished with: the one in hand, or with a pole in
## hand the best one carried. "" for none.
static func line_addr(a: GameAuthority, pid: int) -> String:
	var inv := a.inventory(pid)
	var held = Inventory.held(inv)
	if held == null:
		return ""
	if HandLines.is_hand_line(str(held["item"])):
		return Inventory.selected_addr(inv)
	if str(held["item"]) != POLE:
		return ""
	var best := ""
	var most := -1.0
	for ad: String in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, ad)
		if st == null or not HandLines.is_hand_line(str(st["item"])):
			continue
		var worth := float((Traps.kind_cfg(str(st["item"])).get("catch", {}) as Dictionary).get("trout", 0.0)) + float(st.get("q", 0.0)) * 0.0001
		if worth > most:
			most = worth
			best = ad
	return best


## Is what this player holds fished with?
static func fishes(item: String) -> bool:
	return item == POLE or HandLines.is_hand_line(item)


## How far a throw drawn back `power` (0 to 1) goes.
static func throw_m(item: String, power: float) -> float:
	var c := HandLines.cfg()
	var far := float((c["pole"] as Dictionary)["throw_m"]) if item == POLE else float(c["throw_m"])
	return lerpf(float(c["short_m"]), far, clampf(power, 0.0, 1.0))


# --- right click ------------------------------------------------------------

## A right click belongs to the line: it is out, or it is let down from a canoe.
static func wants(a: GameAuthority, pid: int, item: String) -> bool:
	return fishes(item) and (not line_of(a, pid).is_empty() or not Canoes.riding(a, pid).is_empty())


static func use(a: GameAuthority, pid: int) -> Dictionary:
	return bring_in(a, pid) if not line_of(a, pid).is_empty() else throw_line(a, pid, Vector3.FORWARD, 0.0)


# --- what the player does -----------------------------------------------------

## GameAuthority.request_fish: "throw" (along `dir`, drawn back `power`),
## "strike", "pull", "give" or "in".
static func act(a: GameAuthority, pid: int, what: String, dir: Vector3, power: float) -> Dictionary:
	var ln := line_of(a, pid)
	if what == "throw":
		return throw_line(a, pid, dir, power) if ln.is_empty() else {"ok": false, "reason": ""}
	if ln.is_empty():
		return {"ok": false, "reason": ""}
	match what:
		"strike":
			return strike(a, pid)
		"pull", "give":
			ln["pull"] = what == "pull"
			return {"ok": true, "action": what}
		"in":
			return bring_in(a, pid)
	return {"ok": false, "reason": ""}


## Throw the baited line, or let it straight down from a canoe.
static func throw_line(a: GameAuthority, pid: int, dir: Vector3, power: float) -> Dictionary:
	var held = Inventory.held(a.inventory(pid))
	if held == null or not fishes(str(held["item"])):
		return a._fail(pid, "")
	var addr := line_addr(a, pid)
	if addr == "":
		return a._fail(pid, "Tie a hook and line to the pole first: carry a shell, bone or copper hook line.")
	var kind: String = Inventory.get_slot(a.inventory(pid), addr)["item"]
	var c := HandLines.cfg()
	var boat := Canoes.riding(a, pid)
	var least := float(c["min_depth_m"]) if not boat.is_empty() else float(c["bank_depth_m"])
	var eye := a._eye(pid)
	var p: Vector3 = HandLines.over_side(a, boat, a.players[pid]["pos"], dir, least) if not boat.is_empty() else eye + _flat(dir) * throw_m(str(held["item"]), power)
	var wh := FishHabits.water_here(a, p.x, p.z) if not boat.is_empty() else FishHabits.water_here(a, p.x, p.z, eye.y)
	var depth := wh.x
	p.y = wh.y + depth
	if boat.is_empty():
		var stop := VoxelRaycast.cast(a.world, eye, p + Vector3(0, 0.3, 0) - eye, eye.distance_to(p + Vector3(0, 0.3, 0)))
		if stop.get("hit", false):
			return a._fail(pid, "Something is in the way of the throw.")
		if depth <= 0.0:
			return a._fail(pid, "The hook lands on dry ground: throw out over the water.")
	if depth < least:
		return a._fail(pid, ("The water is too shallow under the canoe for a hand line: paddle out where it's at least %s deep." if not boat.is_empty() \
			else "The water is too shallow there: throw where it's at least %s deep.") % Units.length(least))
	var bait_id := HandLines.bait_of(a, pid, kind)
	if bait_id == "":
		return a._fail(pid, "Bait the hook first: carry %s." % HandLines.bait_names(kind))
	var bait := _take(a, pid, bait_id)
	var hook_m := minf(depth, float(c["line_m"]))
	var ln := {"kind": kind, "item": str(held["item"]), "at": p, "from": a.players[pid]["pos"], "bait": bait, "ph": WAIT, "bite_h": -1.0,
		"species": "", "depth": depth, "bed": wh.y, "hook_m": hook_m, "t": 0.0, "dips": [], "pull": false, "told": false, "show": 0.0}
	_wait(a, pid, ln)
	_lines(a)[pid] = ln
	_show(a, pid, ln)
	if not boat.is_empty():
		ln["rel"] = _flat(dir).rotated(Vector3.UP, -float(boat.get("yaw", 0.0)))   # the side it hangs over
		a.feedback.emit(pid, "You let the line down %s. Watch the float." % ("to the bed, %s" % Units.length(depth) if hook_m >= depth else "as far as it goes, %s" % Units.length(hook_m)))
	return {"ok": true, "action": "throw_line", "at": p, "depth": depth}


## When the next fish comes, and the dips before it takes the bait.
static func _wait(a: GameAuthority, pid: int, ln: Dictionary) -> void:
	var odds := HandLines.odds_at(a, str(ln["kind"]), ln["at"], float(ln["depth"]), float(ln["bed"]), float(ln["hook_m"]))
	ln["odds"] = odds
	ln["ph"] = WAIT
	ln["t"] = 0.0
	ln["bite_h"] = -1.0
	ln["species"] = ""
	HandLines.roll_bite(a, pid, ln, odds)
	ln["dips"] = []
	if float(ln["bite_h"]) < 0.0:
		return
	var span := float(HandLines.cfg()["nibble_s"])
	ln["bite_h"] = float(ln["bite_h"]) + 2.0 / _hour_s()   # the float settles first
	var key := int(floor(a.clock.hours * 3600.0))
	var n := 1 + int(WorldGenerator.hash3(pid, key, 5, HandLines.SALT) * 2.999)
	for i in n:   # seconds before it goes under
		(ln["dips"] as Array).append(lerpf(1.2, span, (float(i) + WorldGenerator.hash3(pid, key, 6 + i, HandLines.SALT) * 0.7) / n))


static func _hour_s() -> float:
	return GameClock.REAL_SECONDS_PER_DAY / 24.0


## Strike: right when the float is under, the fish is on. Too early and a fish
## that was nibbling is gone; with none there nothing happens.
static func strike(a: GameAuthority, pid: int) -> Dictionary:
	var ln := line_of(a, pid)
	match str(ln["ph"]):
		UNDER:
			var from: Vector3 = a.players[pid]["pos"]
			var d := Vector2(from.x - (ln["at"] as Vector3).x, from.z - (ln["at"] as Vector3).z).length()
			ln["fight"] = LineFight.start(str(ln["species"]), maxf(d, 2.5) if Canoes.riding(a, pid).is_empty() else maxf(3.0, float(ln["hook_m"])), int(a.clock.hours * 3600.0) + pid)
			ln["ph"] = FIGHT
			ln["most"] = float((ln["fight"] as Dictionary)["d"]) + float(HandLines.cfg()["spare_m"])
			ln["pull"] = false
			_show(a, pid, ln)
			a.feedback.emit(pid, "It's on! Let go while it runs, hold left click to pull while it rests.")
			return {"ok": true, "action": "hooked"}
		FIGHT:
			ln["pull"] = true
			return {"ok": true, "action": "pull"}
	if _near(a, ln):
		_wait(a, pid, ln)
		_show(a, pid, ln)
		a.feedback.emit(pid, "Too soon: the fish lets go of the bait. Wait until the float goes right under.")
		return {"ok": true, "action": "too_soon"}
	return {"ok": true, "action": "nothing"}


## A fish is at the bait already.
static func _near(a: GameAuthority, ln: Dictionary) -> bool:
	if float(ln["bite_h"]) < 0.0 or (ln["dips"] as Array).is_empty():
		return false
	return (float(ln["bite_h"]) - a.clock.hours) * _hour_s() <= float((ln["dips"] as Array).max())


## Bring the line in. A fish on it is let go, with the bait.
static func bring_in(a: GameAuthority, pid: int) -> Dictionary:
	var ln := line_of(a, pid)
	var had := str(ln["ph"]) == FIGHT
	_end(a, pid)
	a.feedback.emit(pid, "You let the fish go and bring the line in." if had else "You bring the line in. The bait is still on the hook.")
	return {"ok": true, "action": "line_in"}


static func _end(a: GameAuthority, pid: int) -> void:
	var ln := line_of(a, pid)
	_lines(a).erase(pid)
	(a.players[pid] as Dictionary).erase("fishing")
	var bait: Dictionary = ln.get("bait", {})
	if not bait.is_empty() and a.give_stack(pid, bait.duplicate(true)) <= 0:
		a._spawn_item(bait, a.players[pid]["pos"])


# --- each frame on the host ---------------------------------------------------

static func step_all(a: GameAuthority, dt: float) -> void:
	if not a.has_meta(META):
		return
	for pid: int in (a.get_meta(META) as Dictionary).keys():
		if a.players.has(pid):
			step(a, pid, dt)
		else:
			_lines(a).erase(pid)


static func step(a: GameAuthority, pid: int, dt: float) -> void:
	var ln := line_of(a, pid)
	if ln.is_empty():
		return
	HandLines.drift(a, pid, ln, dt)
	var why := _pulled_in(a, pid, ln)
	if why != "":
		_end(a, pid)
		a.feedback.emit(pid, why)
		return
	ln["t"] = float(ln["t"]) + dt
	var was := str(ln["ph"])
	match was:
		WAIT, NIBBLE:
			_watch(a, pid, ln)
		UNDER:
			var c := HandLines.cfg()
			if float(ln["t"]) > float(c["strike_s"]) + float(c["strike_skill_s"]) * a.skill_level(pid, SKILL) / 100.0:
				ln["bait"] = {}
				_end(a, pid)
				a.feedback.emit(pid, "Too late: the bait is gone. You bring the line in.")
				return
		FIGHT:
			_fight(a, pid, ln, dt)
			if line_of(a, pid).is_empty():
				return
	ln["show"] = float(ln["show"]) + dt
	if was != str(ln["ph"]) or ((was == FIGHT or ln.has("rel")) and float(ln["show"]) >= SHOW_S):
		_show(a, pid, ln)


## Why the line comes in by itself, "" while it stays out.
static func _pulled_in(a: GameAuthority, pid: int, ln: Dictionary) -> String:
	var held = Inventory.held(a.inventory(pid))
	if held == null or str(held["item"]) != str(ln["item"]) or line_addr(a, pid) == "" or a._asleep(pid):
		return "You bring the line in."
	var from: Vector3 = ln["from"]
	var now: Vector3 = a.players[pid]["pos"]
	if Vector2(from.x - now.x, from.z - now.z).length() > float(HandLines.cfg()["drift_m"]):
		return "You have moved off, so the line comes in."
	return ""


static func _watch(a: GameAuthority, pid: int, ln: Dictionary) -> void:
	if float(ln["bite_h"]) < 0.0:
		if float(ln["t"]) > 20.0 and not ln["told"]:
			ln["told"] = true
			a.feedback.emit(pid, "Nothing seems to feed here now. Try deeper water, another hour or another place.")
		return
	var s := (float(ln["bite_h"]) - a.clock.hours) * _hour_s()
	if s <= 0.0:
		ln["ph"] = UNDER
		ln["t"] = 0.0
		return
	ln["ph"] = WAIT
	for d: float in ln["dips"]:
		if s <= d and s > d - NIBBLE_S:
			ln["ph"] = NIBBLE


## How much the cord holds: its quality, the pole's bend, the hand's practice.
static func hold(a: GameAuthority, pid: int, item: String) -> float:
	var c := LineFight.cfg()
	var st = Inventory.get_slot(a.inventory(pid), line_addr(a, pid))
	var q := float(st.get("q", 50.0)) if st != null else 50.0
	var out := lerpf(float(c["hold_q0"]), float(c["hold_q100"]), clampf(q, 0.0, 100.0) / 100.0)
	out *= 1.0 + float(c["hold_skill"]) * a.skill_level(pid, SKILL) / 100.0
	return out * (float((HandLines.cfg()["pole"] as Dictionary)["hold"]) if item == POLE else 1.0)


static func _fight(a: GameAuthority, pid: int, ln: Dictionary, dt: float) -> void:
	var f: Dictionary = ln["fight"]
	var was := float(f["d"])
	var end := LineFight.step(f, bool(ln["pull"]), minf(dt, 0.1), hold(a, pid, str(ln["item"])), float(ln["most"]))
	_swim(a, pid, ln, was, dt)
	var nm := Animals.name_of({"species": ln["species"]}).to_lower()
	match end:
		"snap":
			ln["bait"] = {}
			var addr := line_addr(a, pid)
			_end(a, pid)
			Inventory.remove(a.inventory(pid), addr, 1)
			a.inventory_changed.emit(pid)
			a.feedback.emit(pid, "The cord snaps! The %s is gone with the hook." % nm)
		"slack":
			ln["bait"] = {}
			_end(a, pid)
			a.feedback.emit(pid, "The line went slack and the %s threw the hook." % nm)
		"in":
			_land(a, pid, ln, nm)


## The float follows the fish: out and in along the line, and to the side as it
## runs, but never up on land.
static func _swim(a: GameAuthority, pid: int, ln: Dictionary, was: float, dt: float) -> void:
	if not Canoes.riding(a, pid).is_empty():
		return   # straight down
	var f: Dictionary = ln["fight"]
	var from: Vector3 = a.players[pid]["pos"]
	var at: Vector3 = ln["at"]
	var out := Vector2(at.x - from.x, at.z - from.z)
	var turn := (1.0 if int(f["n"]) % 4 < 2 else -1.0) * (0.35 if f["run"] else 0.08) * dt
	var way := out.normalized().rotated(turn) if out.length() > 0.1 else Vector2(0, 1)
	var len := maxf(0.6, out.length() + float(f["d"]) - was)
	for w: Vector2 in [way, out.normalized()]:
		var q := Vector3(from.x + w.x * len, at.y, from.z + w.y * len)
		if FishHabits.water_here(a, q.x, q.z, at.y + 1.0).x > 0.1:
			ln["at"] = q
			return


static func _land(a: GameAuthority, pid: int, ln: Dictionary, nm: String) -> void:
	var sp := str(ln["species"])
	var boat := Canoes.riding(a, pid)
	var pos: Vector3 = a.players[pid]["pos"]
	if not boat.is_empty():
		pos = (boat["pos"] as Vector3) + Vector3(0, Canoes.seat_m(), 0)
	var f: Dictionary = ln["fight"]
	ln["bait"] = {}
	_end(a, pid)
	var id := a.entities.add(Butchery.make(Animals.make(sp, pos)), true)
	WildStocks.take(a, sp, ln["at"], 1, false, pid)
	if str(ln["item"]) == POLE:
		a._wear_held(pid, POLE, -1, {"ok": true})
	a.feedback.emit(pid, "You land a %s%s. Gut it with a sharp edge." % [nm, " in the canoe" if not boat.is_empty() else ""])
	Workpieces._practice(a, pid, SKILL, float(HandLines.cfg()["xp"]) * (0.5 + float(f["s"])))
	var thin := WildStocks.band_text(WildStocks.group_of(sp), WildStocks.level_for(a, sp, ln["at"]))
	if thin != "":
		a.feedback.emit(pid, thin)
	ln["landed"] = id


# --- helpers --------------------------------------------------------------------

static func _show(a: GameAuthority, pid: int, ln: Dictionary) -> void:
	ln["show"] = 0.0
	var at: Vector3 = ln["at"]
	var out := {"at": [snappedf(at.x, 0.05), snappedf(at.y, 0.05), snappedf(at.z, 0.05)], "ph": str(ln["ph"]), "pole": str(ln["item"]) == POLE}
	if str(ln["ph"]) == FIGHT:
		var f: Dictionary = ln["fight"]
		out["strain"] = snappedf(float(f["strain"]), 0.02)
		out["run"] = bool(f["run"])
		out["spent"] = LineFight.spent(f)
	(a.players[pid] as Dictionary)["fishing"] = out


static func _flat(dir: Vector3) -> Vector3:
	var d := Vector3(dir.x, 0, dir.z)
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD


static func _take(a: GameAuthority, pid: int, item: String) -> Dictionary:
	var inv := a.inventory(pid)
	for ad: String in Inventory.addresses(inv):
		var st = Inventory.get_slot(inv, ad)
		if st != null and st["item"] == item:
			var one := Inventory.remove(inv, ad, 1)
			a.inventory_changed.emit(pid)
			return one
	return {}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_line() -> RmbRow:
	# A line brought in, or let down from a canoe (Block, question 3565; Kyle, question 4955).
	return RmbRow.make("fishing.line",
		func(c: RmbClick) -> bool: return LineFishing.wants(c.a, c.pid, c.item),
		func(c: RmbClick) -> Dictionary: return LineFishing.use(c.a, c.pid))
