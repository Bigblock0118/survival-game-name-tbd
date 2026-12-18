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

const SEND_EVERY_M := 1.0


static func haul_cfg(item_id: String) -> Dictionary:
	return Storage.cdef(item_id).get("haul", {})


static func is_hauler(e: Dictionary) -> bool:
	return e.get("type", "") == "storage" and e.has("item") and not haul_cfg(str((e["item"] as Dictionary).get("item", ""))).is_empty()


static func is_hauler_item(item_id: String) -> bool:
	return not haul_cfg(item_id).is_empty()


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
		return a._fail(pid, "Open a travois or sledge first (E on it), then hitch it up.")
	if e.has("hitched") and int(e["hitched"]) != pid:
		return a._fail(pid, "Someone else is pulling it.")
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
	var hc := haul_cfg(str(e["item"]["item"]))
	var rope := float(hc.get("rope_m", 1.6))
	var p: Vector3 = e["pos"]
	var flat := Vector2(to.x - p.x, to.z - p.z)
	var d := flat.length()
	if d <= rope:
		return
	var step := flat.normalized() * (d - rope)
	var nx := p.x + step.x
	var nz := p.z + step.y
	var ny := a.world.ground_height_at(nx, nz, maxf(p.y, to.y) + 1.2)
	var np := Vector3(nx, ny, nz)
	Trails.step(a, "player", p, np)   # a dragged load wears the ground too
	e["pos"] = np
	e["yaw"] = atan2(to.x - nx, to.z - nz)
	e["moved_m"] = float(e.get("moved_m", 0.0)) + p.distance_to(np)
	if float(e["moved_m"]) >= SEND_EVERY_M:
		e["moved_m"] = 0.0
		a.entities.changed(int(e["id"]))


## Weight of the hauler and everything on it.
static func load_kg(e: Dictionary) -> float:
	var kg := Inventory.stack_weight(e["item"])
	for st in Storage.contents(e):
		kg += Inventory.stack_weight(st)
	return kg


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
		if a.world.get_block(b.x, b.y, b.z) == VoxelDefs.WATER and Ice.frozen_at(a.world, b.x, b.z, h):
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
	var hc := haul_cfg(str(e["item"]["item"]))
	var share := load_kg(e) / maxf(1.0, float(hc.get("max_kg", 100.0)))
	var m := lerpf(float(hc.get("empty_mult", 0.9)), float(hc.get("full_mult", 0.55)), clampf(share, 0.0, 1.0))
	if share > 1.0:
		m = float(hc.get("over_mult", 0.25))
	var g: Dictionary = hc.get("ground", {})
	# Snow and ice ease a sledge a lot, but a hauler never pulls you along.
	return minf(1.0, m * float(g.get(ground_at(a, e["pos"]), 1.0)))


## The target panel's line for a hauler.
static func describe(a: GameAuthority, e: Dictionary) -> String:
	var hc := haul_cfg(str(e["item"]["item"]))
	var t := "Load %s of %s" % [Units.mass(load_kg(e)), Units.mass(float(hc.get("max_kg", 100.0)))]
	if e.has("hitched"):
		t += ", hitched"
	return t + ", ground: " + ground_at(a, e["pos"]).replace("_", " ")
