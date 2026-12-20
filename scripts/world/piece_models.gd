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
const MAT_META := "survival_piece_materials"
const CLIP_SHADER := preload("res://scripts/world/piece_clip.gdshader")

const CENTRE := Vector3(0.5, 0.0, 0.5)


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
static func fit(state: int, aabb: AABB) -> Transform3D:
	var h := 2.0 if BlockRegistry.state_name(state).contains("half=") else 1.0
	var sx := 1.0 / aabb.size.x if aabb.size.x > 0.01 else 1.0
	var sy := h / aabb.size.y if aabb.size.y > 0.01 and aabb.size.y < h else 1.0
	var cx := aabb.position.x + aabb.size.x * 0.5
	return Transform3D(Basis.from_scale(Vector3(sx, sy, 1.0)), Vector3(-cx * sx, -aabb.position.y * sy, 0.0))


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


## Model space to block space for a piece whose model has bounds `aabb`.
static func xform(state: int, aabb: AABB) -> Transform3D:
	var f := fit(state, aabb)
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
		var own := path_of(pieces[i + 3])
		for part in parts:
			var path: String = part[0]
			if not by_path.has(path):
				by_path[path] = [[], []]
			var xf: Transform3D = part[1]
			if xf.origin.y < 0.5:
				# Reaching down to (or lying on) a half-height step; a door
				# keeps its height and the wall strips beside it reach down.
				xf = (step if path == own else beside) * xf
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
		var mat := material(path, mesh)
		if mat != null:
			mmi.material_override = mat
		root.add_child(mmi)
	return root
