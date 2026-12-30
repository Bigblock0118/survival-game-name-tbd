class_name Paint
extends RefCounted
## Pigments and painting (M5 leftovers, first draft; ROADMAP "Pigments and
## painting", decided by Block 2026-12-16: ochre and charcoal ground in the
## mortar and mixed with fat). Charcoal is picked out of a cold fire pit with
## E (each burned piece leaves `char_per_kg` of it, data/fire.json); red ochre
## and charcoal grind in the mortar into powder, which a recipe mixes with
## animal fat or tallow into paint. Paint right-clicked onto the face of a
## full solid block paints one mark there (C picks which); the mark is kept in
## that block's per-block data `paint` ({face: [mark, colour]}) and goes with
## the block. Drawn by PaintViews.
##
## Block's answers (2026-12-18): water paint (question 155) is powder stirred
## into water (`mix`), easier than fat paint, but its marks keep the hour they
## were painted ([mark, colour, hours]) and fade over game days and wash off
## in rain (`strength`); paint also marks maps (Maps.marking_tool), tints
## hides, clothing and tools lying on the ground (`tint`), and a scraper or
## sharp edge right-clicked on a painted face scrapes the mark off (`scrape`;
## question 156).

## Marks, in the order C cycles them and the paint atlas lays them out.
const MARKS := ["hand", "dots", "lines", "zigzag", "deer", "sun"]
const MARK_NAMES := {"hand": "a hand print", "dots": "rows of dots", "lines": "parallel lines",
	"zigzag": "a zigzag", "deer": "a deer", "sun": "a sun ring"}
## Face index by normal: +x, -x, +y, -y, +z, -z.
const FACES := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


