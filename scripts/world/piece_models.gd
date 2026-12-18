class_name PieceModels
extends RefCounted
## Building pieces drawn from Block's art-pack models instead of their block
## shape (wall panels, doors, the shutter, chimney, pen hurdles and drive
## fences; Block, question 500). A block type names its model with `model` in
## data/blocks.json (a data/textures.json model key, `item.<id>`); the mesher
## leaves those states out and lists them (`pieces` in its result), and
## ChunkRenderer draws them as MultiMeshes from here. Collision, raycasts,
## sealing and support still use the block's shape boxes. Main thread only.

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


## Where a piece's model sits in its block (block-local, the block's corner
## at the origin). Pack models stand on y = 0, centred on x and z, thin in z
## like a north-facing panel: centred in the block (inset middle), against
## its far face (inset flush), or swung open on its hinge like the open
## shape, then turned to the state's facing.
static func xform(state: int, aabb: AABB) -> Transform3D:
	var sname := BlockRegistry.state_name(state)
	var b := Basis.IDENTITY
	var o := CENTRE
	if sname.contains("open=true"):
		b = Basis(Vector3.UP, -PI * 0.5)   # model x runs along z, its depth along -x
		o = Vector3(aabb.end.z, 0.0, -aabb.position.x)
	elif sname.contains("inset=flush"):
		o = Vector3(0.5, 0.0, -aabb.position.z)
	var turn := Basis(Vector3.UP, -PI * 0.5 * float(_turns(sname)))
	return Transform3D(turn * b, turn * (o - CENTRE) + CENTRE)


static func _turns(sname: String) -> int:
	var i := sname.find("facing=")
	if i < 0:
		return 0
	var v := sname.substr(i + 7)
	var e := v.find(",")
	if e < 0:
		e = v.find("]")
	return int(BlockRegistry.FACING_TURNS.get(v.substr(0, e), 0))


## A node of MultiMeshes for a chunk's pieces (the mesher's flat list of x,
## y, z, state), placed in chunk-local space; null when there are none.
static func build(pieces: PackedInt32Array) -> Node3D:
	if pieces.is_empty():
		return null
	var by_path := {}
	for i in range(0, pieces.size(), 4):
		var st := pieces[i + 3]
		var path := path_of(st)
		if path == "":
			continue
		var mesh := ModelMeshes.mesh(path)
		if mesh == null:
			continue
		var xf := xform(st, mesh.get_aabb())
		xf.origin += Vector3(pieces[i], pieces[i + 1], pieces[i + 2])
		if not by_path.has(path):
			by_path[path] = []
		(by_path[path] as Array).append(xf)
	if by_path.is_empty():
		return null
	var root := Node3D.new()
	root.name = "Pieces"
	for path in by_path:
		var xfs: Array = by_path[path]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ModelMeshes.mesh(path)
		mm.instance_count = xfs.size()
		for k in xfs.size():
			mm.set_instance_transform(k, xfs[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		root.add_child(mmi)
	return root
