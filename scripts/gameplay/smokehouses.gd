class_name Smokehouses
extends RefCounted
## Smokehouses and the chimney block (M5 PR 5; Block's criteria from question
## 51). There is no smokehouse block: a smokehouse is a closed room
## (Shelters.room_at) that meets the criteria:
## - the room is min_m to max_m across, its ceiling at most ceiling_max_m;
## - a firebox: a small space (at most firebox_m) holding a fire, joined to
##   the room by a single 1-block opening (it can share the room's wall);
## - a chimney block (a crafted piece, `chimney` in data/blocks.json) in the
##   walls or roof on the far side of the room from the firebox.
## Food on drying racks, or on cords hung from beams with cordage, smokes from
## the firebox fire while it burns (DryingRacks.dry_food asks smoke_at):
## faster by speed_mult times the setup (the chimney's quality times how well
## the room keeps smoke and heat in), and hung cords faster again (hang_mult;
## Block: hanging from ceiling beams is the most efficient). The room holds
## per_block pieces per floor block times the setup; past that, each piece
## smokes more slowly. The smoke's quality comes from the firebox fire's wood
## (Smoking.smoke_quality). Numbers in data/survival.json "shelter" "smokehouse".
## Hung cords are drying racks ({"type": "rack", "hung": true, "beam": block})
## so DryingRacks handles hanging, taking and drying; a cord whose beam goes
## falls with what hangs on it.
## Indoor smoke (decided by Block, question 107): a fire burning in a closed
## room with no chimney fills it with smoke; anyone inside slowly loses health
## (smoke_health_per_hour) until they get out, let the fire die or build a
## chimney.

const CACHE_META := "survival_smokehouse_cache"
const BURNING := ["kindling", "fuel", "embers"]
const N6 := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]
const HANG_DROP := 0.85   # from a beam's underside down to the cord's foot (the rack bar height)


static func cfg() -> Dictionary:
	return Shelters.cfg()["smokehouse"]


static func is_chimney(m: int) -> bool:
	return VoxelDefs.is_shape(m) and BlockRegistry.type_name(m) == "chimney"


## What a smokehouse needs (outside a closed room).
static func requirements_text() -> String:
	var c := cfg()
	var fb: Array = c["firebox_m"]
	return "Smokehouse: a closed room %s to %s across, ceiling at most %s; a firebox (up to %s x %s, %s high) with a fire, joined by a 1-block opening; a chimney block on the far side; beams and cordage to hang food" % [
		Units.length(float(c["min_m"]), 0), Units.length(float(c["max_m"]), 0), Units.length(float(c["ceiling_max_m"]), 0),
		Units.length(float(fb[0]), 0), Units.length(float(fb[2]), 0), Units.length(float(fb[1]), 0)]


