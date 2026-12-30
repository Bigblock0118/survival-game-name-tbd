class_name FarmHands
extends RefCounted
## What held buttons do at farm and herd work (Block, 2026-12-29;
## docs/design/farm-work-by-hand.md): right click with seed casts it over the
## patches swept over (SeedCast), right click with a vessel squeezes a beast's
## milk, let go at the mark (HandMilking), and E sweeps over a sheep's loose wool
## (WoolPluck). Everything is asked of the authority (request_farm_work).
## One for the player (Player.farm).

const TUG_S := 0.8    # s on bare skin before it counts as a tug
const TUFT := "tuft"
const PATCH := "patch"
const REFUSED_S := 1.5   # s before a refused pluck is tried again

var squeezed := -1.0   # seconds the hand has been closed, -1 when it is open
var _was_down := false
var _shut := false     # this press was refused: nothing more until it is let go
var _sheep := -1       # the sheep E is held on
var _tug := 0.0


## The seed, vessel or sheep this press is for: held work, nothing else.
func takes_right_click(p: Player) -> bool:
	var st = Inventory.held(p.authority.inventory(p.player_id))
	return seed_at(p, p.target) != "" or (st != null and Husbandry.wants_milk(p.authority, str(st["item"]), p.target))


## The seed to cast at `t`, or "". Food that is seed too (a leek, peas) is only
## that over a plot it can be cast on: anywhere else held right click eats it.
static func seed_at(p: Player, t: Dictionary) -> String:
	var a := p.authority
	var item := SeedCast.seed_for(a, p.player_id, t)
	if item != "" and EatHold.edible(a, p.player_id, Inventory.held(a.inventory(p.player_id))) and SeedCast.open(a, Farming.aimed_block(a, t), item).is_empty():
		return ""
	return item


func takes_e(p: Player) -> bool:
	return p.target.has(TUFT)


## Put the patch of soil or tuft of wool under the look line into target `t`.
## A sweep that slips off the sheep for a moment while E is held stays on it.
func aim(p: Player, t: Dictionary, origin: Vector3, dir: Vector3) -> Dictionary:
	var a := p.authority
	if seed_at(p, t) != "":
		var b := Farming.aimed_block(a, t)
		var hit = Plane(Vector3.UP, float(b.y + 1)).intersects_ray(origin, dir)   # the soil itself, not the shoots over it
		if hit is Vector3:
			t["position"] = (hit as Vector3).clamp(Vector3(b) + Vector3(0.01, 1, 0.01), Vector3(b) + Vector3(0.99, 1, 0.99))
		t[PATCH] = SeedCast.patch_at(b, t["position"])
		return t
	if not p._use_down():
		_sheep = -1
	var id := int(t["id"]) if t.get("kind", "") == "entity" else -1
	if not _loose(p, id):
		id = _sheep
		if not _loose(p, id) or not WoolTufts.near(p.entities.get_entity(id), origin, dir):
			_sheep = -1
			return t
	var e := p.entities.get_entity(id)
	if id != int(t.get("id", -1)):
		t = {"kind": "entity", "id": id, "distance": origin.distance_to(e["pos"]), "position": e["pos"], "normal": Vector3i.UP}
	_sheep = id if p._use_down() else -1
	var got := WoolTufts.aim(e, origin, dir)
	t[TUFT] = int(got.get("spot", -1))
	t["bare"] = bool(got.get("bare", false))
	t["position"] = got.get("pos", t["position"])
	return t


func _loose(p: Player, id: int) -> bool:
	if id < 0:
		return false
	var e := p.entities.get_entity(id)
	return e.get("type", "") == "animal" and Husbandry.wool_ready(p.authority, e) and int(e.get("led", -1)) != p.player_id


## What of target `t` the marks change with, for the highlight.
func state(p: Player, t: Dictionary) -> String:
	if t.has(TUFT):
		return ":w%d:%d" % [int(t[TUFT]), WoolPluck.done(p.entities.get_entity(int(t["id"]))).size()]
	if t.has(PATCH):
		var e := SeedCast.crop_at(p.authority, Farming.aimed_block(p.authority, t))
		return ":p%d:%s" % [int(t[PATCH]), e.get(SeedCast.KEY, [])]
	return ""


## The marks of target `t`: true when it has some of its own.
func draw(p: Player, im: ImmediateMesh, t: Dictionary) -> bool:
	if t.has(TUFT):
		WoolTufts.draw_marks(im, p.entities.get_entity(int(t["id"])), p.eye_position(), int(t[TUFT]) if not t["bare"] else -1)
		return true
	if not t.has(PATCH):
		return false
	var b := Farming.aimed_block(p.authority, t)
	var item := seed_at(p, t)
	var free := [] if item == "" else SeedCast.open(p.authority, b, item)
	if free.is_empty():
		return false
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in free:
		CarcassMarks.square(im, SeedCast.spot(b, k) + Vector3(0, 0.02, 0), Vector3.UP, Vector3.BACK, 0.05, true, k == int(t[PATCH]))
	im.surface_end()
	return true


