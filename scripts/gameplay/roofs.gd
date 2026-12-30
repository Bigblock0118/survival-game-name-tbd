class_name Roofs
extends RefCounted
## Roofs (M5 PR 4, first draft; Block's design from questions 10 and 11).
## A roof is a covering laid on rafters: thatch bundles, bark shingles, and
## sod laid over bark (a sod roof needs bark under it to shed water). Items
## name what they make in `roof_cover` (data/items.json): the roof, how many
## items one block takes (`per_block`), how far a covering reaches sideways
## from a rafter (`reach`) and, for sod, the covering it goes `over`.
##
## - Right-click a covering on a rafter: that rafter piece becomes a covered
##   piece (`<roof>_roof`, frame=rafter). It stays part of its run (same beam
##   id), so it falls with the run.
## - Right-click a covering on the side of a roof piece: the block beside it
##   (across the slope) gets a covering with nothing under it (frame=none),
##   held up by a rafter piece within `reach` blocks along that row.
## - Right-click a covering on a ridge beam: a ridge cap (`<roof>_cap`), so
##   the ridge seals and keeps rain off where the two slopes meet.
## - Right-click sod on a bark roof or cap: it becomes sod over the bark.
##
## A swing at a roof piece takes its top covering off (sod first, then the
## bark or thatch) and gives the items back; the rafter or beam stays. A
## covering with nothing to hold it falls as its items (gravity, Block's
## question 35). Covered pieces seal and cover, so rooms under them close.
##
## Corners and hips (first draft): a covering laid beside a roof piece where
## a roof row of the other direction meets it becomes a corner piece
## (`corner` outer or inner on `<roof>_roof`, frame none), picked from the
## neighbours: an outer corner where two slopes rise away from each other
## round the corner of a hip roof (the hip), an inner corner where they meet
## in a valley (the inside corner of an L). A corner piece's facing is the
## one whose left side is its other slope, so it rises toward that facing and
## its left; it is held by either straight neighbour it joins (see
## `corner_neighbours`). At the end of a hip's ridge the two corners meet
## each other: the first is picked from the opposite row running on beside
## the empty block where the second goes. Corners come by themselves where two
## rows really meet (Block and Kyle, question 2102): a covering beside a row,
## with a row rising the other way already beside that spot, is a hip or
## valley. A gable's overhang has only one row beside it, so it stays straight.
## The first piece at a hip's ridge end has only one row beside it too, but
## the hip's end slope runs down from it: the piece one slope step down along
## the end slope (`slope_step`, so any pitch) is a row rising toward it, and
## that is what a gable's overhang lacks (Block, 2026-12-23, question 3540).
##
## Thicker roofs (Block, question 105): one block still takes `per_block`
## coverings, and the same covering right-clicked onto the top of a covered
## piece lays an extra layer (kept under LAYERS_KEY), each raising the piece's
## insulation by `layer_bonus` up to `max_layers` extra layers (data/survival.json
## "shelter" "roof_layers"). A swing takes the top layer off first.
##
## Grass thatch (Block, question 106): a covering's `by_material` (roof_cover
## in data/items.json) scales a piece by what it was made of: thatch tied
## from grass keeps less heat in than reed (`insulation_mult`), and
## `wear_mult` is kept for roof wear in the weather, when that is built.

const FLAT := "flat"   # C also picks this for a covering with a `flat` block: laid level on the wall, not rising
const SOD_KEY := "sod"   # per-block data: the sod laid over a bark covering
const LAYERS_KEY := "layers"   # per-block data: extra layers laid on a covered piece (an Array of stacks)
const DIRS := {"north": Vector3i(0, 0, -1), "east": Vector3i(1, 0, 0), "south": Vector3i(0, 0, 1), "west": Vector3i(-1, 0, 0)}
const OPPOSITE := {"north": "south", "east": "west", "south": "north", "west": "east"}
const LEFT := {"north": "west", "east": "north", "south": "east", "west": "south"}


static func is_roof_state(s: int) -> bool:
	var tn := BlockRegistry.type_name(s)
	return tn.ends_with("_roof") or tn.ends_with("_cap") or tn.ends_with("_flat")


## A level covering laid straight onto the top of walls: no slope, no facing
## (a covering's `flat` names its block; Block, 2026-12-29, boughs over a sod hut).
static func is_flat_state(s: int) -> bool:
	return BlockRegistry.type_name(s).ends_with("_flat")


static func cover_of(item: String) -> Dictionary:
	return GameData.item(item).get("roof_cover", {})


static func is_cover_item(item: String) -> bool:
	return not cover_of(item).is_empty()


## Does right-clicking `item` at `target` lay a roof covering?
static func wants(a: GameAuthority, _pid: int, item: String, target: Dictionary) -> bool:
	var rc := cover_of(item)
	if rc.is_empty() or target.get("kind", "") != "voxel":
		return false
	var b := GameAuthority.block_of(target["micro"])
	var tn := BlockRegistry.type_name(a.world.get_block(b.x, b.y, b.z))
	if rc.has("over"):
		return tn == str(rc["over"]) + "_roof" or tn == str(rc["over"]) + "_cap"
	if tn == "rafter" or tn == "beam" or tn.ends_with("_roof"):
		return true
	if is_flat_state(a.world.get_block(b.x, b.y, b.z)):
		return true   # the next flat piece beside it, or a word on why not
	return _onto_wall(a.world, b, target)   # laid straight onto a wall (question 2106)


