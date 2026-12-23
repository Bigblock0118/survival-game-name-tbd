class_name GroundGroups
extends RefCounted
## The ground's chunks in the middle distance drawn as one mesh per group of
## GROUP x GROUP chunk columns (Q1550, decided by Block, 2026-12-21: "Merge
## ground chunk meshes"; the draw call pass). Each chunk mesh is a draw of
## its own in every pass, and at High the ground was about 850 of the
## 2,100 draws left after the tree tiles were batched.
##
## The look is unchanged:
## - Near chunks (a group reaching within NEAR_M of the focus) stay their own
##   meshes, so an edit shows as soon as its chunk is meshed again.
## - A chunk's own mesh is hidden by the engine once the camera is further
##   than the view distance from the middle of its bounds (visibility range).
##   A group joins only while every chunk in it is well inside that
##   (JOIN_IN), and goes back to single chunks before any could reach it: the
##   chunks' own meshes are made again a few a frame once one comes within
##   SPLIT_IN of it, and swapped in at once (SPLIT_NOW at the latest), so a
##   joined group draws exactly the chunks the engine would. The outer ring
##   is never joined, so the view's edge still cuts off chunk by chunk.
## - Water stays on the chunk's own node (it is sorted by its node); a joined
##   chunk's node keeps only its water surface, with the whole chunk's bounds
##   (`custom_aabb`), so it is hidden and sorted as before.
##
## Chunks the camera can't see (ChunkCulling) are left out of a group's mesh
## (question 1552, decided by Block, 2026-12-21: build it now): they go in a
## second, shadow-only mesh (`_hidden_nodes`, one more draw in the shadow pass
## for a group that has any), so the passes the camera sees draw only what it
## can see, as for single chunks, and the shadows stay. A search that changes
## which of a group's chunks are hidden joins it again (`changed`); until the
## new mesh is in, a chunk that came into sight while in the shadow-only mesh
## is drawn by drawing that whole mesh normally (`reveal`), so nothing seen is
## ever missing.
##
## Joining copies the chunks' opaque arrays into one on a worker thread
## (`join`, static, packed arrays only); the main thread only uploads it.
## While a group is being joined again (a chunk in it changed), it keeps its
## old mesh. A joined chunk's own opaque mesh is let go (the graphics card
## holds the ground once), so the renderer keeps the arrays of the chunks in
## groups that are joined or could join soon (`keeps`), about 40 % of them
## at High; a chunk further out is meshed again when its group wants to join.

const GROUP := 4                  # chunk columns per group edge (64 m)
const NEAR_M := 48.0              # groups reaching this close to the focus stay single chunks
const JOIN_IN := 40.0             # join when every chunk's middle is this far inside the view distance
const SPLIT_IN := 16.0            # start making the chunks' own meshes again when one is within this of it
const SPLIT_NOW := 4.0            # and split at once, ready or not, within this
const RECHECK_M := 4.0            # camera movement that checks the groups again (no more than SPLIT_NOW)
const SPLIT_MESHES := 12          # chunk meshes made again a frame for a split
const KEEP_M := 16.0              # arrays are kept for groups this much beyond the joining distance
const MAX_BUILDING := 2           # joins on the workers at once (they share them with the chunk mesher)
const MAX_SWAPS := 2              # finished joins uploaded in a frame
const SETTLE_MS := 300            # a group joins again only once its chunks stopped changing this long
const HIDDEN_SETTLE_MS := 5000    # and for a change in which of its chunks are hidden, once that stopped changing this long (walking changes it at every chunk crossed; question 1552)

## Group -> {chunk coord -> middle of its mesh's bounds (world)}: chunks that
## have an opaque surface.
var _chunks := {}
## Group -> MeshInstance3D drawing its joined chunks.
var _nodes := {}
## Group -> {chunk coord -> true}: the chunks its node draws (their own nodes
## show only water).
var drawn := {}
## Group -> {chunk coord -> true}: the chunks of `drawn` that are in its
## shadow-only mesh (hidden from the camera when it was joined).
var hidden_in := {}
## Group -> MeshInstance3D (a child of its node) drawing those for shadows only.
var _hidden_nodes := {}
var _want := {}                   # group -> true: should be joined
var _dirty := {}                  # group -> msec of its last change: join again once settled
var _seen_dirty := {}             # group -> msec of its last change in which chunks are hidden: join again once settled (hidden_settle_ms)
var hidden_settle_ms := HIDDEN_SETTLE_MS
var _building := {}               # group -> task id
var _results := []                # [group, arrays, members] from the workers
var _mutex := Mutex.new()
var _cam := Vector3(INF, INF, INF)
var _view := -1.0
var _keep := {}                   # group -> true: its chunks keep their arrays
var checked := false              # a check has run (before it, every chunk keeps its arrays)