## The paint block of an item ({"colour": [r, g, b], "name": ...}), or {}.
static func paint_cfg(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("paint", {})


static func is_paint(item_id: String) -> bool:
	return not paint_cfg(item_id).is_empty()


static func face_of(n: Vector3i) -> int:
	return FACES.find(n)


static func mark_index(mark: String) -> int:
	return maxi(0, MARKS.find(mark))


## The next mark after `mark` (C).
static func next_mark(mark: String, a: GameAuthority = null, pid := 0) -> String:
	var options := MARKS.duplicate()
	if a != null:
		for motif in CaveCamps.cfg()["motifs"]:
			var id := str(motif["id"])
			if Journal.has(a, pid, "carving:" + id):
				options.append(id)
	return options[(options.find(mark) + 1) % options.size()]


static func cave_mark(id: String) -> bool:
	for motif in CaveCamps.cfg()["motifs"]:
		if motif["id"] == id:
			return true
	return false


static func mark_name(id: String) -> String:
	if id.begins_with("cave_"):
		return str(Carvings.motif(id.get_slice("/", 0)).get("title", id))
	return str(MARK_NAMES.get(id, id))


## True when paint right-clicked at this target would paint a block face.
static func wants(a: GameAuthority, item_id: String, target: Dictionary) -> bool:
	return is_paint(item_id) and target.get("kind", "") == "voxel" and face_of(target.get("normal", Vector3i.ZERO)) >= 0


## A paint the player carries ("" = none), for marking maps.
static func carried(a: GameAuthority, pid: int) -> String:
	for pair in Inventory.stacks(a.inventory(pid)):
		if is_paint(str(pair[1]["item"])):
			return str(pair[1]["item"])
	return ""


## Use up one daub of a carried paint. False when there's none.
static func use_daub(a: GameAuthority, pid: int, item_id: String) -> bool:
	var inv := a.inventory(pid)
	for pair in Inventory.stacks(inv):
		if str(pair[1]["item"]) == item_id:
			Inventory.remove(inv, str(pair[0]), 1)
			a.inventory_changed.emit(pid)
			return true
	return false


# --- water paint (Block, question 155) --------------------------------------

## The water paint block of a pigment powder ({"makes", "count", "water_l"}), or {}.
## Also anything else stirred into water by the same rule, with its own
## feedback line in "says" (quicklime slaking, lime putty into limewash).
static func water_cfg(item_id: String) -> Dictionary:
	return GameData.item(item_id).get("water_paint", {})


## A carried container with at least `litres` of plain water, or {}.
static func water_carried(a: GameAuthority, pid: int, litres: float) -> Dictionary:
	for pair in Inventory.stacks(a.inventory(pid)):
		var st: Dictionary = pair[1]
		if WaterContainers.holds_water(str(st["item"])) and Liquids.kind(st) == Liquids.WATER and Liquids.amount(st) >= litres - 0.0001:
			return st
	return {}


## Powder right-clicked at open water, or at nothing while carrying water.
static func wants_mix(a: GameAuthority, pid: int, item_id: String, target: Dictionary) -> bool:
	var wc := water_cfg(item_id)
	if wc.is_empty():
		return false
	var k := str(target.get("kind", ""))
	if k == "water":
		return true
	return k == "" and not water_carried(a, pid, float(wc.get("water_l", 0.1))).is_empty()


## What a water mix still lacks (its "uses", counting the item stirred in
## when it uses more of the same, and a bowl when "bowl" is set), or "".
static func missing(a: GameAuthority, pid: int, item_id: String) -> String:
	var wc := water_cfg(item_id)
	if bool(wc.get("bowl", false)) and not Bowls.carried(a, pid):
		return "You need a bowl to mix it in (a wooden or folded bark bowl)."
	var uses: Dictionary = wc.get("uses", {})
	for u in uses:
		var need := int(uses[u]) + (1 if str(u) == item_id else 0)
		if a.count_item(pid, str(u)) < need:
			return "You need %d %s as well." % [int(uses[u]), ItemDefs.item_name(str(u)).to_lower()]
	return ""


static func mix(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "")
	var wc := water_cfg(str(st["item"]))
	var uses: Dictionary = wc.get("uses", {})   # what else it takes (a second flour for bread dough, questions 2213, 2251)
	var short := missing(a, pid, str(st["item"]))
	if short != "":
		return a._fail(pid, short)
	var how := "a splash of water from the stream"
	if str(target.get("kind", "")) != "water":
		var w := water_carried(a, pid, float(wc["water_l"]))
		if w.is_empty():
			return a._fail(pid, "Stir it into water: aim at open water, or carry some in a container.")
		w["water_l"] = Liquids.amount(w) - float(wc["water_l"])
		if Liquids.amount(w) <= 0.0001:
			Liquids.empty(w)
		how = "a little water from your %s" % ItemDefs.item_name(str(w["item"])).to_lower()
	elif not a._in_reach(pid, target.get("position", a.players[pid]["pos"])):
		return a._fail(pid, "Too far away.")
	Inventory.remove(a.inventory(pid), addr, 1)
	for u in uses:
		Inventory.take_item(a.inventory(pid), str(u), int(uses[u]))
	var made := Quality.make_stack(str(wc["makes"]), int(wc.get("count", 4)))
	if a.give_stack(pid, made) <= 0:
		a._spawn_item(made, a.players[pid]["pos"])
	a.inventory_changed.emit(pid)
	var says := str(wc.get("says", ""))   # lime (Kiln, 2026-12-22): slaking quicklime, thinning putty to limewash
	if says != "":
		a.feedback.emit(pid, says % [how, int(wc.get("count", 1))] if says.count("%") >= 2 else says % how)
		return {"ok": true, "action": "mix_water", "made": str(wc["makes"])}
	a.feedback.emit(pid, "You stir the powder into %s: %d daubs of %s. Water paint is quick to make, but it fades and the rain washes it off." % [
		how, int(wc.get("count", 4)), ItemDefs.item_name(str(wc["makes"])).to_lower()])
	return {"ok": true, "action": "mix_paint", "made": str(wc["makes"])}


## The water block of a paint item ({"fade_days", "rain_wash_h"}), {} for fat paint.
static func water_of(item_id: String) -> Dictionary:
	return paint_cfg(item_id).get("water", {})


## The water paint numbers for a painted colour (by name), from the first water paint of that colour.
static func water_by_colour(colour: String) -> Dictionary:
	for id in GameData.items():
		var pc: Dictionary = GameData.item(str(id)).get("paint", {})
		if str(pc.get("name", "")) == colour and pc.has("water"):
			return pc["water"]
	return {"fade_days": 6.0, "rain_wash_h": 4.0}


## How much of a mark is left (0-1) at game hour `now`. Fat paint marks
## ([mark, colour]) last; water paint marks ([mark, colour, hours painted])
## fade over fade_days, and rain on a face open to the sky washes them off
## (each hour of full rain takes 1 / rain_wash_h). Read-only; a co-op client
## gets the same answer from the same clock and weather.
static func strength(world: VoxelWorld, b: Vector3i, face: int, m: Array, now: float) -> float:
	if m.size() < 3:
		return 1.0
	if m.size() > 3:
		return float(m[3])   # fat paint from a poor batch: fainter, but it lasts
	var wc := water_by_colour(str(m[1]))
	var from := float(m[2])
	var age := maxf(0.0, now - from)
	var fade_h := maxf(1.0, float(wc.get("fade_days", 6.0)) * 24.0)
	var left := 1.0 - age / fade_h
	if left <= 0.0:
		return 0.0
	if Climate.is_fixed() or world == null or face < 0:
		return left
	var o: Vector3i = b + (FACES[face] as Vector3i)
	if not Weather.exposed(world, Vector3(o) + Vector3(0.5, 0.0, 0.5)):
		return left
	var wash := 0.0
	var where := Weather.place(world, Vector3(o))
	var t := from
	var per := 1.0 / maxf(0.1, float(wc.get("rain_wash_h", 4.0)))
	while t < now and wash < left:
		var nxt := minf(now, floorf(t) + 1.0)
		wash += Weather.precip((t + nxt) * 0.5, where) * per * (nxt - t)
		t = nxt
	return clampf(left - wash, 0.0, 1.0)


# --- scraping a mark off (Block, question 156) ------------------------------

## A tool that scrapes paint off: a hide scraper or any carving edge.
static func is_scraper(item_id: String) -> bool:
	var td := ToolDefs.tool_data(item_id)
	return td.has("scrape") or td.has("carve")


## A scraper right-clicked on a painted face.
static func wants_scrape(a: GameAuthority, item_id: String, target: Dictionary) -> bool:
	if not is_scraper(item_id) or target.get("kind", "") != "voxel":
		return false
	var f := face_of(target.get("normal", Vector3i.ZERO))
	if f < 0 or not target.has("micro"):
		return false
	var mi: Vector3i = target["micro"]
	return marks_at(a, Vector3i(floori(mi.x / 2.0), floori(mi.y / 2.0), floori(mi.z / 2.0))).has(f)


static func scrape(a: GameAuthority, pid: int, target: Dictionary) -> Dictionary:
	var mi: Vector3i = target["micro"]
	var b := Vector3i(floori(mi.x / 2.0), floori(mi.y / 2.0), floori(mi.z / 2.0))
	var n: Vector3i = target["normal"]
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.5, 0.5) + Vector3(n) * 0.5):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, 1.0):
		return {"ok": false, "reason": "rate"}
	var cur: Array = a.world.get_block_data(b, "paint")
	if cur.is_empty():
		return a._fail(pid, "There's no paint there.")
	var faces: Dictionary = (cur[0] as Dictionary).duplicate()
	var key := str(face_of(n))
	if not faces.has(key):
		return a._fail(pid, "There's no paint on that face.")
	var m: Array = faces[key]
	faces.erase(key)
	a.world.set_block_data(b, "paint", faces, a.clock.hours)   # {} once bare: PaintViews draws nothing
	a.feedback.emit(pid, "You scrape off %s in %s paint." % [mark_name(str(m[0])), str(m[1])])
	return {"ok": true, "action": "scrape_paint", "position": Vector3(b) + Vector3(0.5, 0.5, 0.5) + Vector3(n) * 0.5}