## Is `target` (at block b) the top or a side of the top piece of a wall,
## with clear space above it? A wattle panel's top is a thin edge, so its
## side near the top does too.
static func _onto_wall(world: VoxelWorld, b: Vector3i, target: Dictionary) -> bool:
	var n: Vector3i = target["normal"]
	if n.y < 0 or not wall_top_at(world, b) or not world.in_bounds_block(b.x, b.y + 1, b.z):
		return false
	return n.y > 0 or world.get_block(b.x, b.y + 1, b.z) == VoxelDefs.AIR


## Can a roof piece be laid straight onto the top of state s (Block chose
## option C on question 2100, any pitch on question 2106)? A wall piece, a
## post or a built stone, cob or brick wall; not a door, a chimney, a beam
## (which takes a ridge cap) or the roof itself.
static func is_wall_top(s: int) -> bool:
	var tn := BlockRegistry.type_name(s)
	if tn in ["beam", "rafter", "hurdle_door", "plank_door", "plank_shutter", "chimney"] or tn.ends_with("_roof") or tn.ends_with("_cap") or tn.ends_with("_flat"):
		return false
	# A wall of laid sod or dirt blocks carries a covering too: the quickest
	# first hut, thatched or boughed (Block, 2026-12-29: bough roofs didn't join the sod hut).
	if s == VoxelDefs.CUT_SOD or s == VoxelDefs.CUT_DIRT:
		return true
	return VoxelDefs.carries(s) or tn.contains("dry_stone") or tn in ["cob", "limewashed_cob"] or tn.contains("brick")


## A complete cell wall still carries a roof when its surface is finished.
## Missing or non-wall cells do not qualify as a complete wall.
static func wall_top_at(world: VoxelWorld, b: Vector3i) -> bool:
	var s := world.get_block(b.x, b.y, b.z)
	if s != VoxelDefs.SUBDIV:
		return is_wall_top(s)
	for cell in world.get_cells(b.x, b.y, b.z):
		if not VoxelDefs.solid(cell) or not is_wall_top(cell):
			return false
	return true


## The pitch a covering is laid at when it starts a roof on a wall: "1_1"
## unless the target names another (C cycles it; question 2106).
static func pitch_of(target: Dictionary) -> String:
	var p := str(target.get("roof_pitch", "1_1"))
	return p if p in Beams.PITCHES or p == FLAT else "1_1"


## The pitch for a sloped roof of covering rc: flat is only for a covering that has a flat block.
static func pitch_of_for(target: Dictionary, rc: Dictionary) -> String:
	var p := pitch_of(target)
	return "1_1" if p == FLAT else p


## The next piece up (dir 1) or down (dir -1) the slope from a piece at b
## rising toward d at `pitch` with `part`: [block, part] (Beams.piece_block's
## order: a 1:2 roof climbs a block every two pieces, a 2:1 roof two pieces
## every block).
static func slope_step(b: Vector3i, d: Vector3i, pitch: String, part: String, dir: int) -> Array:
	match pitch:
		"1_2":
			if dir > 0:
				return [b + d, "high"] if part == "low" else [b + d + Vector3i.UP, "low"]
			return [b - d - Vector3i.UP, "high"] if part == "low" else [b - d, "low"]
		"2_1":
			if dir > 0:
				return [b + Vector3i.UP, "high"] if part == "low" else [b + d + Vector3i.UP, "low"]
			return [b - d - Vector3i.UP, "high"] if part == "low" else [b - Vector3i.UP, "low"]
	return [b + (d + Vector3i.UP) * dir, "low"]


