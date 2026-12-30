class_name Shapes
extends RefCounted
## Block shapes (M5 step 2, first draft): posts, bedding and later beams,
## roofs and panels. A shape is a non-cube block state from data/blocks.json,
## placed and taken down as a whole 1 m block. The item it was placed from
## (with its materials and quality) is kept in the block's per-block data, so
## it comes back unchanged.
##
## Gravity (decided by Block, roadmap question 35): placed building parts
## need support. A shape rests on a solid block top below it (any solid cell
## of the top layer), or on a shape that carries (a post). When that goes, it
## falls and lands as its item. Natural terrain never falls this way; loose
## material keeps slumping (Settling). The check runs in Settling's waves, so
## a stack of parts comes down one after another.
## The authority's request_place, request_swing and the settling waves
## forward here; these helpers change the world only through the authority.
##
## Walls and openings (M5 PR 1): a type with a 'facing' property is turned to
## face away from the player when placed (a wall panel spans across your
## view). A type with 'half' is two blocks tall (doors): both halves are
## placed, taken down and fall together, and the item is kept on the lower
## half. Opening and closing is in Doors.
## A type with 'end' is two blocks long, lying on the ground (the bed-sized
## reed mat, asked for by Kyle, 2026-12-20; every bed since Block's
## 2026-12-20 ask: leaf-litter bed, down bedroll, cloth blanket): the foot is
## the block placed, the head one block on along its facing (away from the
## player), and both are placed, taken down and fall together, the item kept
## on the foot. Breaking or burning either end takes the whole bed.
##
## Beams and rafters (M5 PR 3) are placed, taken down and fall as whole runs:
## place, take_down and settle forward them to Beams.

const DATA_KEY := "item"

## Posts a wall line runs between (they give its direction, not its side).
const POSTS := ["post", "pole_post"]


static func is_shape_item(item: String) -> bool:
	return ItemDefs.places_shape(item) >= 0


## Check a whole set of block changes before spending anything. Each chunk
## has a bounded palette; even after compaction it must hold all live states
## plus the states of the new pieces. Use the same conservative check for
## a door/bed or beam spanning several blocks or chunks.
static func can_write(world: VoxelWorld, parts: Array) -> bool:
	var by_chunk := {}
	for pt in parts:
		var b: Vector3i = pt[0]
		var state := int(pt[1])
		if not world.in_bounds_block(b.x, b.y, b.z) or state < 0 or state == VoxelDefs.SUBDIV:
			return false
		if world.get_block_raw(b.x, b.y, b.z) == state:
			return false
		var cc := Vector3i(b.x >> 4, b.y >> 4, b.z >> 4)
		var wanted: Dictionary = by_chunk.get(cc, {})
		wanted[state] = true
		by_chunk[cc] = wanted
	for cc in by_chunk:
		var ch := world.chunk_at(cc)
		var wanted: Dictionary = by_chunk[cc]
		# Fast path: all requested states fit without compacting.
		var new_states := 0
		for state in wanted:
			if not ch.palette.has(int(state)):
				new_states += 1
		if ch.palette.size() + new_states <= ChunkData.SUBDIV:
			continue
		var needed := wanted.duplicate()
		for i in ch.identity:
			needed[ch.palette[i]] = true
		for idx in ch.blocks:
			if idx != ChunkData.SUBDIV:
				needed[ch.palette[idx]] = true
		for cells in ch.micro.values():
			for idx in cells:
				needed[ch.palette[idx]] = true
		if needed.size() > ChunkData.SUBDIV:
			return false
	return true


const WRITE_REFUSAL := "That block could not be changed; your materials are unchanged."


## Place the selected shape item into the block in front of the aimed face.
static func place(a: GameAuthority, pid: int, addr: String, item: String, target: Dictionary) -> Dictionary:
	if Beams.is_run_state(ItemDefs.places_shape(item)):
		return Beams.place(a, pid, addr, item, target)
	var st = Inventory.get_slot(a.inventory(pid), addr)
	var pl := plan(a, pid, item, target, wood_of(st))
	if not pl["ok"]:
		return a._fail(pid, str(pl["why"]))
	var world := a.world
	var b: Vector3i = pl["block"]
	var s := int(pl["state"])
	var one: Dictionary = (st as Dictionary).duplicate(true)
	one["count"] = 1   # the piece keeps one of the stack, not the whole stack's count
	if not can_write(world, pl["parts"]):
		return a._fail(pid, WRITE_REFUSAL)
	for pt in pl["parts"]:
		var pb: Vector3i = pt[0]
		world.set_block(pb.x, pb.y, pb.z, int(pt[1]))
	Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	world.set_block_data(b, DATA_KEY, one, a.clock.hours)
	Doors.pair_up(world, b)   # beside a lone shut door or shutter: double doors
	if bool(pl["driven"]) and target.get("kind", "") == "water":
		Weirs.on_set(a, b)   # it wears in running water from now (Block, question 125)
	return {"ok": true, "action": "place", "block": b, "position": pl["center"], "shape": s}