## Does this closed room (Shelters.room_at result and its interior) meet the
## smokehouse criteria? {"ok", "why": [String], "fire": fire entity or {},
## "main": {Vector3i: true} (the room without the firebox), "setup",
## "capacity", "area"}
static func check(a: GameAuthority, room: Dictionary, interior: Dictionary) -> Dictionary:
	var c := cfg()
	var out := {"ok": false, "why": [], "fire": {}, "main": {}, "setup": 0.0, "capacity": 0, "area": 0}
	var why: Array = out["why"]
	if not bool(room.get("closed", false)):
		why.append("a closed room")
		return out
	# The firebox: a fire in a small space with one way into the room.
	var fb: Array = c["firebox_m"]
	var size := Vector3i(int(fb[0]), int(fb[1]), int(fb[2]))
	var box := {}
	var center := Vector3(room["lo"]) + Vector3(room["hi"] - room["lo"]) * 0.5
	for f in a.entities.within_xz(center, float(Shelters.cfg()["room_max_m"]), ["fire"]):
		var fbk := Cellars.block_of(f["pos"])
		if not interior.has(fbk):
			continue
		box = _firebox(interior, fbk, size)
		if box.is_empty():
			box = _firebox(interior, fbk, Vector3i(size.z, size.y, size.x))
		if not box.is_empty():
			out["fire"] = f
			break
	if box.is_empty():
		why.append("a firebox with a fire (up to %s x %s, %s high), joined to the room by one 1-block opening" % [
			Units.length(float(size.x), 0), Units.length(float(size.z), 0), Units.length(float(size.y), 0)])
		return out
	var fire_cells: Dictionary = box["cells"]
	var opening: Vector3i = box["opening"]
	var main := {}
	var lo := Vector3i(1 << 20, 1 << 20, 1 << 20)
	var hi := -lo
	for p in interior:
		if fire_cells.has(p) or p == opening:
			continue
		main[p] = true
		lo = Vector3i(mini(lo.x, p.x), mini(lo.y, p.y), mini(lo.z, p.z))
		hi = Vector3i(maxi(hi.x, p.x), maxi(hi.y, p.y), maxi(hi.z, p.z))
	out["main"] = main
	var w := hi.x - lo.x + 1
	var d := hi.z - lo.z + 1
	var h := hi.y - lo.y + 1
	var mn := int(c["min_m"])
	var mx := int(c["max_m"])
	if main.is_empty() or mini(w, d) < mn or maxi(w, d) > mx:
		why.append("a room %s to %s across (now %s by %s)" % [Units.length(float(mn), 0), Units.length(float(mx), 0),
			Units.length(float(maxi(w, 0)), 0), Units.length(float(maxi(d, 0)), 0)])
	if h > int(c["ceiling_max_m"]):
		why.append("a ceiling at most %s (now %s)" % [Units.length(float(c["ceiling_max_m"]), 0), Units.length(float(h), 0)])
	# The chimney: walling the room, on the far side from the firebox.
	var mid := Vector2((lo.x + hi.x + 1) * 0.5, (lo.z + hi.z + 1) * 0.5)
	var to_fire := Vector2(opening.x + 0.5, opening.z + 0.5) - mid
	var chimney := Vector3i(-1, -1, -1)
	var found := false
	for ch in room.get("chimneys", []):
		var cb: Vector3i = ch
		if not _touches(main, cb):
			continue
		var to_ch := Vector2(cb.x + 0.5, cb.z + 0.5) - mid
		if to_fire.length() < 0.5 or to_fire.dot(to_ch) < 0.0:
			chimney = cb
			found = true
			break
	if not found:
		why.append("a chimney block in the wall or roof on the far side from the firebox")
	if not why.is_empty():
		return out
	var cols := {}
	for p in main:
		cols[Vector2i(p.x, p.z)] = true
	var ins_f := clampf(float(room.get("insulation", 0.0)) / maxf(0.01, float(Shelters.cfg()["solid_min"])), 0.5, 1.0)
	var setup := _piece_factor(a.world, chimney) * ins_f
	out["ok"] = true
	out["setup"] = setup
	out["area"] = cols.size()
	out["capacity"] = maxi(1, roundi(float(cols.size()) * float(c["per_block"]) * setup))
	return out


## The firebox around the fire at f: the room's cells inside a size box
## (tried in every position that holds f) reached from f, when exactly one
## room cell outside the box touches them (the opening). {} if none fits.
static func _firebox(interior: Dictionary, f: Vector3i, size: Vector3i) -> Dictionary:
	for ox in size.x:
		for oz in size.z:
			for oy in size.y:
				var lo := f - Vector3i(ox, oy, oz)
				var hi := lo + size - Vector3i.ONE
				var cells := {f: true}
				var queue: Array[Vector3i] = [f]
				var exits := {}
				var qi := 0
				while qi < queue.size() and exits.size() <= 1:
					var p: Vector3i = queue[qi]
					qi += 1
					for dv in N6:
						var n: Vector3i = p + dv
						if not interior.has(n) or cells.has(n):
							continue
						if n.x >= lo.x and n.x <= hi.x and n.y >= lo.y and n.y <= hi.y and n.z >= lo.z and n.z <= hi.z:
							cells[n] = true
							queue.append(n)
						else:
							exits[n] = true
				if exits.size() == 1:
					return {"cells": cells, "opening": exits.keys()[0]}
	return {}


static func _touches(cells: Dictionary, b: Vector3i) -> bool:
	for dv in N6:
		if cells.has(b + dv):
			return true
	return false


