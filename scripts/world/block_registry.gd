class_name BlockRegistry
extends RefCounted
## Block types from data/blocks.json, expanded into numbered block states
## (16-bit, up to 65,536). A type with properties (for example facing or
## species) gets one state per combination, in file order, first property
## slowest. State 255 is reserved: in chunk arrays it marks a subdivided block.
##
## Property tables are packed arrays (index = state id), sized at least 256
## so SUBDIV and every byte value can be looked up safely. They live in Engine
## metadata (see GameData for why); worker threads get copies through
## snapshots and never call into this script.
## Main thread only.

const PATH := "res://data/blocks.json"
const META := "survival_block_registry"
const MAX_STATES := 65536
const SUBDIV := 255
## States 0..IDENTITY_MAX-1 form every chunk's identity palette, so the world
## generator writes those state ids as raw bytes. It can write any later state
## too: each chunk gets its own short list for those (ChunkData.gen_extra), so
## a generated block can be anywhere in data/blocks.json.
const IDENTITY_MAX := 64
const HARVEST := {"none": 0, "soil": 1, "stone": 2, "unbreakable": 3, "loose": 4}
const TYPE_KEYS := ["name", "label", "solid", "harvest", "breaks_to", "toughness", "yields", "falls", "repose", "side_as",
	"color", "subdivides", "properties", "shape", "shape_by", "open_shape", "drops", "carries", "light_only", "hangs", "seals", "covers", "insulation", "half_of", "half_top", "model", "worn", "on_step", "ground"]
const SHAPE_KEYS := ["boxes", "slopes", "quads"]
const UNKNOWN := "unknown"
## How a piece stands over a half-height step (the `step` table; HalfSteps).
const STEP_NONE := 0
const STEP_REACH := 1
const STEP_LIE := 2
const STEP_SILL := 3
const STEP_MODES := {"none": STEP_NONE, "reach": STEP_REACH, "lie": STEP_LIE, "sill": STEP_SILL}
## Quarter turns about the vertical axis for each facing value. Shape boxes
## are written facing north (a wall panel spans x and is thin in z).
const QUAD_STRIDE := 14
const FACING_TURNS := {"north": 0, "east": 1, "south": 2, "west": 3}


static func tables() -> Dictionary:
	if not Engine.has_meta(META):
		reload_blocks()
	return Engine.get_meta(META)


