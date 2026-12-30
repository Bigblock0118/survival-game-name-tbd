class_name Mining
extends RefCounted
## Mining (M8 copper bridge, asked for by Block, 2026-12-18): fire-setting,
## cracked rock and cave-ins. The tools are items: the antler pick breaks only
## rock up to its `max_toughness` (soft rock, or hard rock cracked by fire),
## the grooved stone maul breaks any rock and crushes ore. Numbers in
## data/metal.json "fire_setting" and "cave_in". Called through the
## authority, so every change still goes through it.
##
## Cracked rock: the authority's `work` holds "crack:x,y,z" (a cell) -> the
## multiplier on that cell's toughness (1 = sound). Fire-setting writes it
## when a strong fire against rock dies down (Block, question 602: fire, then
## water thrown on the hot rock cracks it further). Breaking the cell clears it.
##
## Cave-ins (Block, question 600, by rock strength): digging a cell out under
## a natural rock roof measures the open width under it; past the rock's
## span, and not held by a beam frame (question 12), the roof creaks and
## drops dust, then falls as rubble after `warn_h`. Pending falls are kept in
## the authority's `work` under "caveins" as [x, y, z, due hours] of the roof
## cell, and checked again when due (a frame put up in time saves it).

const PENDING := "caveins"


static func fcfg() -> Dictionary:
	return GameData.metal_cfg("fire_setting")


static func ccfg() -> Dictionary:
	return GameData.metal_cfg("cave_in")


# --- cracked rock ----------------------------------------------------------------

## Toughness multiplier of cell mc (1 = sound rock, less once fire-cracked).
static func crack(a: GameAuthority, mc: Vector3i) -> float:
	return float(a.work.get(GameAuthority.work_key("crack", mc), 1.0))


## Toughness of cell mc (material m) after any cracking.
static func toughness(a: GameAuthority, mc: Vector3i, m: int) -> float:
	var t := VoxelDefs.toughness(m)
	if VoxelDefs.harvest_class(m) != VoxelDefs.CLASS_STONE:
		return t
	return t * crack(a, mc)


## Why tool_id can't break cell mc now ("" = it can): the antler pick only
## works rock up to its max_toughness. With pid, the held stack's metal can
## reach further (profile: a bronze pick breaks sound granite), and iron ore
## takes a bronze or iron pick whatever its toughness (IronGate).
static func refuse(a: GameAuthority, tool_id: String, mc: Vector3i, m: int, pid := -1) -> String:
	if ToolDefs.action_for(m) != "break":
		return ""
	var gate := IronGate.ore_refusal(a, pid, tool_id, m)
	if gate != "":
		return gate   # iron ore takes a bronze pick, cracked by fire or not (Block, 2026-12-28)
	var p := profile(a, pid, tool_id, m)
	if not p.has("max_toughness") or toughness(a, mc, m) <= float(p["max_toughness"]) + 0.0001:
		return ""
	return "%s is too hard for an %s. Crack it with a fire against the face first, or break it with a maul or hammerstone." % [
		VoxelDefs.material_name(m), ItemDefs.item_name(tool_id).to_lower()]


## The tool profile pid swings at material m with: the item's profile, with
## the held stack's by_material "tool" entry for that action laid over it.
## A bronze pick's reaches sound granite and basalt, at its "hard_mult" of
## the damage on rock tougher than "hard_above" (Block, question 3462).
static func profile(a: GameAuthority, pid: int, tool_id: String, m: int) -> Dictionary:
	var p := ToolDefs.profile_for(tool_id, m)
	if pid < 0 or tool_id == ToolDefs.HAND or p.is_empty():
		return p
	var st = Inventory.held(a.inventory(pid))
	if st == null or str(st["item"]) != tool_id:
		return p
	var tools: Dictionary = ItemDefs.by_material(st).get("tool", {})
	var over: Dictionary = tools.get(ToolDefs.action_for(m), {})
	if over.is_empty():
		return p
	var out := p.duplicate()
	out.merge(over, true)
	return out


## The damage one swing of profile p does to cell mc of material m: less on
## rock tougher than the profile's "hard_above" (a bronze pick on granite).
static func damage(a: GameAuthority, p: Dictionary, mc: Vector3i, m: int) -> float:
	var dmg := float(p.get("damage", 0.0))
	if p.has("hard_above") and toughness(a, mc, m) > float(p["hard_above"]) + 0.0001:
		dmg *= float(p.get("hard_mult", 1.0))
	return dmg


