class_name BuildSiteViews
extends RefCounted
## How a big thing put up piece by piece is drawn (BuildSites; Block,
## question 109104 and the plan of 2026-12-29). The finished thing's own model
## is cut up: every face goes to the pole, board or lashing of
## data/hand_moves/big.json it lies nearest, so what is set looks exactly as it
## will when the thing stands, and what is still to come is the same faces
## see-through. The cut meshes are made once a recipe and shared.
## Looks only: nothing here reads or changes game state.

const META := "survival_build_site_pieces"
const FAKE_ID := -7109   # the finished thing the model is taken from: never a real entity
const NEAR_M := 0.02     # a face further than this from every part goes to the stage's "rest"
const MESH_USEC := 2000  # making the pieces' meshes, a frame
const RIB_M := 0.02      # cells of what is drawn here
const SMALL_M := 0.09    # a face this small is not split between two parts
const POLE := [Color8(118, 88, 60), Color8(98, 72, 50), Color8(140, 106, 72)]
const WITHY := [Color8(150, 118, 72), Color8(128, 98, 58)]
const TONES := {"poles": POLE, "withies": WITHY, "stone": [Color8(186, 178, 162), Color8(170, 162, 148), Color8(200, 192, 176)],
	"copper": [Color8(196, 122, 70), Color8(182, 108, 60)], "leather": [Color8(134, 92, 60), Color8(120, 80, 52)]}   # "draw" in the data
const FAINT := Color(1.0, 1.0, 1.0, 0.1)      # what comes later
const NEXT := Color(1.0, 0.8, 0.3, 0.42)      # what goes in now


## The finished thing of layout `key` (BuildParts.key) as EntityViews draws it,
## its foot at the origin.
static func finished(ev: EntityViews, key: String) -> Node3D:
	var item := str(GameData.recipe(key.get_slice("|", 0))["output"])
	var site: Dictionary = BuildParts.craft(key)["site"]
	var root := Node3D.new()
	if bool(site.get("bench", false)):
		for at: Array in site.get("copies", [[0, 0, 0]]):
			var one := MeshInstance3D.new()
			one.mesh = VoxelItems.mesh(item)
			one.position = Vector3(at[0], at[1], at[2])
			root.add_child(one)
		return root
	if site.has("as"):
		_machine(ev, key, site, Quality.make_stack(item), root)
		return root
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	var st := Quality.make_stack(item)
	var got: Material = null
	if DryingRacks.is_rack_item(item):
		StorageMeshes._rack_mesh(ev, {"id": FAKE_ID, "type": "rack", "pos": Vector3.ZERO, "rack": st, "stacks": []}, root, mat)
	elif Compost.is_bin_item(item):
		got = PieceMeshes.compost_mesh(ev, {"id": FAKE_ID, "type": "compost", "pos": Vector3.ZERO, "item": st}, root, mi, mat)
	else:
		got = StorageMeshes._storage_mesh(ev, {"id": FAKE_ID, "type": "storage", "pos": Vector3.ZERO, "item": st}, root, mi, mat)
		ev._animals.erase(FAKE_ID)
		ev._hauler_look.erase(FAKE_ID)
	if mi.mesh != null:
		mi.material_override = got if got != null else (mat if mi.mesh.get_surface_count() > 0 and mi.mesh.surface_get_material(0) == null else null)
		root.add_child(mi)
	else:
		mi.free()
	return root


## A machine or mill, drawn by its own system at yaw 0 and standing still.
static func _machine(ev: EntityViews, key: String, site: Dictionary, st: Dictionary, root: Node3D) -> void:
	var e := {"id": FAKE_ID, "pos": Vector3.ZERO, "yaw": 0.0, "axis": "x", "side": [1, 0], "w": 0.0, "load": {}, "mid": {}, "done": [], "stack": st}
	e.merge(site["as"], true)
	if site.has("hub"):
		var at := key.get_slice("|", 1).split_floats(",") if key.contains("|") else PackedFloat64Array([site["hub"][1], site["hub"][2]])
		e["hub"] = Vector3(0, at[0], at[1])
	var mi := MeshInstance3D.new()
	var got := Systems.mesh(ev, e, root, mi, StandardMaterial3D.new())
	if mi.mesh != null:
		mi.material_override = got
		root.add_child(mi)
	else:
		mi.free()
	for s in Systems.view_scripts():
		var v = ev.system_view(s)
		if v.has_method("forget"):
			v.forget(FAKE_ID)


# --- the cut ----------------------------------------------------------------------

