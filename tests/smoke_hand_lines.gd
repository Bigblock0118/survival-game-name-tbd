extends RefCounted
## Smoke checks for fishing with a line (LineFishing, HandLines; Block,
## 2026-12-29, questions 3565 and 4955): thrown from the bank, the strike, the
## fight and the ways to lose a fish, the pole, the boxes, and let down from a
## canoe. Digs its own pond in the flat site and puts the ground back after. Own
## file; run from smoke_test.gd with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- fishing with a line")
	var a: GameAuthority = t.authority
	var ents: EntityManager = t.entities
	t.check(HandLines.is_hand_line("bone_hook_line") and HandLines.is_hand_line("copper_hook_line") and not HandLines.is_hand_line("gorge_line"),
		"the bone and copper hook lines are hand lines; the gorge isn't")
	t.check(not HandLines.cfg().is_empty() and float(HandLines.cfg().get("mult", 0.0)) > 1.0,
		"a hand line is fished faster than a set line")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the hand line tests")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	var dug := _dig_pond(a, site)
	var surf := float(site.y + 1)
	var mid := Vector3(site.x + 4.5, surf, site.z + 4.5)
	# On foot, a hook line held over the pond is still set as a trap.
	t._stand(Vector3(site.x - 1.5, surf, site.z + 4.5))
	a.give_stack(1, Quality.make_stack("bone_hook_line"))
	a.give_stack(1, Quality.make_stack("fish_raw", 3))
	t._select("bone_hook_line")
	t.check(not LineFishing.wants(a, 1, "bone_hook_line"), "on foot a right-click with a hook line still sets it as a trap")
	_bank(t, a, ents, site)
	_pole(t, a, site)
	_boxes(t, a)
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("bone_hook_line"))
	a.give_stack(1, Quality.make_stack("fish_raw", 3))
	var cid := _canoe(a, ents, mid)
	t._stand(mid)
	Storage.open(a, 1, cid, ents.get_entity(cid))
	var rb := a.request_board(1, true)
	t.check(rb.get("ok", false) and not Canoes.riding(a, 1).is_empty(), "you sit in the canoe on the pond (%s)" % str(rb.get("reason", "")))
	if Canoes.riding(a, 1).is_empty():
		_undo(t, a, ents, cid, dug, saved_pos)
		return
	t._select("bone_hook_line")
	_depths(t, a)
	# From a canoe the line goes straight down, by either button.
	var r := a.request_place(1, "", {})
	var ln := LineFishing.line_of(a, 1)
	t.check(r.get("ok", false) and str(r.get("action", "")) == "throw_line" and not ln.is_empty(), "in the canoe a right-click lets the line down (%s)" % str(r.get("reason", "")))
	t.check(a.count_item(1, "fish_raw") == 2 and a.count_item(1, "bone_hook_line") == 1, "one bait goes on the hook and the line stays in your hand")
	var hull: Dictionary = Canoes.riding(a, 1)
	var off: Vector3 = ((ln.get("at", hull["pos"]) as Vector3) - (hull["pos"] as Vector3)).rotated(Vector3.UP, -float(hull.get("yaw", 0.0)))
	t.check(absf(off.x) > Canoes.half_size(hull).x + 0.3 and absf(off.x) < 2.0, "the float sits beside the canoe, not in it (%.2f m from its middle)" % off.x)
	t.check(absf(float(ln.get("depth", 0.0)) - 3.0) < 0.3, "the line goes down to the bed, 3 m (%s)" % str(ln.get("depth", 0.0)))
	r = a.request_place(1, "", {})
	t.check(r.get("ok", false) and str(r.get("action", "")) == "line_in" and a.count_item(1, "fish_raw") == 3 and LineFishing.line_of(a, 1).is_empty(),
		"a second right-click brings it in with the bait")
	a.request_fish(1, "throw", Vector3.FORWARD, 0.0)
	var got := _catch(a, ents)
	t.check(str(got.get("species", "")) != "" and (got["pos"] as Vector3).distance_to(Canoes.riding(a, 1)["pos"]) < 1.5, "a fish fought in from the canoe lies by the seat")
	if not got.is_empty():
		ents.remove(int(got["id"]))
	# The canoe moves off: the line comes in with its bait.
	a.request_fish(1, "throw", Vector3.FORWARD, 0.0)
	var baits := a.count_item(1, "fish_raw")
	ln = LineFishing.line_of(a, 1)
	var was: Vector3 = ln["at"]
	for i in 12:   # half a metre a second, as a river takes it: 6 m would be past drift_m
		ln["from"] = (ln["from"] as Vector3) - Vector3(0.5, 0, 0)
		LineFishing.step(a, 1, 1.0)
		ln["t"] = 0.0
		ln["ph"] = LineFishing.WAIT
		ln["bite_h"] = -1.0
	t.check(not LineFishing.line_of(a, 1).is_empty(), "a canoe drifting with the stream keeps its line down")
	a.players[1]["pos"] = (a.players[1]["pos"] as Vector3) + Vector3(0.4, 0, 0)
	LineFishing.step(a, 1, 0.1)
	t.check(absf((ln["at"] as Vector3).x - was.x - 0.4) < 0.05, "and the float goes along beside it (%.2f m)" % ((ln["at"] as Vector3).x - was.x))
	ln["from"] = (ln["from"] as Vector3) + Vector3(float(HandLines.cfg()["drift_m"]) + 1.0, 0, 0)
	LineFishing.step(a, 1, 0.1)
	t.check(LineFishing.line_of(a, 1).is_empty() and a.count_item(1, "fish_raw") == baits + 1, "moving off pulls the line in with the bait still on")
	_undo(t, a, ents, cid, dug, saved_pos)