## (Re)load data/blocks.json. Returns true when there were no errors.
static func reload_blocks() -> bool:
	var errors: Array[String] = []
	var data := {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		errors.append("cannot open %s" % PATH)
	else:
		var json := JSON.new()
		if json.parse(f.get_as_text()) != OK:
			errors.append("blocks.json line %d: %s" % [json.get_error_line(), json.get_error_message()])
		elif typeof(json.data) != TYPE_DICTIONARY:
			errors.append("blocks.json: top level must be an object")
		else:
			data = json.data
		f.close()
	var t := build(data, errors)
	install(t)
	return errors.is_empty()


static func install(t: Dictionary) -> void:
	Engine.set_meta(META, t)


static func errors() -> Array[String]:
	return tables()["errors"]


## Expand block types into state tables. Pure: tests call it with their own
## data to check expansion and palettes beyond the identity range.
static func build(data: Dictionary, errors: Array[String]) -> Dictionary:
	var props: Dictionary = data.get("properties", {})
	var types: Array = data.get("blocks", [])
	# Shapes: boxes in 1/16 m inside a 1 m block, [x0, y0, z0, x1, y1, z1].
	var shapes: Dictionary = data.get("shapes", {})
	var shape_names := PackedStringArray([""])   # index 0 = no shape (a full cube or nothing)
	var shape_boxes: Array = [PackedFloat32Array()]
	var shape_slopes: Array = [PackedFloat32Array()]
	var shape_quads: Array = [PackedFloat32Array()]
	for sn in shapes:
		var sd: Dictionary = shapes[sn] if typeof(shapes[sn]) == TYPE_DICTIONARY else {}
		for k in sd:
			if not SHAPE_KEYS.has(k):
				errors.append("blocks.json: shape %s has unknown key %s" % [sn, k])
		var bx := PackedFloat32Array()
		for b in sd.get("boxes", []):
			var ok := typeof(b) == TYPE_ARRAY and (b as Array).size() == 6
			if ok:
				for i in 3:
					var lo := float(b[i])
					var hi := float(b[i + 3])
					ok = ok and lo >= 0.0 and hi <= 16.0 and lo < hi
			if not ok:
				errors.append("blocks.json: shape %s box %s must be [x0, y0, z0, x1, y1, z1] in 0..16 with x0 < x1" % [sn, str(b)])
				continue
			for i in 6:
				bx.append(float(b[i]) / 16.0)
		if bx.is_empty():
			errors.append("blocks.json: shape %s has no boxes" % sn)
		# Slopes (drawn instead of the boxes, which stay for collision):
		# [x0, y0, z0, x1, y1, z1, rise], a slab whose y range is y0..y1 at its
		# south edge (z1) and rise higher at its north edge (z0). Stored as 8
		# floats: low corner (y at x0, z0), high corner, rise along +x, rise along +z.
		var sl := PackedFloat32Array()
		for b in sd.get("slopes", []):
			if typeof(b) != TYPE_ARRAY or (b as Array).size() != 7 or float(b[0]) >= float(b[3]) or float(b[1]) >= float(b[4]) or float(b[2]) >= float(b[5]):
				errors.append("blocks.json: shape %s slope %s must be [x0, y0, z0, x1, y1, z1, rise]" % [sn, str(b)])
				continue
			var rise := float(b[6]) / 16.0
			sl.append_array([float(b[0]) / 16.0, float(b[1]) / 16.0 + rise, float(b[2]) / 16.0,
				float(b[3]) / 16.0, float(b[4]) / 16.0 + rise, float(b[5]) / 16.0, 0.0, -rise])
		# Quads (roof corners and hips, drawn instead of the boxes like slopes):
		# [x0, z0, x1, z1, y0, y1, h_nw, h_ne, h_se, h_sw], a slab over the
		# footprint whose bottom is y0 and top y1 above a surface raised h at
		# each corner, split into two triangles along the north-west to
		# south-east diagonal. Stored as 14 floats: (x, z, h) at the four
		# corners in ring order (the diagonal joins the 1st and 3rd), y0, y1.
		var qd := PackedFloat32Array()
		for q in sd.get("quads", []):
			if typeof(q) != TYPE_ARRAY or (q as Array).size() != 10 or float(q[0]) >= float(q[2]) or float(q[1]) >= float(q[3]) or float(q[4]) >= float(q[5]):
				errors.append("blocks.json: shape %s quad %s must be [x0, z0, x1, z1, y0, y1, h_nw, h_ne, h_se, h_sw]" % [sn, str(q)])
				continue
			var x0 := float(q[0]) / 16.0
			var z0 := float(q[1]) / 16.0
			var x1 := float(q[2]) / 16.0
			var z1 := float(q[3]) / 16.0
			qd.append_array([x0, z0, float(q[6]) / 16.0, x1, z0, float(q[7]) / 16.0, x1, z1, float(q[8]) / 16.0,
				x0, z1, float(q[9]) / 16.0, float(q[4]) / 16.0, float(q[5]) / 16.0])
		shape_names.append(sn)
		shape_boxes.append(bx)
		shape_slopes.append(sl)
		shape_quads.append(qd)
	for p in props:
		if typeof(props[p]) != TYPE_ARRAY or (props[p] as Array).is_empty():
			errors.append("blocks.json: property %s needs a list of values" % p)
	# Pass 1: state names, in order.
	var names := PackedStringArray()
	var type_of := PackedInt32Array()
	var type_names := PackedStringArray()
	var type_first := PackedInt32Array()
	var type_props: Array = []
	var ids := {}
	for ti in types.size():
		var b = types[ti]
		if typeof(b) != TYPE_DICTIONARY or String((b as Dictionary).get("name", "")) == "":
			errors.append("blocks.json: block %d needs a name" % ti)
			b = {"name": "invalid_%d" % ti}
		var bd: Dictionary = b
		var tn: String = bd["name"]
		for k in bd:
			if not TYPE_KEYS.has(k):
				errors.append("blocks.json: %s has unknown key %s" % [tn, k])
		if type_names.has(tn):
			errors.append("blocks.json: duplicate block %s" % tn)
		type_names.append(tn)
		var plist: Array = []
		for pn in bd.get("properties", []):
			if not props.has(pn):
				errors.append("blocks.json: %s uses unknown property %s" % [tn, pn])
			else:
				plist.append(String(pn))
		type_props.append(plist)
		type_first.append(-1)
		var combos: Array = [""]
		for pn in plist:
			var next: Array = []
			for c in combos:
				for v in props[pn]:
					next.append((c + "," if c != "" else "") + "%s=%s" % [pn, v])
			combos = next
		for c in combos:
			if names.size() == SUBDIV:
				names.append("(subdivided)")
				type_of.append(-1)
			if names.size() >= MAX_STATES:
				errors.append("blocks.json: more than %d block states" % MAX_STATES)
				break
			var sn: String = tn if c == "" else "%s[%s]" % [tn, c]
			if type_first[ti] < 0:
				type_first[ti] = names.size()
			ids[sn] = names.size()
			names.append(sn)
			type_of.append(ti)
	var count := names.size()
	if not ids.has(UNKNOWN):
		errors.append("blocks.json: needs an '%s' block (stands in for blocks a save has that the file lacks)" % UNKNOWN)
	var size := maxi(count, 256)
	var labels := PackedStringArray()
	labels.resize(size)
	var solid := PackedByteArray()
	solid.resize(size)
	var harvest := PackedByteArray()
	harvest.resize(size)
	var breaks_to := PackedInt32Array()
	breaks_to.resize(size)
	var tough := PackedFloat32Array()
	tough.resize(size)
	tough.fill(1.0)
	var yields := PackedStringArray()
	yields.resize(size)
	var falls := PackedByteArray()
	falls.resize(size)
	var repose := PackedByteArray()
	repose.resize(size)
	repose.fill(1)
	var side_as := PackedInt32Array()
	side_as.resize(size)
	var colors := PackedColorArray()
	colors.resize(size)
	var cells := PackedInt32Array()   # 8 states per state: the cells of a freshly subdivided block
	cells.resize(size * 8)
	var shape := PackedInt32Array()   # shape index per state (0 = none)
	shape.resize(size)
	var carries := PackedByteArray()  # a shape that holds up a shape placed on it
	carries.resize(size)
	var light_only := PackedByteArray()  # a carrying shape that holds only light things (a pole upright)
	light_only.resize(size)
	var hangs := PackedByteArray()  # a shape held up by the solid block above it (a stalactite)
	hangs.resize(size)
	var drops := PackedStringArray()  # item a shape comes back as when taken down or when it falls
	drops.resize(size)
	# Room checks (M5): a state that seals stops air and heat at its block (full
	# solid blocks always do); one that covers keeps rain off what is under it.
	var seals := PackedByteArray()
	seals.resize(size)
	var covers := PackedByteArray()
	covers.resize(size)
	# How well a sealing block keeps heat in (0-1), before its quality and condition.
	var insul := PackedFloat32Array()
	insul.resize(size)
	# Pieces drawn from an art-pack model instead of their shape or faces
	# (`model` in blocks.json, a data/textures.json model key): 1 + the index
	# in piece_models, -1 for a two-block piece's upper half (drawn by its
	# lower half's model), 0 for the mesher.
	var piece := PackedInt32Array()
	piece.resize(size)
	var piece_models: Array[String] = []
	# Roof joins for the mesher (BuildingJoins): 1 a ridge cap along x, 2 a
	# ridge cap along z, 3 a sloped roof covering, 4 and 5 a bare
	# beam along x or z, 0 anything else.
	var roof_kind := PackedByteArray()
	roof_kind.resize(size)
	# Blocks a roof standing on them carries on up to its slab (the mesher's
	# _roof_infill): 1 a built wall, 0 natural ground (`ground` in blocks.json),
	# a loose heap (`falls`) or anything not a full block.
	var wall := PackedByteArray()
	wall.resize(size)
	# How worn a ground top is (trails; `worn` in blocks.json): the mesher
	# softens the edge where tops of different wear meet. 0: no blending.
	var worn := PackedByteArray()
	worn.resize(size)
	# How a piece stands over a half-height step (HalfSteps; Block, 2026-12-20):
	# STEP_REACH, its foot reaches 0.5 m down onto the step (posts, walls,
	# hurdles); STEP_LIE, it lies on the step 0.5 m lower (beds, mats, slabs,
	# paving); STEP_SILL, it keeps its height on the grid over a threshold
	# under it (doors: Block, 2026-12-20; the `sill` table); STEP_NONE, it doesn't (roofs,
	# beams, caps). Taken from the shape (a piece no taller than 0.5 m lies, a
	# two-block piece stands on a sill), or `on_step` in blocks.json.
	var step := PackedByteArray()
	step.resize(size)
	# Boxes per state (shapes turned to the state's facing, open doors swung).
	# Half-height natural ground (quarter-block terrain): a half block is the
	# bottom half of its `half_of` block, stored as one byte like a full block
	# and read everywhere as a subdivided block whose lower 4 cells are that
	# block and upper 4 air (VoxelWorld.get_block gives SUBDIV for it).
	var half := PackedInt32Array()          # half state -> its full block (0 = not a half block)
	half.resize(size)
	var half_variant := PackedInt32Array()  # full block -> its half state (0 = none)
	half_variant.resize(size)
	# What fills a half block's upper half (Block, question 192): air on dry
	# ground, water on a river, stream or pond bed ('half_top': "water").
	var half_top := PackedInt32Array()
	half_top.resize(size)
	var bed_half_variant := PackedInt32Array()  # full block -> its under-water half state (0 = none)
	bed_half_variant.resize(size)
	var state_boxes: Array = []
	state_boxes.resize(size)
	var state_slopes: Array = []
	state_slopes.resize(size)
	var state_quads: Array = []
	state_quads.resize(size)
	for s in size:
		state_boxes[s] = PackedFloat32Array()
		state_slopes[s] = PackedFloat32Array()
		state_quads[s] = PackedFloat32Array()
	for s in size:
		side_as[s] = s if s < count else 0
		labels[s] = "?"
	# Pass 2: per-type values, copied to each of the type's states.
	for s in count:
		var ti: int = type_of[s]
		if ti < 0:
			continue
		var bd: Dictionary = types[ti] if typeof(types[ti]) == TYPE_DICTIONARY else {}
		var tn: String = type_names[ti]
		labels[s] = String(bd.get("label", tn))
		solid[s] = 1 if bool(bd.get("solid", false)) else 0
		var hv: String = String(bd.get("harvest", "none"))
		if not HARVEST.has(hv):
			errors.append("blocks.json: %s has unknown harvest '%s'" % [tn, hv])
		harvest[s] = int(HARVEST.get(hv, 0))
		breaks_to[s] = _type_state(bd.get("breaks_to", ""), type_names, type_first, tn, "breaks_to", errors, 0)
		if (hv == "soil" or hv == "stone") and breaks_to[s] == 0:
			errors.append("blocks.json: %s is %s but has no breaks_to" % [tn, hv])
		tough[s] = float(bd.get("toughness", 1.0))
		if tough[s] <= 0.0:
			errors.append("blocks.json: %s toughness must be above 0" % tn)
		yields[s] = String(bd.get("yields", ""))
		if hv == "loose" and yields[s] == "":
			errors.append("blocks.json: %s is loose but yields nothing" % tn)
		falls[s] = 1 if bool(bd.get("falls", false)) else 0
		wall[s] = 1 if solid[s] == 1 and falls[s] == 0 and not bool(bd.get("ground", false)) else 0
		repose[s] = clampi(int(bd.get("repose", 1)), 1, 8)
		side_as[s] = _type_state(bd.get("side_as", ""), type_names, type_first, tn, "side_as", errors, s)
		var c: Array = bd.get("color", [1, 0, 1])
		if c.size() < 3:
			errors.append("blocks.json: %s color needs 3 or 4 numbers" % tn)
			c = [1, 0, 1]
		colors[s] = Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]) if c.size() > 3 else 1.0)
		var sub: Dictionary = bd.get("subdivides", {})
		var top := _type_state(sub.get("top", ""), type_names, type_first, tn, "subdivides top", errors, s)
		var bottom := _type_state(sub.get("bottom", ""), type_names, type_first, tn, "subdivides bottom", errors, s)
		for ci in 8:
			cells[s * 8 + ci] = top if ci >= 4 else bottom
		if String(bd.get("half_of", "")) != "":
			var full := _type_state(bd.get("half_of", ""), type_names, type_first, tn, "half_of", errors, 0)
			if full > 0:
				if solid[s] == 1 or bd.has("shape") or bd.has("subdivides"):
					errors.append("blocks.json: %s is a half block, so it can't be solid, a shape or subdivide" % tn)
					solid[s] = 0
				half[s] = full
				var up := _type_state(bd.get("half_top", ""), type_names, type_first, tn, "half_top", errors, 0)
				half_top[s] = up
				if up == 0:
					half_variant[full] = s
				else:
					bed_half_variant[full] = s
				for ci in 8:
					cells[s * 8 + ci] = full if ci < 4 else up
		var sh := String(bd.get("shape", ""))
		if sh != "":
			var si := shape_names.find(sh)
			if si <= 0:
				errors.append("blocks.json: %s has unknown shape '%s'" % [tn, sh])
			else:
				shape[s] = si
				if solid[s] == 1:
					errors.append("blocks.json: %s has a shape, so it can't be solid (shapes are not full cubes)" % tn)
					solid[s] = 0
				if String(bd.get("drops", "")) == "":
					errors.append("blocks.json: %s is a shape but drops no item" % tn)
				var sname: String = names[s]
				var open := sname.contains("open=true")
				var use := si
				var by: Dictionary = bd.get("shape_by", {}) if typeof(bd.get("shape_by", {})) == TYPE_DICTIONARY else {}
				for key in by:
					var bi_ := shape_names.find(String(by[key]))
					if bi_ <= 0:
						errors.append("blocks.json: %s shape_by has unknown shape '%s'" % [tn, str(by[key])])
					elif _has_values(sname, String(key)):
						use = bi_
						break
				var osh := String(bd.get("open_shape", ""))
				if osh != "":
					var oi := shape_names.find(osh)
					if oi <= 0:
						errors.append("blocks.json: %s has unknown open_shape '%s'" % [tn, osh])
					elif open:
						use = oi
				# A right-hinged door or shutter is the left one mirrored across
				# the block's width (double doors: Doors).
				var bx: PackedFloat32Array = shape_boxes[use]
				if sname.contains("hinge=right"):
					bx = _mirrored(bx)
				state_boxes[s] = _turned(bx, _turns_of(sname))
				state_slopes[s] = _turned_slopes(shape_slopes[use], _turns_of(sname))
				state_quads[s] = _turned_quads(shape_quads[use], _turns_of(sname))
		var mk := String(bd.get("model", ""))
		if mk != "":
			if not piece_models.has(mk):
				piece_models.append(mk)
			piece[s] = -1 if (names[s] as String).contains("half=upper") else piece_models.find(mk) + 1
		if tn.ends_with("_cap"):
			roof_kind[s] = 2 if (names[s] as String).contains("axis=z") else 1
		elif tn.ends_with("_roof"):
			roof_kind[s] = 3
		elif tn == "beam":
			roof_kind[s] = 5 if (names[s] as String).contains("axis=z") else 4
		carries[s] = 1 if bool(bd.get("carries", false)) else 0
		light_only[s] = 1 if bool(bd.get("light_only", false)) else 0
		worn[s] = clampi(int(bd.get("worn", 0)), 0, 15)
		if shape[s] > 0:
			step[s] = _step_mode(bd, tn, state_boxes[s], state_slopes[s], roof_kind[s] if roof_kind[s] < 4 else 0, errors)
		hangs[s] = 1 if bool(bd.get("hangs", false)) else 0
		drops[s] = String(bd.get("drops", ""))
		var is_open: bool = (names[s] as String).contains("open=true")
		seals[s] = 1 if solid[s] == 1 or (bool(bd.get("seals", false)) and not is_open) else 0
		covers[s] = 1 if solid[s] == 1 or (bool(bd.get("covers", false)) and not is_open) else 0
		insul[s] = clampf(float(bd.get("insulation", 0.5 if seals[s] == 1 else 0.0)), 0.0, 1.0)
	# A door's threshold over a half-height step (HalfSteps; Block, 2026-12-20):
	# under its closed leaf, at least 0.3 m deep, 0.5 m high (x0, y0, z0, x1, y1, z1).
	var sill := PackedFloat32Array()
	sill.resize(size * 6)
	for s in count:
		if step[s] == STEP_SILL:
			var nm: String = names[s]
			var closed: int = int(ids.get(nm.replace("open=true", "open=false"), s))
			var sb := _sill_of(state_boxes[closed])
			for k in 6:
				sill[s * 6 + k] = sb[k]
	var bi := _box_index(state_boxes)
	var si_ := _box_index(state_slopes, 8)
	var qi := _box_index(state_quads, QUAD_STRIDE)
	# What darkens the corners of the faces round it (ChunkMesher's corner
	# shading): solid ground, and built pieces that fill their whole block (plank,
	# log and brick walls); 2 is a block dug or built in part, whose cells say.
	var crowd := solid.duplicate()
	for s in count:
		var b0: int = bi[0][s] * 6
		if shape[s] > 0 and bi[1][s] == 1 and bi[2].slice(b0, b0 + 6) == PackedFloat32Array([0.0, 0.0, 0.0, 1.0, 1.0, 1.0]):
			crowd[s] = 1
	crowd[255] = 2
	var identity := PackedInt32Array()
	for s in mini(count, IDENTITY_MAX):
		identity.append(s)
	return {"names": names, "ids": ids, "count": count, "size": size, "labels": labels, "solid": solid, "crowd": crowd,
		"harvest": harvest, "breaks_to": breaks_to, "toughness": tough, "yields": yields, "falls": falls,
		"repose": repose, "side_as": side_as, "colors": colors, "cells": cells, "identity": identity,
		"type_of": type_of, "type_names": type_names, "type_first": type_first, "type_props": type_props,
		"shape": shape, "carries": carries, "light_only": light_only, "hangs": hangs, "drops": drops, "shape_names": shape_names,
		"seals": seals, "covers": covers, "insulation": insul, "half_base": half, "half_variant": half_variant,
		"half_top": half_top, "bed_half_variant": bed_half_variant, "piece": piece, "piece_models": piece_models,
		"roof_kind": roof_kind, "wall": wall, "worn": worn, "step": step, "sill": sill, "box_first": bi[0], "box_count": bi[1], "boxes": bi[2],
		"slope_first": si_[0], "slope_count": si_[1], "slopes": si_[2],
		"quad_first": qi[0], "quad_count": qi[1], "quads": qi[2],
		"unknown": int(ids.get(UNKNOWN, 0)), "errors": errors}


