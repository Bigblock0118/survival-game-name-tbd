class_name WaterFlow
extends RefCounted
## Water flows into holes (asked for by Block, first draft). An empty block
## beside water, or under it, fills with water a short game time later; the
## new water can then fill the next block, so a trench dug from the river
## floods along its length and a pit beside a pond fills up. Water never
## rises: it spreads sideways at its own level and falls into gaps below,
## and off an edge into dug ground a step or more down (`_pours`).
## Only ground the player opened up can fill (at or below the generator's
## surface), or a block the river or pond's own water stood in (at or below
## its water surface: a dam pulled out of the stream), so water never climbs
## over a natural bank or spills down the small falls between river reaches.
## Every river and pond still has an endless supply: nothing drains.
## Water flows cell by cell too (asked for by Block, 2026-12-19): the open
## cells of a partly dug block, or the open upper half of a half block,
## fill where water stands beside them at the same height or above them, so
## water reaches into half blocks and dug steps instead of stopping at them.
## State: `GameAuthority.flow` (block -> game hour it fills), saved.
## Numbers: data/survival.json "water" (fill_minutes, max_fills_per_step).

const SIDES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
## Time a frame spends looking at edited blocks (`note_edits`). A beaver
## pond filling (a hundred blocks of water at once) took 10 to 18 ms in one
## frame on the cloud machine; the rest waits, in order, for the next frame
## (the spike pass, asked for by Block, 2026-12-23).
const EDIT_BUDGET_US := 1500
## Edits looked at between clock checks.
const EDIT_SLICE := 16
## Edited blocks still to look at: [[edits, game hour they fill, next
## index], ...] in authority meta, saved with the world (`pending_to_save`)
## with the edits the world logged since the last step, so a dam closed or a
## trench dug just before a save still fills and pools after the load.
const PENDING_META := "flow_pending_edits"
const BUDGET_META := "flow_edit_budget_us"


## The edits still to look at, as the save keeps them: [{"due": game hour,
## "blocks": PackedInt32Array of x, y, z}, ...], the world's edit log since
## the last step last (filling `fill_minutes` from now). Reads only: saving
## changes nothing.
static func pending_to_save(a: GameAuthority) -> Array:
	var out: Array = []
	var q: Array = a.get_meta(PENDING_META) if a.has_meta(PENDING_META) else []
	for batch in q:
		var list: Array = batch[0]
		out.append(_batch(list.slice(int(batch[2])), float(batch[1])))
	if not a.world.edit_log.is_empty():
		out.append(_batch(a.world.edit_log, a.clock.hours + float(GameData.survival_cfg("water")["fill_minutes"]) / 60.0))
	return out


static func _batch(list: Array, due: float) -> Dictionary:
	var xyz := PackedInt32Array()
	xyz.resize(list.size() * 3)
	for i in list.size():
		var v: Vector3i = list[i]
		xyz[i * 3] = v.x
		xyz[i * 3 + 1] = v.y
		xyz[i * 3 + 2] = v.z
	return {"due": due, "blocks": xyz}


## On a load: the saved edits still to look at take the place of the ones
## the world left behind had (F9), which belong to that world. Read only as
## a game hour and whole block numbers.
static func pending_from_save(a: GameAuthority, data: Variant) -> void:
	if a.has_meta(PENDING_META):
		a.remove_meta(PENDING_META)
	if typeof(data) != TYPE_ARRAY:
		return
	var q: Array = []
	for b in data:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var due = (b as Dictionary).get("due")
		var xyz = (b as Dictionary).get("blocks")
		if not (typeof(due) in [TYPE_FLOAT, TYPE_INT]) or not is_finite(float(due)) or typeof(xyz) != TYPE_PACKED_INT32_ARRAY:
			continue
		var list: Array[Vector3i] = []
		var p: PackedInt32Array = xyz
		for i in p.size() / 3:
			list.append(Vector3i(p[i * 3], p[i * 3 + 1], p[i * 3 + 2]))
		if not list.is_empty():
			q.append([list, float(due), 0])
	if not q.is_empty():
		a.set_meta(PENDING_META, q)