## Thrown from the bank: how far, what is refused, the strike and the ways to
## lose a fish.
static func _bank(t, a: GameAuthority, ents: EntityManager, site: Vector3i) -> void:
	var out := Vector3(1, 0, 0)
	_take_all(a, "fish_raw")
	var r := a.request_fish(1, "throw", out, 0.6)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("Bait"), "with no bait the line isn't thrown (%s)" % str(r.get("reason", "")))
	a.give_stack(1, Quality.make_stack("fish_raw", 5))
	r = a.request_fish(1, "throw", -out, 0.6)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("dry ground") and a.count_item(1, "fish_raw") == 5, "thrown over land it is refused, bait and all (%s)" % str(r.get("reason", "")))
	r = a.request_fish(1, "throw", out, 0.6)
	var ln := LineFishing.line_of(a, 1)
	t.check(r.get("ok", false) and not ln.is_empty() and a.count_item(1, "fish_raw") == 4, "drawn back and let go over the pond, the line is out with one bait on it (%s)" % str(r.get("reason", "")))
	if ln.is_empty():
		return
	var at: Vector3 = ln["at"]
	t.check(absf(at.x - (site.x - 1.5) - LineFishing.throw_m("bone_hook_line", 0.6)) < 0.1 and absf(at.y - (site.y + 1)) < 0.6,
		"it lands as far out as it was drawn back, on the water (%.1f m)" % (at.x - site.x + 1.5))
	t.check(LineFishing.shown(a, 1).get("ph", "") == LineFishing.WAIT, "everyone's game is told where the float is")
	t.check(not (ln["odds"] as Dictionary).is_empty() and float(ln["bite_h"]) > a.clock.hours and not (ln["dips"] as Array).is_empty(), "a fish will come to it, after a nibble or more")
	# Dips before the bite; a strike at one frightens it off.
	var deep := float((ln["dips"] as Array).max())
	ln["bite_h"] = a.clock.hours + (deep - 0.05) / LineFishing._hour_s()
	LineFishing.step(a, 1, 0.05)
	t.check(str(ln["ph"]) == LineFishing.NIBBLE, "the float dips when it nibbles")
	r = a.request_fish(1, "strike", Vector3.ZERO, 0.0)
	t.check(str(r.get("action", "")) == "too_soon" and str(ln["ph"]) == LineFishing.WAIT and float(ln["bite_h"]) > a.clock.hours, "a strike at a nibble is too soon: it goes, and the bait stays out")
	# Under, and nobody strikes.
	_bite(a)
	t.check(str(ln["ph"]) == LineFishing.UNDER, "when its time comes the float goes under")
	LineFishing.step(a, 1, 60.0)
	t.check(LineFishing.line_of(a, 1).is_empty() and LineFishing.shown(a, 1).is_empty() and a.count_item(1, "fish_raw") == 4 and a.count_item(1, "bone_hook_line") == 1,
		"left too long the bait is gone, the line kept")
	# Struck and fought in.
	a.request_fish(1, "throw", out, 0.6)
	var before := ents.typed("carcass").size()
	var got := _catch(a, ents)
	t.check(not got.is_empty() and ents.typed("carcass").size() == before + 1 and a.count_item(1, "fish_raw") == 3 and a.count_item(1, "bone_hook_line") == 1,
		"struck in time and pulled between its runs, the %s is landed, the bait eaten" % str(got.get("species", "")))
	if not got.is_empty():
		ents.remove(int(got["id"]))
	# Slack: it throws the hook, the line is kept.
	a.request_fish(1, "throw", out, 0.6)
	_bite(a)
	a.request_fish(1, "strike", Vector3.ZERO, 0.0)
	for i in 600:
		LineFishing.step(a, 1, 0.1)
		if LineFishing.line_of(a, 1).is_empty():
			break
	t.check(LineFishing.line_of(a, 1).is_empty() and a.count_item(1, "bone_hook_line") == 1 and ents.typed("carcass").size() == before, "never pulled, it throws the hook but you keep the line")
	# Snapped: the hook line is lost.
	a.request_fish(1, "throw", out, 0.6)
	_bite(a)
	LineFishing.line_of(a, 1)["species"] = "sturgeon"
	a.request_fish(1, "strike", Vector3.ZERO, 0.0)
	a.request_fish(1, "pull", Vector3.ZERO, 0.0)
	for i in 600:
		LineFishing.step(a, 1, 0.1)
		if LineFishing.line_of(a, 1).is_empty():
			break
	t.check(a.count_item(1, "bone_hook_line") == 0 and ents.typed("carcass").size() == before, "hauled on without letting go, a sturgeon snaps the cord and takes the hook line")
	# Another thing in hand: the line comes in.
	a.give_stack(1, Quality.make_stack("bone_hook_line"))
	t._select("bone_hook_line")
	a.request_fish(1, "throw", out, 0.6)
	a.give_stack(1, Quality.make_stack("stick"))
	t._select("stick")
	LineFishing.step(a, 1, 0.1)
	t.check(LineFishing.line_of(a, 1).is_empty(), "taking another thing in hand pulls the line in")