## Lay one block of covering from the stack at addr (see the header).
static func lay(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	var world := a.world
	var pl := plan_lay(a, pid, item, target, addr)
	if not pl["ok"]:
		return a._fail(pid, str(pl["why"]))
	if bool(pl.get("layer", false)):
		return add_layer(a, pid, addr, item, pl["block"])
	var rc := cover_of(item)
	var b: Vector3i = pl["from"]
	var at: Vector3i = pl["block"]
	var ns := int(pl["state"])
	var key := SOD_KEY if rc.has("over") else Shapes.DATA_KEY
	if at == b:
		if not _swap(a, b, ns):
			return a._fail(pid, Shapes.WRITE_REFUSAL)
	else:
		if not Shapes.can_write(world, [[at, ns]]) or not world.set_block(at.x, at.y, at.z, ns):
			return a._fail(pid, Shapes.WRITE_REFUSAL)
		world.redraw_above_sides(at)
	var used := Inventory.remove(a.inventory(pid), addr, int(rc.get("per_block", 1)))
	a.inventory_changed.emit(pid)
	world.set_block_data(at, key, used, a.clock.hours)
	return {"ok": true, "action": "place", "block": at, "position": Vector3(at) + Vector3(0.5, 0.5, 0.5), "shape": ns, "roof": str(rc["roof"])}


## Where right-clicking covering `item` at `target` would lay it, without
## changing anything: the laying and the see-through preview both use it
## (the building review, Block, question 2100, 2026-12-22). `addr` is the
## stack it comes from ("" for the held one). Returns {ok, why, block (where
## the covering goes), from (the block aimed at), state, layer (true: an
## extra layer on a covered piece)}; block and state are filled as far as
## they can be when it can't go.
static func plan_lay(a: GameAuthority, pid: int, item: String, target: Dictionary, addr := "") -> Dictionary:
	var out := {"ok": false, "why": "", "layer": false}
	var world := a.world
	var rc := cover_of(item)
	if rc.is_empty() or target.get("kind", "") != "voxel":
		out["why"] = "Aim at a wall top, a rafter, a beam or a roof piece."
		return out
	var roof := str(rc["roof"])
	var per := int(rc.get("per_block", 1))
	var st = Inventory.get_slot(a.inventory(pid), addr) if addr != "" else Inventory.held(a.inventory(pid))
	var b := GameAuthority.block_of(target["micro"])
	var s := world.get_block(b.x, b.y, b.z)
	var tn := BlockRegistry.type_name(s)
	var at := b
	var ns := -1
	var key := Shapes.DATA_KEY
	out["from"] = b
	out["block"] = b
	if rc.has("over"):
		var rid := Beams.id_at(world, b)
		ns = _restyle(s, roof)
		key = SOD_KEY
		out["state"] = ns
		if a.beams.has(rid) and Beams.on_light_bearing(world, a.beams[rid]):
			out["why"] = "A pole upright or brush wall is too slight to carry a sod roof: rest the roof on wooden posts or stronger walls."
			return out
	elif tn == "rafter":
		ns = BlockRegistry.state_of(roof + "_roof", _geometry(s, "rafter"))
	elif tn == "beam":
		ns = BlockRegistry.state_of(roof + "_cap", {"axis": BlockRegistry.property(s, "axis"), "level": BlockRegistry.property(s, "level")})
	elif is_flat_state(s):
		# The next level piece beside a flat one (the same covering), held by
		# a wall or by reaching out from a piece that is.
		var n: Vector3i = target["normal"]
		if str(rc.get("flat", "")) != tn:
			out["why"] = "That can't take a %s covering." % roof
			return out
		if n.y != 0:
			out["why"] = "Aim at the side of a flat roof piece to cover the next block."
			return out
		at = b + n
		out["block"] = at
		ns = s
		out["state"] = ns
		var why := _space_for(a, at, ns, b)
		if why != "":
			out["why"] = why
			return out
	elif _onto_wall(world, b, target):
		# Straight onto a wall, rising away from you at the pitch C picks
		# (Block, questions 2100 and 2106), or lying level when C picked flat
		# and the covering has a flat block (Block, 2026-12-29).
		at = b + Vector3i.UP
		out["block"] = at
		if pitch_of(target) == FLAT and rc.has("flat"):
			ns = BlockRegistry.state_of(str(rc["flat"]))
		else:
			var look := Vector3(at) + Vector3(0.5, 0.5, 0.5) - (a.players[pid]["pos"] as Vector3)
			ns = BlockRegistry.state_of(roof + "_roof", {"facing": Shapes.facing_of_look(look), "pitch": pitch_of_for(target, rc), "part": "low", "frame": "none"})
		out["state"] = ns
		out["direct"] = true
		var why := _space_for(a, at, ns, b)
		if why != "":
			out["why"] = why
			return out
	elif tn.ends_with("_roof") and _next_up(world, b, s, target) >= 0:
		# The top of a roof row: the next piece up the slope (question 2106).
		var up := slope_step(b, DIRS[BlockRegistry.property(s, "facing")], BlockRegistry.property(s, "pitch"), BlockRegistry.property(s, "part"), 1)
		at = up[0]
		out["block"] = at
		ns = _next_up(world, b, s, target)
		ns = BlockRegistry.state_of(roof + "_roof", _geometry(ns, "none"))
		out["state"] = ns
		out["up"] = true
		var why := _space_for(a, at, ns, b)
		if why != "":
			out["why"] = why
			return out
	elif tn.ends_with("_roof"):
		var normal: Vector3i = target["normal"]
		var lat := _lateral(s)
		if normal != lat and normal != -lat:
			if _on_top(target, s) and tn == roof + "_roof" and not world.get_block_data(b, Shapes.DATA_KEY).is_empty():
				out["layer"] = true
				out["state"] = s
				if st == null or int(st["count"]) < per:
					out["why"] = "One block of %s roof takes %d × %s." % [roof, per, ItemDefs.item_name(item)]
					return out
				if layers_at(world, b).size() >= int(layers_cfg().get("max_layers", 3)):
					out["why"] = "That roof is as thick as it is worth making it."
					return out
				if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.5, 0.5)):
					out["why"] = "Too far away."
					return out
				out["ok"] = true
				return out
			out["why"] = "Aim at the side of a roof piece (across the slope) to cover the next block."
			return out
		at = b + normal
		out["block"] = at
		if not world.in_bounds_block(at.x, at.y, at.z):
			out["why"] = "That space isn't clear."
			return out
		ns = BlockRegistry.state_of(roof + "_roof", _geometry(s, "none"))
		# A corner comes by itself where two rows really meet, or at a hip's
		# ridge end where its end slope runs down from the piece (questions
		# 2102 and 3540); a gable's overhang stays straight.
		var corner := pick_corner(world, at, s)
		if not corner.is_empty():
			corner["frame"] = "none"
			ns = BlockRegistry.state_of(roof + "_roof", corner)
		out["state"] = ns
		if world.get_block(at.x, at.y, at.z) != VoxelDefs.AIR:
			out["why"] = "That space isn't clear."
			return out
		if is_corner(s):
			out["why"] = "Lay the next piece from a straight roof piece."
			return out
		if not held(world, at, ns, b):
			out["why"] = "A %s roof reaches only %s from a rafter, a wall or a post." % [roof, Units.length(float(rc.get("reach", 1)), 0)]
			return out
		for sb in VoxelDefs.shape_boxes(ns):
			var why := Digging.blocked_by_bodies(a, AABB(Vector3(at) + sb.position, sb.size))
			if why != "":
				out["why"] = why
				return out
	out["state"] = ns
	if ns < 0:
		out["why"] = "That can't take a %s covering." % roof
		return out
	if st == null or int(st["count"]) < per:
		out["why"] = "One block of %s roof takes %d × %s." % [roof, per, ItemDefs.item_name(item)]
		return out
	if world.get_block_data(at, key).size() > 0 and at == b:
		out["why"] = "That is covered already."
		return out
	if not a._in_reach(pid, Vector3(at) + Vector3(0.5, 0.5, 0.5)):
		out["why"] = "Too far away."
		return out
	out["ok"] = true
	return out