static func group_of(cc: Vector3i) -> Vector2i:
	return Vector2i(floori(float(cc.x) / GROUP), floori(float(cc.z) / GROUP))


## A chunk with an opaque surface whose middle is `mid`, or none (`mid` null).
func set_chunk(cc: Vector3i, mid: Variant) -> void:
	var g := group_of(cc)
	if mid == null:
		if _chunks.has(g):
			(_chunks[g] as Dictionary).erase(cc)
			if (_chunks[g] as Dictionary).is_empty():
				_chunks.erase(g)
	else:
		if not _chunks.has(g):
			_chunks[g] = {}
		_chunks[g][cc] = mid
	if _want.has(g):
		_dirty[g] = Time.get_ticks_msec()


func is_drawn(cc: Vector3i) -> bool:
	var g := group_of(cc)
	return drawn.has(g) and (drawn[g] as Dictionary).has(cc)


## Chunks drawn by groups' shadow-only meshes.
func hidden_joined_count() -> int:
	var n := 0
	for g in hidden_in:
		n += (hidden_in[g] as Dictionary).size()
	return n


## A chunk of a joined group changed whether the camera can see it: the
## group is joined again (its chunks sorted again into seen and hidden) once
## no such change came for `hidden_settle_ms`, so a walk, which changes
## them at every chunk crossed, doesn't join groups again and again; the
## renderer draws a chunk come into sight at once meanwhile.
func changed(g: Vector2i) -> void:
	if _want.has(g):
		_seen_dirty[g] = Time.get_ticks_msec()


func group_count() -> int:
	return _nodes.size()


func joined_chunk_count() -> int:
	var n := 0
	for g in drawn:
		n += (drawn[g] as Dictionary).size()
	return n


## Which groups should be joined, from the camera (`cam`, the engine's
## visibility ranges are measured from it) and the focus (near ring).
## Returns [groups to split now, groups to start splitting].
func check(cam: Vector3, focus: Vector3, view: float) -> Array:
	var now: Array = []
	var soon: Array = []
	if cam.distance_to(_cam) < RECHECK_M and view == _view:
		return [now, soon]
	_cam = cam
	_view = view
	checked = true
	_keep.clear()
	for g in _chunks:
		var far := 0.0
		for cc in _chunks[g]:
			far = maxf(far, cam.distance_to(_chunks[g][cc]))
		var x0 := float(g.x * GROUP * VoxelDefs.CHUNK)
		var z0 := float(g.y * GROUP * VoxelDefs.CHUNK)
		var w := float(GROUP * VoxelDefs.CHUNK)
		var dx := maxf(0.0, maxf(x0 - focus.x, focus.x - (x0 + w)))
		var dz := maxf(0.0, maxf(z0 - focus.z, focus.z - (z0 + w)))
		var near := sqrt(dx * dx + dz * dz) < NEAR_M
		if far <= view - JOIN_IN + KEEP_M:
			_keep[g] = true
		if far > view - SPLIT_NOW:
			if _want.has(g) or drawn.has(g):
				_want.erase(g)
				_dirty.erase(g)
				_seen_dirty.erase(g)
				now.append(g)
		elif near or far > view - SPLIT_IN:
			if _want.has(g) or drawn.has(g):
				_want.erase(g)
				_dirty.erase(g)
				_seen_dirty.erase(g)
				soon.append(g)
		elif not _want.has(g) and far <= view - JOIN_IN:
			_want[g] = true
			_dirty[g] = Time.get_ticks_msec() - SETTLE_MS   # may join at once
	for g in drawn.keys():
		if not _chunks.has(g):
			_want.erase(g)
			_dirty.erase(g)
			_seen_dirty.erase(g)
			now.append(g)
	return [now, soon]