## Flat box tables for the mesher, mover and raycast: per state the first box
## and the box count, and all boxes as 6 floats (metres inside the block).
## States with identical boxes share them.
static func _box_index(state_boxes: Array, stride := 6) -> Array:
	var first := PackedInt32Array()
	var count := PackedInt32Array()
	var flat := PackedFloat32Array()
	var seen := {}
	first.resize(state_boxes.size())
	count.resize(state_boxes.size())
	for s in state_boxes.size():
		var bx: PackedFloat32Array = state_boxes[s]
		if bx.is_empty():
			continue
		if not seen.has(bx):
			seen[bx] = flat.size() / stride
			flat.append_array(bx)
		first[s] = seen[bx]
		count[s] = bx.size() / stride
	return [first, count, flat]


## Does state name sname have every "property=value" in want ("a=b,c=d")?
## How a piece of type `tn` stands over a half-height step: `on_step` in
## blocks.json, or from its shape: roofs, caps and sloped pieces don't (they
## rest on frames), one that hangs doesn't, a piece no taller than 0.5 m lies
## on the step, a two-block piece (a door) keeps its 2 m on the grid over a
## threshold under its leaf, and any other piece reaches down to it.
static func _step_mode(bd: Dictionary, tn: String, boxes: PackedFloat32Array, slopes: PackedFloat32Array,
		roof: int, errors: Array[String]) -> int:
	if bd.has("on_step"):
		var v := String(bd["on_step"])
		if not STEP_MODES.has(v):
			errors.append("blocks.json: %s on_step must be none, reach or lie, not '%s'" % [tn, v])
			return STEP_NONE
		return int(STEP_MODES[v])
	if roof != 0 or not slopes.is_empty() or bool(bd.get("hangs", false)):
		return STEP_NONE
	var top := 0.0
	var low := 1.0
	for i in range(0, boxes.size() - 5, 6):
		low = minf(low, boxes[i + 1])
		top = maxf(top, boxes[i + 4])
	if boxes.is_empty() or low > 0.001:
		return STEP_NONE   # nothing touching the block's floor
	if top <= 0.5:
		return STEP_LIE
	return STEP_SILL if (bd.get("properties", []) as Array).has("half") else STEP_REACH