## Where right-clicking shape item `item` at `target` would put it, without
## changing anything: the placing and the see-through preview both use it
## (the building review, Block, question 2100, 2026-12-22).
## Returns {ok, why, block, state, parts: [[block, state]...], center, driven};
## `block`, `state` and `parts` are filled as far as they can be even when it
## can't go, so the preview can show where it would have stood.
static func plan(a: GameAuthority, pid: int, item: String, target: Dictionary, wood := "") -> Dictionary:
	var out := {"ok": false, "why": "", "parts": [], "driven": false}
	var world := a.world
	var driven := str(GameData.item(item).get("drive_in", "")) != ""
	out["driven"] = driven
	var b: Vector3i
	if target.get("kind", "") == "water" and (driven or item == "wall_log"):
		b = bed_block(world, GameAuthority.block_of(target["micro"]))
	elif target.get("kind", "") != "voxel":
		out["why"] = "Aim at the ground or a block face." if target.get("kind", "") != "water" \
			else "%s can't stand in water." % ItemDefs.item_name(item)
		return out
	else:
		b = HalfSteps.piece_block(world, target)   # on a half-height step: above it, standing on it
	if not world.in_bounds_block(b.x, b.y, b.z):
		out["why"] = "Out of bounds."
		return out
	var center := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	var first := ItemDefs.places_shape(item)
	var look := center - (a.players[pid]["pos"] as Vector3)
	var s := state_for(first, look, str(target.get("inset", "")))
	if is_line_piece(s):
		var cont := line_from_neighbours(world, b, look)
		if not cont.is_empty():
			var inset := str(cont["inset"]) if str(cont["inset"]) != "" else str(target.get("inset", ""))
			s = state_facing(first, str(cont["facing"]), inset)
			out["continues"] = str(cont["from"])
	s = with_wood(s, wood)
	var tall := BlockRegistry.property(s, "half") == "lower"
	var long := BlockRegistry.property(s, "end") == "foot"
	var hb := b + facing_step(s)
	var parts := [[b, s]]
	if tall:
		parts.append([b + Vector3i.UP, partner_state(s)])
	if long:
		parts.append([hb, partner_state(s)])
	out["block"] = b
	out["state"] = s
	out["center"] = center
	out["parts"] = parts
	var cur := world.get_block(b.x, b.y, b.z)
	# Pieces driven in on stakes (pen hurdles) stand in water too, on the
	# bed of a stream or pond: the wattle of a fish weir (M5 leftovers).
	if cur == VoxelDefs.WATER and (driven or (item == "wall_log" and not Sea.at(world, b.x, b.z))):
		cur = VoxelDefs.AIR
	if cur == VoxelDefs.WATER:
		out["why"] = "%s can't stand in water." % ItemDefs.item_name(item)
		return out
	if cur != VoxelDefs.AIR:
		out["why"] = "%s needs a clear %s space." % [ItemDefs.item_name(item), Units.length(1.0, 0)]
		return out
	if tall:
		if not world.in_bounds_block(b.x, b.y + 1, b.z) or world.get_block(b.x, b.y + 1, b.z) != VoxelDefs.AIR:
			out["why"] = "%s needs %s of clear height." % [ItemDefs.item_name(item), Units.length(2.0, 0)]
			return out
	if long:
		if not world.in_bounds_block(hb.x, hb.y, hb.z) or world.get_block(hb.x, hb.y, hb.z) != VoxelDefs.AIR:
			out["why"] = "%s needs %s of clear ground in front of you." % [ItemDefs.item_name(item), Units.length(2.0, 0)]
			return out
		if not supported(world, hb, partner_state(s)) or HalfSteps.on_step(world, hb, partner_state(s)) != HalfSteps.on_step(world, b, s):
			out["why"] = "%s needs level ground under its whole length." % ItemDefs.item_name(item)
			return out
	if not supported(world, b, s):
		out["why"] = unsupported_why(world, b, s, item)
		return out
	var drive := str(GameData.item(item).get("drive_in", ""))
	if drive != "" and a.count_item(pid, drive) <= 0:
		out["why"] = "Its stakes are driven into the ground: carry a %s." % ItemDefs.item_name(drive).to_lower()
		return out
	if not a._in_reach(pid, center):
		out["why"] = "Too far away."
		return out
	for pt in parts:
		var pb: Vector3i = pt[0]
		for sb in world.piece_boxes(pb.x, pb.y, pb.z, int(pt[1])):
			var why := Digging.blocked_by_bodies(a, AABB(Vector3(pb) + sb.position, sb.size))
			if why != "":
				out["why"] = why
				return out
	out["ok"] = true
	return out