## Quality and condition factor of the placed piece at b (a chimney block).
static func _piece_factor(world: VoxelWorld, b: Vector3i) -> float:
	var d := world.get_block_data(b, Shapes.DATA_KEY)
	if d.is_empty() or typeof(d[0]) != TYPE_DICTIONARY:
		return 1.0
	return Shelters.piece_factor(d[0])


## The smokehouse around block b, cached until a block changes or a fire is
## lit or put out nearby: check()'s result, or {} outside a closed room.
static func house_at(a: GameAuthority, b: Vector3i) -> Dictionary:
	var sig := []
	for f in a.entities.within_xz(Vector3(b), float(Shelters.cfg()["room_max_m"]), ["fire"]):
		sig.append([int(f["id"]), f["pos"]])
	var key := [a.world.get_instance_id(), a.world.edit_count, sig]
	var cache: Dictionary = Engine.get_meta(CACHE_META, {})
	if cache.get("key", []) != key:
		cache = {"key": key, "at": {}}
		Engine.set_meta(CACHE_META, cache)
	var at: Dictionary = cache["at"]
	if at.has(b):
		return at[b]
	var room := Shelters.room_at(a.world, b)
	var r := {}
	if bool(room["closed"]):
		r = check(a, room, room["interior"])
		if not bool(r["ok"]):
			r = {}
	at[b] = r
	# Every block of the same room shares the answer.
	if not r.is_empty():
		for p in r["main"]:
			at[p] = r
	return r


## Smoke reaching a rack or hung cord at pos from a working smokehouse:
## {"fire": the firebox fire, "mult": how much faster it smokes} or {}.
static func smoke_at(a: GameAuthority, pos: Vector3, hung: bool) -> Dictionary:
	if a.world == null:
		return {}
	var h := house_at(a, Cellars.block_of(pos))
	if h.is_empty():
		return {}
	var f: Dictionary = a.entities.get_entity(int((h["fire"] as Dictionary).get("id", -1)))
	if f.is_empty() or not BURNING.has(str(f.get("stage", ""))):
		return {}
	var c := cfg()
	var main: Dictionary = h["main"]
	var pieces := 0
	for r in a.entities.within_xz(pos, float(c["max_m"]) * 1.5, ["rack"]):
		if main.has(Cellars.block_of(r["pos"])):
			pieces += DryingRacks.piece_count(r)
	var crowd := minf(1.0, float(h["capacity"]) / float(maxi(1, pieces)))
	var mult := float(c["speed_mult"]) * float(h["setup"]) * crowd * (float(c["hang_mult"]) if hung else 1.0)
	return {"fire": f, "mult": mult}


## One line for the Surroundings panel in a closed room.
static func status_text(a: GameAuthority, room: Dictionary, interior: Dictionary) -> String:
	var r := check(a, room, interior)
	if not bool(r["ok"]):
		return "Smokehouse: needs " + ", ".join(r["why"])
	var lit := BURNING.has(str((r["fire"] as Dictionary).get("stage", "")))
	return "Smokehouse: yes; holds about %d pieces, smokes %.1fx as fast as a campfire rack (cords hung from beams faster)%s" % [
		int(r["capacity"]), float(cfg()["speed_mult"]) * float(r["setup"]), "" if lit else "; light the firebox fire"]


# --- cords hung from beams ---------------------------------------------------------

## A beam or ridge cap block: food can hang from it on a cord.
static func is_hang_beam(m: int) -> bool:
	if not VoxelDefs.is_shape(m):
		return false
	var tn := BlockRegistry.type_name(m)
	return tn == "beam" or tn.ends_with("_cap")


## Right-click cordage at a beam: hang a cord from it.
static func wants_hang(a: GameAuthority, item: String, target: Dictionary) -> bool:
	if item != "cordage" or target.get("kind", "") != "voxel" or a.world == null:
		return false
	var b := GameAuthority.block_of(target["micro"])
	return a.world.in_bounds_block(b.x, b.y, b.z) and is_hang_beam(a.world.get_block(b.x, b.y, b.z))


