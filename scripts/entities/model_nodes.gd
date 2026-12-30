class_name ModelNodes
extends RefCounted
## Close-up models drawn so that the renderer can leave out each part on its
## own (Block, question 3500, 2026-12-23). A MultiMesh is drawn whole into
## each split of the sun's shadow map and by the camera, the things behind
## the camera too, and EntityViews kept one per model for everything within
## reach. In thick forest the close-up pack trees were 65 to 80 % of the
## shadow pass (`docs/report/2026-12-23-low-sun-snow-measure.md`).
##
## - A pack tree is one MeshInstance3D each: the renderer still draws the
##   trees of one mesh as one instanced draw, but culls each tree.
## - A plant or ground item (a stone, a stick) keeps its MultiMesh, which
##   carries each instance's fade band (ModelFade), but one per CELL_M
##   square instead of one per model: about as few triangles as one node
##   each, for a few more draws, with no shader change.
## On lavapipe in thick forest the shadow pass fell from 7.44 to 4.60 M
## triangles and the camera's from 5.78 to 4.34 M, with the same picture.
##
## The model's own MultiMeshInstance3D stays as the holder of its mesh,
## shadow setting and trunk step (`girth_k`), with no instances; what is
## drawn is here, under the same parent, so the transforms are the same.

## Instance parameters copied from the model's holder onto each tree.
const PARAMS := ["girth_k"]
## The square a plant or item MultiMesh covers (metres).
const CELL_M := 16.0

var parent: Node3D
var riders := {}   # near MultiMesh -> floating slots
var _lists := {}   # model path -> {cell: the entries it was last given} (plants, items)
var _pools := {}   # model path -> Array of MeshInstance3D (trees) or {cell: MultiMeshInstance3D} (plants, items)


func _init(p: Node3D) -> void:
	parent = p


## Draws pack tree holder `mi` (model `path`) at transforms `xfs`, one node
## each, reusing the nodes drawn last time; none when `xfs` is empty.
func place(path: String, mi: MultiMeshInstance3D, xfs: Array) -> void:
	var pool: Array = _pools.get(path, [])
	while pool.size() > xfs.size():
		(pool.pop_back() as Node).queue_free()
	while pool.size() < xfs.size():
		var n := MeshInstance3D.new()
		n.mesh = mi.multimesh.mesh
		n.cast_shadow = mi.cast_shadow
		for k in PARAMS:
			var v: Variant = mi.get_instance_shader_parameter(k)
			if v != null:
				n.set_instance_shader_parameter(k, v)
		parent.add_child(n)
		pool.append(n)
	for i in xfs.size():
		(pool[i] as MeshInstance3D).transform = xfs[i]
	if pool.is_empty():
		_pools.erase(path)
	else:
		_pools[path] = pool


## Draws plant or item holder `mi` (model `path`, custom data and colours)
## at `entries` ([Transform3D, colour, band], as EntityViews._pack takes
## them), one MultiMesh per CELL_M square, reusing last time's. A square
## whose entries are the ones it has is left alone: as the camera moves,
## only the squares at the edge of its reach change.
func place_cells(path: String, mi: MultiMeshInstance3D, entries: Array) -> void:
	var by_cell := {}
	for en in entries:
		var o: Vector3 = (en[0] as Transform3D).origin
		var c := Vector2i(floori(o.x / CELL_M), floori(o.z / CELL_M))
		if not by_cell.has(c):
			by_cell[c] = []
		(by_cell[c] as Array).append(en)
	var pool: Dictionary = _pools.get(path, {})
	for c in pool.keys():
		if not by_cell.has(c):
			riders.erase((pool[c] as MultiMeshInstance3D).multimesh)
			(pool[c] as Node).queue_free()
			pool.erase(c)
	var had: Dictionary = _lists.get(path, {})
	for c in by_cell:
		var cm: MultiMeshInstance3D = pool.get(c)
		if cm == null:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.use_colors = true
			mm.mesh = mi.multimesh.mesh
			cm = MultiMeshInstance3D.new()
			cm.multimesh = mm
			cm.cast_shadow = mi.cast_shadow
			parent.add_child(cm)
			pool[c] = cm
		var list: Array = by_cell[c]
		if had.has(c) and had[c] == list:
			continue
		cm.cast_shadow = mi.cast_shadow if ShadowCasting.any_tall(mi.multimesh.mesh, list) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cm.multimesh.instance_count = list.size()
		cm.multimesh.buffer = EntityViews._pack(list)
		var moving := FloatingItems.slots(list)
		if moving.is_empty():
			riders.erase(cm.multimesh)
		else:
			riders[cm.multimesh] = moving
	if pool.is_empty():
		_pools.erase(path)
		_lists.erase(path)
	else:
		_pools[path] = pool
		_lists[path] = by_cell


## How many of model `path` are drawn.
func count(path: String) -> int:
	var pool: Variant = _pools.get(path)
	if pool is Array:
		return (pool as Array).size()
	var n := 0
	if pool is Dictionary:
		for c in pool:
			n += ((pool as Dictionary)[c] as MultiMeshInstance3D).multimesh.instance_count
	return n


## How many things are drawn, every model.
func total() -> int:
	var n := 0
	for path in _pools:
		n += count(path)
	return n


## The nodes drawing model `path` (trees' MeshInstance3Ds, or the plant or
## item model's MultiMeshInstance3Ds).
func nodes_of(path: String) -> Array:
	var pool: Variant = _pools.get(path)
	if pool is Dictionary:
		return (pool as Dictionary).values()
	return pool if pool is Array else []


## The Shadows option: model `path` casts shadows or not.
func set_shadow(path: String, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	for n in nodes_of(path):
		(n as GeometryInstance3D).cast_shadow = mode
