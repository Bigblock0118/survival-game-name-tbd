class_name DamMouths
extends RefCounted
## A channel dug into the edge of a dam's pool (Block, question 116203,
## 2026-12-29; WaterRaces runs the water down it). The pool settles to the
## channel's floor and stands there, and the stream leaves down the channel
## instead of over the dam. Before that, any cut that led lower drained the
## pool to under the cut, so a channel off a pond could never hold water.
## Only a channel does this: a cut more than `max_mouths` columns wide lets the
## pool out as a gap in the dam does. Shut the channel anywhere and the pool
## rises again. Numbers: data/survival.json "water" "races".


## Ground the player dug out at height y of column c: at or below the land the
## world made there, and open or wet now.
static func dug(w: VoxelWorld, c: Vector2i, y: int) -> bool:
	if y > w.gen_height(c.x, c.y):
		return false
	var m := w.get_block(c.x, y, c.y)
	return m == VoxelDefs.AIR or m == VoxelDefs.WATER or (m == VoxelDefs.SUBDIV and not WaterFlow._half_as_made(w, Vector3i(c.x, y, c.y)))


## `Dams.flood`, and where it finds a way out through dug ground, whether the
## pool would stand at y with its water leaving down a channel there. Then the
## flood is "ok" with "race": true, its "wet" stops at the channel's mouth, and
## "reach" is all the water both looks touched.
static func flood(a: GameAuthority, seed: Vector2i, y: int, cols: Dictionary, need: Variant = null) -> Dictionary:
	var f := Dams.flood(a, seed, y, cols, need)
	if f.has("need") or f["ok"]:
		return f
	var w := a.world
	var any := false
	for c: Vector2i in f["wet"]:
		if dug(w, c, y):
			any = true
			break
	if not any or dug(w, seed, y):
		return f
	var mouths := {}
	var g := Dams.flood(a, seed, y, cols, need, null, mouths)
	if g.has("need"):
		return g
	if not g["ok"] or mouths.is_empty():
		return f
	var most := int(WaterRaces.cfg().get("max_mouths", 3))
	var runs := false
	while not mouths.is_empty():
		var one := _group(mouths)
		var shallow := true
		for c in one:
			shallow = shallow and _floored(w, c, y)
		if one.size() <= most and shallow:
			runs = true
			continue
		# A pit in the bank (the dam's dirt was dug there) that leads nowhere
		# only fills; any other wide or deeper cut lets the pool out.
		var pit := Dams.flood(a, one[0], y, cols, need, g["wet"])
		if pit.has("need"):
			return pit
		if not pit["ok"]:
			return f
	if not runs:
		return f
	g["race"] = true
	var reach: Dictionary = (f["wet"] as Dictionary).duplicate()
	reach.merge(g["wet"])
	g["reach"] = reach
	return g


## Take one side-to-side group of columns out of `mouths`.
static func _group(mouths: Dictionary) -> Array[Vector2i]:
	var first: Vector2i = mouths.keys()[0]
	var out: Array[Vector2i] = [first]
	mouths.erase(first)
	var i := 0
	while i < out.size():
		for s in Dams.SIDES:
			var q: Vector2i = out[i] + s
			if mouths.erase(q):
				out.append(q)
		i += 1
	return out


## The bed of the cut is right under y: the pool stands one block in it.
static func _floored(w: VoxelWorld, c: Vector2i, y: int) -> bool:
	for ci in 4:
		var m := w.get_micro(c.x * 2 + (ci & 1), y * 2 - 1, c.y * 2 + (ci >> 1))
		if m == VoxelDefs.AIR or m == VoxelDefs.WATER:
			return false
	return true
