class_name ChunkCulling
extends RefCounted
## Which chunks the camera can't see, kept up to date for ChunkRenderer
## (question 1623, decided by Block, 2026-12-21: build the face-connection
## search now). The search itself is ChunkVisibility.search_grid.
##
## - The mesher works out each chunk's face connections on its worker thread
##   (result "conn"); chunks it skips are open all through when all air and
##   closed when all opaque (`set_conn`).
## - When the camera enters another chunk, or now and then while chunks
##   change (`SEARCH_EVERY_MS`), the connections of the chunks around the
##   camera (out to the view distance) are handed to a worker thread as one
##   packed grid; it searches from the camera's chunk and returns the chunks
##   whose reach changed since the last search.
## - The chunks next to the camera's own (one chunk every way) always count
##   as seen, so a search a frame or two behind the camera never hides what
##   is right beside it.

const SEARCH_EVERY_MS := 1000     # a search for changed chunks at most this often
const H := VoxelWorld.SIZE_CHUNKS.y   # chunk heights in the world

var _cols := {}                   # Vector2i column -> PackedInt32Array(H) of conn (ALL where unknown)
var _hidden := {}                 # Vector3i -> true: the last search didn't reach it
var _dirty := false               # a chunk's connections changed since the last search
var _cam := Vector3i(-99999, -99999, -99999)   # camera chunk of the last search
var _last_ms := -100000
var _task := -1
var _result: Array = []           # [changes] from the worker
var _mutex := Mutex.new()
var _grid := PackedByteArray()    # last search's reach, and its corner column and width
var _grid_o := Vector2i.ZERO
var _grid_w := 0
var searches := 0


static func cam_chunk(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / VoxelDefs.CHUNK), clampi(floori(p.y / VoxelDefs.CHUNK), 0, H - 1), floori(p.z / VoxelDefs.CHUNK))


func set_conn(cc: Vector3i, conn: int) -> void:
	if cc.y < 0 or cc.y >= H:
		return
	var col := Vector2i(cc.x, cc.z)
	var a: PackedInt32Array
	if _cols.has(col):
		a = _cols[col]
	else:
		a = PackedInt32Array()
		a.resize(H)
		a.fill(ChunkVisibility.ALL)
	if a[cc.y] == conn:
		return
	a[cc.y] = conn
	_cols[col] = a
	_dirty = true


## True if chunk `cc` can't be seen from the camera's chunk `cam`.
func hidden(cc: Vector3i, cam: Vector3i) -> bool:
	if not _hidden.has(cc):
		return false
	return absi(cc.x - cam.x) > 1 or absi(cc.y - cam.y) > 1 or absi(cc.z - cam.z) > 1


## Start a search when needed and take in a finished one. Returns the chunks
## whose seen state may have changed (their nodes are set again).
func step(cam_pos: Vector3, view: float) -> Array:
	var out: Array = []
	var cam := cam_chunk(cam_pos)
	if cam != _cam:
		# The chunks next to the old and new camera chunk change their override.
		for c in [_cam, cam]:
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var cc: Vector3i = c + Vector3i(dx, dy, dz)
						if _hidden.has(cc):
							out.append(cc)
	_mutex.lock()
	var res: Array = _result
	_result = []
	_mutex.unlock()
	if not res.is_empty():
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_grid = res[1]
		_grid_o = res[2]
		_grid_w = res[3]
		var ch: PackedInt32Array = res[0]
		var k := 0
		while k < ch.size():
			Crumb.n = 123
			var cc := Vector3i(ch[k], ch[k + 1], ch[k + 2])
			if ch[k + 3] == 1:
				_hidden[cc] = true
			else:
				_hidden.erase(cc)
			out.append(cc)
			k += 4
	var now := Time.get_ticks_msec()
	if _task < 0 and (cam != _cam or _dirty and now - _last_ms >= SEARCH_EVERY_MS):
		_start(cam, view)
		_last_ms = now
	return out


func _start(cam: Vector3i, view: float) -> void:
	_cam = cam
	_dirty = false
	searches += 1
	var r := int(ceil(view / VoxelDefs.CHUNK)) + 1
	var w := 2 * r + 1
	var o := Vector2i(cam.x - r, cam.z - r)
	var cols: Array = []
	cols.resize(w * w)
	for z in w:
		for x in w:
			var col := Vector2i(o.x + x, o.y + z)
			if _cols.has(col):
				cols[x + z * w] = _cols[col]
	var prev := _grid
	var po := _grid_o
	var pw := _grid_w
	var sy := cam.y
	_task = WorkerThreadPool.add_task(func() -> void:
		var res := ChunkCulling.search(cols, w, o, sy, prev, po, pw)
		_mutex.lock()
		_result = res
		_mutex.unlock(), false, "chunk culling")


## The worker's part: pack the columns into a grid, search it from its middle
## column at height `sy`, and list what changed. Static, locals only.
static func search(cols: Array, w: int, o: Vector2i, sy: int, prev: PackedByteArray, po: Vector2i, pw: int) -> Array:
	var conn := PackedInt32Array()
	conn.resize(w * w * H)
	conn.fill(ChunkVisibility.ALL)
	for i in cols.size():
		if cols[i] == null:
			continue
		var a: PackedInt32Array = cols[i]
		for y in H:
			conn[i + y * w * w] = a[y]
	var r := (w - 1) / 2
	var reach := ChunkVisibility.search_grid(conn, w, H, r, sy, r)
	return [ChunkVisibility.changes(prev, po, pw, reach, o, w, H), reach, o, w]


func hidden_count() -> int:
	return _hidden.size()


## Forget every result (culling turned off): returns the chunks that were hidden.
func clear() -> Array:
	var out: Array = _hidden.keys()
	_hidden.clear()
	_grid = PackedByteArray()
	_grid_w = 0
	_cam = Vector3i(-99999, -99999, -99999)
	return out


func wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_mutex.lock()
		_result = []
		_mutex.unlock()