## The lowest water block in the column under the water block `b` (the
## one on the bed), for pieces driven into a stream bed.
static func bed_block(world: VoxelWorld, b: Vector3i) -> Vector3i:
	var out := b
	while out.y > 0 and world.get_block(out.x, out.y - 1, out.z) == VoxelDefs.WATER:
		out.y -= 1
	return out


## The state of shape type `first` (its first state) turned to face along
## `look` (from the player to the block): a panel spans across the view.
## `inset` ("middle" or "flush", for types with that property; decided by
## Block, question 82): a panel across the middle of its block, or flush
## against its far face so it lines up with a full-block wall beside it.
static func state_for(first: int, look: Vector3, inset := "") -> int:
	if BlockRegistry.property(first, "facing") == "":
		return first
	return state_facing(first, facing_of_look(look), inset)


## The facing a piece placed along `look` (from the player to the block)
## takes: away from the player, so it spans across the view.
static func facing_of_look(look: Vector3) -> String:
	if absf(look.x) > absf(look.z):
		return "east" if look.x > 0.0 else "west"
	return "south" if look.z > 0.0 else "north"


## The state of shape type `first` facing `facing`, with `inset` where the
## type has one (a door as its lower half, a long piece as its foot).
static func state_facing(first: int, facing: String, inset := "") -> int:
	var tn := BlockRegistry.type_name(first)
	if BlockRegistry.property(first, "facing") == "":
		return first
	var vals := {"facing": facing}
	if BlockRegistry.property(first, "half") != "":
		vals["half"] = "lower"
	if BlockRegistry.property(first, "end") != "":
		vals["end"] = "foot"
	if inset != "" and BlockRegistry.property(first, "inset") != "":
		vals["inset"] = inset
	var st := BlockRegistry.state_of(tn, vals)
	return st if st >= 0 else first


## The wood a stack is made of: its first part's material ("oak"), or "".
## Only wooden pieces whose block type has a `wood` property show it.
static func wood_of(st) -> String:
	if typeof(st) != TYPE_DICTIONARY:
		return ""
	var parts: Array = ((st as Dictionary).get("state", {}) as Dictionary).get("parts", [])
	if parts.is_empty() or GameData.material(str((parts[0] as Dictionary).get("material", ""))).get("category", "") != "wood":
		return ""
	return str((parts[0] as Dictionary).get("material", ""))


## State s made of `wood` (a block type with a `wood` property: the log, plank
## and stair blocks; Block, 2026-12-28: "all wood building materials should
## have color and texture to match the tree they come from"). Any other state, and "" or a wood the type has no look for,
## stays as it is.
static func with_wood(s: int, wood: String) -> int:
	if wood == "":
		return s
	return BlockRegistry.with_property(s, "wood", wood)


## A piece that stands in a wall line: it has a facing but isn't a bed or
## mat (`end`) or a roof or rafter (`pitch`). Wall panels, log and daubed
## walls, doors, shutters, hurdles and drive fences.
static func is_line_piece(s: int) -> bool:
	return BlockRegistry.property(s, "facing") != "" and BlockRegistry.property(s, "end") == "" \
		and BlockRegistry.property(s, "pitch") == "" and not is_stairs(s)


## Wooden stairs face along the way they rise, so they never join a wall line.
static func is_stairs(s: int) -> bool:
	return BlockRegistry.type_name(s) == "wooden_stairs"


