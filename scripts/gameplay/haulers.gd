class_name Haulers
extends RefCounted
## Dragged haulers (M5 leftovers, first draft; Block chose "both, one
## mechanic", 2026-12-17): the pole travois early and the plank sledge later.
## Both are placed storage (Storage, entity type "storage") whose item has a
## `haul` block in data/items.json under `container`. From the open storage
## panel "Hitch up" ties it to the player (request_hitch); it then trails
## behind on its traces (`rope_m`), its contents riding along, and slows the
## player by its load and the ground under it. "Unhitch" (or a jump, a swim,
## dying) leaves it standing where it is.
##
## Entity keys while hitched: "hitched" (player id), "yaw" (facing the
## player), "moved_m" (distance since the last change sent to views and
## co-op clients).
##
## A lashed log (Block, question 151; first draft): right-click cordage onto
## a felled log while pulling a hauler near it to lash the log on (one
## cordage; at most the hauler's `log_max_m` long). The log entity is kept on
## the hauler under "log" (its species, condition, length, radius and work)
## and weighs by its volume and its wood's density (`log_kg`, heavier green).
## Press "Cut loose" in the hauler's open panel (`cut_loose`; Kyle, question
## 402) or right-click cordage onto the hauler again to cut it loose: the log
## lies down beside it. Full blocks stay off haulers.

const SEND_EVERY_M := 1.0


static func haul_cfg(item_id: String) -> Dictionary:
	return Storage.cdef(item_id).get("haul", {})


static func is_hauler(e: Dictionary) -> bool:
	return e.get("type", "") == "storage" and e.has("item") and not haul_cfg(str((e["item"] as Dictionary).get("item", ""))).is_empty()


static func is_hauler_item(item_id: String) -> bool:
	return not haul_cfg(item_id).is_empty()


## The log and traces live on the placed entity, not its inventory stack.
## Both ways of picking a hauler up must leave those in the world.
static func take_up_refusal(e: Dictionary) -> String:
	if not is_hauler(e):
		return ""
	if not Lifting.cargo_of(e).is_empty():
		return "Lift the %s off before picking it up." % Lifting.name_of(Lifting.cargo_of(e)[0])
	if Canoes.is_canoe(e):
		return Canoes.take_up_refusal(e)
	if int(e.get("hitched", -1)) >= 0:
		return "Unhitch the hauler before picking it up."
	if e.has("ox"):
		return "Unhitch the ox before picking it up."
	if e.has("log"):
		return "Cut the lashed log loose before picking up the hauler."
	return Carts.take_up_refusal(e)


## The hauler `pid` is pulling, or {}.
static func hitched_to(a: GameAuthority, pid: int) -> Dictionary:
	var id := int(a.players.get(pid, {}).get("hauling", -1))
	if id < 0:
		return {}
	var e := a.entities.get_entity(id)
	if e.is_empty() or int(e.get("hitched", -1)) != pid:
		a.players[pid].erase("hauling")
		return {}
	return e


## Hitch up the open hauler, or unhitch the one being pulled.
static func toggle(a: GameAuthority, pid: int) -> Dictionary:
	var cur := hitched_to(a, pid)
	if not cur.is_empty():
		unhitch(a, pid)
		return {"ok": true, "action": "unhitch", "id": int(cur["id"])}
	var e := Storage.open_entity(a, pid)
	if e.is_empty() or not is_hauler(e):
		return a._fail(pid, "Open a pole drag sled or sledge first (E on it), then hitch it up.")
	return _hitch(a, pid, e)