## The threshold under a door's closed leaf (its boxes, 6 floats each): the
## leaf's footprint, widened to at least 0.3 m across the doorway's depth,
## filling the step's upper half (y -0.5 to 0).
static func _sill_of(boxes: PackedFloat32Array) -> PackedFloat32Array:
	var x0 := 1.0
	var x1 := 0.0
	var z0 := 1.0
	var z1 := 0.0
	for i in range(0, boxes.size() - 5, 6):
		x0 = minf(x0, boxes[i])
		z0 = minf(z0, boxes[i + 2])
		x1 = maxf(x1, boxes[i + 3])
		z1 = maxf(z1, boxes[i + 5])
	if x1 <= x0 or z1 <= z0:
		return PackedFloat32Array([0.0, -0.5, 0.0, 1.0, 0.0, 1.0])
	if x1 - x0 < z1 - z0:
		var c := clampf((x0 + x1) * 0.5, 0.15, 0.85)
		x0 = minf(x0, c - 0.15)
		x1 = maxf(x1, c + 0.15)
	else:
		var c := clampf((z0 + z1) * 0.5, 0.15, 0.85)
		z0 = minf(z0, c - 0.15)
		z1 = maxf(z1, c + 0.15)
	return PackedFloat32Array([x0, -0.5, z0, x1, 0.0, z1])