## The axis a line piece in state s runs along: "x" (facing north or south)
## or "z" (facing east or west).
static func line_axis(s: int) -> String:
	var f := BlockRegistry.property(s, "facing")
	return "x" if f == "north" or f == "south" else "z"


## How a wall piece set at block b stands when it continues a wall beside it
## (Block, question 2101, 2026-12-22): it copies the facing and the middle or
## flush of the piece it continues, so a wall comes out straight and even from
## either side. First the piece under it (a wall going up a course), then a
## wall piece beside it in line (one whose line runs through b; at a corner,
## the one along the player's view), then a post beside it, which gives the
## line's direction and leaves its side to the player. {} when nothing is there
## to continue: the player's view and C decide, as before.
## Returns {facing, inset ("" to keep the player's), from ("below", "line" or
## "post")}.
static func line_from_neighbours(world: VoxelWorld, b: Vector3i, look: Vector3) -> Dictionary:
	var below := world.get_block(b.x, b.y - 1, b.z) if b.y > 0 else VoxelDefs.AIR
	if is_line_piece(below):
		return {"facing": BlockRegistry.property(below, "facing"), "inset": BlockRegistry.property(below, "inset"), "from": "below"}
	var lf := facing_of_look(look)
	var mine := "x" if lf == "north" or lf == "south" else "z"
	var lines: Array = []
	var posts: Array[String] = []
	for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var n: Vector3i = b + d
		if not world.in_bounds_block(n.x, n.y, n.z):
			continue
		var ns := world.get_block(n.x, n.y, n.z)
		var axis := "x" if d.x != 0 else "z"
		if is_line_piece(ns):
			if line_axis(ns) == axis:
				lines.append(ns)   # its line runs on through b
		elif BlockRegistry.type_name(ns) in POSTS:
			posts.append(axis)
	if not lines.is_empty():
		var pick: int = lines[0]
		for ls in lines:
			if line_axis(int(ls)) == mine:
				pick = int(ls)
				break
		return {"facing": BlockRegistry.property(pick, "facing"), "inset": BlockRegistry.property(pick, "inset"), "from": "line"}
	if not posts.is_empty():
		var axis2: String = mine if posts.has(mine) else posts[0]
		var f := lf
		if axis2 == "x" and (f == "east" or f == "west"):
			f = "south" if look.z >= 0.0 else "north"
		elif axis2 == "z" and (f == "north" or f == "south"):
			f = "east" if look.x >= 0.0 else "west"
		return {"facing": f, "inset": "", "from": "post"}
	return {}


## Other half of a two-block piece in state s (same facing and open state):
## a door's other half, or a long piece's other end.
static func partner_state(s: int) -> int:
	var h := BlockRegistry.property(s, "half")
	var vals := {}
	if h != "":
		vals["half"] = "upper" if h == "lower" else "lower"
	else:
		var en := BlockRegistry.property(s, "end")
		if en == "":
			return -1
		vals["end"] = "head" if en == "foot" else "foot"
	for p in ["facing", "open", "inset", "hinge"]:
		var v := BlockRegistry.property(s, p)
		if v != "":
			vals[p] = v
	return BlockRegistry.state_of(BlockRegistry.type_name(s), vals)


## Block of the other half of a two-block piece at b (state s), or b itself
## when s is a one-block piece or the other half is missing.
static func partner_block(world: VoxelWorld, b: Vector3i, s: int) -> Vector3i:
	var h := BlockRegistry.property(s, "half")
	var en := BlockRegistry.property(s, "end")
	var o := b
	if h != "":
		o = b + (Vector3i.UP if h == "lower" else Vector3i.DOWN)
	elif en != "":
		o = b + (facing_step(s) if en == "foot" else -facing_step(s))
	else:
		return b
	if world.in_bounds_block(o.x, o.y, o.z) and BlockRegistry.type_name(world.get_block(o.x, o.y, o.z)) == BlockRegistry.type_name(s):
		return o
	return b


## Blocks a piece in state s takes when its base (lower half, foot) is at
## b: [[block, state], ...], the base first, then a door's upper half or a
## long piece's head.
static func piece_parts(s: int, b: Vector3i) -> Array:
	var out := [[b, s]]
	if BlockRegistry.property(s, "half") == "lower":
		out.append([b + Vector3i.UP, partner_state(s)])
	elif BlockRegistry.property(s, "end") == "foot":
		out.append([b + facing_step(s), partner_state(s)])
	return out


