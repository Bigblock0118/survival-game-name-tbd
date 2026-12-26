extends RefCounted
## Smoke checks for held actions that stop when their job is done (HeldStop;
## Block's Stone Age playtest, findings 7, 18 and 23; vault task T-0137).
## Holding the fire drill on a lit fire, the scraper on a scraped pelt and E
## on loose clay with no room each give one message and then send nothing
## more until the key is pressed again; a refusal that can change while held
## (too far away) still repeats; letting go, or taking another item in hand,
## lets the held action work again. Own file so parallel branches don't
## collide in smoke_test.gd; run from there with `t` = the smoke test.

const STROKES := 12   # strokes "held" in each check (the playtest saw 6 to 21 repeats)


static func run(t, site: Vector3i) -> void:
	print("-- Held actions stop when their job is done (HeldStop)")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the held action checks")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	var saved_inv: Dictionary = a.inventory(1).duplicate(true)
	a.survival_frozen = true
	var gy := site.y + 1
	t._stand(Vector3(site.x + 0.5, gy, site.z + 0.5))
	var said: Array[String] = []
	var heard := func(pid: int, text: String) -> void:
		if pid == 1 and text != "":
			said.append(text)
	a.feedback.connect(heard)
	_fire_drill(t, a, site, gy, said)
	_scraper(t, a, site, gy, said)
	_clay(t, a, w, site, gy, said)
	_release(t)
	a.feedback.disconnect(heard)
	var inv := a.inventory(1)
	for k in saved_inv:
		inv[k] = saved_inv[k]
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## Hold the key for STROKES strokes as Player does: each stroke sends the
## request unless the held action is stopped, and notes its result. Returns
## how many requests went out.
static func _hold_strokes(t, hs: HeldStop, button: String, in_hand: String, send: Callable) -> int:
	var sent := 0
	for i in STROKES:
		hs.step(button, true, in_hand)
		if hs.blocks(button):
			continue
		var res: Dictionary = send.call()
		hs.note(button, res, in_hand)
		sent += 1
		t.tick(1500)   # the stroke's time
	return sent


static func _count(said: Array[String], text: String) -> int:
	var n := 0
	for s in said:
		if s.begins_with(text):
			n += 1
	return n


## Finding 7: the drill held on a fire that is already burning.
static func _fire_drill(t, a: GameAuthority, site: Vector3i, gy: int, said: Array[String]) -> void:
	var pos := Vector3(site.x + 1.5, gy, site.z + 0.5)
	var fid := a.entities.add({"type": "fire", "pos": pos, "stage": "fuel", "stage_h": 0.0, "lay": [], "tinder": {}, "cook": [],
		"burn_h": 6.0, "heat_v": 0.0, "ash": 0.0, "drill": 0})
	t._clear_inv()
	t._hold("fire_drill")
	var in_hand := HeldStop.in_hand_of(a.inventory(1))
	var tgt := {"kind": "entity", "id": fid, "position": pos}
	var first := a.request_swing(1, tgt)
	t.check(not first.get("ok", true) and first.get("stop", false), "the drill on a burning fire is refused with a stop (%s)" % str(first))
	said.clear()
	var hs := HeldStop.new()
	var sent := _hold_strokes(t, hs, HeldStop.LMB, in_hand, func() -> Dictionary: return a.request_swing(1, tgt))
	t.check(sent == 1 and _count(said, "It's already burning.") == 1,
		"holding the drill on a lit fire says \"already burning\" once and stops (%d sent, %d said)" % [sent, _count(said, "It's already burning.")])
	# Out of reach can change while held (walk up to it): it still repeats.
	t._stand(Vector3(site.x + 0.5 - 12.0, gy, site.z + 0.5))
	said.clear()
	var far := HeldStop.new()
	var sent_far := _hold_strokes(t, far, HeldStop.LMB, in_hand, func() -> Dictionary: return a.request_swing(1, tgt))
	t.check(sent_far == STROKES and _count(said, "Too far away.") == STROKES,
		"\"too far away\" can change while held, so it keeps repeating (%d sent)" % sent_far)
	t._stand(Vector3(site.x + 0.5, gy, site.z + 0.5))
	a.entities.remove(fid)


