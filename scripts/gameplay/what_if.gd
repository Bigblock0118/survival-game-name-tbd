class_name WhatIf
extends RefCounted
## "What would fall if this came down?" (the building review, round 2, option
## A; Block, 2026-12-27): a read-only prediction of the settling wave that
## follows taking a post, wall, beam or rafter down.
## It never touches the real world: the cells taken away are kept in an
## overlay (WhatIfWorld) that reads through to the real world, so the same
## support rules the game settles by (Shapes.supported, Beams.bears,
## Roofs.held) run on it unchanged.
## The tally is {item id: count} of what would come down besides the piece
## itself. It is capped, and "capped" is true when the cap stopped the search.
## Not predicted: the creak-and-fall of a mined earth roof (Mining), which
## has its own warning, and loose ground slumping.

const MAX_WAVES := 12
const MAX_CELLS := 600
static var _memo := {}
static var _memo_edit := -1
const SIDES := [Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]


## The result of taking the piece at block b down: {"tally": {}, "pieces": n,
## "capped": bool}. `tally` leaves out what the swing itself gives back.
static func fall_if_removed(a: GameAuthority, b: Vector3i) -> Dictionary:
	var out := {"tally": {}, "pieces": 0, "capped": false}
	var base := a.world
	var s := base.get_block(b.x, b.y, b.z)
	if s == VoxelDefs.AIR or s == VoxelDefs.SUBDIV:
		return out
	var ov := WhatIfWorld.new(base)
	var queue := {}
	# What the swing itself removes: a whole run, or a piece with its partner.
	var first: Array[Vector3i] = []
	var id := Beams.id_at(base, b) if VoxelDefs.is_shape(s) and Beams.is_run_state(s) else -1
	if id >= 0 and a.beams.has(id):
		for bb in a.beams[id]["blocks"]:
			first.append(bb)
	else:
		first.append(b)
		if VoxelDefs.is_shape(s):
			var o := Shapes.partner_block(base, b, s)
			if o != b:
				first.append(o)
	for f in first:
		ov.gone[f] = true
	for f in first:
		_disturb(queue, f)
	var seen := 0
	for _wave in MAX_WAVES:
		if queue.is_empty():
			break
		var batch: Array = queue.keys()
		queue = {}
		for c in batch:
			seen += 1
			if seen > MAX_CELLS:
				out["capped"] = true
				return out
			var fell := _settle(a, ov, c, out)
			for f in fell:
				_disturb(queue, f)
	if not queue.is_empty():
		out["capped"] = true
	return out


## The cells the real wave would look at after block p changed.
static func _disturb(queue: Dictionary, p: Vector3i) -> void:
	queue[p + Vector3i.UP] = true
	for h in SIDES:
		queue[p + h] = true
		queue[p + Vector3i.UP + h] = true
		queue[p + Vector3i.DOWN + h] = true


## One cell's turn, as Shapes.settle takes it: returns the blocks that fell.
static func _settle(a: GameAuthority, ov: WhatIfWorld, b: Vector3i, out: Dictionary) -> Array[Vector3i]:
	var none: Array[Vector3i] = []
	if ov.gone.has(b) or not ov.in_bounds_block(b.x, b.y, b.z):
		return none
	var s := ov.get_block(b.x, b.y, b.z)
	if not VoxelDefs.is_shape(s):
		return none
	if Beams.is_run_state(s):
		var id := Beams.id_at(ov, b)
		if id >= 0 and a.beams.has(id):
			var rec: Dictionary = a.beams[id]
			if Beams.bears(ov, rec):
				return none
			var gone: Array[Vector3i] = []
			for stack in rec["stacks"]:
				_add(out, stack)
			for bb in rec["blocks"]:
				var v: Vector3i = bb
				if ov.gone.has(v):
					continue
				if Beams.is_run_state(ov.get_block(v.x, v.y, v.z)) and Beams.id_at(ov, v) == id:
					for st in Roofs.coverings_at(ov, v):
						_add(out, st)
					ov.gone[v] = true
					gone.append(v)
			return gone
		if Shapes.supported(ov, b) or Beams._lone_held(ov, b):
			return none
		for st in Beams.lone_stacks(ov, b):
			_add(out, st)
		ov.gone[b] = true
		return [b] as Array[Vector3i]
	if Roofs.is_roof_state(s):
		if Roofs.held(ov, b, s, Vector3i(-1, -1, -1)):
			return none
		for st in Roofs.coverings_at(ov, b):
			_add(out, st)
		ov.gone[b] = true
		return [b] as Array[Vector3i]
	if Shapes.supported(ov, b):
		return none
	var base_b := Shapes.base_block(ov, b, s)
	var bs := ov.get_block(base_b.x, base_b.y, base_b.z)
	_add(out, Shapes._stack_of(ov, base_b, bs))
	var gone2: Array[Vector3i] = [base_b]
	ov.gone[base_b] = true
	var o := Shapes.partner_block(ov, base_b, bs)
	if o != base_b:
		ov.gone[o] = true
		gone2.append(o)
	return gone2


static func _add(out: Dictionary, st: Variant) -> void:
	if typeof(st) != TYPE_DICTIONARY:
		return
	var item := str((st as Dictionary).get("item", ""))
	if item == "":
		return
	var t: Dictionary = out["tally"]
	t[item] = int(t.get(item, 0)) + maxi(int((st as Dictionary).get("count", 1)), 1)
	out["pieces"] = int(out["pieces"]) + 1


## The target box line for block b, kept for the world's current edit count:
## the prediction runs once for each piece and edit, not every frame.
static func cached_line(a: GameAuthority, b: Vector3i) -> String:
	if _memo.size() > 64 or _memo_edit != a.world.edit_count:
		_memo = {}
		_memo_edit = a.world.edit_count
	if not _memo.has(b):
		_memo[b] = line(fall_if_removed(a, b))
	return _memo[b]


## A short line for the target box: "Taking it down also brings down: 2 posts, a beam".
## Empty when nothing else would fall.
static func line(result: Dictionary) -> String:
	var tally: Dictionary = result["tally"]
	if tally.is_empty():
		return ""
	var names: Array[String] = []
	var keys: Array = tally.keys()
	keys.sort()
	for k in keys:
		var n := int(tally[k])
		var nm := ItemDefs.item_name(str(k))
		names.append(nm if n <= 1 else "%d %s" % [n, nm])
	var more := "+" if bool(result.get("capped", false)) else ""
	return "Taking it down also brings down: %s%s" % [", ".join(names), more]