## Underside height of the beam at b.
static func beam_bottom(m: int, b: Vector3i) -> float:
	match BlockRegistry.property(m, "level"):
		"high":
			return b.y + 0.75
		"middle":
			return b.y + 0.375
	return float(b.y)


static func hang(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var world := a.world
	var b := GameAuthority.block_of(target["micro"])
	var m := world.get_block(b.x, b.y, b.z)
	var top := beam_bottom(m, b)
	var pos := Vector3(b.x + 0.5, top - HANG_DROP, b.z + 0.5)
	for y in range(floori(pos.y), floori(top - 0.01) + 1):
		if y == b.y:
			continue
		if not world.in_bounds_block(b.x, y, b.z) or world.get_block(b.x, y, b.z) != VoxelDefs.AIR:
			return a._fail(pid, "No room to hang a cord under this beam.")
	if not a._in_reach(pid, pos + Vector3(0, HANG_DROP, 0)):
		return a._fail(pid, "Too far away.")
	for _r in a.entities.near(pos, 0.3, "rack"):
		return a._fail(pid, "A cord already hangs there.")
	var st := Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add({"type": "rack", "pos": pos, "rack": st, "stacks": [], "hung": true, "beam": b}, true)
	a.feedback.emit(pid, "You hang a cord from the beam. Right-click fish or meat onto it to hang them (%d fit); in a smokehouse they smoke fastest." % int(cfg()["hang_max"]))
	return {"ok": true, "action": "hang_cord", "id": id, "position": pos}


## A hung cord whose beam is gone falls, with what hangs on it. True if it fell.
static func settle_cord(a: GameAuthority, id: int, e: Dictionary) -> bool:
	if not bool(e.get("hung", false)):
		return false
	var b: Vector3i = e.get("beam", Vector3i.ZERO)
	if a.world.in_bounds_block(b.x, b.y, b.z) and is_hang_beam(a.world.get_block(b.x, b.y, b.z)):
		return false
	var pos: Vector3 = e["pos"]
	var ground := Vector3(pos.x, a.world.ground_height_at(pos.x, pos.z, pos.y + 0.5), pos.z)
	a._spawn_item((e["rack"] as Dictionary).duplicate(true), ground)
	for st in e["stacks"]:
		a._spawn_item((st as Dictionary).duplicate(true), ground)
	a.entities.remove(id)
	return true


# --- smoke from indoor fires (question 107) -----------------------------------------

## Is the closed room in Shelters.evaluate's result st filled with smoke: a
## fire burning in it and no chimney block walling it?
static func smoky(a: GameAuthority, st: Dictionary) -> bool:
	if not st.has("interior") or not (st.get("room", {}) as Dictionary).get("chimneys", []).is_empty():
		return false
	var interior: Dictionary = st["interior"]
	var any: Vector3 = Vector3.ZERO
	for p in interior:
		any = Vector3(p)
		break
	for f in a.entities.within_xz(any, float(Shelters.cfg()["room_max_m"]), ["fire"]):
		if BURNING.has(str(f.get("stage", ""))) and interior.has(Cellars.block_of(f["pos"])) and Fires.smoke_thickness(f) >= 0.5:
			return true
	return false


## Player pid stands in st for dt game hours: smoke costs health, and the
## player is told once when it starts. players[pid]["smoky"] drives the HUD badge.
static func indoor_smoke(a: GameAuthority, pid: int, st: Dictionary, dt: float) -> void:
	var p: Dictionary = a.players[pid]
	var now := smoky(a, st)
	if now and not bool(p.get("smoky", false)):
		a.feedback.emit(pid, "Smoke fills the room: the fire has no chimney. It will slowly hurt you; get out, let the fire die or build a chimney block into the wall or roof.")
	p["smoky"] = now
	if now and p.has("vitals"):
		Survival.hurt(p["vitals"], float(cfg()["smoke_health_per_hour"]) * dt, "smoke")


# --- right click (RmbTable) ----------------------------------------------


static func rmb_hang() -> RmbRow:
	return RmbRow.make("smoke.hang",
		func(c: RmbClick) -> bool: return Smokehouses.wants_hang(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Smokehouses.hang(c.a, c.pid, c.addr, c.target)).sent()