## Set the authority's budget for `note_edits` (below 0: every edit at once,
## as the smoke test's shared world wants).
static func set_budget_us(a: GameAuthority, us: int) -> void:
	a.set_meta(BUDGET_META, us)


## True when water would flow into block `b`: some of it is open (a whole
## empty block, a dug block's open cells, a half block's upper half), it was
## ground at generation, and water stands beside or above the open part.
static func feeds(world: VoxelWorld, b: Vector3i) -> bool:
	return wet_cells(world, b) != 0


## The cells of block `b` water would flow into, as a mask (bit = cell index
## x + z * 2 + y * 4): open cells with water beside them at the same height
## or over them, spreading through the block's other open cells the same
## way (never upward). 0 when water can't reach it.
static func wet_cells(world: VoxelWorld, b: Vector3i) -> int:
	# The generator's data first: it answers most blocks without reading (and
	# so filling) their chunk column.
	if not world.in_map_xz(b.x, b.z):
		return 0
	if not world.has_column_data():
		return 0
	# Ground the player opened up, or where the stream or pond's own water
	# stood (its surface, a dam pool's over it): a beaver dam pulled apart
	# lets the stream back through its gap (Block, 2026-12-23: it stood as a
	# wall of water either side).
	if b.y > world.gen_height(b.x, b.z) and b.y > world.water_surface(b.x, b.z):
		return 0
	var m := world.get_block(b.x, b.y, b.z)
	if m != VoxelDefs.AIR and m != VoxelDefs.SUBDIV:
		return 0
	var open := 0
	if m == VoxelDefs.AIR:
		open = 0xFF
	else:
		for ci in 8:
			if world.get_micro(b.x * 2 + (ci & 1), b.y * 2 + (ci >> 2), b.z * 2 + ((ci >> 1) & 1)) == VoxelDefs.AIR:
				open |= 1 << ci
	if open == 0:
		return 0
	# A bank's half-height top left as the world made it stays dry beside the
	# stream it always stood by (`_natural_only`).
	if m == VoxelDefs.SUBDIV and _natural_only(world, b):
		return 0
	var wet := 0
	var grew := true
	while grew:
		grew = false
		for ci in 8:
			var bit := 1 << ci
			if (open & bit) == 0 or (wet & bit) != 0:
				continue
			var cx := ci & 1
			var cz := (ci >> 1) & 1
			var cy := ci >> 2
			var mx := b.x * 2 + cx
			var my := b.y * 2 + cy
			var mz := b.z * 2 + cz
			# Water over it: in this block's upper cell, or the block above.
			var fed := (cy == 0 and (wet & (1 << (ci + 4))) != 0) or world.get_micro(mx, my + 1, mz) == VoxelDefs.WATER
			if not fed:
				# Beside it at the same height: this block's other cell, or
				# the touching cell of the next block.
				fed = (wet & (1 << (ci ^ 1))) != 0 or (wet & (1 << (ci ^ 2))) != 0
				if not fed:
					var ox := mx + (1 if cx == 1 else -1)
					var oz := mz + (1 if cz == 1 else -1)
					fed = world.get_micro(ox, my, mz) == VoxelDefs.WATER or world.get_micro(mx, my, oz) == VoxelDefs.WATER
					if not fed and cy == 1:
						fed = _pours(world, mx, my + 1, mz, ox, oz)
			if fed:
				wet |= bit
				grew = true
	return wet


## Block `b` is a half-height bank top as the world made it, and the only
## water beside it is the world's own (the higher reach of a stream at its
## step down to the next). Looking at such a block after a pond drained let
## that reach run into it, where it stood as a slab hanging over the lower
## reach.
static func _natural_only(world: VoxelWorld, b: Vector3i) -> bool:
	if not _half_as_made(world, b):
		return false
	if _wet(world, b + Vector3i(0, 1, 0)):
		return false
	for d in SIDES:
		var q := b + d
		if _wet(world, q) and q.y > world.base_water_surface(q.x, q.z):
			return false
	return true