## A fishing pole throws a carried hook line further and holds more.
static func _pole(t, a: GameAuthority, _site: Vector3i) -> void:
	t.check(str(GameData.recipe("fishing_pole").get("output", "")) == "fishing_pole" and HeldModels.has_model("fishing_pole") and VoxelItems.is_voxelized("fishing_pole"),
		"a fishing pole is made from a pole and has its model")
	t._clear_inv()
	a.give_stack(1, Quality.make_stack("fishing_pole"))
	a.give_stack(1, Quality.make_stack("fish_raw", 2))
	t._select("fishing_pole")
	var r := a.request_fish(1, "throw", Vector3(1, 0, 0), 0.3)
	t.check(not r.get("ok", true) and str(r.get("reason", "")).contains("hook line"), "a pole needs a hook line carried")
	a.give_stack(1, Quality.make_stack("shell_hook_line"))
	a.give_stack(1, Quality.make_stack("copper_hook_line"))
	r = a.request_fish(1, "throw", Vector3(1, 0, 0), 0.3)
	t.check(r.get("ok", false) and str(LineFishing.line_of(a, 1).get("kind", "")) == "copper_hook_line", "with a pole in hand the best hook line carried is fished (%s)" % str(r.get("reason", "")))
	t.check(LineFishing.throw_m("fishing_pole", 1.0) > LineFishing.throw_m("bone_hook_line", 1.0) * 1.5 and LineFishing.hold(a, 1, "fishing_pole") > LineFishing.hold(a, 1, "bone_hook_line"),
		"the pole throws further, and bends so the cord takes more")
	a.request_fish(1, "in", Vector3.ZERO, 0.0)
	var model := HeldModels.build("fishing_pole", PlayerModel.material)
	var tip := FishingPole.tip_of(model)
	var up := _tip_at(model, tip)
	model.rotation_degrees.x = FishingPole.TILT + 34.0   # held up against a fish
	FishingPole.bend(tip, 0.75, Vector3(0, -1.5, -6))
	var down := _tip_at(model, tip)
	t.check(up.y > 1.9 and down.y < up.y - 0.25 and -down.z > 0.7, "a fish on bows the pole right over (its tip %.2f m down and %.2f m forward)" % [up.y - down.y, -down.z])
	model.rotation_degrees.x = FishingPole.TILT
	var far := Vector3(3, -1, -6)
	FishingPole.bend(tip, 0.7, model.transform * far)
	t.check(_tip_at(model, tip).x > 0.2, "the pole bows to the side the fish is on")
	model.rotation_degrees.x = FishingPole.TILT + 34.0
	FishingPole.bend(tip, 0.7, Vector3(0, -1.5, -6))
	var back := _tip_at(model, tip).length()
	model.rotation_degrees.x = FishingPole.TILT
	FishingPole.bend(tip, 0.7, Vector3(0, -1.5, -6))
	t.check(back < _tip_at(model, tip).length() - 0.03, "pulled back against the fish it bows more than pointed at it")
	var lay := FpHands.layout("fishing_pole")
	var along := model.basis.y.normalized()
	for side: String in ["left", "right"]:
		var at: Vector3 = lay[side]
		t.check((at - along * at.dot(along)).length() < 0.02, "the %s hand is on the pole" % side)
	model.free()