## A cell changed: it is no longer the rock that was cracked.
static func forget(a: GameAuthority, mc: Vector3i) -> void:
	a.work.erase(GameAuthority.work_key("crack", mc))


## Multiply the crack of every stone cell within r metres of pos by mult.
static func _crack_around(a: GameAuthority, pos: Vector3, r: float, mult: float) -> int:
	var lo := float(fcfg().get("min_mult", 0.15))
	var n := 0
	var cr := int(ceil(r / VoxelDefs.MICRO_SIZE))
	var c := Vector3i(floori(pos.x / VoxelDefs.MICRO_SIZE), floori(pos.y / VoxelDefs.MICRO_SIZE), floori(pos.z / VoxelDefs.MICRO_SIZE))
	for dy in range(-1, cr + 2):
		for dz in range(-cr, cr + 1):
			for dx in range(-cr, cr + 1):
				var mc := c + Vector3i(dx, dy, dz)
				if GameAuthority.micro_center(mc).distance_to(pos + Vector3(0, 0.25, 0)) > r + 0.0001:
					continue
				if VoxelDefs.harvest_class(a.world.get_micro(mc.x, mc.y, mc.z)) != VoxelDefs.CLASS_STONE:
					continue
				a.work[GameAuthority.work_key("crack", mc)] = maxf(lo, crack(a, mc) * mult)
				n += 1
	return n


## Is there stone within r metres of a fire at pos? (Checked once per fire.)
static func _rock_near(a: GameAuthority, pos: Vector3, r: float) -> bool:
	var cr := int(ceil(r / VoxelDefs.MICRO_SIZE))
	var c := Vector3i(floori(pos.x / VoxelDefs.MICRO_SIZE), floori(pos.y / VoxelDefs.MICRO_SIZE), floori(pos.z / VoxelDefs.MICRO_SIZE))
	for dy in range(0, cr + 2):
		for dz in range(-cr, cr + 1):
			for dx in range(-cr, cr + 1):
				var mc := c + Vector3i(dx, dy, dz)
				if VoxelDefs.harvest_class(a.world.get_micro(mc.x, mc.y, mc.z)) == VoxelDefs.CLASS_STONE:
					return true
	return false


# --- fire-setting ----------------------------------------------------------------

## Called for each fire from Fires.step_all (dt in game hours): a strong fire
## against rock heats it; when it dies down the rock cracks. Returns messages.
static func fire_set(a: GameAuthority, e: Dictionary, dt: float) -> Array:
	var out := []
	var c := fcfg()
	if str(e.get("wild", "")) == "grass" and float(FireSpread.cfg()["grass"]["hours"]) < float(c.get("min_h", 0.5)):
		return out   # burning grass never lasts long enough to fire-set rock (skips a rock search per spot of a grass fire)
	var stage := str(e.get("stage", ""))
	if stage == "fuel":
		if not e.has("rock_near"):
			e["rock_near"] = _rock_near(a, e["pos"], float(c.get("radius_m", 1.0)))
		if bool(e["rock_near"]):
			e["set_h"] = float(e.get("set_h", 0.0)) + dt
		return out
	if stage == "kindling" or float(e.get("set_h", 0.0)) <= 0.0:
		return out
	var h := float(e["set_h"])
	e.erase("set_h")
	if h < float(c.get("min_h", 0.5)):
		return out
	var f := clampf(h / maxf(0.01, float(c.get("full_h", 3.0))), 0.0, 1.0)
	var mult := 1.0 - (1.0 - float(c.get("fire_mult", 0.5))) * f
	if _crack_around(a, e["pos"], float(c.get("radius_m", 1.0)), mult) > 0:
		e["rock_hot_h"] = a.clock.hours
		out.append("As the fire dies down, the scorched rock beside it ticks and splits: it is cracked%s. Throw water on it while it is hot to crack it deeper." % (
			" right through" if f >= 0.99 else ""))
	return out


## The fire whose rock is still hot near cell mc, or {}.
static func hot_fire_near(a: GameAuthority, mc: Vector3i) -> Dictionary:
	var c := fcfg()
	var p := GameAuthority.micro_center(mc)
	for f in a.entities.near(p, float(c.get("quench_m", 1.5)) + 0.5, "fire"):
		if not f.has("rock_hot_h"):
			continue
		if a.clock.hours - float(f["rock_hot_h"]) <= float(c.get("hot_h", 2.0)):
			return f
	return {}