## The pieces of layout `rid` (BuildParts.key): {key: Mesh}. A key is "p:STAGE:PART" for
## what is set into place and "m:STAGE:MARK" for what shows once that mark is
## worked. All at once, for tests and pictures; play asks `ready` first.
static func pieces(ev: EntityViews, rid: String) -> Dictionary:
	while not ready(ev, rid):
		var job: Dictionary = _cache()[rid]
		if job.has("task") and not job.has("cut"):
			OS.delay_msec(1)
	return _cache()[rid]["meshes"]


static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)


## True once the pieces are there. Asked every frame until then: the model is
## taken apart on a worker thread and its meshes are made a few a frame, since
## cutting a boat's 16,000 faces at once is a long frame.
static func ready(ev: EntityViews, rid: String) -> bool:
	var all := _cache()
	if not all.has(rid):
		var whole := finished(ev, rid)
		var mats := []
		var work := []
		_gather(whole, Transform3D.IDENTITY, owners(rid), work, mats)
		whole.free()
		_drawn(rid, work, mats)
		var got := {}
		all[rid] = {"mats": mats, "got": got, "meshes": {}, "task": WorkerThreadPool.add_task(_cut_all.bind(work, got))}
		return false
	var job: Dictionary = all[rid]
	if job.has("done"):
		return true
	if not job.has("cut"):
		if not WorkerThreadPool.is_task_completed(int(job["task"])):
			return false
		WorkerThreadPool.wait_for_task_completion(int(job["task"]))
		job["cut"] = true
	var t0 := Time.get_ticks_usec()
	var left: Dictionary = job["got"]
	for key: String in left.keys():
		job["meshes"][key] = _mesh(left[key], job["mats"])
		left.erase(key)
		if Time.get_ticks_usec() - t0 > MESH_USEC:
			return false
	job["done"] = true
	return true


## One piece's groups ([material index, vertices, normals, colours, uvs]) as a mesh.
static func _mesh(groups: Array, mats: Array) -> ArrayMesh:
	var by := {}
	for g: Array in groups:
		if not by.has(g[0]):
			by[g[0]] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
		for w in 4:
			by[g[0]][w].append_array(g[w + 1])
	var m := ArrayMesh.new()
	for k: int in by:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = by[k][0]
		arrays[Mesh.ARRAY_NORMAL] = by[k][1]
		arrays[Mesh.ARRAY_COLOR] = by[k][2]
		arrays[Mesh.ARRAY_TEX_UV] = by[k][3]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(m.get_surface_count() - 1, mats[k])
	return m


## Everything that can own a face: {"key" or "stage" (a tie: its marks share
## it), "part", "box", "rest", "of"}.
static func owners(rid: String) -> Array:
	var out := []
	for i in (BuildParts.craft(rid)["stages"] as Array).size():
		var sg := BuildParts.stage(rid, i)
		var ps: Array = sg.get("set", [])
		for j in ps.size():
			if not (ps[j] as Dictionary).has("draw"):
				out.append(_owner(ps[j], "p:%d:%d" % [i, j], i, PackedVector3Array()))
		for t: Dictionary in sg.get("ties", []):
			if not t.has("draw"):
				out.append(_owner(t, "", i, BuildParts.marks(rid, i)))
	return out


static func _owner(p: Dictionary, key: String, stage: int, marks: PackedVector3Array) -> Dictionary:
	return {"key": key, "stage": stage, "marks": marks, "part": p, "rest": bool(p.get("rest", false)), "of": p.get("of", []),
		"box": BuildParts.part_box(p).grow(NEAR_M)}


## Which of `own` the point `p` of a face belongs to.
static func key_at(own: Array, p: Vector3) -> String:
	var best := {}
	var best_d := INF
	var rest := {}
	for o: Dictionary in own:
		if bool(o["rest"]):
			rest = o
		elif (o["box"] as AABB).has_point(p):
			var d := BuildParts.distance(o["part"], p)
			if d < best_d:
				best_d = d
				best = o
	if best_d > NEAR_M:
		if not rest.is_empty():
			best = rest
		else:
			for o: Dictionary in own:
				var d := BuildParts.distance(o["part"], p)
				if d < best_d:
					best_d = d
					best = o
	if best.is_empty():
		return ""
	if str(best["key"]) != "":
		return str(best["key"])
	var marks: PackedVector3Array = best["marks"]
	var k := 0
	for m in marks.size():
		if marks[m].distance_squared_to(p) < marks[k].distance_squared_to(p):
			k = m
	return "m:%d:%d" % [int(best["stage"]), k]