## Block `b` is a half-height top the world made and nobody has dug into:
## its lower cells are still ground.
static func _half_as_made(world: VoxelWorld, b: Vector3i) -> bool:
	if world.gen == null or not world.gen.gen_is_half(b.x, b.y, b.z) or world.get_block(b.x, b.y, b.z) != VoxelDefs.SUBDIV:
		return false
	for ci in 4:
		var m := world.get_micro(b.x * 2 + (ci & 1), b.y * 2, b.z * 2 + (ci >> 1))
		if m == VoxelDefs.AIR or m == VoxelDefs.WATER:
			return false
	return true


## Most blocks water falls off a step into dug ground (`_pours`): further, a
## trench's lower end stays dry.
const POUR_MAX := 4


## Water beside the open air over cell (mx, my - 1, mz) runs off its edge
## and down into that cell: a trench dug down a slope fills step by step
## (Block's playtest, 2026-12-26). It used to stop, standing as a wall, where
## the ground fell below the stream's level. Only dug ground takes it
## (`wet_cells`), so nothing runs over a natural bank.
static func _pours(world: VoxelWorld, mx: int, my: int, mz: int, ox: int, oz: int) -> bool:
	for y in range(my, my + POUR_MAX * 2):
		if world.get_micro(mx, y, mz) != VoxelDefs.AIR:
			return false
		if world.get_micro(ox, y, mz) == VoxelDefs.WATER or world.get_micro(mx, y, oz) == VoxelDefs.WATER:
			return true
	return false


## Look at every block edited since the last step (and its neighbours) and
## queue the ones water will flow into, until `budget_us` has gone (below 0:
## all of them; left out, the authority's budget, else EDIT_BUDGET_US). The
## rest wait in order for the next call, keeping the game hour they fill at.
static func note_edits(a: GameAuthority, budget_us: int = -2) -> void:
	if budget_us == -2:
		budget_us = int(a.get_meta(BUDGET_META)) if a.has_meta(BUDGET_META) else EDIT_BUDGET_US
	var q: Array = a.get_meta(PENDING_META) if a.has_meta(PENDING_META) else []
	var edits := a.world.take_edits()
	if not edits.is_empty():
		q.append([edits, a.clock.hours + float(GameData.survival_cfg("water")["fill_minutes"]) / 60.0, 0])
	if q.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	while not q.is_empty():
		var batch: Array = q[0]
		var list: Array = batch[0]
		var due := float(batch[1])
		var i := int(batch[2])
		var j := list.size() if budget_us < 0 else mini(list.size(), i + EDIT_SLICE)
		var part := list.slice(i, j)
		Dams.note(a, part)   # dams across running water (Block chose real pools)
		WaterRaces.note(a, part)   # dug channels that run (Block, question 116203)
		for b in part:
			_consider(a, b, due)
			_consider(a, b + Vector3i(0, -1, 0), due)
			for d in SIDES:
				_consider(a, b + d, due)
				# Dug ground a step or more down beside it (`_pours`).
				var g := a.world.gen_height(b.x + d.x, b.z + d.z)
				if g < b.y and g >= b.y - POUR_MAX:
					_consider(a, Vector3i(b.x + d.x, g, b.z + d.z), due)
		if j >= list.size():
			q.remove_at(0)
		else:
			batch[2] = j
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	if q.is_empty():
		a.remove_meta(PENDING_META)
	else:
		a.set_meta(PENDING_META, q)


## A block whose look would read a chunk column not filled yet is queued
## without looking: `fill` looks when its time comes (and finds nothing to
## fill where water can't reach), once `step` has had the column filled on
## the worker threads. Reading it here filled it on this thread, and a
## beaver dam laid in new land far ahead (generator output in a column just
## filled, logged as an edit) held a frame for a third of a second on CI's
## slow two-thread machine.
static func _consider(a: GameAuthority, b: Vector3i, due: float) -> void:
	if a.flow.has(b):
		return
	if not unfilled_near(a.world, b).is_empty() or feeds(a.world, b):
		a.flow[b] = due