static func _tip_at(root: Node3D, tip: Node3D) -> Vector3:
	var p := Vector3.ZERO
	var n := tip
	while n != root:
		p = n.transform * p
		n = n.get_parent() as Node3D
	return p


## What the box says: what is missing, throwing, a line that is out, a fish on.
static func _boxes(t, a: GameAuthority) -> void:
	var hc := HintCtx.new()
	hc.authority = a
	hc.entities = a.entities
	hc.pid = 1
	var rows := FishingHints.rows(hc)
	t.check(rows.size() == 1 and str(rows[0][0]) == "Hold LMB" and bool(rows[0][2]), "with pole, line and bait the box says how to throw")
	_take_all(a, "fish_raw")
	rows = FishingHints.rows(hc)
	t.check(not bool(rows[0][2]) and str(rows[0][1]).contains("bait"), "without bait it says so")
	var cue := FishCue.new()
	cue.step(a, 1, 0.5, 0.1)
	t.check(cue.on() and is_equal_approx(cue.progress, 0.5) and cue.title == "", "drawing back fills the bar")
	a.players[1]["fishing"] = {"at": [0, 0, 0], "ph": LineFishing.FIGHT, "strain": 0.9, "run": true, "spent": false, "pole": true}
	cue.step(a, 1, -1.0, 9.0)
	t.check(cue.danger and cue.mark > 0.0 and cue.words.contains("let go"), "a fish running hard turns the bar red and says let go")
	a.players[1].erase("fishing")
	cue.step(a, 1, -1.0, 0.1)
	t.check(not cue.on(), "with no line out the box is the target's again")


## The fish that will come takes the bait now.
static func _bite(a: GameAuthority) -> void:
	LineFishing.line_of(a, 1)["bite_h"] = a.clock.hours
	LineFishing.step(a, 1, 0.01)