## Every surface under `n` with the parts it can go to, as one job for a
## worker: [arrays, transform, material index, owners]. Main thread.
static func _gather(n: Node, up: Transform3D, own: Array, work: Array, mats: Array) -> void:
	if n.is_queued_for_deletion() or (n is Node3D and not (n as Node3D).visible):
		return
	var xf := up * (n as Node3D).transform if n is Node3D else up
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null:
		var mine := own.filter(func(o: Dictionary) -> bool: return (o["of"] as Array).any(func(w: String) -> bool: return str(mi.name).begins_with(w)))
		if mine.is_empty():
			mine = own.filter(func(o: Dictionary) -> bool: return (o["of"] as Array).is_empty())
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override if mi.material_override != null else mi.get_active_material(s)
			if mi.mesh.has_meta(SpinParts.STILL):
				mat = mi.mesh.get_meta(SpinParts.STILL)   # a wheel stands still while it is built
			work.append([mi.mesh.surface_get_arrays(s), xf, _mat(mats, mat), mine if not mine.is_empty() else own])
	for c in n.get_children():
		_gather(c, xf, own, work, mats)


static func _mat(mats: Array, m: Material) -> int:
	if not mats.has(m):
		mats.append(m)
	return mats.find(m)


## On a worker thread: only its own arrays and static functions.
static func _cut_all(work: Array, out: Dictionary) -> void:
	for w: Array in work:
		if w[1] is Array:
			_cut(_rod_arrays(w[0], w[1]), Transform3D.IDENTITY, w[2], w[3], out)
		else:
			_cut(w[0], w[1], w[2], w[3], out)


static func _cut(arrays: Array, xf: Transform3D, mat: int, own: Array, out: Dictionary) -> void:
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var cs := PackedColorArray()
	if arrays[Mesh.ARRAY_COLOR] != null:
		cs = arrays[Mesh.ARRAY_COLOR]
	var us := PackedVector2Array()
	if arrays[Mesh.ARRAY_TEX_UV] != null:
		us = arrays[Mesh.ARRAY_TEX_UV]
	var ix := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		ix = arrays[Mesh.ARRAY_INDEX]
	else:
		ix = PackedInt32Array(range(vs.size()))
	var at := {}      # cell: key, since the two faces of a square lie together
	var bins := {}    # key: [material index, vertices, normals, colours, uvs]
	for t in ix.size() / 3:
		var tri := []
		for j in 3:
			var q := ix[t * 3 + j]
			tri.append([xf * vs[q], (xf.basis * ns[q]).normalized(), cs[q] if not cs.is_empty() else Color.WHITE, us[q] if not us.is_empty() else Vector2.ZERO])
		_share(tri, mat, own, at, bins, 0)
	for k in bins:
		if not out.has(k):
			out[k] = []
		(out[k] as Array).append(bins[k])