static func _has_values(sname: String, want: String) -> bool:
	var i := sname.find("[")
	if i < 0:
		return false
	var have := sname.substr(i + 1, sname.length() - i - 2).split(",")
	for pv in want.split(","):
		if not have.has(pv.strip_edges()):
			return false
	return true


## Quarter turns for a state name's facing property (0 when it has none). A
## beam's axis=x is one turn (shapes are written along z).
static func _turns_of(sname: String) -> int:
	if sname.contains("axis=x"):
		return 1
	var i := sname.find("facing=")
	if i < 0:
		return 0
	var v := sname.substr(i + 7)
	var e := v.find(",")
	if e < 0:
		e = v.find("]")
	return int(FACING_TURNS.get(v.substr(0, e), 0))


## Boxes (6 floats each, metres in the block) turned by quarter turns about
## the block's vertical centre line: north -> east -> south -> west.
static func _turned(bx: PackedFloat32Array, turns: int) -> PackedFloat32Array:
	var out := bx.duplicate()
	for t in turns:
		var nxt := PackedFloat32Array()
		for i in range(0, out.size(), 6):
			# (x, z) -> (1 - z, x): north-facing (thin in z) becomes east-facing (thin in x).
			var x0 := 1.0 - out[i + 5]
			var x1 := 1.0 - out[i + 2]
			nxt.append_array([x0, out[i + 1], out[i], x1, out[i + 4], out[i + 3]])
		out = nxt
	return out