## Every frame. True when a held button is at this work, and does nothing else.
func step(p: Player, held: Variant, delta: float) -> bool:
	var down := p._rmb_down()
	var pressed := down and not _was_down
	_was_down = down
	if not down:
		_shut = false
	if not p.input_enabled or Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED or p.authority.vitals(p.player_id).get("asleep", false):
		if squeezed >= 0.0:
			squeezed = -1.0
			p.authority.request_farm_work(p.player_id, "stop", {})   # a panel opened: the hand comes off
		return false
	if squeezed >= 0.0 or (pressed and held != null and Husbandry.wants_milk(p.authority, str(held["item"]), p.target)):
		return _milk(p, down, pressed, delta)
	var item := seed_at(p, p.target) if down else ""
	if item != "":
		_sow(p, item)
		return true
	if p._use_down() and p.target.has(TUFT):
		_pluck(p, delta)
		return true
	_tug = 0.0
	return false


## The host's answer to a joined player's request, which had only said
## "pending": a refusal that waiting won't mend ends the hold, said once.
func answered(p: Player, what: String, res: Dictionary) -> void:
	if res.get("ok", false) or str(res.get("reason", "")) in ["rate", "spot"] or what in ["let_go", "stop"]:
		return
	p.holds.answered(HoldToggle.USE if what == "pluck" else HoldToggle.RMB, res)
	if what == "pluck":
		p._cooldown = maxf(p._cooldown, REFUSED_S)
		return
	_shut = true
	if what == "squeeze":
		squeezed = -1.0


func _ask(p: Player, what: String, t: Dictionary) -> Dictionary:
	var res := p.authority.request_farm_work(p.player_id, what, t)
	if res.get("ok", false):
		p.acted.emit("request_farm_work", res, t)
		p._last_hl_key = ""
	return res


func _milk(p: Player, down: bool, pressed: bool, delta: float) -> bool:
	if pressed:
		var res := _ask(p, "squeeze", p.target)
		p.holds.answered(HoldToggle.RMB, res)
		_shut = not res.get("ok", false) and not res.get("pending", false)
		squeezed = -1.0 if _shut else 0.0
		if not _shut:
			p.feedback.play_motion("milk", float(HandMilking.cfg()["full_s"]))
		return true
	squeezed += delta
	if down:
		p.holds.answered(HoldToggle.RMB, {"ok": true})   # with "Toggle hold actions" the hand stays closed until the next press
		return true
	squeezed = -1.0
	_ask(p, "let_go", p.target)
	return true


func _sow(p: Player, item: String) -> void:
	if p._cooldown > 0.0 or _shut:
		return
	var b := Farming.aimed_block(p.authority, p.target)
	var free := SeedCast.open(p.authority, b, item)
	if not free.has(int(p.target.get(PATCH, -1))) and (not free.is_empty() or SeedCast.unsprouted(SeedCast.crop_at(p.authority, b))):
		return   # on the way to the next patch
	var res := _ask(p, "sow", p.target)
	p.holds.answered(HoldToggle.RMB, res)
	if res.get("ok", false) or res.get("pending", false):
		p._cooldown = float(SeedCast.cfg()["stroke_s"])
		p.feedback.play_motion("sow", p._cooldown * 2.0)
	elif not res.get("reason", "") in ["rate", "spot"]:
		_shut = true   # said why once


func _pluck(p: Player, delta: float) -> void:
	var k := int(p.target[TUFT])
	if k < 0 or not p.target["bare"]:
		_tug = 0.0
	if k < 0 or p._cooldown > 0.0:
		return
	var t := {"kind": "entity", "id": int(p.target["id"]), "spot": k, "position": p.target["position"], "normal": Vector3i.UP}
	if p.target["bare"]:
		_tug += delta
		if _tug < TUG_S:
			return
		_tug = 0.0
		t["over"] = true
	var res := _ask(p, "pluck", t)
	p.holds.answered(HoldToggle.USE, res)
	var s := float(Husbandry.wool_cfg(str(p.entities.get_entity(int(t["id"])).get("species", "sheep"))).get("stroke_s", 0.8))
	p._cooldown = 0.05 if res.get("reason", "") in ["rate", "spot"] else s if res.get("ok", false) or res.get("pending", false) else REFUSED_S
	if res.get("ok", false) or res.get("pending", false):
		p.feedback.play_motion("pluck", s)