## One face to the part it lies on; a long one across two parts is halved.
static func _share(tri: Array, mat: int, own: Array, at: Dictionary, bins: Dictionary, deep: int) -> void:
	var a: Vector3 = tri[0][0]
	var b: Vector3 = tri[1][0]
	var c: Vector3 = tri[2][0]
	var mid := (a + b + c) / 3.0
	var cell := Vector3i((mid / 0.015).floor())
	if not at.has(cell):
		at[cell] = key_at(own, mid)
	var key: String = at[cell]
	var e := [a.distance_to(b), b.distance_to(c), c.distance_to(a)]
	var far: float = e.max()
	if far > SMALL_M and deep < 9:
		for p: Vector3 in [a.lerp(mid, 0.12), b.lerp(mid, 0.12), c.lerp(mid, 0.12)]:
			if key_at(own, p) == key:
				continue
			var i := e.find(far)
			var j := (i + 1) % 3
			var o := (i + 2) % 3
			var h := []
			for w in 4:
				h.append(tri[i][w] + (tri[j][w] - tri[i][w]) * 0.5)
			_share([tri[i], h, tri[o]], mat, own, at, bins, deep + 1)
			_share([h, tri[j], tri[o]], mat, own, at, bins, deep + 1)
			return
	if not bins.has(key):
		bins[key] = [mat, PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
	var into: Array = bins[key]
	for v: Array in tri:
		for w in 4:
			into[w + 1].append(v[w])


## Parts the finished model hides (a hide boat's ribs and keel), drawn as
## plain rods until the thing is done.
## So are the rough stands under a piece worked before what will carry it is
## there ("props"): their key says until which stage they stand.
static func _drawn(rid: String, work: Array, mats: Array) -> void:
	for p: Dictionary in BuildParts.craft(rid)["site"].get("props", []):
		_draw(p, "x:%d:0" % int(p["until"]), work, mats)
	for i in (BuildParts.craft(rid)["stages"] as Array).size():
		var sg := BuildParts.stage(rid, i)
		var pts := BuildParts.marks(rid, i)
		var ps: Array = sg.get("set", [])
		for j in ps.size():
			if (ps[j] as Dictionary).has("draw"):
				_draw(ps[j], "p:%d:%d" % [i, j], work, mats)
		for t: Dictionary in sg.get("ties", []):
			if t.has("draw"):
				var mid := BuildParts.part_box(t).get_center()
				var k := 0
				for m in pts.size():
					if pts[m].distance_squared_to(mid) < pts[k].distance_squared_to(mid):
						k = m
				_draw(t, "m:%d:%d" % [i, k], work, mats)


## A part the finished model doesn't show, as a job for the worker: its rods
## filled in cells there, since a boat's ribs take 50 ms.
static func _draw(p: Dictionary, key: String, work: Array, mats: Array) -> void:
	var one := VoxelShapes.new(RIB_M)
	one.put(Vector3i.ZERO, POLE)
	var tones: Array = TONES.get(str(p.get("draw", "poles")), POLE)
	work.append([((p.get("rods", []) as Array) + (p.get("boxes", []) as Array)).duplicate(true), tones.duplicate(), _shape_mat(mats, one), [_owner(p, key, 0, PackedVector3Array())]])


static func _shape_mat(mats: Array, one: VoxelShapes) -> int:
	return _mat(mats, one.mesh().surface_get_material(0))


## On a worker thread: rods filled in cells, as a surface's arrays.
static func _rod_arrays(rods: Array, tones: Array) -> Array:
	var g := VoxelShapes.new(RIB_M)
	for r: Array in rods:
		if r.size() == 6:
			g.box(Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]), tones)
			continue
		g.rod(Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]), float(r[6]), tones)
	var seen := {}
	for k: Vector3i in g.cells:
		seen[k] = VoxelItems.seen(g.cells[k])
	return VoxelItems._grid_arrays(seen, RIB_M, Vector3.ZERO, true)


# --- drawing one -------------------------------------------------------------------

## The keys of site `e`: {"done": [...], "next": [...], "later": [...]}.
static func shown(e: Dictionary, keys: Array) -> Dictionary:
	var now := int(e.get("stage", 0))
	var did := HandMoves.done(e, int(e.get("hits", 0)), int(Crafting.current_stage(e).get("hits", 0)))
	var here: Array = e.get("set", [])
	var out := {"done": [], "next": [], "later": []}
	for k: String in keys:
		var w := k.split(":")
		if w.size() < 3:
			continue
		var i := int(w[1])
		if w[0] == "x":
			if now <= i:
				out["done"].append(k)
			continue
		if w[0] == "p" and now > int((BuildParts.sets(BuildParts.key(e), i)[int(w[2])] as Dictionary).get("until", now)):
			continue   # it is in its real place by now
		var on := i < now or (i == now and (here if w[0] == "p" else did).has(int(w[2])))
		out["done" if on else ("next" if i == now else "later")].append(k)
	return out


## Site `e` as it stands now, turned the way it faces, into `root`: a node for
## each piece, all sharing the recipe's meshes, so a stroke only makes nodes.
static func draw(ev: EntityViews, e: Dictionary, root: Node3D) -> void:
	if not ready(ev, BuildParts.key(e)):
		var w := Later.new()
		w.views = ev
		w.site = e
		root.add_child(w)
		return
	var ps := pieces(ev, BuildParts.key(e))
	var look := shown(e, ps.keys())
	var turn := Basis(Vector3.UP, float(e.get("yaw", 0.0)))
	for made: Array in [["done", Color(0, 0, 0, 0)], ["next", NEXT], ["later", FAINT]]:
		for k: String in look[made[0]]:
			add_piece(root, ps[k], made[1]).basis = turn


static func add_piece(root: Node3D, m: Mesh, ghost: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	if ghost.a > 0.0:
		mi.material_override = ghost_material(ghost)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## Waits for a site's pieces to be cut, then draws it.
class Later extends Node3D:
	var views: EntityViews
	var site: Dictionary

	func _process(_dt: float) -> void:
		if BuildSiteViews.ready(views, BuildParts.key(site)):
			set_process(false)
			BuildSiteViews.draw(views, site, self)


## One see-through material for each tint, shared by every site.
static func ghost_material(c: Color) -> StandardMaterial3D:
	var key := META + "_" + c.to_html()
	if not Engine.has_meta(key):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		Engine.set_meta(key, m)
	return Engine.get_meta(key)