## The roof_layers numbers (data/survival.json "shelter").
static func layers_cfg() -> Dictionary:
	return Shelters.cfg().get("roof_layers", {})


## The extra layers laid on block b (stacks), oldest first.
static func layers_at(world: VoxelWorld, b: Vector3i) -> Array:
	var v := world.get_block_data(b, LAYERS_KEY)
	if v.is_empty() or typeof(v[0]) != TYPE_ARRAY:
		return []
	return v[0]


## Lay one more layer of the same covering on a covered roof piece
## (question 105): it uses per_block items like the first.
static func add_layer(a: GameAuthority, pid: int, addr: String, item: String, b: Vector3i) -> Dictionary:
	var world := a.world
	var rc := cover_of(item)
	var per := int(rc.get("per_block", 1))
	var layers := layers_at(world, b).duplicate(true)
	if layers.size() >= int(layers_cfg().get("max_layers", 3)):
		return a._fail(pid, "That roof is as thick as it is worth making it.")
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.5, 0.5)):
		return a._fail(pid, "Too far away.")
	var used := Inventory.remove(a.inventory(pid), addr, per)
	if used.is_empty():
		return a._fail(pid, "")
	a.inventory_changed.emit(pid)
	layers.append(used)
	world.set_block_data(b, LAYERS_KEY, layers, a.clock.hours)
	var s := world.get_block(b.x, b.y, b.z)
	a.feedback.emit(pid, "You lay another layer on: %d thick now." % (layers.size() + 1))
	return {"ok": true, "action": "place", "block": b, "position": Vector3(b) + Vector3(0.5, 0.5, 0.5), "shape": s,
		"roof": str(rc["roof"]), "layers": layers.size()}


## How much a roof piece's own covering changes its insulation: extra layers
## add layer_bonus each (question 105), and what the covering was made of
## scales it (`by_material`, grass thatch below reed: question 106). 1 for
## anything that isn't a roof piece.
static func insulation_mult(world: VoxelWorld, b: Vector3i, s: int) -> float:
	if not is_roof_state(s):
		return 1.0
	var f := 1.0
	var cov := world.get_block_data(b, Shapes.DATA_KEY)
	if not cov.is_empty() and typeof(cov[0]) == TYPE_DICTIONARY:
		f *= material_mult(cov[0], "insulation_mult")
	var layers := layers_at(world, b)
	f *= 1.0 + float(layers_cfg().get("layer_bonus", 0.1)) * mini(layers.size(), int(layers_cfg().get("max_layers", 3)))
	return f


## A covering stack's `by_material` factor `key` (1 when none applies).
static func material_mult(st: Dictionary, key: String) -> float:
	var bm: Dictionary = cover_of(str(st.get("item", ""))).get("by_material", {})
	if bm.is_empty():
		return 1.0
	var parts: Array = st.get("state", {}).get("parts", [])
	var mat := ""
	if not parts.is_empty() and typeof(parts[0]) == TYPE_DICTIONARY:
		mat = str((parts[0] as Dictionary).get("material", ""))
	if mat == "":
		var dp: Array = GameData.item(str(st.get("item", ""))).get("parts", [])
		mat = str((dp[0] as Dictionary).get("default", "")) if not dp.is_empty() else ""
	return float((bm.get(mat, {}) as Dictionary).get(key, 1.0))