## World generation lays a placed piece of `item` with its base at b, turned
## to face along `look` (camps' lean-tos and beds; not a player edit): every
## block it takes (a bed's head too) is written, the item kept on the base,
## and the chunks are left unmodified. Blocks are written only where the
## world is air, in chunk columns in `cols` (Vector2i, empty = all) or already
## filled, never in a column not filled yet: reading one would fill it on this
## thread while the fill workers may be filling it too. A piece across two
## columns is finished by whichever column's stamp comes second. The other
## half is written only when the base is there (just written, or kept from
## before), so no lone head is left. Returns the blocks written.
static func stamp_generated(w: VoxelWorld, b: Vector3i, item: String, look: Vector3, cols: Array = []) -> Array:
	var out: Array = []
	var parts := piece_parts(state_for(ItemDefs.places_shape(item), look), b)
	for k in parts.size():
		var pb: Vector3i = parts[k][0]
		var col := Vector2i(pb.x >> 4, pb.z >> 4)
		if not cols.is_empty() and not cols.has(col) and not w.filled.has(col):
			continue
		if k > 0 and not cols.is_empty() and not cols.has(Vector2i(b.x >> 4, b.z >> 4)) and not w.filled.has(Vector2i(b.x >> 4, b.z >> 4)):
			continue
		if not w.in_bounds_block(pb.x, pb.y, pb.z) or w.get_block(pb.x, pb.y, pb.z) != VoxelDefs.AIR:
			continue
		if k > 0 and w.get_block(b.x, b.y, b.z) != int(parts[0][1]):
			continue
		# Generator output, not a player edit: each chunk keeps the modified
		# flag it had (a filled column outside `cols` may hold a player's edits).
		var ch := w.chunk_at(Vector3i(pb.x >> 4, pb.y >> 4, pb.z >> 4))
		var was := ch.modified
		# The campers levelled the ground: a half-height block under a piece
		# (quarter-block terrain) is filled up to its whole block.
		if w.is_half_block(pb.x, pb.y - 1, pb.z):
			var below := w.chunk_at(Vector3i(pb.x >> 4, (pb.y - 1) >> 4, pb.z >> 4))
			var below_was := below.modified
			w.set_block(pb.x, pb.y - 1, pb.z, w.ground_block(pb.x, pb.y - 1, pb.z))
			below.modified = below_was
		w.set_block(pb.x, pb.y, pb.z, int(parts[k][1]))
		if k == 0:
			w.set_block_data(pb, DATA_KEY, Quality.make_stack(item, 1), 0.0)
		ch.modified = was
		out.append(pb)
	return out


## Lower (item-keeping) block of the piece at b: a door's lower half, a
## long piece's foot.
static func base_block(world: VoxelWorld, b: Vector3i, s: int) -> Vector3i:
	if BlockRegistry.property(s, "half") == "upper" or BlockRegistry.property(s, "end") == "head":
		return partner_block(world, b, s)
	return b


## One block along the facing of state s (north is -z, east +x), or zero
## for a state with no facing.
static func facing_step(s: int) -> Vector3i:
	match BlockRegistry.property(s, "facing"):
		"north":
			return Vector3i(0, 0, -1)
		"south":
			return Vector3i(0, 0, 1)
		"east":
			return Vector3i(1, 0, 0)
		"west":
			return Vector3i(-1, 0, 0)
	return Vector3i.ZERO


## A swing at a shape takes it down whole, by hand or with any tool, and
## gives its item back (or leaves it on the ground when there's no room).
static func take_down(a: GameAuthority, pid: int, mc: Vector3i) -> Dictionary:
	var world := a.world
	var b := GameAuthority.block_of(mc)
	var s := world.get_block(b.x, b.y, b.z)
	if not VoxelDefs.is_shape(s):
		return a._fail(pid, "")
	if Roofs.is_roof_state(s):
		return Roofs.take_down(a, pid, mc)
	if Beams.is_run_state(s):
		return Beams.take_down(a, pid, mc)
	var center := Vector3(b) + Vector3(0.5, 0.5, 0.5)
	if not a._in_reach(pid, center):
		return a._fail(pid, "Too far away.")
	if not a._rate_ok(pid, 0.5):
		return {"ok": false, "reason": "rate"}
	b = base_block(world, b, s)
	s = world.get_block(b.x, b.y, b.z)
	var st := _stack_of(world, b, s)
	_remove(a, b)
	var res := {"ok": true, "action": "take_down", "block": b, "material": s, "item": st["item"], "completed": true}
	if a.give_stack(pid, st) == 0:
		res["item_entity"] = _drop(a, b, st)
	return res


