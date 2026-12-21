class_name PieceModels
extends RefCounted
## Building pieces drawn from Block's art-pack models instead of their block
## shape (wall panels, doors, the shutter, chimney, pen hurdles and drive
## fences; Block, question 500). A block type names its model with `model` in
## data/blocks.json (a data/textures.json model key, `item.<id>`); the mesher
## leaves those states out and lists them (`pieces` in its result, STRIDE
## ints each: x, y, z, state, the states at +x, -x, +z and -z, the state
## over its top, the states under the +x, -x, +z and -z neighbours, and how it
## stands over a half-height step: 0, BlockRegistry.STEP_REACH or STEP_LIE),
## and ChunkRenderer draws them as MultiMeshes from here.
## Collision, raycasts, sealing and support still use the block's shape boxes.
## Main thread only.
##
## Joins (Block asked that building pieces join seamlessly): each model is
## fitted to its block (`fit`: a full 1 m wide, and as tall as its block or
## two when it is shorter), and BuildingJoins adds what meets the neighbours
## (panels reaching a post or a crossing wall, trimmed at an outside corner,
## filled up under a roof). Pieces use `piece_clip.gdshader`, which keeps the
## part of an instance its custom data allows.

const STRIDE := 14
const NO_CUT := Color(-9.0, 9.0, 99.0, 0.0)
const BODY_META := "survival_piece_bodies"
const CUT_SLACK := 0.002     # model metres kept past the body, so its own faces aren't shaved
const MAT_META := "survival_piece_materials"
const CLIP_SHADER := preload("res://scripts/world/piece_clip.gdshader")

const CENTRE := Vector3(0.5, 0.0, 0.5)
## Model space flipped across its x: with a model path ending in
## ModelMeshes.MIRROR (the model mirrored the same way), the two cancel.
const FLIP_X := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)


## The model file for a block state, or "" when it isn't drawn from a model
## (or is the upper half of a two-block piece, drawn by its lower half).
static func path_of(state: int) -> String:
	var t := BlockRegistry.tables()
	var piece: PackedInt32Array = t["piece"]
	if state < 0 or state >= piece.size() or piece[state] <= 0:
		return ""
	var m := BlockTextures.model(String((t["piece_models"] as Array)[piece[state] - 1]))
	if m.is_empty():
		return ""
	return str((m["near"] as Array)[0])


## Model space to fitted space: a full 1 m wide, centred on x, standing on
## y = 0 and as tall as its block (two for a two-block piece) when the model
## is shorter (Block's pack models are a few centimetres short of the block,
## which left light lines between pieces). Taller models keep their height.
## A wall panel, door or shutter is fitted by its body (`body`), so its
## boards, not just its corner posts, meet the pieces above and beside it.
static func fit(state: int, aabb: AABB) -> Transform3D:
	var h := 2.0 if BlockRegistry.state_name(state).contains("half=") else 1.0
	var bx := body(state, aabb)
	var sx := 1.0 / bx.size.x if bx.size.x > 0.01 else 1.0
	var sy := h / bx.size.y if bx.size.y > 0.01 and bx.size.y < h else 1.0
	var cx := bx.position.x + bx.size.x * 0.5
	return Transform3D(Basis.from_scale(Vector3(sx, sy, 1.0)), Vector3(-cx * sx, -bx.position.y * sy, 0.0))


## The part of a wall panel, door or shutter model (bounds `aabb`, model
## space) its boards fill along their whole length: Block's pack models have
## corner posts that reach the edge while the boards stop 2 to 5 cm short
## (a door's planks under its stiles' tops, a wattle panel's weave beside
## its right post), which left gaps between stacked or side-by-side pieces
## (Block, 2026-12-20). `aabb` itself for other pieces. Measured once per
## model from its triangles and kept as shares of its bounds.
static func body(state: int, aabb: AABB) -> AABB:
	if not BlockRegistry.state_name(state).contains("inset="):
		return aabb
	var path := path_of(state)
	if path == "":
		return aabb
	if not Engine.has_meta(BODY_META):
		Engine.set_meta(BODY_META, {})
	var cache: Dictionary = Engine.get_meta(BODY_META)
	if not cache.has(path):
		cache[path] = _body_shares(ModelMeshes.mesh(path))
	var sh: Array = cache[path]
	var p := aabb.position + Vector3(aabb.size.x * float(sh[0]), aabb.size.y * float(sh[2]), 0.0)
	var e := aabb.position + Vector3(aabb.size.x * float(sh[1]), aabb.size.y * float(sh[3]), aabb.size.z)
	return AABB(Vector3(p.x, p.y, aabb.position.z), e - Vector3(p.x, p.y, aabb.position.z))