## A swing at a roof piece takes its top covering off.
static func take_down(a: GameAuthority, pid: int, mc: Vector3i) -> Dictionary:
	var world := a.world
	var b := GameAuthority.block_of(mc)
	var s := world.get_block(b.x, b.y, b.z)
	if not a._in_reach(pid, Vector3(b) + Vector3(0.5, 0.5, 0.5)):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, 0.5):
		return {"ok": false, "reason": "rate"}
	var tn := BlockRegistry.type_name(s)
	var got: Array = []
	var sod := world.get_block_data(b, SOD_KEY)
	var layers := layers_at(world, b).duplicate(true)
	if not layers.is_empty():
		# The top layer first (question 105).
		got.append(layers.pop_back())
		if layers.is_empty():
			world.set_block_data(b, LAYERS_KEY, null, a.clock.hours)
		else:
			world.set_block_data(b, LAYERS_KEY, layers, a.clock.hours)
	elif tn.begins_with("sod_") and not sod.is_empty():
		got.append(sod[0])
		if not _swap(a, b, _restyle(s, "bark"), [SOD_KEY]):
			return a._fail(pid, Shapes.WRITE_REFUSAL)
	else:
		var cov := world.get_block_data(b, Shapes.DATA_KEY)
		if not cov.is_empty():
			got.append(cov[0])
		if tn.ends_with("_cap"):
			if not _swap(a, b, BlockRegistry.state_of("beam", {"axis": BlockRegistry.property(s, "axis"), "level": BlockRegistry.property(s, "level")}), [Shapes.DATA_KEY, SOD_KEY, LAYERS_KEY]):
				return a._fail(pid, Shapes.WRITE_REFUSAL)
		elif BlockRegistry.property(s, "frame") == "rafter":
			var g := _geometry(s, "")
			g.erase("frame")
			if not _swap(a, b, BlockRegistry.state_of("rafter", g), [Shapes.DATA_KEY, SOD_KEY, LAYERS_KEY]):
				return a._fail(pid, Shapes.WRITE_REFUSAL)
		else:
			Shapes._remove_one(a, b)
	var res := {"ok": true, "action": "take_down", "block": b, "material": s, "completed": true}
	for st in got:
		res["item"] = (st as Dictionary)["item"]
		var n := a.give_stack(pid, st)
		if n < int(st["count"]):
			var rest: Dictionary = st.duplicate(true)
			Inventory.drop_front(rest, n)
			res["item_entity"] = Shapes._drop(a, b, rest)
	return res


## Settling wave hook for a covering with nothing under it: it falls as its
## items when no rafter holds it. Returns true when it fell.
static func settle(a: GameAuthority, b: Vector3i) -> bool:
	var s := a.world.get_block(b.x, b.y, b.z)
	if held(a.world, b, s, Vector3i(-1, -1, -1)):
		return false
	var stacks := coverings_at(a.world, b)
	Shapes._remove_one(a, b)
	for st in stacks:
		Shapes._drop(a, b, st)
	return true


## The covering stacks kept on block b (bark or thatch, then sod).
static func coverings_at(world: VoxelWorld, b: Vector3i) -> Array:
	var out: Array = []
	for k in [Shapes.DATA_KEY, SOD_KEY]:
		var v := world.get_block_data(b, k)
		if not v.is_empty() and typeof(v[0]) == TYPE_DICTIONARY:
			out.append((v[0] as Dictionary).duplicate(true))
	for st in layers_at(world, b):
		if typeof(st) == TYPE_DICTIONARY:
			out.append((st as Dictionary).duplicate(true))
	return out


