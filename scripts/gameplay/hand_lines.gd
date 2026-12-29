class_name HandLines
extends RefCounted
## Hand lines from a canoe (Block, question 3565 (b): "a hand line with a
## bone hook for deep water, used only from a canoe"; Kyle, question 4955:
## a hook and line from the canoe out in deep water, for cod and flounder).
##
## Sitting in a canoe with a hook line in hand, a right-click lets the line
## down over the side, baited from what you carry. The hook hangs as deep as
## the water under the canoe, or as far as the line reaches. A fish that
## lives at that depth (FishHabits: adult cod keep to deep water, flounder
## to the bed) and in that water takes it far sooner than it would a set
## line ('mult' times a set line's chance an hour). A tug says one is on:
## right-click within 'hold_h' game hours to haul it in, or it throws the
## hook and the bait is gone. Paddling off, getting out or taking another
## thing in hand pulls the line in.
##
## Kept on the host only, in the authority's meta, not saved: a line that is
## down when the game is saved is simply in hand again after loading.
## Numbers in data/animals.json "hand_lines" (first draft).

const META := "hand_lines"
const SALT := 49550


static func cfg() -> Dictionary:
	return Animals.cfg("hand_lines")


## Can this item be fished as a hand line? (A set trap kind with
## "hand_line": true: the hook lines, not the gorge.)
static func is_hand_line(item_id: String) -> bool:
	return Traps.is_trap_item(item_id) and bool(Traps.kind_cfg(item_id).get("hand_line", false))


static func _lines(a: GameAuthority) -> Dictionary:
	if not a.has_meta(META):
		a.set_meta(META, {})
	return a.get_meta(META)


## The line player `pid` has down, or {}.
static func line_of(a: GameAuthority, pid: int) -> Dictionary:
	if not a.has_meta(META):
		return {}
	return (a.get_meta(META) as Dictionary).get(pid, {})


## True when a right-click with `item` is a hand line from a canoe: the
## player sits in one and holds a hook line (whatever is aimed at).
static func wants(a: GameAuthority, pid: int, item: String, _target: Dictionary) -> bool:
	return is_hand_line(item) and not Canoes.riding(a, pid).is_empty()


## Right-click: let the line down, or haul in what is on it.
static func use(a: GameAuthority, pid: int, addr: String, _target: Dictionary) -> Dictionary:
	if line_of(a, pid).is_empty():
		return let_down(a, pid, addr)
	return pull_up(a, pid)


## The hourly chance each fish takes the hook at `p`, with the hook `hook_m`
## down in water `depth` deep over a bed at `bed` ({species: chance}).
static func odds_at(a: GameAuthority, kind: String, p: Vector3, depth: float, bed: float, hook_m: float) -> Dictionary:
	var catch: Dictionary = Traps.kind_cfg(kind).get("catch", {})
	var hour := fmod(a.clock.hours, 24.0)
	var place := SeaPlaces.name_at(a.world, p.x, p.z)   # a fishing bank bites best (Kyle, 2026-12-28)
	var out := {}
	for sp in catch:
		var s := str(sp)
		if Animals.spec(s).is_empty() or not Animals.in_waters(a, s, p.x, p.z) or not Animals.active(s, hour):
			continue
		if not FishHabits.depth_fits(s, depth):
			continue
		if bool(Animals.spec(s).get("bottom", false)):
			# A bed fish takes only a hook that reaches the bed.
			if hook_m < depth - 0.01 or not FishHabits.bed_fits(a, s, p.x, p.z, bed):
				continue
		else:
			var r := FishHabits.depth_range(s)
			if hook_m < minf(r.x, depth) - 0.01:
				continue   # the hook hangs above the water it keeps to
		out[s] = float(catch[sp]) * SeaPlaceLife.crowd(s, place)
	return WildStocks.scaled_odds(a, out, p)   # fished out (question 2210)


## Let the line down over the side of the canoe player `pid` sits in.
static func let_down(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "")
	var kind: String = st["item"]
	var boat := Canoes.riding(a, pid)
	if boat.is_empty():
		return a._fail(pid, "Fish a hand line from a canoe, out on the water.")
	var p: Vector3 = boat["pos"]
	var wh := FishHabits.water_here(a, p.x, p.z)
	var depth := wh.x
	var c := cfg()
	if depth < float(c.get("min_depth_m", 2.0)):
		return a._fail(pid, "The water is too shallow under the canoe for a hand line: paddle out where it's at least %s deep." % Units.length(float(c.get("min_depth_m", 2.0))))
	var need: Array = Traps.kind_cfg(kind).get("bait", [])
	var bait_id := ""
	for iid in need:
		if a.count_item(pid, str(iid)) > 0:
			bait_id = str(iid)
			break
	if bait_id == "" and not need.is_empty():
		var names := PackedStringArray()
		for iid in need:
			names.append(ItemDefs.item_name(str(iid)).to_lower())
		return a._fail(pid, "Bait the hook first: carry %s." % " or ".join(names))
	var bait := {}
	if bait_id != "":
		var inv := a.inventory(pid)
		for ad in Inventory.addresses(inv):
			var s2 = Inventory.get_slot(inv, ad)
			if s2 != null and s2["item"] == bait_id:
				bait = Inventory.remove(inv, ad, 1)
				break
		a.inventory_changed.emit(pid)
	var line_m := float(c.get("line_m", 30.0))
	var hook_m := minf(depth, line_m)
	var now := a.clock.hours
	var odds := odds_at(a, kind, p, depth, wh.y, hook_m)
	var ln := {"kind": kind, "at": p, "bait": bait, "down_h": now, "bite_h": -1.0, "species": "",
		"hooked_h": -1.0, "depth": depth, "hook_m": hook_m}
	_roll_bite(a, pid, ln, odds)
	_lines(a)[pid] = ln
	var how := "to the bed, %s down" % Units.length(depth) if hook_m >= depth else "until the line runs out, %s down" % Units.length(hook_m)
	a.feedback.emit(pid, "You bait the hook with %s and let the line down %s.  Keep the canoe still and wait for a tug; right-click again to pull it up." % [
		ItemDefs.item_name(bait_id).to_lower() if bait_id != "" else "nothing", how])
	return {"ok": true, "action": "let_down_line", "depth": depth, "odds": odds}