## Boxes (6 floats each) mirrored across the block's width (x -> 1 - x),
## before turning: a right-hinged door swings on the other side.
static func _mirrored(bx: PackedFloat32Array) -> PackedFloat32Array:
	var out := bx.duplicate()
	for i in range(0, out.size(), 6):
		out[i] = 1.0 - bx[i + 3]
		out[i + 3] = 1.0 - bx[i]
	return out


## Slopes (8 floats each) turned by quarter turns like _turned: the rise
## along z becomes a rise along x.
static func _turned_slopes(sl: PackedFloat32Array, turns: int) -> PackedFloat32Array:
	var out := sl.duplicate()
	for t in turns:
		var nxt := PackedFloat32Array()
		for i in range(0, out.size(), 8):
			var sx := out[i + 6]
			var sz := out[i + 7]
			nxt.append_array([1.0 - out[i + 5], out[i + 1] + sz, out[i], 1.0 - out[i + 2], out[i + 4] + sz, out[i + 3], -sz, sx])
		out = nxt
	return out


## Quads (QUAD_STRIDE floats each) turned like _turned: each corner point
## (x, z) goes to (1 - z, x), keeping the ring order and so the diagonal.
static func _turned_quads(qd: PackedFloat32Array, turns: int) -> PackedFloat32Array:
	var out := qd.duplicate()
	for t in turns:
		for i in range(0, out.size(), QUAD_STRIDE):
			for c in 4:
				var x := out[i + c * 3]
				var z := out[i + c * 3 + 1]
				out[i + c * 3] = 1.0 - z
				out[i + c * 3 + 1] = x
	return out