## True if the chunks of group `g` keep their arrays (it is joined, about to
## join or split, or could join soon).
func keeps(g: Vector2i) -> bool:
	return not checked or _keep.has(g) or _want.has(g) or drawn.has(g)


## A check from wherever the camera is next time.
func recheck() -> void:
	_cam = Vector3(INF, INF, INF)


## Groups to join now: not being joined already, and none of their chunks
## changed in the last SETTLE_MS (chunks streaming in, or meshed again for
## their arrays, would each join the whole group again); `room()` of them
## can start.
func to_build() -> Array:
	var out: Array = []
	var now := Time.get_ticks_msec()
	# A group whose last chunk went (let go while far, or meshed again with
	# no ground) has nothing to join: forget its marks until a chunk comes
	# back, or it was read for chunks it no longer has every frame (a script
	# error after jumping back to a place seen before, 2026-12-22). A group
	# still drawn is split by the next `check`.
	for g in _dirty.keys():
		if not _chunks.has(g):
			_dirty.erase(g)
	for g in _seen_dirty.keys():
		if not _chunks.has(g):
			_seen_dirty.erase(g)
	for g in _dirty:
		if not _building.has(g) and now - int(_dirty[g]) >= SETTLE_MS:
			out.append(g)
	for g in _seen_dirty:
		if not _building.has(g) and not _dirty.has(g) and now - int(_seen_dirty[g]) >= hidden_settle_ms:
			out.append(g)
	return out


func room() -> int:
	return MAX_BUILDING - _building.size()


## Join group g on a worker: `parts` ([chunk origin, arrays]) the camera can
## see and `hidden_parts` it can't, into a mesh each; `members` every chunk
## joined and `hidden` those of `hidden_parts`.
func start(g: Vector2i, parts: Array, members: Dictionary, hidden_parts: Array = [], hidden: Dictionary = {}) -> void:
	_dirty.erase(g)
	_seen_dirty.erase(g)
	var origin := Vector3(g.x * GROUP * VoxelDefs.CHUNK, 0, g.y * GROUP * VoxelDefs.CHUNK)
	var job := func() -> void:
		var arrays := join(parts, origin)
		var harrays := join(hidden_parts, origin)
		_mutex.lock()
		_results.append([g, arrays, members, harrays, hidden])
		_mutex.unlock()
	_building[g] = WorkerThreadPool.add_task(job, false, "join ground")


## Finished joins, at most MAX_SWAPS a frame: [group, arrays, members,
## hidden arrays, hidden members], for groups still wanted.
func take_results() -> Array:
	_mutex.lock()
	var res := _results.slice(0, MAX_SWAPS)
	_results = _results.slice(MAX_SWAPS)
	_mutex.unlock()
	var out: Array = []
	for r in res:
		var g: Vector2i = r[0]
		if _building.has(g):
			WorkerThreadPool.wait_for_task_completion(_building[g])
			_building.erase(g)
		if _want.has(g):
			out.append(r)
	return out


func wait_all() -> void:
	for g in _building:
		WorkerThreadPool.wait_for_task_completion(_building[g])
	_building.clear()


## One opaque surface from the chunks' own (`parts`: [chunk origin, arrays]),
## its vertices measured from `origin`. Worker thread: packed arrays only.
static func join(parts: Array, origin: Vector3) -> Array:
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uu := PackedVector2Array()
	var ii := PackedInt32Array()
	for p in parts:
		var a: Array = p[1]
		var base := vv.size()
		var at: Vector3 = p[0]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		vv.append_array(Transform3D(Basis.IDENTITY, at - origin) * v)
		nn.append_array(a[Mesh.ARRAY_NORMAL])
		cc.append_array(a[Mesh.ARRAY_COLOR])
		uu.append_array(a[Mesh.ARRAY_TEX_UV])
		var src: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var n0 := ii.size()
		ii.resize(n0 + src.size())
		for k in src.size():
			ii[n0 + k] = src[k] + base
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vv
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_COLOR] = cc
	out[Mesh.ARRAY_TEX_UV] = uu
	out[Mesh.ARRAY_INDEX] = ii
	return out