## The cut (piece_clip.gdshader custom data, model space) that trims what
## sticks out past a piece's body once it is fitted (a door's stile tops),
## so nothing reaches into the block above or beside; NO_CUT for pieces fitted
## by their bounds.
static func body_cut(state: int, aabb: AABB) -> Color:
	var bx := body(state, aabb)
	if bx == aabb:
		return NO_CUT
	return Color(bx.position.x - CUT_SLACK, bx.end.x + CUT_SLACK, bx.end.y + CUT_SLACK, 0.0)


## [left, right, bottom, top] of a mesh's body as shares of its bounds: the
## innermost edge its triangles reach across the middle 80 % of the other
## way. [0, 1, 0, 1] when it can't be measured or looks unlike a panel.
static func _body_shares(mesh: Mesh) -> Array:
	var whole := [0.0, 1.0, 0.0, 1.0]
	if mesh == null or mesh.get_surface_count() == 0:
		return whole
	var ab := mesh.get_aabb()
	if ab.size.x < 0.01 or ab.size.y < 0.01:
		return whole
	const BINS := 20
	# Per bin across x: the highest and lowest y reached; per bin up y: the
	# lowest and highest x reached.
	var top := PackedFloat32Array()
	var bot := PackedFloat32Array()
	var x_lo := PackedFloat32Array()
	var x_hi := PackedFloat32Array()
	top.resize(BINS)
	top.fill(-INF)
	x_hi.resize(BINS)
	x_hi.fill(-INF)
	bot.resize(BINS)
	bot.fill(INF)
	x_lo.resize(BINS)
	x_lo.fill(INF)
	for si in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx := PackedInt32Array()
		if a[Mesh.ARRAY_INDEX] != null:
			idx = a[Mesh.ARRAY_INDEX]
		else:
			idx.resize(v.size())
			for i in v.size():
				idx[i] = i
		for t in range(0, idx.size() - 2, 3):
			var p0 := v[idx[t]]
			var p1 := v[idx[t + 1]]
			var p2 := v[idx[t + 2]]
			var x0 := (minf(p0.x, minf(p1.x, p2.x)) - ab.position.x) / ab.size.x
			var x1 := (maxf(p0.x, maxf(p1.x, p2.x)) - ab.position.x) / ab.size.x
			var y0 := (minf(p0.y, minf(p1.y, p2.y)) - ab.position.y) / ab.size.y
			var y1 := (maxf(p0.y, maxf(p1.y, p2.y)) - ab.position.y) / ab.size.y
			for k in BINS:
				var c := (k + 0.5) / BINS
				if c >= x0 - 0.001 and c <= x1 + 0.001:
					top[k] = maxf(top[k], y1)
					bot[k] = minf(bot[k], y0)
				if c >= y0 - 0.001 and c <= y1 + 0.001:
					x_lo[k] = minf(x_lo[k], x0)
					x_hi[k] = maxf(x_hi[k], x1)
	var l := -INF
	var r := INF
	var b := -INF
	var tp := INF
	for k in range(2, BINS - 2):
		l = maxf(l, x_lo[k])
		r = minf(r, x_hi[k])
		b = maxf(b, bot[k])
		tp = minf(tp, top[k])
	var out := [l, r, b, tp]
	# Only trim a little (pack models' boards fall a few centimetres short).
	if l < 0.0 or l > 0.1 or r > 1.0 or r < 0.9 or b < 0.0 or b > 0.1 or tp > 1.0 or tp < 0.9:
		return whole
	return out


## How a piece in state `state` is drawn over a half-height step under it
## (`mode`, the mesher's step entry; HalfSteps): a reaching piece is
## stretched down 0.5 m from its top (its foot meets the step, its top stays
## on the grid), a lying piece lowered 0.5 m. A door (STEP_SILL) keeps its
## 2 m over its threshold (identity), but the 1 m wall strips drawn beside it
## (`own` false: BuildingJoins parts from another model) reach down.
static func on_step(state: int, mode: int, own := true) -> Transform3D:
	if mode == BlockRegistry.STEP_LIE:
		return Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 0.0))
	if mode == BlockRegistry.STEP_SILL and not own:
		return Transform3D(Basis.from_scale(Vector3(1.0, 1.5, 1.0)), Vector3(0.0, -0.5, 0.0))
	if mode != BlockRegistry.STEP_REACH:
		return Transform3D.IDENTITY
	var h := 2.0 if BlockRegistry.state_name(state).contains("half=") else 1.0
	return Transform3D(Basis.from_scale(Vector3(1.0, (h + 0.5) / h, 1.0)), Vector3(0.0, -0.5, 0.0))