## Finding 23: the scraper held on a pelt that is already scraped.
static func _scraper(t, a: GameAuthority, site: Vector3i, gy: int, said: Array[String]) -> void:
	var pos := Vector3(site.x + 1.5, gy, site.z + 1.5)
	var st := Quality.make_stack("hare_hide")
	st["condition"] = "scraped"
	var iid := a._spawn_item(st, pos)
	t._clear_inv()
	t._hold("scraper")
	var in_hand := HeldStop.in_hand_of(a.inventory(1))
	var tgt := {"kind": "entity", "id": iid, "position": pos}
	said.clear()
	var hs := HeldStop.new()
	var sent := _hold_strokes(t, hs, HeldStop.LMB, in_hand, func() -> Dictionary: return a.request_swing(1, tgt))
	var n := _count(said, "Nothing to do with that here")
	t.check(sent == 1 and n == 1, "holding the scraper on a scraped pelt says \"nothing to do\" once and stops (%d sent, %d said)" % [sent, n])
	t.check(not a.entities.get_entity(iid).is_empty(), "the pelt is left lying where it was")
	a.entities.remove(iid)


## Finding 18: E held on loose clay with the hotbar and basket full.
static func _clay(t, a: GameAuthority, w: VoxelWorld, site: Vector3i, gy: int, said: Array[String]) -> void:
	var b := Vector3i(site.x + 2, gy, site.z)
	var old := w.get_block(b.x, b.y, b.z)
	w.set_block(b.x, b.y, b.z, VoxelDefs.LOOSE_CLAY)
	t._clear_inv()
	var inv := a.inventory(1)
	for i in Inventory.hotbar_size(inv):
		inv["hotbar"][i] = Quality.make_stack("scraper")
	var pk := Inventory.pack(inv)
	for i in pk.size():
		pk[i] = Quality.make_stack("scraper")
	var mc := Vector3i(b.x * 2, b.y * 2, b.z * 2)
	var tgt := {"kind": "voxel", "micro": mc, "normal": Vector3i.UP, "position": GameAuthority.micro_center(mc)}
	t.check(a._room_for(1, "raw_clay") != "", "the hotbar and basket are full for the clay check")
	var in_hand := HeldStop.in_hand_of(inv)
	said.clear()
	var hs := HeldStop.new()
	var sent := _hold_strokes(t, hs, HeldStop.E, in_hand, func() -> Dictionary: return a.request_scoop(1, tgt))
	var n := _count(said, "No room for raw clay")
	t.check(sent == 1 and n == 1, "holding E on clay with no room says \"no room\" once and stops (%d sent, %d said)" % [sent, n])
	t.check(VoxelDefs.is_loose(w.get_micro(mc.x, mc.y, mc.z)), "the clay is left where it was")
	w.set_block(b.x, b.y, b.z, old)


## Letting go, or another item taken in hand, lets the held action work again;
## a result with no stop changes nothing; the co-op host's answer maps to the
## held key it belongs to.
static func _release(t) -> void:
	var hs := HeldStop.new()
	hs.note(HeldStop.LMB, {"ok": false, "reason": "Too far away."}, "0:fire_drill")
	t.check(not hs.blocks(HeldStop.LMB), "a refusal with no stop doesn't stop the held action")
	hs.note(HeldStop.LMB, {"ok": false, "reason": "x", "stop": true}, "0:fire_drill")
	hs.step(HeldStop.LMB, true, "0:fire_drill")
	t.check(hs.blocks(HeldStop.LMB) and not hs.blocks(HeldStop.E), "a stop holds only its own key while it stays down")
	hs.step(HeldStop.LMB, false, "0:fire_drill")
	t.check(not hs.blocks(HeldStop.LMB), "letting go of the key lets it work again on the next press")
	hs.note(HeldStop.E, {"ok": false, "stop": true}, "0:")
	hs.step(HeldStop.E, true, "1:stone_hand_axe")
	t.check(not hs.blocks(HeldStop.E), "taking another item in hand lets it work again")
	t.check(HeldStop.BUTTON_OF.get("request_swing", "") == HeldStop.LMB and HeldStop.BUTTON_OF.get("request_scoop", "") == HeldStop.E,
		"a co-op client's host answers stop the held key they belong to (request_swing: left click, request_scoop: E)")
	t.check(ReplicaAuthority.FORWARDED.has("request_swing") and ReplicaAuthority.FORWARDED.has("request_scoop"),
		"the held requests are forwarded to the co-op host, whose answer carries the stop")