# --- tinting things (Block, question 156) -----------------------------------

## Can this stack take a tint: a tool, something worn, or a hide?
static func tintable(st: Dictionary) -> bool:
	var d := GameData.item(str(st.get("item", "")))
	if d.has("tool") or d.has("clothing") or d.has("wear"):
		return true
	var parts: Array = st.get("state", {}).get("parts", [])
	return not parts.is_empty() and str(GameData.material(str(parts[0].get("material", ""))).get("category", "")) == "hide"


## Paint right-clicked onto an item lying on the ground that takes a tint.
static func wants_tint(a: GameAuthority, item_id: String, target: Dictionary) -> bool:
	if not is_paint(item_id) or target.get("kind", "") != "entity":
		return false
	var e := a.entities.get_entity(int(target["id"]))
	return e.get("type", "") == "item" and tintable(GameAuthority.entity_stack(e))


static func tint(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	var id := int(target["id"])
	var e := a.entities.get_entity(id)
	if st == null or e.is_empty():
		return a._fail(pid, "")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var colour := str(paint_cfg(str(st["item"])).get("name", "red"))
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	_set_tint(e, colour)
	a.entities.changed(id)
	var what := ItemDefs.item_name(str(e.get("item", ""))).to_lower()
	a.feedback.emit(pid, "You rub %s paint into the %s: it's tinted %s now." % [colour, what, colour])
	return {"ok": true, "action": "tint", "id": id, "tint": colour}


## Ground items keep their stack's keys on the entity (GameAuthority.entity_stack).
static func _set_tint(e: Dictionary, colour: String) -> void:
	e["tint"] = colour


## " [painted red]" for a tinted stack, "" otherwise.
static func tint_tag(st: Dictionary) -> String:
	return " [painted %s]" % str(st["tint"]) if st.has("tint") else ""


## Why this face can't take paint ("" when it can).
static func why_not(a: GameAuthority, b: Vector3i, n: Vector3i) -> String:
	var m := a.world.get_block(b.x, b.y, b.z)
	if m == VoxelDefs.SUBDIV or not VoxelDefs.solid(m):
		return "Paint takes only on the face of a whole solid block."
	var o := b + n
	var mo := a.world.get_block(o.x, o.y, o.z)
	if mo == VoxelDefs.SUBDIV or VoxelDefs.solid(mo):
		return "That face is covered."
	var tn := BlockRegistry.type_name(m)
	for wet in ["water"]:
		if tn.contains(wet):
			return "Paint won't take there."
	return ""


## Paint one mark on the aimed face with the held paint (target "mark").
static func apply(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing to paint with.")
	var item := str(st["item"])
	var mi: Vector3i = target["micro"]
	var b := Vector3i(floori(mi.x / 2.0), floori(mi.y / 2.0), floori(mi.z / 2.0))
	var n: Vector3i = target["normal"]
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.5, 0.5) + Vector3(n) * 0.5):
		return a._fail(pid, "Too far away to paint.")
	var why := why_not(a, b, n)
	if why != "":
		return a._fail(pid, why)
	var mark := str(target.get("mark", MARKS[0]))
	var blocks: Array[Vector3i] = [b]
	if cave_mark(mark):
		if not Journal.has(a, pid, "carving:" + mark):
			return a._fail(pid, "Copy that painting into your journal first.")
		if not FACES.has(n) or n.y != 0:
			return a._fail(pid, "Aim at the bottom left of a wall.")
		blocks = Carvings.blocks({"base": b, "right": Vector3i(n.z, 0, -n.x)})
		for cell in blocks:
			if not a._in_reach(pid, Vector3(cell) + Vector3.ONE * 0.5 + Vector3(n) * 0.5):
				return a._fail(pid, "Bring the whole painting within reach.")
			if why_not(a, cell, n) != "":
				return a._fail(pid, "The painting needs four clear faces, two across and two high.")
	elif not MARKS.has(mark):
		return a._fail(pid, "Unknown paint mark.")
	var colour := str(paint_cfg(item).get("name", "red"))
	# Keep the existing per-face record. Each quarter can fade or be scraped independently.
	for i in blocks.size():
		var cell := blocks[i]
		var cur: Array = a.world.get_block_data(cell, "paint")
		var faces: Dictionary = (cur[0] as Dictionary).duplicate() if not cur.is_empty() else {}
		var entry: Array = [mark if blocks.size() == 1 else "%s/%d" % [mark, i], colour]
		if not water_of(item).is_empty():
			entry.append(a.clock.hours)
		elif PoorBatch.lost(st) > 0.0:
			entry.append_array([-1.0, PoorBatch.cover(st)])
		faces[str(face_of(n))] = entry
		a.world.set_block_data(cell, "paint", faces, a.clock.hours)
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "You daub %s in %s %spaint." % [mark_name(mark), colour, "" if water_of(item).is_empty() else "water "])
	return {"ok": true, "action": "paint", "position": Vector3(b) + Vector3(0.5, 0.5, 0.5) + Vector3(n) * 0.5, "mark": mark}