## Right-click water from a container onto hot, fire-set rock: quench it.
static func wants_quench(a: GameAuthority, st, target: Dictionary) -> bool:
	if st == null or target.get("kind", "") != "voxel" or bool(target.get("lay", false)):
		return false
	if not WaterContainers.holds_water(str(st["item"])) or Liquids.kind(st) != "water" or Liquids.amount(st) <= 0.0:
		return false
	var mc: Vector3i = target["micro"]
	if VoxelDefs.harvest_class(a.world.get_micro(mc.x, mc.y, mc.z)) != VoxelDefs.CLASS_STONE:
		return false
	return not hot_fire_near(a, mc).is_empty()


static func quench(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var c := fcfg()
	var st = Inventory.get_slot(a.inventory(pid), addr)
	var mc: Vector3i = target["micro"]
	if not a._in_reach(pid, GameAuthority.micro_center(mc)):
		return a._fail(pid, "Too far away.")
	var f := hot_fire_near(a, mc)
	if f.is_empty() or st == null:
		return a._fail(pid, "")
	var use := minf(float(c.get("quench_l", 1.0)), Liquids.amount(st))
	st["water_l"] = Liquids.amount(st) - use
	if Liquids.amount(st) <= 0.0001:
		Liquids.empty(st)
	a.inventory_changed.emit(pid)
	var n := _crack_around(a, f["pos"], float(c.get("quench_m", 1.5)), float(c.get("quench_mult", 0.55)))
	f.erase("rock_hot_h")
	a.entities.changed(int(f["id"]))
	a.feedback.emit(pid, "You throw %s of water on the hot rock: it hisses, steams and cracks with sharp reports." % Units.volume(use))
	return {"ok": true, "action": "quench", "cracked": n}


# --- cave-ins --------------------------------------------------------------------

## Natural rock or soil that caves in (soil: question 603, Block). Placed
## sod and packed earth aren't listed in span_m, so built roofs never fall.
static func caves(m: int) -> bool:
	var hc := VoxelDefs.harvest_class(m)
	return (hc == VoxelDefs.CLASS_STONE or hc == VoxelDefs.CLASS_SOIL) and VoxelDefs.breaks_to(m) > 0


## How wide (metres) the rock or soil of cell state m spans unsupported, or -1
## when it isn't natural rock or soil that caves in.
static func span_limit(a: GameAuthority, mc: Vector3i, m: int) -> float:
	if not caves(m):
		return -1.0
	var spans: Dictionary = ccfg().get("span_m", {})
	var tn := BlockRegistry.type_name(m)
	if not spans.has(tn):
		return -1.0
	var lim := float(spans[tn])
	if crack(a, mc) < 0.999:
		lim *= float(fcfg().get("cracked_span_mult", 0.6))
	return lim


## The roof cell over cell mc (first solid cell within look_up above), or
## Vector3i(0, -1, 0) for none.
static func roof_over(w: VoxelWorld, mc: Vector3i) -> Vector3i:
	var up := int(ccfg().get("look_up", 4))
	for dy in range(1, up + 1):
		if VoxelDefs.solid(w.get_micro(mc.x, mc.y + dy, mc.z)):
			return mc + Vector3i(0, dy, 0)
	return Vector3i(0, -1, 0)


## Open cells (in metres) under a roof along one axis from (x, row, z): walls
## stop it, and so does a column with no roof (open sky).
static func _width(w: VoxelWorld, x: int, row: int, z: int, d: Vector3i) -> float:
	var scan := int(ccfg().get("scan", 24))
	var up := int(ccfg().get("look_up", 4))
	var n := 1
	for s in [1, -1]:
		for k in range(1, scan + 1):
			var cx: int = x + d.x * k * s
			var cz: int = z + d.z * k * s
			if VoxelDefs.solid(w.get_micro(cx, row, cz)):
				break
			var roofed := false
			for dy in range(1, up + 1):
				if VoxelDefs.solid(w.get_micro(cx, row + dy, cz)):
					roofed = true
					break
			if not roofed:
				break
			n += 1
	return n * VoxelDefs.MICRO_SIZE


## The unsupported span (metres) under roof cell rc: the narrower open width.
static func span_under(w: VoxelWorld, rc: Vector3i) -> float:
	var row := rc.y - 1
	return minf(_width(w, rc.x, row, rc.z, Vector3i(1, 0, 0)), _width(w, rc.x, row, rc.z, Vector3i(0, 0, 1)))


## Is roof cell rc held by a beam frame (question 12): a level beam run that
## bears, with something solid on top of it touching the roof, within reach
## forward and back of it and past its ends?
static func framed(a: GameAuthority, rc: Vector3i) -> bool:
	var fc: Dictionary = ccfg().get("frame", {})
	var rb := GameAuthority.block_of(rc)
	for id in a.beams:
		var rec: Dictionary = a.beams[id]
		if str(rec.get("kind", "beam")) != "beam":
			continue
		var blocks: Array = rec["blocks"]
		if blocks.is_empty():
			continue
		var b0: Vector3i = blocks[0]
		if absi(b0.x - rb.x) + absi(b0.z - rb.z) > 24 or rb.y < b0.y or rb.y > b0.y + 2:
			continue
		var touches := false
		for bb in blocks:
			var top: Vector3i = (bb as Vector3i) + Vector3i(0, 1, 0)
			if a.world.get_block(top.x, top.y, top.z) != VoxelDefs.AIR:
				touches = true
				break
		if not touches or not Beams.bears(a.world, rec):
			continue
		var s := clampf(float(rec.get("limit_m", 0.0)) / maxf(0.1, float(fc.get("ref_span_m", 8.0))), 0.0, 1.0)
		var fwd := roundi(lerpf(float(fc.get("fwd_min", 2)), float(fc.get("fwd_max", 8)), s))
		var side := roundi(lerpf(float(fc.get("side_min", 1)), float(fc.get("side_max", 4)), s))
		var d: Vector3i = rec["dir"]
		var along_lo := mini(b0.x * d.x + b0.z * d.z, (blocks[blocks.size() - 1] as Vector3i).x * d.x + (blocks[blocks.size() - 1] as Vector3i).z * d.z)
		var along_hi := maxi(b0.x * d.x + b0.z * d.z, (blocks[blocks.size() - 1] as Vector3i).x * d.x + (blocks[blocks.size() - 1] as Vector3i).z * d.z)
		var along := rb.x * d.x + rb.z * d.z
		var across := absi((rb.x - b0.x) * absi(d.z) + (rb.z - b0.z) * absi(d.x))
		if along >= along_lo - side and along <= along_hi + side and across <= fwd:
			return true
	return false


## Cell mc was just dug out: check the roof over it.
static func after_open(a: GameAuthority, mc: Vector3i) -> void:
	var rc := roof_over(a.world, mc)
	if rc.y < 0:
		return
	var lim := span_limit(a, rc, a.world.get_micro(rc.x, rc.y, rc.z))
	if lim < 0.0 or span_under(a.world, rc) <= lim + 0.001 or framed(a, rc):
		return
	var pend: Array = (a.work.get(PENDING, []) as Array).duplicate(true)
	for p in pend:
		if Vector3i(int(p[0]), int(p[1]), int(p[2])).distance_to(rc) <= 2.0:
			return   # already coming down
	pend.append([rc.x, rc.y, rc.z, a.clock.hours + float(ccfg().get("warn_h", 0.1))])
	a.work[PENDING] = pend
	var what := "Earth trickles down from the roof" if VoxelDefs.harvest_class(a.world.get_micro(rc.x, rc.y, rc.z)) == VoxelDefs.CLASS_SOIL else "The roof creaks and grit trickles down"
	_tell_near(a, GameAuthority.micro_center(rc), what + ": it is too wide here to hold up unsupported. Get out from under it, or prop it with a beam frame!")


## A beam run was taken down or fell (question 604, Block): check the roof
## over the open space it could have held, one column per block, so a roof
## that is now too wide creaks and falls after the same warning.
static func after_frame_gone(a: GameAuthority, rec: Dictionary) -> void:
	if str(rec.get("kind", "beam")) != "beam":
		return
	var blocks: Array = rec.get("blocks", [])
	if blocks.is_empty():
		return
	var fc: Dictionary = ccfg().get("frame", {})
	var fwd := int(fc.get("fwd_max", 8))
	var side := int(fc.get("side_max", 4))
	var b0: Vector3i = blocks[0]
	var b1: Vector3i = blocks[blocks.size() - 1]
	var lo := Vector3i(mini(b0.x, b1.x), b0.y, mini(b0.z, b1.z))
	var hi := Vector3i(maxi(b0.x, b1.x), b0.y, maxi(b0.z, b1.z))
	var d: Vector3i = rec.get("dir", Vector3i(1, 0, 0))
	var ex := side if d.x != 0 else fwd
	var ez := side if d.z != 0 else fwd
	for bz in range(lo.z - ez, hi.z + ez + 1):
		for bx in range(lo.x - ex, hi.x + ex + 1):
			var mc := Vector3i(bx * 2, b0.y * 2 + 1, bz * 2)
			if VoxelDefs.solid(a.world.get_micro(mc.x, mc.y, mc.z)):
				continue
			after_open(a, mc)


static func _tell_near(a: GameAuthority, pos: Vector3, text: String) -> void:
	for pid in a.players:
		if (a.players[pid]["pos"] as Vector3).distance_to(pos) <= 16.0:
			a.feedback.emit(pid, text)


## Every frame from the authority: bring down roofs whose warning is over.
static func step(a: GameAuthority) -> void:
	if not a.work.has(PENDING):
		return
	var pend: Array = a.work[PENDING]
	var keep := []
	var due := []
	for p in pend:
		if a.clock.hours >= float(p[3]):
			due.append(p)
		else:
			keep.append(p)
	if due.is_empty():
		return
	if keep.is_empty():
		a.work.erase(PENDING)
	else:
		a.work[PENDING] = keep
	for p in due:
		collapse(a, Vector3i(int(p[0]), int(p[1]), int(p[2])))


## Bring the roof at rc down, unless it is now held or narrow enough.
## Returns the cells that fell.
static func collapse(a: GameAuthority, rc: Vector3i) -> int:
	var m := a.world.get_micro(rc.x, rc.y, rc.z)
	var lim := span_limit(a, rc, m)
	if lim < 0.0 or framed(a, rc):
		return 0
	if VoxelDefs.solid(a.world.get_micro(rc.x, rc.y - 1, rc.z)) or span_under(a.world, rc) <= lim + 0.001:
		return 0
	var soil := VoxelDefs.harvest_class(m) == VoxelDefs.CLASS_SOIL
	var c := ccfg()
	var r := int(c.get("fall_r", 1))
	var thick := int(c.get("fall_cells", 2))
	var n := 0
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var col := rc + Vector3i(dx, 0, dz)
			# Only roof cells over open space come down (a wall cell stays).
			if VoxelDefs.solid(a.world.get_micro(col.x, col.y - 1, col.z)):
				continue
			for dy in thick:
				var cm := col + Vector3i(0, dy, 0)
				var s := a.world.get_micro(cm.x, cm.y, cm.z)
				if span_limit(a, cm, s) < 0.0:
					break
				a.world.set_micro(cm.x, cm.y, cm.z, VoxelDefs.breaks_to(s))
				forget(a, cm)
				a.work.erase(GameAuthority.work_key("cell", cm))
				a.disturb(cm)
				n += 1
	if n == 0:
		return 0
	var at := GameAuthority.micro_center(rc)
	for pid in a.players:
		var pp: Vector3 = a.players[pid]["pos"]
		if Vector2(pp.x - at.x, pp.z - at.z).length() <= (r + 1.5) * VoxelDefs.MICRO_SIZE and pp.y < at.y and at.y - pp.y < 3.0:
			_roof_hit(a, pid, float(c.get("hurt", 35.0)))
			a.feedback.emit(pid, "The roof comes down on you in a rush of earth!" if soil else "The roof comes down on you in a roar of rock!")
	_tell_near(a, at, "The unsupported earth overhead slumps in." if soil else "With a crack and a roar, the unsupported roof falls in.")
	return n


static func _roof_hit(a: GameAuthority, pid: int, damage: float) -> void:
	var v := a.vitals(pid)
	Survival.hurt(v, damage)
	if Survival.health(v) <= 0.0:
		PlayerSurvival.die(a, pid, "cave_in")


## A line for inspecting a cell: how cracked it is.
static func note(a: GameAuthority, mc: Vector3i) -> String:
	var k := crack(a, mc)
	if k >= 0.999:
		return ""
	return "  Cracked by fire (%d%% as hard)." % roundi(k * 100.0)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_quench() -> RmbRow:
	# Water on fire-set rock (Block, question 602).
	return RmbRow.make("rock.quench",
		func(c: RmbClick) -> bool: return Mining.wants_quench(c.a, c.st, c.target),
		func(c: RmbClick) -> Dictionary: return Mining.quench(c.a, c.pid, c.addr, c.target))
