class_name Seines
extends RefCounted
## The beach seine (asked for by Kyle, 2026-12-24; docs/design/fish-frames-and-seines.md):
## a long net with floats along its top and sinkers along its foot, a staff
## at each end. Right-click it onto the shore: one end's staff is driven in
## there and you hold the other as the net pays out. Two players each hold
## an end and wade through the shallows; a player on their own leaves the
## staked end on the bank and wades out in an arc. Walking both ends back up
## onto the shore hauls the net in: the fish in the water it swept come up
## with it, by the area swept, how deep it was, the bed and what lives there.
##
## Entity {"type": "seine", "pos": the net's middle, "a", "b": its ends,
## "ha", "hb": the player holding each end (-1: staked in the ground or let
## go), "net": the seine's stack, "swept" (m2 of water swept since the last
## haul, counting only the share the net reaches the bed in), "sx", "sz",
## "sd", "rock" (sums for the swept area's middle, depth and rocky share),
## "surf": the water's surface at the last sweep, "bow": the way the net
## last moved (it trails behind), "hauls"}. The host moves held ends with
## their holders every frame (step_all); clients draw what it sends.
## Numbers in data/animals.json "seine".

const TYPE := "seine"
const ITEM := "beach_seine"
const SALT := 7741
const FREE := -1


static func cfg() -> Dictionary:
	return Animals.cfg("seine")


static func is_seine(item_id: String) -> bool:
	return item_id == ITEM


static func length_m() -> float:
	return float(cfg().get("length_m", 20.0))


## The end key ("a" or "b") pid holds, or "".
static func held_end(e: Dictionary, pid: int) -> String:
	if int(e.get("ha", FREE)) == pid:
		return "a"
	if int(e.get("hb", FREE)) == pid:
		return "b"
	return ""


static func other(k: String) -> String:
	return "b" if k == "a" else "a"


## Water depth over the ground at point p (feet height), 0 when dry.
static func depth_at(a: GameAuthority, p: Vector3) -> float:
	var x := floori(p.x * 2.0)
	var z := floori(p.z * 2.0)
	var y := floori((p.y + 0.05) * 2.0)
	if a.world.get_micro(x, y, z) != VoxelDefs.WATER:
		return 0.0
	var top := y
	while top - y < 8 and a.world.get_micro(x, top + 1, z) == VoxelDefs.WATER:
		top += 1
	return maxf(0.0, (top + 1) * 0.5 + Sea.surface_shift(a.world, p.x, p.z) - p.y)


static func ashore(a: GameAuthority, p: Vector3) -> bool:
	return depth_at(a, p) <= float(cfg().get("ashore_m", 0.2))


# --- setting it out ----------------------------------------------------------