## Strike the next bite and fight it as a careful player does. The carcass, or {}.
static func _catch(a: GameAuthority, ents: EntityManager) -> Dictionary:
	var had := {}
	for e: Dictionary in ents.typed("carcass"):
		had[int(e["id"])] = true
	_bite(a)
	a.request_fish(1, "strike", Vector3.ZERO, 0.0)
	for i in 900:
		var ln := LineFishing.line_of(a, 1)
		if ln.is_empty():
			break
		a.request_fish(1, "give" if (ln["fight"] as Dictionary)["run"] else "pull", Vector3.ZERO, 0.0)
		LineFishing.step(a, 1, 0.1)
	for e: Dictionary in ents.typed("carcass"):
		if not had.has(int(e["id"])):
			return e
	return {}


## Which fish take the hook by its depth: none in water shallower than they
## keep to, a bed fish only when the hook reaches the bed.
static func _depths(t, a: GameAuthority) -> void:
	var p: Vector3 = Canoes.riding(a, 1)["pos"]
	var wh := FishHabits.water_here(a, p.x, p.z)
	var all := HandLines.odds_at(a, "bone_hook_line", p, wh.x, wh.y, wh.x)
	var short := HandLines.odds_at(a, "bone_hook_line", p, wh.x, wh.y, 0.2)
	t.check(short.size() <= all.size(), "a hook hanging just under the surface takes no more kinds than one at the bed")
	var shallow := HandLines.odds_at(a, "bone_hook_line", p, 0.1, wh.y, 0.1)
	t.check(shallow.is_empty(), "no fish lives in a hand's depth of water")
	var bottom_ok := true
	for sp in all:
		if bool(Animals.spec(str(sp)).get("bottom", false)) and short.has(sp):
			bottom_ok = false
	t.check(bottom_ok, "a bed fish takes only a hook that reaches the bed")


static func _take_all(a: GameAuthority, item: String) -> void:
	var inv := a.inventory(1)
	for ad in Inventory.addresses(inv):
		var s = Inventory.get_slot(inv, ad)
		if s != null and s["item"] == item:
			Inventory.remove(inv, ad, int(s["count"]))
	a.inventory_changed.emit(1)


static func _canoe(a: GameAuthority, ents: EntityManager, at: Vector3) -> int:
	var st := Gathering.stack_of(Canoes.ITEM, "pine", "green")
	var slots := []
	slots.resize(int(Storage.cdef(Canoes.ITEM).get("slots", 6)))
	st["contents"] = slots
	var id := ents.add({"type": "storage", "pos": at - Vector3(0, 1, 0), "item": st, "by": 1, "yaw": 0.0}, true)
	Canoes.settle(a, ents.get_entity(id))
	return id


## A pond 9 by 9 blocks and 3 m deep, open above.
static func _dig_pond(a: GameAuthority, site: Vector3i) -> Dictionary:
	var was := {}
	for bx in range(site.x, site.x + 9):
		for bz in range(site.z, site.z + 9):
			for by in range(site.y - 2, site.y + 1):
				var k := Vector3i(bx, by, bz)
				was[k] = a.world.get_block(bx, by, bz)
				a.world.set_block(bx, by, bz, VoxelDefs.WATER)
			for by in [site.y + 1, site.y + 2]:
				var k := Vector3i(bx, by, bz)
				was[k] = a.world.get_block(bx, by, bz)
				a.world.set_block(bx, by, bz, VoxelDefs.AIR)
	return was


static func _undo(t, a: GameAuthority, ents: EntityManager, cid: int, dug: Dictionary, saved_pos: Vector3) -> void:
	if not Canoes.riding(a, 1).is_empty():
		a.request_board(1, false)
	a.players[1].erase("boat")
	if not ents.get_entity(cid).is_empty():
		ents.remove(cid)
	for k in dug:
		a.world.set_block(k.x, k.y, k.z, int(dug[k]))
	t._clear_inv()
	a.update_player_position(1, saved_pos)
	a.survival_frozen = false