## Why a block `s` of `item` cannot be set at b with nothing to hold it.
static func unsupported_why(world: VoxelWorld, b: Vector3i, s: int, item: String) -> String:
	var name := ItemDefs.item_name(item)
	if world.get_block(b.x, b.y - 1, b.z) == VoxelDefs.AIR:
		# Nothing below at all: a gap in a wall top or a roof. Say what spans it.
		var reach := hang_reach(s)
		if reach > 0:
			return "%s reaches only %s past a wall or post. To roof a wider gap, lay a hewn beam across it first." % [name, Units.length(float(reach), 0)]
		return "%s needs a wall, a post or solid ground under it. To roof a gap, lay a hewn beam across it first." % name
	return "%s needs solid ground or a post under it." % name


## Does the block at b have something under it that holds a shape up? `s`
## is the piece's state (default: what is at b now): a piece that stands on
## a half-height step is held up by the step (HalfSteps). `heavy`: the piece is
## a hewn beam, which a pole upright is too slight to carry (question 1143).
static func supported(world: VoxelWorld, b: Vector3i, s := -1, heavy := false) -> bool:
	if b.y <= 0:
		return true
	if s < 0:
		s = world.get_block(b.x, b.y, b.z)
	if stands_on(world, b, s, heavy):
		return true
	return hangs_from_side(world, b, s)


## Does the piece in block b stand on solid ground, a wall or a post directly
## under it (a stalactite hangs from the solid above instead)?
static func stands_on(world: VoxelWorld, b: Vector3i, s: int, heavy := false) -> bool:
	if VoxelDefs.hangs(s):
		return VoxelDefs.solid(world.get_block(b.x, b.y + 1, b.z))   # a stalactite (caves)
	var below := world.get_block(b.x, b.y - 1, b.z)
	if below == VoxelDefs.SUBDIV:
		var cells := world.get_cells(b.x, b.y - 1, b.z)
		for ci in range(4, 8):
			if VoxelDefs.solid(cells[ci]):
				return true
		return world.step_drop(b.x, b.y, b.z, s) > 0.0
	if heavy and VoxelDefs.light_only(below):
		return false
	return VoxelDefs.solid(below) or VoxelDefs.carries(below)


## How many blocks a crafted wall, roof or floor block reaches out over a gap
## from a block that stands (data/survival.json "building"); 0 for the rest.
static func hang_reach(s: int) -> int:
	var table: Dictionary = GameData.survival_cfg("building").get("hang_reach", {})
	return int(table.get(BlockRegistry.type_name(s), 0))


## Is the piece in block b held from the side (Block, 2026-12-28)? Along a row
## of blocks at its own height, a block that itself stands on something is
## within `hang_reach` blocks and nothing but blocks lies between: a lid, a
## lintel over a doorway, a short overhang. The row ends at the first air.
static func hangs_from_side(world: VoxelWorld, b: Vector3i, s: int) -> bool:
	var reach := hang_reach(s)
	if reach <= 0:
		return false
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		for k in range(1, reach + 1):
			var n: Vector3i = b + d * k
			var ns := world.get_block(n.x, n.y, n.z)
			if ns == VoxelDefs.AIR or not (VoxelDefs.solid(ns) or VoxelDefs.carries(ns)):
				break
			if stands_on(world, n, ns):
				return true
	return false


## Settling wave hook: cell c changed or was disturbed. If it is part of a
## shape that lost its support, the shape falls. Returns true when it fell.
static func settle(a: GameAuthority, c: Vector3i) -> bool:
	var world := a.world
	var b := GameAuthority.block_of(c)
	var s := world.get_block(b.x, b.y, b.z)
	if VoxelDefs.is_shape(s) and Beams.is_run_state(s):
		return Beams.settle(a, b)
	if VoxelDefs.is_shape(s) and Roofs.is_roof_state(s):
		return Roofs.settle(a, b)
	if not VoxelDefs.is_shape(s) or supported(world, b):
		return false
	b = base_block(world, b, s)
	s = world.get_block(b.x, b.y, b.z)
	var st := _stack_of(world, b, s)
	_remove(a, b)
	_drop(a, b, st)
	return true