## Right-click the seine onto the ground or the bed: stake one end there and
## hold the other.
static func set_out(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel":
		return a._fail(pid, "Drive the staff into the ground or the bed at the water's edge.")
	var mc: Vector3i = target["micro"]
	var c := GameAuthority.micro_center(mc)
	var at := Vector3(c.x, (mc.y + 1) * VoxelDefs.MICRO_SIZE, c.z)
	if not a._in_reach(pid, at):
		return a._fail(pid, "Too far away.")
	var me: Vector3 = a.players[pid]["pos"]
	var inv := a.inventory(pid)
	var st := Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var e := {"type": TYPE, "pos": (at + me) * 0.5, "a": at, "b": me, "ha": FREE, "hb": pid, "net": st,
		"swept": 0.0, "sx": 0.0, "sz": 0.0, "sd": 0.0, "rock": 0.0, "surf": -1.0, "bow": Vector2.ZERO, "hauls": 0}
	var id := a.entities.add(e, true)
	a.feedback.emit(pid, "You drive one staff in here and pay the seine out from the other. Wade out through the shallows in an arc and come back ashore to haul it in; someone else can take the staked end (E) and haul with you.")
	return {"ok": true, "action": "set_out_seine", "id": id}


# --- E, hold E ----------------------------------------------------------------

## E: stake the end you hold where you stand, or take up a free end in reach.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var k := held_end(e, pid)
	if k != "":
		e["h" + k] = FREE
		e[k] = a.players[pid]["pos"]
		a.entities.changed(id)
		a.feedback.emit(pid, "You drive your staff into the bed: that end stays here.")
		return {"ok": true, "action": "stake_seine", "end": k}
	var me: Vector3 = a.players[pid]["pos"]
	var best := ""
	var best_d := float(cfg().get("take_m", 3.0))
	for end in ["a", "b"]:
		if int(e["h" + end]) != FREE:
			continue
		var d := me.distance_to(e[end] as Vector3)
		if d <= best_d:
			best_d = d
			best = end
	if best == "":
		if int(e["ha"]) != FREE and int(e["hb"]) != FREE:
			return a._fail(pid, "Both ends of the seine are held.")
		return a._fail(pid, "Walk up to the staked end to take it.")
	e["h" + best] = pid
	a.entities.changed(id)
	var mate := int(e["h" + other(best)])
	a.feedback.emit(pid, "You pull up the staff and take this end of the seine.%s" % ("  Wade through the shallows together and come ashore to haul." if mate != FREE else ""))
	if mate != FREE and mate != pid:
		a.feedback.emit(mate, "%s has taken the other end of the seine." % str(a.players.get(pid, {}).get("name", "Someone")))
	return {"ok": true, "action": "take_seine_end", "end": best}


## Hold E: take the whole seine up, if nobody else holds an end.
static func take(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	for end in ["a", "b"]:
		var h := int(e["h" + end])
		if h != FREE and h != pid:
			return a._fail(pid, "Someone else holds an end of the seine.")
	var me: Vector3 = a.players[pid]["pos"]
	for end in ["a", "b"]:
		if int(e["h" + end]) != pid and me.distance_to(e[end] as Vector3) > float(cfg().get("take_m", 3.0)) * 2.0:
			return a._fail(pid, "Bring both ends in first: walk to the other staff.")
	var st: Dictionary = (e["net"] as Dictionary).duplicate(true)
	if a.give_stack(pid, st) == 0:
		return a._fail(pid, a._room_for(pid, str(st["item"])))
	a.entities.remove(id)
	a.feedback.emit(pid, "You gather the seine up and roll it round its staffs.")
	return {"ok": true, "action": "take_up_seine"}


# --- moving and hauling (host) -------------------------------------------------

## Every frame on the host: held ends follow their holders.
static func step_all(a: GameAuthority) -> void:
	var ids := a.entities.ids_of_type(TYPE)
	if ids.is_empty():
		return
	for id in ids:
		var e := a.entities.get_entity(int(id))
		if not e.is_empty():
			step(a, int(id), e)


static func step(a: GameAuthority, id: int, e: Dictionary) -> void:
	var c := cfg()
	var length := length_m()
	var a0: Vector3 = e["a"]
	var b0: Vector3 = e["b"]
	var na := a0
	var nb := b0
	var dropped := false
	for k in ["a", "b"]:
		var h := int(e["h" + k])
		if h == FREE:
			continue
		if not a.players.has(h) or bool((a.players[h] as Dictionary).get("dead", false)):
			e["h" + k] = FREE
			dropped = true
			continue
		var p: Vector3 = a.players[h]["pos"]
		var o: Vector3 = nb if k == "a" else na
		var d := Vector2(p.x - o.x, p.z - o.z).length()
		if d > length + float(c.get("let_go_m", 4.0)):
			e["h" + k] = FREE   # walked off with it pulled tight: the staff is torn from the hand
			dropped = true
			a.feedback.emit(h, "The seine pulls tight and the staff is torn from your hands. Go back for it (E).")
			continue
		if d > length:
			var dir := Vector2(p.x - o.x, p.z - o.z).normalized() * length
			p = Vector3(o.x + dir.x, p.y, o.z + dir.y)
		if k == "a":
			na = p
		else:
			nb = p
	var moved := maxf(Vector2(na.x - a0.x, na.z - a0.z).length(), Vector2(nb.x - b0.x, nb.z - b0.z).length())
	if moved < float(c.get("step_m", 0.25)) and not dropped:
		return
	_sweep(a, e, a0, b0, na, nb)
	e["a"] = na
	e["b"] = nb
	e["pos"] = (na + nb) * 0.5
	a.entities.changed(id)
	if float(e["swept"]) >= float(c.get("min_m2", 15.0)) and ashore(a, na) and ashore(a, nb):
		haul(a, id, e)


## Add the water the net crossed going from chord a0-b0 to chord a1-b1.
static func _sweep(a: GameAuthority, e: Dictionary, a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3) -> void:
	var c := cfg()
	# The quad's area, by the shoelace formula in x and z.
	var pts := [a0, b0, b1, a1]
	var s := 0.0
	for i in 4:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[(i + 1) % 4]
		s += p.x * q.z - q.x * p.z
	var area := absf(s) * 0.5
	var m0 := (a0 + b0) * 0.5
	var m1 := (a1 + b1) * 0.5
	var mv := Vector2(m1.x - m0.x, m1.z - m0.z)
	if mv.length() > 0.05:
		e["bow"] = mv.normalized()
	if area <= 0.0:
		return
	# The water where the net's middle is now (it bows out behind the ends).
	var mid := (m0 + m1) * 0.5
	var bow: Vector2 = e["bow"]
	var bowed := mid - Vector3(bow.x, 0.0, bow.y) * minf(a1.distance_to(b1), length_m()) * 0.25
	var top := maxf(a1.y, b1.y) + 3.0
	var w := FishHabits.water_here(a, bowed.x, bowed.z, top)
	var depth := w.x
	if depth < float(c.get("min_depth_m", 0.25)):
		return
	e["surf"] = w.y + depth
	# Deeper than the net reaches, fish slip out under its foot.
	var eff := area * clampf(float(c.get("drop_m", 1.8)) / depth, 0.0, 1.0)
	e["swept"] = float(e["swept"]) + eff
	e["sx"] = float(e["sx"]) + bowed.x * eff
	e["sz"] = float(e["sz"]) + bowed.z * eff
	e["sd"] = float(e["sd"]) + depth * eff
	if FishHabits.bed_kind(a, bowed.x, bowed.z, w.y) == "rock":
		e["rock"] = float(e["rock"]) + eff


## What a haul of this sweep brings in: {species: count}.
static func catch_of(a: GameAuthority, id: int, e: Dictionary) -> Dictionary:
	var c := cfg()
	var swept := float(e["swept"])
	if swept <= 0.0:
		return {}
	var mid := Vector3(float(e["sx"]) / swept, float(e["surf"]), float(e["sz"]) / swept)
	var depth := float(e["sd"]) / swept
	var rock := float(e["rock"]) / swept
	var hour := fmod(a.clock.hours, 24.0)
	var odds := WildStocks.scaled_odds(a, c["catch"], mid)   # fished out waters give less (question 2210)
	var escape := 1.0 - rock * float(c.get("rock_escape", 0.6))
	var out := {}
	var total := 0
	var k := 0
	for sp in odds:
		k += 1
		if not Animals.active(str(sp), hour) or not Traps.lives_here(a, str(sp), mid):
			continue
		if FishHabits.depth_range(str(sp)).x > depth + float(c.get("inshore_m", 2.0)):
			continue   # a deep-water fish: it doesn't come in to the shallows
		if not FishHabits.bed_fits(a, str(sp), mid.x, mid.z, mid.y - depth):
			continue
		var want := swept / 100.0 * float(odds[sp]) * escape
		var n := int(floor(want))
		if WorldGenerator.hash3(id, int(e["hauls"]), k, SALT) < want - n:
			n += 1
		n = mini(n, int(c.get("max_fish", 24)) - total)
		if n > 0:
			out[sp] = n
			total += n
	return out


## Both ends came ashore: the net and what it holds are hauled in.
static func haul(a: GameAuthority, id: int, e: Dictionary) -> void:
	var c := cfg()
	var got := catch_of(a, id, e)
	var rock := float(e["rock"]) / maxf(float(e["swept"]), 0.001)
	var swept := float(e["swept"])
	var na: Vector3 = e["a"]
	var nb: Vector3 = e["b"]
	var at := (na + nb) * 0.5
	var bits := PackedStringArray()
	var i := 0
	for sp in got:
		var n := int(got[sp])
		for j in n:
			var off := Vector3(cos(i * 2.4) * 0.6, 0.0, sin(i * 2.4) * 0.6) * (1.0 + i * 0.08)
			var p := at + off
			p.y = a.world.ground_height_at(p.x, p.z, at.y + 2.0)
			a.entities.add(Butchery.make(Animals.make(str(sp), p)), true)
			i += 1
		WildStocks.take(a, str(sp), at, maxi(1, ceili(n * float(c.get("stock_share", 0.25)))))
		bits.append("%d %s" % [n, Animals.name_of({"species": sp}).to_lower()])
	e["hauls"] = int(e["hauls"]) + 1
	for k in ["swept", "sx", "sz", "sd", "rock"]:
		e[k] = 0.0
	var msg := "You haul the seine up onto the shore. "
	if bits.is_empty():
		msg += "It comes in empty: nothing was in the water you swept just now."
	else:
		msg += "In the bag of the net: %s, flapping on the shore. Butcher them with a sharp edge." % ", ".join(bits)
	if rock > 0.3:
		msg += "  The foot rope snagged on the rocks, and fish slipped out under it."
	# The net wears with every haul, more over rock.
	var net: Dictionary = e["net"]
	var torn := Durability.wear(net, float(c.get("wear", 1.0)) * (1.0 + rock * float(c.get("rock_wear", 3.0))))
	var holders := []
	for k in ["a", "b"]:
		var h := int(e["h" + k])
		if h != FREE and not holders.has(h):
			holders.append(h)
	if torn:
		msg += "  The net has torn beyond mending."
		a.entities.remove(id)
	else:
		a.entities.changed(id)
		msg += "  Wade out again to sweep more, or hold E to roll the seine up."
	for h in holders:
		a.feedback.emit(int(h), msg)
	if not bits.is_empty() and not holders.is_empty():
		var sp0: String = got.keys()[0]
		var thin := WildStocks.band_text(WildStocks.group_of(sp0), WildStocks.level_for(a, sp0, at))
		if thin != "":
			for h in holders:
				a.feedback.emit(int(h), thin)


# --- looks and hints -------------------------------------------------------------

static func aabb(e: Dictionary) -> AABB:
	var na: Vector3 = e["a"]
	var nb: Vector3 = e["b"]
	var lo := na.min(nb) - Vector3(0.6, 0.6, 0.6)
	var hi := na.max(nb) + Vector3(0.6, 1.8, 0.6)
	return AABB(lo, hi - lo)


static func describe(e: Dictionary) -> String:
	var held := 0
	for k in ["a", "b"]:
		if int(e["h" + k]) != FREE:
			held += 1
	var ends: String = ["both ends staked", "one end held", "both ends held"][held]
	var swept := float(e.get("swept", 0.0))
	if swept <= 0.0:
		return "%s; nothing swept yet" % ends
	if swept < float(cfg().get("min_m2", 15.0)):
		return "%s; keep wading: it hasn't swept much water yet" % ends
	return "%s; bring both ends ashore to haul it in" % ends


static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"spot": false,   # lies in the water and along the shore: takes no spot (PlacedThings)
			"aabb": aabb,
			"interact": interact,
			"take_up": true,
			"take_step": take,
			"hint": SeineHints.fill,
			"mesh": SeineViews.mesh_hook,
			"restyle": SeineViews.restyle,
			"redraw": true,
		}},
		"place_item": [is_seine, set_out],
		"rmb_set_down": SeineHints.rmb_set_down,
	}