## The chunk columns `wet_cells` would read for block `b` (its own and the
## four beside it) that aren't filled yet; empty when the generator's data
## already answers (outside the map, above the generated ground).
static func unfilled_near(world: VoxelWorld, b: Vector3i) -> Array:
	var out: Array = []
	if not world.in_map_xz(b.x, b.z) or not world.has_column_data():
		return out
	if b.y > world.gen_height(b.x, b.z) and b.y > world.water_surface(b.x, b.z):
		return out
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cc := Vector2i((b.x + d.x) >> 4, (b.z + d.y) >> 4)
		if not out.has(cc) and world.in_map_column(cc.x, cc.y) and not world.filled.has(cc):
			out.append(cc)
	return out


## Fill the blocks whose time has come (a few per frame at most). A block
## beside a chunk column not filled yet waits: the column is filled on the
## worker threads (once its region is made) and the block fills on a later
## frame, as it would have, instead of the column being filled on this one.
static func step(a: GameAuthority) -> void:
	note_edits(a)
	WaterRaces.step(a)
	if a.flow.is_empty():
		return
	var now := a.clock.hours
	var cap := int(GameData.survival_cfg("water")["max_fills_per_step"])
	var n := 0
	var start: Array = []
	for b in a.flow.keys():
		if float(a.flow[b]) > now:
			continue
		var need := unfilled_near(a.world, b)
		if not need.is_empty():
			for cc in need:
				if not start.has(cc) and a.world.region_ready(cc):
					start.append(cc)
			continue
		a.flow.erase(b)
		if fill(a.world, b):
			n += 1
			if n >= cap:
				break
	# Only with no fill in flight: making a chunk while fill workers run waits
	# for them (`VoxelWorld._chunk_raw`), as Trails.seed_some does.
	if not start.is_empty() and a.world.prefill_poll():
		a.world.prefill_start(start)


## Let water into block `b` now: a whole empty block becomes water, a
## partly open one gets water in the cells it reaches. True when any filled.
static func fill(world: VoxelWorld, b: Vector3i) -> bool:
	var wet := wet_cells(world, b)
	if wet == 0:
		return false
	if wet == 0xFF and world.get_block(b.x, b.y, b.z) == VoxelDefs.AIR:
		return world.set_block(b.x, b.y, b.z, VoxelDefs.WATER)
	var changed := false
	for ci in 8:
		if (wet & (1 << ci)) != 0:
			changed = world.set_micro(b.x * 2 + (ci & 1), b.y * 2 + (ci >> 2), b.z * 2 + ((ci >> 1) & 1), VoxelDefs.WATER) or changed
	return changed


## Most blocks one patch of water `drain_stranded` follows before it leaves
## the patch be (a patch this big is a pond the player dug, not a slab).
const STRANDED_MAX_BLOCKS := 512