## Is a covering in state s at block b held? By a rafter piece within its
## reach along its row, or by something it rests on: a wall, a post or a
## beam under it or under a piece within reach along its row or up and down
## its slope, or a ridge beam, wall or post its top leans on (Block,
## question 2106). `extra` counts as a matching piece for a corner (the one
## aimed at while placing).
static func held(world: VoxelWorld, b: Vector3i, s: int, extra: Vector3i) -> bool:
	if is_flat_state(s):
		# A level piece stands on a wall or post under it, or hangs out a block
		# or so from one that does, like any crafted floor (Shapes.hang_reach).
		return Shapes.supported(world, b, s)
	if BlockRegistry.property(s, "frame") == "rafter" or BlockRegistry.type_name(s).ends_with("_cap"):
		return true
	if is_corner(s):
		for nb in corner_neighbours(b, s):
			if nb[0] == extra or _slope_at(world, nb[0], str(nb[1]), s):
				return true
		return false
	var reach := int(cover_of(VoxelDefs.drops(s)).get("reach", 1))
	var lat := _lateral(s)
	for sign in [1, -1]:
		for k in range(1, reach + 1):
			var n: Vector3i = b + lat * sign * k
			if not world.in_bounds_block(n.x, n.y, n.z):
				break
			var ns := world.get_block(n.x, n.y, n.z)
			var ntn := BlockRegistry.type_name(ns)
			if not (ntn == "rafter" or ntn.ends_with("_roof")) or not _same_slope(ns, s) or is_corner(ns):
				break
			if ntn == "rafter" or BlockRegistry.property(ns, "frame") == "rafter" or _rests(world, n, ns):
				return true
	if _rests(world, b, s):
		return true
	# Up and down its slope: a piece within reach (in blocks across the
	# ground) that rests on a wall, a post, a beam or a rafter (question 2106).
	var d: Vector3i = DIRS[BlockRegistry.property(s, "facing")]
	var pitch := BlockRegistry.property(s, "pitch")
	if Beams._holds(world, b + d) and not _is_slope(world, b + d, s, BlockRegistry.property(s, "part")) \
			and not _is_slope(world, b + d, s, "high" if BlockRegistry.property(s, "part") == "low" else "low"):
		return true   # its high edge leans on a ridge beam, a wall or a post beside it
	for dir in [1, -1]:
		var at := b
		var part := BlockRegistry.property(s, "part")
		var run := 0
		while run <= reach:
			var nx := slope_step(at, d, pitch, part, dir)
			var n: Vector3i = nx[0]
			if n.x != at.x or n.z != at.z:
				run += 1
			if run > reach:
				break
			if dir > 0 and (Beams._holds(world, n) and not _is_slope(world, n, s, str(nx[1]))):
				return true   # its top rests on a ridge beam, a wall or a post
			if not world.in_bounds_block(n.x, n.y, n.z):
				break
			if not _is_slope(world, n, s, str(nx[1])):
				break
			var ns := world.get_block(n.x, n.y, n.z)
			if BlockRegistry.property(ns, "frame") == "rafter" or BlockRegistry.type_name(ns) == "rafter" or _rests(world, n, ns):
				return true
			at = n
			part = str(nx[1])
	return false


## Does the roof or rafter piece ns at block n rest on a wall top, a post or
## a beam under it? The ground or another roof piece under it doesn't count:
## a roof is held by what it is built on.
static func _rests(world: VoxelWorld, n: Vector3i, _ns: int) -> bool:
	if n.y <= 0 or not world.in_bounds_block(n.x, n.y - 1, n.z):
		return false
	var below := world.get_block(n.x, n.y - 1, n.z)
	return wall_top_at(world, n + Vector3i.DOWN) or BlockRegistry.type_name(below) == "beam"


## Is block n a roof or rafter piece on the same slope as s, with `part`?
static func _is_slope(world: VoxelWorld, n: Vector3i, s: int, part: String) -> bool:
	if not world.in_bounds_block(n.x, n.y, n.z):
		return false
	var ns := world.get_block(n.x, n.y, n.z)
	var ntn := BlockRegistry.type_name(ns)
	if not (ntn == "rafter" or ntn.ends_with("_roof")) or is_corner(ns):
		return false
	return BlockRegistry.property(ns, "facing") == BlockRegistry.property(s, "facing") \
		and BlockRegistry.property(ns, "pitch") == BlockRegistry.property(s, "pitch") and BlockRegistry.property(ns, "part") == part


## The state of the next piece up the slope from roof piece s at b (one with
## no rafter under it) when its top is aimed at, the space is free and the
## piece would be held; else -1 (then the top takes another layer, Block's
## question 105).
static func _next_up(world: VoxelWorld, b: Vector3i, s: int, target: Dictionary) -> int:
	if not _on_top(target, s) or is_corner(s) or BlockRegistry.property(s, "frame") != "none":
		return -1   # on rafters the next piece goes on the next rafter piece
	var up := slope_step(b, DIRS[BlockRegistry.property(s, "facing")], BlockRegistry.property(s, "pitch"), BlockRegistry.property(s, "part"), 1)
	var at: Vector3i = up[0]
	if not world.in_bounds_block(at.x, at.y, at.z) or world.get_block(at.x, at.y, at.z) != VoxelDefs.AIR:
		return -1
	var ns := BlockRegistry.state_of(BlockRegistry.type_name(s), {"facing": BlockRegistry.property(s, "facing"),
		"pitch": BlockRegistry.property(s, "pitch"), "part": str(up[1]), "frame": "none"})
	if ns < 0 or not held(world, at, ns, b):
		return -1
	return ns


## Is `target` on the top of roof piece s: its upper face, or the riser of a
## step of its slope that faces down the slope (a slope is struck on either)?
static func _on_top(target: Dictionary, s: int) -> bool:
	var n: Vector3i = target["normal"]
	return n == Vector3i(0, 1, 0) or n == -(DIRS[BlockRegistry.property(s, "facing")] as Vector3i)