## When the next fish takes the hook, and which: a wait drawn from the
## summed chance an hour (times 'mult'), the fish by its share of it.
static func _roll_bite(a: GameAuthority, pid: int, ln: Dictionary, odds: Dictionary) -> void:
	var total := 0.0
	for sp in odds:
		total += float(odds[sp])
	var rate := total * float(cfg().get("mult", 12.0))
	if rate <= 0.0:
		return
	var key := int(floor(a.clock.hours * 600.0))
	var u := clampf(WorldGenerator.hash3(pid, key, 1, SALT), 0.0, 0.999)
	ln["bite_h"] = a.clock.hours - log(1.0 - u) / rate
	var pick := WorldGenerator.hash3(pid, key, 2, SALT) * total
	for sp in odds:
		pick -= float(odds[sp])
		ln["species"] = sp
		if pick <= 0.0:
			break


## Haul in the fish on the line, or pull the line up empty.
static func pull_up(a: GameAuthority, pid: int) -> Dictionary:
	var ln := line_of(a, pid)
	_lines(a).erase(pid)
	if float(ln.get("hooked_h", -1.0)) < 0.0:
		_give_bait(a, pid, ln)
		a.feedback.emit(pid, "You pull the line up.%s" % ("  The bait is still on the hook." if not (ln.get("bait", {}) as Dictionary).is_empty() else ""))
		return {"ok": true, "action": "pull_line"}
	var sp: String = ln["species"]
	var boat := Canoes.riding(a, pid)
	var cpos: Vector3 = (boat["pos"] as Vector3) + Vector3(0, Canoes.seat_m(), 0) if not boat.is_empty() else a._eye(pid) - Vector3(0, GameAuthority.EYE_HEIGHT, 0)
	var c := Butchery.make(Animals.make(sp, cpos))
	var id := a.entities.add(c, true)
	WildStocks.take(a, sp, ln["at"], 1, false, pid)
	a.feedback.emit(pid, "You haul in a %s, hand over hand, and land it in the canoe.  Butcher it with a sharp edge." % Animals.name_of({"species": sp}).to_lower())
	var thin := WildStocks.band_text(WildStocks.group_of(sp), WildStocks.level_for(a, sp, ln["at"]))
	if thin != "":
		a.feedback.emit(pid, thin)
	return {"ok": true, "action": "haul_line", "species": sp, "carcass": id}


static func _give_bait(a: GameAuthority, pid: int, ln: Dictionary) -> void:
	var bait: Dictionary = ln.get("bait", {})
	if bait.is_empty():
		return
	if a.give_stack(pid, bait.duplicate(true)) <= 0:
		a._spawn_item(bait, a._eye(pid) - Vector3(0, GameAuthority.EYE_HEIGHT, 0))


## Pull the line in without a catch: what is on the hook comes back unless
## a fish had it.
static func _end(a: GameAuthority, pid: int, why: String) -> void:
	var ln := line_of(a, pid)
	_lines(a).erase(pid)
	if float(ln.get("hooked_h", -1.0)) >= 0.0:
		why += "  The fish on it got away with the bait."
	else:
		_give_bait(a, pid, ln)
	a.feedback.emit(pid, why)


## Each frame on the host, for a player with a line down: a bite when its
## time comes, a lost fish when it isn't hauled in, the line pulled in when
## the canoe moves off, they get out or take something else in hand.
static func step(a: GameAuthority, pid: int) -> void:
	var ln := line_of(a, pid)
	if ln.is_empty():
		return
	var boat := Canoes.riding(a, pid)
	if boat.is_empty():
		_end(a, pid, "You pull the line in.")
		return
	var held = Inventory.held(a.inventory(pid))
	if held == null or str(held["item"]) != str(ln["kind"]):
		_end(a, pid, "You pull the line in.")
		return
	var at: Vector3 = ln["at"]
	var bp: Vector3 = boat["pos"]
	if Vector2(bp.x - at.x, bp.z - at.z).length() > float(cfg().get("drift_m", 5.0)):
		_end(a, pid, "The canoe has moved off: you pull the line in.")
		return
	var now := a.clock.hours
	var hooked := float(ln["hooked_h"])
	if hooked < 0.0:
		if float(ln["bite_h"]) >= 0.0 and now >= float(ln["bite_h"]):
			ln["hooked_h"] = now
			ln["bait"] = {}   # taken
			a.feedback.emit(pid, "A tug on the line: something has taken the bait!  Right-click to haul it in.")
	elif now > hooked + float(cfg().get("hold_h", 0.1)):
		_lines(a).erase(pid)
		a.feedback.emit(pid, "The line goes slack: it threw the hook and took the bait.  Right-click to let the line down again.")