## Shift+E (Kyle, 2026-12-26: "should be hold shift and e to drag it", since
## the panel stays open and you can't walk with it): hitch up hauler `id`
## aimed at, with no panel; Shift+E again (`id` -1, or the one pulled) lets
## go of the one being pulled.
static func toggle_at(a: GameAuthority, pid: int, id: int) -> Dictionary:
	var cur := hitched_to(a, pid)
	if not cur.is_empty() and (id < 0 or id == int(cur["id"])):
		unhitch(a, pid)
		a.feedback.emit(pid, "You let go of the traces.")
		return {"ok": true, "action": "unhitch", "id": int(cur["id"])}
	var e := a.entities.get_entity(id) if id >= 0 else {}
	if e.is_empty() or not is_hauler(e):
		return a._fail(pid, "Aim at a drag sled, sledge or boat and press Shift+E to drag it.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	return _hitch(a, pid, e)


static func _hitch(a: GameAuthority, pid: int, e: Dictionary) -> Dictionary:
	var team := Draft.toggle(a, pid, e)   # an ox put in or taken out (Draft)
	if not team.is_empty():
		return team
	var cart_why := Carts.hitch_refusal(e)
	if cart_why != "":
		return a._fail(pid, cart_why)
	if e.has("hitched") and int(e["hitched"]) != pid:
		return a._fail(pid, "Someone else is pulling it.")
	var boat_why := Canoes.hitch_refusal(a, e, pid)
	if boat_why != "":
		return a._fail(pid, boat_why)
	if a.players[pid].has("hauling"):
		unhitch(a, pid)
	e["hitched"] = pid
	e["moved_m"] = 0.0
	a.players[pid]["hauling"] = int(e["id"])
	a.entities.changed(int(e["id"]))
	var nm := ItemDefs.item_name(str(e["item"]["item"])).to_lower()
	a.feedback.emit(pid, "You take up the %s's traces. It drags behind you; the heavier it's loaded the slower you go, and it pulls easier on trails." % nm)
	return {"ok": true, "action": "hitch", "id": int(e["id"])}


static func unhitch(a: GameAuthority, pid: int) -> void:
	var e := hitched_to(a, pid)
	a.players[pid].erase("hauling")
	if e.is_empty():
		return
	e.erase("hitched")
	e.erase("moved_m")
	a.entities.changed(int(e["id"]))


## The player moved from `from` to `to` (GameAuthority.update_player_position):
## drag the hauler along behind on its traces. A jump of 3 m or more (a
## teleport, respawn or load) or deep water drops the traces.
static func follow(a: GameAuthority, pid: int, from: Vector3, to: Vector3) -> void:
	var e := hitched_to(a, pid)
	if e.is_empty():
		return
	if from.distance_to(to) >= 3.0 or Animals._water_at(a, to + Vector3(0, 0.9, 0)):
		unhitch(a, pid)
		a.feedback.emit(pid, "You let go of the traces.")
		return
	drag_to(a, e, to, float(haul_cfg(str(e["item"]["item"])).get("rope_m", 1.6)))


## Slide a hauler after whoever pulls it (a player, or an ox: Draft), now at
## `to`, on `rope` metres of traces. False when it is held fast (a cart at a
## step too high to heave it up).
static func drag_to(a: GameAuthority, e: Dictionary, to: Vector3, rope: float) -> bool:
	var p: Vector3 = e["pos"]
	var flat := Vector2(to.x - p.x, to.z - p.z)
	var d := flat.length()
	if d <= rope:
		return true
	var step := flat.normalized() * (d - rope)
	var nx := p.x + step.x
	var nz := p.z + step.y
	var ny := a.world.ground_height_at(nx, nz, maxf(p.y, to.y) + 1.2)
	var np := Vector3(nx, ny, nz)
	if Carts.too_steep(e, p, np):
		return false
	Trails.step(a, "player", p, np, false)   # a dragged load wears the ground too
	e["pos"] = np
	e["yaw"] = atan2(to.x - nx, to.z - nz)
	if Canoes.is_canoe(e):
		e["pos"] = Vector3(nx, Canoes.rest_y(a.world, np), nz)   # a dragged canoe floats once it reaches deep enough water
	e["moved_m"] = float(e.get("moved_m", 0.0)) + p.distance_to(np)
	if float(e["moved_m"]) >= SEND_EVERY_M:
		e["moved_m"] = 0.0
		a.entities.changed(int(e["id"]))
	return true


## Weight of the hauler and everything on it.
static func load_kg(e: Dictionary) -> float:
	var kg := Inventory.stack_weight(e["item"])   # the hauler with its grid's contents
	kg += Lifting.cargo_kg(e)   # baskets and boxes set on it (Lifting)
	if e.has("log"):
		kg += log_kg(e["log"])
	return kg


## Weight of a log: its volume times its wood's density (materials.json
## traits), heavier while green (`green_mult` in the hauling numbers).
static func log_kg(lg: Dictionary) -> float:
	var r := float(lg.get("radius", 0.2))
	var vol := PI * r * r * float(lg.get("length", 1.0))
	var dens := float(GameData.material(str(lg.get("species", "oak"))).get("traits", {}).get("density", 600))
	var cond := str(lg.get("condition", "green"))
	var mult := float(log_cfg().get("green_mult", 1.4)) if cond == "green" else (0.7 if cond == "punky" else 1.0)
	return vol * dens * mult


static func log_cfg() -> Dictionary:
	return GameData.item("travois").get("container", {}).get("haul", {}).get("log", {})


## Does right-clicking `item` at `target` lash a log on or cut it loose?
static func wants_lash(a: GameAuthority, pid: int, item: String, target: Dictionary) -> bool:
	if target.get("kind", "") != "entity" or not _is_cord(item):
		return false
	var e := a.entities.get_entity(int(target["id"]))
	if str(e.get("type", "")) == "log":
		return not hitched_to(a, pid).is_empty()
	return is_hauler(e) and e.has("log")


static func _is_cord(item: String) -> bool:
	return item == "cordage" or item == "rope"   # grass twine, bast and sinew cord are all cordage; rope lashes longer logs (question 1491)


static func lash(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var id := int(target["id"])
	var e := a.entities.get_entity(id)
	if is_hauler(e):
		return _unlash(a, pid, id, e)
	var h := hitched_to(a, pid)
	if h.is_empty():
		return a._fail(pid, "Hitch up a pole drag sled or sledge first, then lash the log onto it.")
	if h.has("log"):
		return a._fail(pid, "There's a log on it already.")
	var hc := haul_cfg(str(h["item"]["item"]))
	var lash_item := str(Inventory.get_slot(a.inventory(pid), addr)["item"])
	var max_m := float(hc.get("log_max_m", 0.0)) * Cords.lash_log_mult(lash_item)
	if max_m <= 0.0:
		return a._fail(pid, "This can't carry a log.")
	if float(e.get("length", 0.0)) > max_m + 0.001:
		if lash_item != "rope" and float(e.get("length", 0.0)) <= max_m * Cords.lash_log_mult("rope") + 0.001:
			return a._fail(pid, "Too long to lash on with cordage: cut the log down to %s, or lash it with rope." % Units.length(max_m, 1))
		return a._fail(pid, "Too long for it: cut the log down to %s or less first." % Units.length(max_m, 1))
	var mid: Vector3 = (e["pos"] as Vector3) + (e["dir"] as Vector3) * float(e["length"]) * 0.5
	if (h["pos"] as Vector3).distance_to(mid) > float(log_cfg().get("reach_m", 4.0)) or not a._in_reach(pid, e["pos"]) and not a._in_reach(pid, mid):
		return a._fail(pid, "Bring the %s up beside the log first." % ItemDefs.item_name(str(h["item"]["item"])).to_lower())
	var rope: Dictionary = (Inventory.get_slot(a.inventory(pid), addr) as Dictionary).duplicate(true)
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var lg := e.duplicate(true)
	for k in ["id", "pos", "dir", "type"]:
		lg.erase(k)
	if lash_item == "rope":
		rope["count"] = 1
		lg["rope"] = rope   # rope is untied and kept when the log comes off; cordage is cut
	a.entities.remove(id)
	h["log"] = lg
	a.entities.changed(int(h["id"]))
	a.feedback.emit(pid, "You lash the log on (%s). Press \"Cut loose\" in its panel, or right-click it with cordage again, to cut it loose." % Units.mass(log_kg(lg)))
	return {"ok": true, "action": "lash", "id": int(h["id"])}


## The "Cut loose" button (Kyle, question 402): cut the log off the open
## travois or sledge.
static func cut_loose(a: GameAuthority, pid: int) -> Dictionary:
	var e := Storage.open_entity(a, pid)
	if e.is_empty() or not is_hauler(e):
		return a._fail(pid, "Open a pole drag sled or sledge first (E on it).")
	if not e.has("log"):
		return a._fail(pid, "There's no log lashed on it.")
	return _unlash(a, pid, int(e["id"]), e)


static func _unlash(a: GameAuthority, pid: int, hid: int, h: Dictionary) -> Dictionary:
	if not a._in_reach(pid, h["pos"]):
		return a._fail(pid, "Too far away.")
	var lg: Dictionary = (h["log"] as Dictionary).duplicate(true)
	h.erase("log")
	var rope: Dictionary = lg.get("rope", {})
	lg.erase("rope")
	var yaw := float(h.get("yaw", 0.0))
	var dir := Vector3(-sin(yaw), 0.0, -cos(yaw))   # lying along the hauler, its butt at the back
	var side := Vector3(cos(yaw), 0.0, -sin(yaw)) * (float(lg.get("radius", 0.2)) + 0.6)
	var start: Vector3 = (h["pos"] as Vector3) + side
	var r := float(lg.get("radius", 0.2))
	start.y = a.world.ground_height_at(start.x, start.z, start.y + 1.0) + r
	lg["type"] = "log"
	lg["pos"] = start
	lg["dir"] = dir
	var nid := a.entities.add(lg, true)
	a.entities.changed(hid)
	if not rope.is_empty():
		Workpieces._give_or_drop(a, pid, rope, h["pos"])   # rope is untied and kept (question 1491)
		a.inventory_changed.emit(pid)
		a.feedback.emit(pid, "You untie the rope, coil it and roll the log off.")
		return {"ok": true, "action": "unlash", "id": nid, "rope": true}
	a.feedback.emit(pid, "You cut the lashing and roll the log off.")
	return {"ok": true, "action": "unlash", "id": nid}


## What the ground under p is for dragging: "snow" (lying snow), "ice"
## (frozen water), "frozen" (frozen ground; question 150), "trail" (worn
## path), "tall_grass", "rough" (among trees, or stony, sandy or gravelly
## ground) or "open".
static func ground_at(a: GameAuthority, p: Vector3) -> String:
	var b := Vector3i(floori(p.x), floori(p.y - 0.05), floori(p.z))
	if a.clock != null and not Climate.is_fixed():
		var h := a.clock.hours
		if Snow.lying_cm(a.world, p, h) >= float(Snow.cfg()["show_cm"]):
			return "snow"
		if a.world.get_micro(floori(p.x * 2.0), floori((p.y - 0.05) * 2.0), floori(p.z * 2.0)) == VoxelDefs.WATER \
				and Ice.frozen_at(a.world, b.x, b.z, h):
			return "ice"
		if Ice.ground_frozen(a.world, p, h):
			return "frozen"
	if Trails.wear_at(a, Vector2i(b.x, b.z)) >= Trails.stage_at("trodden"):
		return "trail"
	var bn := BlockRegistry.type_name(a.world.get_block(b.x, b.y, b.z))
	if bn.contains("rubble") or bn.contains("gravel") or bn.contains("sand") or bn.contains("granite") or bn.contains("limestone") or bn.contains("chert"):
		return "rough"
	if not a.entities.near(p, 1.8, "tree").is_empty():
		return "rough"
	if TallGrass.at_block(a, b) >= 0.6:
		return "tall_grass"
	return "open"


## Speed multiplier for a player pulling a hauler (1 when not hauling): from
## empty_mult down to full_mult as the load nears max_kg (and past it to
## over_mult), times the ground's factor for this hauler.
static func speed_mult(a: GameAuthority, pid: int) -> float:
	var e := hitched_to(a, pid)
	if e.is_empty():
		return 1.0
	return pull_mult(a, e, haul_cfg(str(e["item"]["item"])))


## How a hauler's load and the ground under it slow its puller, whose own
## numbers (max_kg, empty_mult, full_mult, over_mult) are `who`.
static func pull_mult(a: GameAuthority, e: Dictionary, who: Dictionary) -> float:
	var share := load_kg(e) / maxf(1.0, float(who.get("max_kg", 100.0)))
	var m := lerpf(float(who.get("empty_mult", 0.9)), float(who.get("full_mult", 0.55)), clampf(share, 0.0, 1.0))
	if share > 1.0:
		m = float(who.get("over_mult", 0.25))
	var g: Dictionary = haul_cfg(str(e["item"]["item"])).get("ground", {})
	# Snow and ice ease a sledge a lot, but a hauler never pulls you along.
	return minf(1.0, m * float(g.get(ground_of(a, e), 1.0)))


## The ground under hauler `e`, in its own words (a cart tells roads and mud).
static func ground_of(a: GameAuthority, e: Dictionary) -> String:
	return Carts.ground_at(a, e) if Carts.is_cart(e) else ground_at(a, e["pos"])


## The target panel's line for a hauler.
static func describe(a: GameAuthority, e: Dictionary) -> String:
	var hc := haul_cfg(str(e["item"]["item"]))
	if e.has("ox") or Carts.is_cart(e):
		hc = Draft.ox_cfg(e)   # what the ox can pull
	var t := "Load %s of %s" % [Units.mass(load_kg(e)), Units.mass(float(hc.get("max_kg", 100.0)))]
	if e.has("ox"):
		t += ", hitched to an ox"
	if e.has("hitched"):
		t += ", hitched"
	if e.has("log"):
		t += ", a %s log lashed on" % Units.length(float(e["log"].get("length", 1.0)))
	var parts := Carts.describe(e)
	return t + ", ground: " + ground_of(a, e).replace("_", " ") + ("" if parts == "" else "\n" + parts)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_lash() -> RmbRow:
	return RmbRow.make("hauler.lash",
		func(c: RmbClick) -> bool: return Haulers.wants_lash(c.a, c.pid, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Haulers.lash(c.a, c.pid, c.addr, c.target)).sent()