static func _type_state(v, type_names: PackedStringArray, type_first: PackedInt32Array, owner: String, key: String,
		errors: Array[String], fallback: int) -> int:
	var n := String(v)
	if n == "":
		return fallback
	var ti := type_names.find(n)
	if ti < 0:
		errors.append("blocks.json: %s %s '%s' is not a block" % [owner, key, n])
		return fallback
	return type_first[ti]


# --- lookups (main thread) -----------------------------------------------------

static func count() -> int:
	return tables()["count"]


## State id for a state name ("granite", "post[facing=north]"), or -1.
static func id(state_name: String) -> int:
	return int(tables()["ids"].get(state_name, -1))


## Like id(), but a state name saved before its type gained a property
## ("wattle_wall[facing=north]" after "inset" was added) still finds the
## state, with the new property at its first value, as does a name saved
## before its type had any property ("woven_mat" before it was bed-sized).
## -1 when the type or a saved value no longer exists.
static func id_of_saved(state_name: String) -> int:
	if state_name.begins_with("chinked_dry_stone_"):   # renamed 2026-12-21 (Block, question 1403): the one block became moss and clay ones
		state_name = "moss_packed_dry_stone_" + state_name.substr(18)
	elif state_name.begins_with("chinked_log_wall"):   # renamed 2026-12-21 (Block, question 1772): a moss and a clay look for log wall seams
		state_name = "moss_packed_log_wall" + state_name.substr(16)
	var s := id(state_name)
	var i := state_name.find("[")
	if s < 0 and i < 0:
		return state_of(state_name)   # saved before the type had any property ("woven_mat")
	if s >= 0 or i < 0 or not state_name.ends_with("]"):
		return s
	var vals := {}
	for kv in state_name.substr(i + 1, state_name.length() - i - 2).split(","):
		var p := kv.split("=")
		if p.size() == 2:
			vals[p[0]] = p[1]
	return state_of(state_name.substr(0, i), vals)