## Why a roof piece ns can't go in the block at (from the block aimed at), or "".
static func _space_for(a: GameAuthority, at: Vector3i, ns: int, from: Vector3i) -> String:
	var world := a.world
	if ns < 0:
		return "That can't take a roof piece."
	if not world.in_bounds_block(at.x, at.y, at.z) or world.get_block(at.x, at.y, at.z) != VoxelDefs.AIR:
		return "That space isn't clear."
	if not held(world, at, ns, from):
		if is_flat_state(ns):
			return "A flat roof reaches only %s past a wall or post. Lay a hewn beam across a wider gap first." % Units.length(float(Shapes.hang_reach(ns)), 0)
		return "Nothing there to hold it up."
	for sb in VoxelDefs.shape_boxes(ns):
		var why := Digging.blocked_by_bodies(a, AABB(Vector3(at) + sb.position, sb.size))
		if why != "":
			return why
	return ""


## The two coverings that run on to a bare ridge beam (state m at block b) from
## both sides and close over it (`ChunkMesher.ridge_carry`), or [] when they
## don't. Such a beam seals, keeps rain off and keeps heat in like the roof
## beside it, as it looks (Kyle, 2026-12-21).
static func ridge_coverings(world: VoxelWorld, b: Vector3i, m: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var t := BlockRegistry.tables()
	var rk: PackedByteArray = t["roof_kind"]
	if m < 0 or m >= rk.size() or rk[m] < 4:
		return out
	var d := Vector3i(0, 0, 1) if rk[m] == 4 else Vector3i(1, 0, 0)
	var at: Array[Vector3i] = [b - d, b + d, b - d + Vector3i.DOWN, b + d + Vector3i.DOWN]
	var sides := PackedInt32Array()
	for q in at:
		sides.append(world.get_block(q.x, q.y, q.z) if world.in_bounds_block(q.x, q.y, q.z) else VoxelDefs.AIR)
	var c := ChunkMesher.ridge_carry(m, sides, world.get_block(b.x, b.y + 1, b.z), rk, t["boxes"], t["box_first"], t["box_count"],
		t["slopes"], t["slope_first"], t["slope_count"])
	if not c.is_empty() and c[13] > 0.5:
		out.append(at[2 * int(c[4])])
		out.append(at[1 + 2 * int(c[10])])
	return out


## Does the roof close over the bare ridge beam m at block b?
static func ridge_closed(world: VoxelWorld, b: Vector3i, m: int) -> bool:
	return not ridge_coverings(world, b, m).is_empty()


static func is_corner(s: int) -> bool:
	var c := BlockRegistry.property(s, "corner")
	return c == "outer" or c == "inner"


## The corner piece (facing, pitch, part, corner) for a covering laid at
## block b beside straight roof piece s, or {} when no roof row of the other
## direction meets it there. Outer (a hip): the other row's piece is on the
## side s rises toward, rising toward s's side of b. Inner (a valley): it is
## on the side s falls away from, rising away from s's side. The first corner
## at a hip's ridge end is picked too, when the hip's end slope runs down from
## it (`_hip_end_below`).
static func pick_corner(world: VoxelWorld, b: Vector3i, s: int) -> Dictionary:
	var f1 := BlockRegistry.property(s, "facing")
	if not DIRS.has(f1):
		return {}
	for f2 in DIRS:
		var d2: Vector3i = DIRS[f2]
		if d2 == DIRS[f1] or d2 == -DIRS[f1]:
			continue
		for kind in ["outer", "inner"]:
			# s must sit on the side f2 points to (outer) or away from it (inner).
			var s_side: Vector3i = d2 if kind == "outer" else -d2
			if not _slope_at(world, b + s_side, f1, s):
				continue
			var q_at: Vector3i = b + (DIRS[f1] if kind == "outer" else -DIRS[f1])
			var found := _slope_at(world, q_at, f2, s) or _corner_with(world, q_at, f2, s)
			# The end of a hip's ridge: the two corners there meet each other,
			# so the first one goes in where the opposite row runs on beside it.
			if not found and kind == "outer" and world.in_bounds_block(q_at.x, q_at.y, q_at.z) \
					and world.get_block(q_at.x, q_at.y, q_at.z) == VoxelDefs.AIR:
				found = _slope_at(world, q_at + s_side, OPPOSITE[f1], s) and not _slope_at(world, b - s_side, f1, s) \
						and _hip_end_below(world, b, f2, s)
			if found:
				var facing: String = f1 if LEFT[f1] == f2 else f2
				return {"facing": facing, "pitch": BlockRegistry.property(s, "pitch"),
					"part": BlockRegistry.property(s, "part"), "corner": kind}
	return {}


## Does the hip's end slope run down from block b? The end slope rises toward
## `facing` (the way s lies from b); its row one slope step down from b, at the
## pitch of `like`, rises toward `facing` too. A gable's overhang has no such
## row, which is how the two are told apart (Block, 2026-12-23, question 3540).
static func _hip_end_below(world: VoxelWorld, b: Vector3i, facing: String, like: int) -> bool:
	var down := slope_step(b, DIRS[facing], BlockRegistry.property(like, "pitch"), BlockRegistry.property(like, "part"), -1)
	var at: Vector3i = down[0]
	if not world.in_bounds_block(at.x, at.y, at.z):
		return false
	var n := world.get_block(at.x, at.y, at.z)
	var tn := BlockRegistry.type_name(n)
	if not (tn == "rafter" or tn.ends_with("_roof")):
		return false
	var f := BlockRegistry.property(n, "facing")
	if is_corner(n):
		return f == facing or LEFT.get(f, "") == facing
	return f == facing and BlockRegistry.property(n, "pitch") == BlockRegistry.property(like, "pitch") \
			and BlockRegistry.property(n, "part") == str(down[1])


## The two straight pieces a corner piece at b joins: [block, facing] each.
static func corner_neighbours(b: Vector3i, s: int) -> Array:
	var f1 := BlockRegistry.property(s, "facing")
	var f2: String = LEFT.get(f1, "west")
	var d1: Vector3i = DIRS.get(f1, Vector3i.ZERO)
	var d2: Vector3i = DIRS.get(f2, Vector3i.ZERO)
	if BlockRegistry.property(s, "corner") == "outer":
		return [[b + d2, f1], [b + d1, f2]]
	return [[b - d2, f1], [b - d1, f2]]


## Is there a straight rafter or roof piece at b rising toward `facing`, with
## the pitch and part of `like`?
static func _slope_at(world: VoxelWorld, b: Vector3i, facing: String, like: int) -> bool:
	if not world.in_bounds_block(b.x, b.y, b.z):
		return false
	var n := world.get_block(b.x, b.y, b.z)
	var tn := BlockRegistry.type_name(n)
	if not (tn == "rafter" or tn.ends_with("_roof")) or is_corner(n):
		return false
	return BlockRegistry.property(n, "facing") == facing and BlockRegistry.property(n, "pitch") == BlockRegistry.property(like, "pitch") \
		and BlockRegistry.property(n, "part") == BlockRegistry.property(like, "part")


## Is there a corner piece at b, with the pitch and part of `like`, one of
## whose two slopes rises toward `facing`?
static func _corner_with(world: VoxelWorld, b: Vector3i, facing: String, like: int) -> bool:
	if not world.in_bounds_block(b.x, b.y, b.z):
		return false
	var n := world.get_block(b.x, b.y, b.z)
	if not is_corner(n) or BlockRegistry.property(n, "pitch") != BlockRegistry.property(like, "pitch") \
			or BlockRegistry.property(n, "part") != BlockRegistry.property(like, "part"):
		return false
	var f := BlockRegistry.property(n, "facing")
	return f == facing or LEFT.get(f, "") == facing


## The direction across a roof piece's slope.
static func _lateral(s: int) -> Vector3i:
	var f := BlockRegistry.property(s, "facing")
	return Vector3i(0, 0, 1) if f == "east" or f == "west" else Vector3i(1, 0, 0)


static func _same_slope(x: int, y: int) -> bool:
	for p in ["facing", "pitch", "part"]:
		if BlockRegistry.property(x, p) != BlockRegistry.property(y, p):
			return false
	return true


## facing, pitch and part of rafter or roof state s (plus frame, if given).
static func _geometry(s: int, frame: String) -> Dictionary:
	var g := {}
	for p in ["facing", "pitch", "part"]:
		g[p] = BlockRegistry.property(s, p)
	if frame != "":
		g["frame"] = frame
	return g


## The same roof or cap state in another covering.
static func _restyle(s: int, roof: String) -> int:
	var tn := BlockRegistry.type_name(s)
	var suffix := "_cap" if tn.ends_with("_cap") else "_roof"
	var vals := {}
	for p in ["facing", "pitch", "part", "frame", "corner", "axis", "level"]:
		var v := BlockRegistry.property(s, p)
		if v != "":
			vals[p] = v
	return BlockRegistry.state_of(roof + suffix, vals)


## Change block b's state, keeping its per-block data (its beam id and
## coverings) except the keys in `drop`.
static func _swap(a: GameAuthority, b: Vector3i, ns: int, drop: Array = []) -> bool:
	var keep := {}
	for k in [Beams.DATA_KEY, Shapes.DATA_KEY, SOD_KEY, LAYERS_KEY]:
		if drop.has(k):
			continue
		var v := a.world.get_block_data(b, k)
		if not v.is_empty():
			keep[k] = v
	if not Shapes.can_write(a.world, [[b, ns]]) or not a.world.set_block(b.x, b.y, b.z, ns):
		return false
	a.world.redraw_above_sides(b)
	for k in keep:
		a.world.set_block_data(b, k, keep[k][0], float(keep[k][1]))
	for ci in VoxelDefs.MICRO_CELLS:
		a.disturb(b * 2 + VoxelDefs.cell_coords(ci))
	return true


# --- right click (RmbTable) ----------------------------------------------


static func rmb_lay() -> RmbRow:
	return RmbRow.make("roof.lay",
		func(c: RmbClick) -> bool: return Roofs.wants(c.a, c.pid, c.item, c.target),
		func(c: RmbClick) -> Dictionary: return Roofs.lay(c.a, c.pid, c.addr, c.item, c.target)).sent_when(func(c: RmbClick) -> bool: return Roofs.is_cover_item(c.item))