## Degrees of comfort a bedding piece gives a sleeper beyond sparing the
## bare-ground penalty (item "bedding_c": a woven mat, M4.1 leftovers).
static func bedding_c(a: GameAuthority, pos: Vector3) -> float:
	if not on_bedding(a, pos):
		return 0.0
	var b := HalfSteps.piece_at_feet(a.world, pos)
	return float(GameData.item(VoxelDefs.drops(a.world.get_block(b.x, b.y, b.z))).get("bedding_c", 0.0))


## How much faster rest comes back asleep on the bedding at pos (item
## "bed_rest", Kyle, 2026-12-20): 1 on the bare ground or leaf litter.
static func bed_rest(a: GameAuthority, pos: Vector3) -> float:
	if not on_bedding(a, pos):
		return 1.0
	var b := HalfSteps.piece_at_feet(a.world, pos)
	return float(GameData.item(VoxelDefs.drops(a.world.get_block(b.x, b.y, b.z))).get("bed_rest", 1.0))


## Is player pid lying on bedding? (Sleeping on it needs no extra warmth.)
static func on_bedding(a: GameAuthority, pos: Vector3) -> bool:
	var b := HalfSteps.piece_at_feet(a.world, pos)   # a bed lying on a half-height step
	return is_bedding(a.world.get_block(b.x, b.y, b.z))


## Is state s a bedding piece (leaf litter, a reed mat, a bedroll)?
static func is_bedding(s: int) -> bool:
	return VoxelDefs.is_shape(s) and bool(GameData.item(VoxelDefs.drops(s)).get("bedding", false))


## Where a sleeper lies on the bedding piece at block b: the middle of the
## whole piece (both ends of a bed), on its top. The height is the foot's,
## so a pillow at the head doesn't lift you, whichever end you used.
static func lie_point(world: VoxelWorld, b: Vector3i) -> Vector3:
	var s := world.get_block(b.x, b.y, b.z)
	var o := partner_block(world, b, s)
	var f := base_block(world, b, s)
	var boxes := world.piece_boxes(f.x, f.y, f.z, world.get_block(f.x, f.y, f.z))   # lower when it lies on a half-height step
	var top := -1.0 if not boxes.is_empty() else 0.0
	for sb in boxes:
		top = maxf(top, sb.end.y)
	return (Vector3(b) + Vector3(o)) * 0.5 + Vector3(0.5, top, 0.5)


## The stack a placed piece gives back: always one. Until 2026-12-22 a piece
## placed from a stack kept the whole stack's count (it set a stray "n"), so
## taking it down gave back as many as were in the stack (Block's co-op
## playtest, 2026-12-22: "panels duplicated"; solo too). Pieces in older
## saves still hold that count and are read as one.
static func _stack_of(world: VoxelWorld, b: Vector3i, s: int) -> Dictionary:
	var d := world.get_block_data(b, DATA_KEY)
	if not d.is_empty() and typeof(d[0]) == TYPE_DICTIONARY:
		var st := (d[0] as Dictionary).duplicate(true)
		st["count"] = 1
		st.erase("n")
		return st
	return Quality.make_stack(VoxelDefs.drops(s), 1)


static func _remove(a: GameAuthority, b: Vector3i) -> void:
	var o := partner_block(a.world, b, a.world.get_block(b.x, b.y, b.z))
	if o != b:
		_remove_one(a, o)
	_remove_one(a, b)


static func _remove_one(a: GameAuthority, b: Vector3i) -> void:
	a.world.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	a.world.redraw_above_sides(b)   # a roof piece beside a ridge beam
	# What stood on it is checked next wave (and items resting on it settle).
	for ci in VoxelDefs.MICRO_CELLS:
		a.disturb(b * 2 + VoxelDefs.cell_coords(ci))
	Settling.items(a, Vector3(b) + Vector3(0.5, 0.5, 0.5))


static func _drop(a: GameAuthority, b: Vector3i, st: Dictionary) -> int:
	var at := Vector3(b) + Vector3(0.5, 0.0, 0.5)
	at.y = a.world.ground_height_at(at.x, at.z, at.y + 0.5)
	return a._spawn_item(st, at)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_place() -> RmbRow:
	return RmbRow.make("shape.place",
		func(c: RmbClick) -> bool: return Shapes.is_shape_item(c.item),
		func(c: RmbClick) -> Dictionary: return Shapes.place(c.a, c.pid, c.addr, c.item, c.target))