static func state_name(s: int) -> String:
	var n: PackedStringArray = tables()["names"]
	return n[s] if s >= 0 and s < n.size() else "?"


## State of a type with the given property values (unset ones take the first value).
static func state_of(type_name: String, values := {}) -> int:
	var t := tables()
	var ti: int = (t["type_names"] as PackedStringArray).find(type_name)
	if ti < 0:
		return -1
	var plist: Array = t["type_props"][ti]
	if plist.is_empty():
		return t["type_first"][ti]
	var parts := PackedStringArray()
	for pn in plist:
		# `_first_value` reads through every state name: only for a property
		# the caller left out (as a `get` default it ran for every property).
		parts.append("%s=%s" % [pn, values[pn] if values.has(pn) else _first_value(pn)])
	return id("%s[%s]" % [type_name, ",".join(parts)])


static func _first_value(prop: String) -> String:
	# Property lists are not kept in the tables; read them from the state names.
	var t := tables()
	for s in int(t["count"]):
		var n: String = t["names"][s]
		var i := n.find(prop + "=")
		if i >= 0:
			var v := n.substr(i + prop.length() + 1)
			var e := v.find(",")
			if e < 0:
				e = v.find("]")
			return v.substr(0, e)
	return ""


static func type_name(s: int) -> String:
	var t := tables()
	if s < 0 or s >= int(t["count"]):
		return "?"
	var ti: int = t["type_of"][s]
	return t["type_names"][ti] if ti >= 0 else "?"


## State s with property `prop` set to `value` (the same type, the other
## properties as they were), or s itself when the type has no such property
## or value: a wooden piece takes the wood it is made of this way.
static func with_property(s: int, prop: String, value: String) -> int:
	var n := state_name(s)
	var i := n.find("[")
	if i < 0 or property(s, prop) == "":
		return s
	var parts := PackedStringArray()
	for kv in n.substr(i + 1, n.length() - i - 2).split(","):
		var p := kv.split("=")
		parts.append("%s=%s" % [p[0], value] if p.size() == 2 and p[0] == prop else kv)
	var out := id("%s[%s]" % [n.substr(0, i), ",".join(parts)])
	return out if out >= 0 else s


## Every state of a block type, in order.
static func states_of_type(type_name: String) -> PackedInt32Array:
	var t := tables()
	var out := PackedInt32Array()
	var ti: int = (t["type_names"] as PackedStringArray).find(type_name)
	if ti < 0:
		return out
	var tof: PackedInt32Array = t["type_of"]
	for s in range(int(t["type_first"][ti]), int(t["count"])):
		if tof[s] == ti:
			out.append(s)
		elif tof[s] >= 0:
			break
	return out


## Value of property `prop` in state s ("" when it has none).
static func property(s: int, prop: String) -> String:
	var n := state_name(s)
	var i := n.find("[")
	if i < 0:
		return ""
	for kv in n.substr(i + 1, n.length() - i - 2).split(","):
		var p := kv.split("=")
		if p.size() == 2 and p[0] == prop:
			return p[1]
	return ""