## The marks painted on block b: {face index: [mark, colour]} ({} if none).
static func marks_at(a: GameAuthority, b: Vector3i) -> Dictionary:
	var cur: Array = a.world.get_block_data(b, "paint")
	if cur.is_empty():
		return {}
	var out := {}
	for k in (cur[0] as Dictionary):
		out[int(k)] = cur[0][k]
	return out


## Colour of a paint by its name (from the paint items in data/items.json).
static func colour_of(name: String) -> Color:
	for id in GameData.items():
		var pc: Dictionary = GameData.item(str(id)).get("paint", {})
		if str(pc.get("name", "")) == name:
			var c: Array = pc["colour"]
			return Color(float(c[0]), float(c[1]), float(c[2]))
	return Color(0.6, 0.25, 0.15)


# --- charcoal from a cold fire pit ------------------------------------------

## Whole charcoal pieces waiting in a fire's ashes.
static func charcoal_in(e: Dictionary) -> int:
	return int(floor(float(e.get("char", 0.0)) + 0.0001))


## What burning one piece leaves as charcoal (Fires._burn).
static func char_from(item_id: String) -> float:
	return float(GameData.item(item_id).get("weight", 0.0)) * float(Fires.cfg().get("char_per_kg", 0.0))


## E on a cold fire pit with charcoal in it: pick the pieces out.
static func take_charcoal(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if str(e.get("stage", "")) != "out" or charcoal_in(e) < 1:
		return {}
	var n := charcoal_in(e)
	var got := 0
	for i in n:
		if a.give_stack(pid, Quality.make_stack("charcoal")) == 0:
			break
		got += 1
	if got == 0:
		return a._fail(pid, a._room_for(pid, "charcoal"))
	e["char"] = float(e.get("char", 0.0)) - got
	a.entities.changed(id)
	a.feedback.emit(pid, "You pick %d piece%s of charcoal out of the cold ashes." % [got, "" if got == 1 else "s"])
	return {"ok": true, "action": "take_charcoal", "count": got}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_apply() -> RmbRow:
	return RmbRow.make("paint.apply",
		func(c: RmbClick) -> bool: return Paint.wants(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Paint.apply(c.a, c.pid, c.addr, c.target)).sent()


static func rmb_tint() -> RmbRow:
	return RmbRow.make("paint.tint",
		func(c: RmbClick) -> bool: return Paint.wants_tint(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Paint.tint(c.a, c.pid, c.addr, c.target)).sent()


static func rmb_mix() -> RmbRow:
	return RmbRow.make("paint.mix",
		func(c: RmbClick) -> bool: return Paint.wants_mix(c.a, c.pid, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Paint.mix(c.a, c.pid, c.addr, c.target)).sent()


static func rmb_scrape() -> RmbRow:
	return RmbRow.make("paint.scrape",
		func(c: RmbClick) -> bool: return Paint.wants_scrape(c.a, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Paint.scrape(c.a, c.pid, c.target)).sent()