## Take away water left standing with nothing to feed it, in the chunks
## `chunk_coords` (Vector3i) of a loaded save: a patch of water cells (and
## whole blocks joined to them) that touches no water the world made (the
## river, a pond, a cave pool, a standing dam pool) and stands on the bank
## of a stream or pond above its water.
## A drained dam pool used to leave such slabs in the half blocks along both
## banks (Block's report, 2026-12-23; `Dams._drain_fed` now takes them as
## it drains); this clears those in worlds played before. A patch reaching
## a chunk column not filled, or past STRANDED_MAX_BLOCKS, is left as it is.
## A patch reaching a column in `fed` (Vector2i -> true: where water
## lifters pour, Norias.spout_cols) is kept: it has something feeding it.
## Returns the number of blocks changed.
static func drain_stranded(world: VoxelWorld, chunk_coords: Array, fed: Dictionary = {}) -> int:
	if not world.has_column_data():
		return 0
	var done := {}
	# Blocks of patches kept: a later patch that reaches one joins it and is
	# kept too. A kept patch stops looking once it finds fed water, so blocks
	# it had queued are in `done` without being followed; without this a
	# bank half block beside one of them was cut off from the pond and
	# drained (a new beaver pond's edge, at every load).
	var kept := {}
	var changed := 0
	for cc in chunk_coords:
		var cv: Vector3i = cc
		if not world.filled.has(Vector2i(cv.x, cv.z)):
			continue
		var c := world.chunk_at(cv)
		if c == null:
			continue
		for bi in c.micro.keys():
			var i := int(bi)
			var b := Vector3i(cv.x * 16 + (i & 15), cv.y * 16 + (i >> 8), cv.z * 16 + ((i >> 4) & 15))
			if done.has(b) or not _wet(world, b):
				continue
			var patch: Array[Vector3i] = [b]
			done[b] = true
			var keep := false
			var banked := false   # stands beside lower water: on a stream or pond's bank
			var k := 0
			while k < patch.size():
				var p: Vector3i = patch[k]
				k += 1
				if _natural(world, p) or patch.size() > STRANDED_MAX_BLOCKS or fed.has(Vector2i(p.x, p.z)):
					keep = true
					break
				for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
					var q := p + d
					if d.y == 0 and not banked:
						var qs := world.water_surface(q.x, q.z)
						banked = qs >= 0 and qs < p.y
					if kept.has(q):
						keep = true
						break
					if done.has(q) or not world.in_map_xz(q.x, q.z):
						continue
					if not world.filled.has(Vector2i(q.x >> 4, q.z >> 4)):
						keep = true
						break
					if _wet(world, q):
						done[q] = true
						patch.append(q)
				if keep:
					break
				# Water running down to it off a trench's higher step (`_pours`).
				for q: Vector3i in _poured_from(world, p):
					if kept.has(q) or not world.filled.has(Vector2i(q.x >> 4, q.z >> 4)):
						keep = true
						break
					if not done.has(q):
						done[q] = true
						patch.append(q)
				if keep:
					break
			if keep:
				for p in patch:
					kept[p] = true
				continue
			if not banked:
				continue   # a pond the player dug and closed off keeps its water
			for p in patch:
				if world.get_block(p.x, p.y, p.z) == VoxelDefs.WATER:
					world.set_block(p.x, p.y, p.z, VoxelDefs.AIR)
				else:
					for ci in 8:
						var mx := p.x * 2 + (ci & 1)
						var my := p.y * 2 + (ci >> 2)
						var mz := p.z * 2 + ((ci >> 1) & 1)
						if world.get_micro(mx, my, mz) == VoxelDefs.WATER:
							world.set_micro(mx, my, mz, VoxelDefs.AIR)
				changed += 1
	return changed


## The water blocks beside the open air over dug block `b`, which run down
## into it (`_pours`). None for a bank's own half-height top: water left
## there by a drained pond is what `drain_stranded` clears.
static func _poured_from(world: VoxelWorld, b: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if _half_as_made(world, b):
		return out
	for up in range(1, POUR_MAX + 1):
		if world.get_block(b.x, b.y + up, b.z) != VoxelDefs.AIR:
			break
		for d in SIDES:
			var q := b + d + Vector3i(0, up, 0)
			if world.in_map_xz(q.x, q.z) and _wet(world, q):
				out.append(q)
	return out


## Block `b` holds water: a water block, or a part block with a water cell.
static func _wet(world: VoxelWorld, b: Vector3i) -> bool:
	var m := world.get_block(b.x, b.y, b.z)
	if m == VoxelDefs.WATER:
		return true
	if m != VoxelDefs.SUBDIV:
		return false
	for ci in 8:
		if world.get_micro(b.x * 2 + (ci & 1), b.y * 2 + (ci >> 2), b.z * 2 + ((ci >> 1) & 1)) == VoxelDefs.WATER:
			return true
	return false


## Water the world keeps fed at block `b`: at or under its column's water
## surface (the river, a pond, a standing dam pool), or the generator's own
## water there (a cave pool, the wet half of a bank's shallow ring).
static func _natural(world: VoxelWorld, b: Vector3i) -> bool:
	if b.y <= world.water_surface(b.x, b.z):
		return true
	var gen := world.gen
	if gen == null:
		return true
	return gen.gen_block(b.x, b.y, b.z) == VoxelDefs.WATER or gen.gen_is_wet_half(b.x, b.y, b.z)


static func to_save(flow: Dictionary) -> Dictionary:
	return flow.duplicate()


static func from_save(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	return (d as Dictionary).duplicate()