## Where a fitted model (bounds `naabb`) sits in its block (block-local, the
## block's corner at the origin). Pack models are thin in z like a
## north-facing panel: centred in the block (inset middle), against its far
## face (inset flush), or swung open on its hinge like the open shape, then
## turned to the state's facing.
static func place(state: int, naabb: AABB) -> Transform3D:
	var sname := BlockRegistry.state_name(state)
	var b := Basis.IDENTITY
	var o := CENTRE
	if sname.contains("open=true"):
		b = Basis(Vector3.UP, -PI * 0.5)   # model x runs along z, its depth along -x
		o = Vector3(naabb.end.z, 0.0, -naabb.position.x)
	elif sname.contains("inset=flush"):
		o = Vector3(0.5, 0.0, -naabb.position.z)
	var turn := Basis(Vector3.UP, -PI * 0.5 * float(_turns(sname)))
	return Transform3D(turn * b, turn * (o - CENTRE) + CENTRE)


## Is the piece in this state drawn mirrored (a right-hinged door or
## shutter, the right leaf of a double door; Doors)?
static func is_mirrored(state: int) -> bool:
	return BlockRegistry.state_name(state).contains("hinge=right")


## Block space mirrored across the block's width along a piece's line (x for
## a piece facing north or south, z for east or west), about its middle.
static func mirror(state: int) -> Transform3D:
	if _turns(BlockRegistry.state_name(state)) % 2 == 0:
		return Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3(1, 0, 0))
	return Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(0, 0, 1))


## Model space to block space for a piece whose model has bounds `aabb`.
## A right-hinged piece is mirrored (bounds only: BuildingJoins draws it from
## the mirrored model).
static func xform(state: int, aabb: AABB) -> Transform3D:
	var f := fit(state, aabb)
	if is_mirrored(state):
		return mirror(state) * place(state, f * aabb) * f
	return place(state, f * aabb) * f


## A material like the model's own that also takes the per-instance cut
## (piece_clip.gdshader), or null when the model's material isn't a plain
## textured one. Cached per model.
static func material(path: String, mesh: Mesh) -> Material:
	if not Engine.has_meta(MAT_META):
		Engine.set_meta(MAT_META, {})
	var cache: Dictionary = Engine.get_meta(MAT_META)
	if cache.has(path):
		return cache[path]
	var out: ShaderMaterial = null
	var src := mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null
	if src is StandardMaterial3D and (src as StandardMaterial3D).albedo_texture != null:
		out = ShaderMaterial.new()
		out.shader = CLIP_SHADER
		out.set_shader_parameter("albedo_tex", (src as StandardMaterial3D).albedo_texture)
	cache[path] = out
	return out


static func _turns(sname: String) -> int:
	var i := sname.find("facing=")
	if i < 0:
		return 0
	var v := sname.substr(i + 7)
	var e := v.find(",")
	if e < 0:
		e = v.find("]")
	return int(BlockRegistry.FACING_TURNS.get(v.substr(0, e), 0))


## Is `path` (a part BuildingJoins drew) the piece's own model, or its own
## model mirrored (a right-hinged door or shutter), not a wall copied beside it?
static func is_own(path: String, state: int) -> bool:
	return path.trim_suffix(ModelMeshes.MIRROR) == path_of(state)


## A node of MultiMeshes for a chunk's pieces (the mesher's flat list,
## STRIDE ints each), placed in chunk-local space; null when there are none.
static func build(pieces: PackedInt32Array) -> Node3D:
	if pieces.is_empty():
		return null
	var by_path := {}   # path -> [transforms, cuts]
	for i in range(0, pieces.size() - STRIDE + 1, STRIDE):
		var at := Vector3(pieces[i], pieces[i + 1], pieces[i + 2])
		var parts := BuildingJoins.parts(pieces, i)
		var step := on_step(pieces[i + 3], pieces[i + 13])
		var beside := on_step(pieces[i + 3], pieces[i + 13], false)
		for part in parts:
			var path: String = part[0]
			if not by_path.has(path):
				by_path[path] = [[], []]
			var xf: Transform3D = part[1]
			if xf.origin.y < 0.5:
				# Reaching down to (or lying on) a half-height step; a door
				# keeps its height and the wall strips beside it reach down.
				xf = (step if is_own(path, pieces[i + 3]) else beside) * xf
			xf.origin += at
			(by_path[path][0] as Array).append(xf)
			(by_path[path][1] as Array).append(part[2])
	if by_path.is_empty():
		return null
	var root := Node3D.new()
	root.name = "Pieces"
	for path in by_path:
		var xfs: Array = by_path[path][0]
		var cuts: Array = by_path[path][1]
		var mesh := ModelMeshes.mesh(path)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for k in xfs.size():
			mm.set_instance_transform(k, xfs[k])
			mm.set_instance_custom_data(k, cuts[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var mat := material(path.trim_suffix(ModelMeshes.MIRROR), mesh)
		if mat != null:
			mmi.material_override = mat
		root.add_child(mmi)
	return root
