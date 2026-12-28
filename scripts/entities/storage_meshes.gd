class_name StorageMeshes
## How EntityViews draws vessels (tubs, pots, troughs set down), placed
## storage (boxes, pits, baskets, chests), the raised cache, and clothes and
## tool racks with what hangs on them. Moved out of entity_views.gd by the
## second code review (Block, 2026-12-18), like PieceMeshes. Each takes the
## EntityViews it builds for (`ev`).

## A bark tub set down on the ground: pale bark walls, the water surface
## (steaming white when it boils) and any spent stones in it.
static func _vessel_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	if HotStones.is_pit_liner(str(e["stack"]["item"])):
		return PieceMeshes.liner_mesh(ev, e, root, mi, mat)
	var vid := str(e["stack"]["item"])
	if SoakingJars.is_jar(e):
		return _soaking_jar(ev, e, root, mi, mat)
	if VesselModels.has_model(vid):
		# Block's voxel pail, trough and waterskin, holding what it holds.
		var fill := Liquids.amount(e["stack"]) / maxf(Liquids.capacity(e["stack"]), 0.001)
		mi.mesh = null
		root.add_child(VesselModels.build(vid, fill, HotStones.boiling(e), BerryMead.flavoured(e["stack"])))
		return null
	if _pack_vessel(ev, e, root, mi):
		return null
	match str(GameData.item(str(e["stack"]["item"])).get("vessel_look", "")):
		"bucket":
			return PieceMeshes.bucket_mesh(ev, e, root, mi, mat)
		"trough":
			return PieceMeshes.trough_mesh(ev, e, root, mi, mat)
	var m := CylinderMesh.new()
	m.top_radius = 0.2
	m.bottom_radius = 0.17
	m.height = 0.26
	m.radial_segments = 10
	mi.mesh = m
	mi.position.y = 0.13
	mat.albedo_color = Color(0.86, 0.84, 0.76)
	var cap := WaterContainers.capacity(e["stack"]["item"])
	var fill := WaterContainers.water_l(e["stack"]) / cap if cap > 0.0 else 0.0
	if fill > 0.01:
		var w := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.18
		wm.bottom_radius = 0.18
		wm.height = 0.01
		w.mesh = wm
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.85, 0.88, 0.9) if HotStones.boiling(e) else Color(0.2, 0.3, 0.35)
		if BerryMead.flavoured(e["stack"]):
			wmat.albedo_color = BerryMead.AMBER
		w.material_override = wmat
		w.position.y = 0.02 + 0.22 * fill
		root.add_child(w)
	return ev._surf("bark.birch", mat.albedo_color, Color(0.85, 0.85, 0.85), 4.0)


## The soaking jar set down (question 3534 (b)): the box jar, what it holds
## showing in its mouth (water, brown tan liquor, milky limewater), and the
## clay lid on top when it is closed.
static func _soaking_jar(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var st: Dictionary = e["stack"]
	mi.mesh = PotModels.mesh("soaking_jar")
	mat.albedo_color = EntityViews.item_color(st)
	if st.has("lid"):
		var lid := MeshInstance3D.new()
		lid.mesh = PotModels.mesh("lid")
		lid.position.y = 0.46
		var lc := EntityViews.item_color(st["lid"])
		lid.material_override = ev._surf("detail.soft", lc, lc * 1.2, 4.0)
		root.add_child(lid)
	elif Liquids.amount(st) > 0.05:
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.19, 0.01, 0.19)
		w.mesh = wm
		var c := BerryMead.AMBER if BerryMead.flavoured(st) else SoakingJars.liquid_colour(st)
		w.material_override = ev._surf("detail.soft", c, c, 4.0)
		w.position.y = 0.395 + 0.04 * clampf(Liquids.amount(st) / maxf(Liquids.capacity(st), 0.001), 0.0, 1.0)
		root.add_child(w)
	return ev._surf("detail.soft", mat.albedo_color, mat.albedo_color * 1.2, 4.0)


## A set-down vessel from Block's container pack (`item.<id>` in
## data/textures.json "models"): the empty model, or with water in it its
## `_full` model, whose Water_Surface is lowered to the level held (steaming
## white when it boils). False when the item has no pack model.
static func _pack_vessel(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D) -> bool:
	if ev._voxel_placed(str(e["stack"]["item"]), root, mi):
		return true   # the bags are opaque, so no water surface shows
	var m := BlockTextures.model("item." + str(e["stack"]["item"]))
	if m.is_empty():
		return false
	var path := str((m["near"] as Array)[0])
	var fill := Liquids.amount(e["stack"]) / maxf(Liquids.capacity(e["stack"]), 0.001)
	var full := path.trim_suffix(".glb") + "_full.glb"
	if fill > 0.01 and ResourceLoader.exists(full):
		path = full
	var inst := ModelMeshes.instance(path)
	if inst == null:
		return false
	mi.mesh = null
	root.add_child(inst)
	var w := inst.find_child("Water_Surface", true, false) as MeshInstance3D
	if w != null:
		var top := w.position.y + w.get_aabb().get_center().y
		w.position.y -= top * 0.8 * (1.0 - clampf(fill, 0.0, 1.0))   # empty would be near the floor
		if HotStones.boiling(e) or BerryMead.flavoured(e["stack"]):
			var wm := StandardMaterial3D.new()
			wm.albedo_color = BerryMead.AMBER if BerryMead.flavoured(e["stack"]) else Color(0.85, 0.88, 0.9)
			w.material_override = wm
	return true


## Snow packed into a pit or round a box or basket (ColdStores, question
## 4303): one shared mesh per size and height.
static func _snow(e: Dictionary, root: Node3D) -> void:
	var kg := ColdStores.snow_kg(e)
	if kg <= 0.0 or not ColdStores.holds_snow(e):
		return
	var level := clampi(ceili(4.0 * kg / float(ColdStores.cfg()["max_kg"])), 1, 4)
	var half := Vector2(0.13, 0.13)   # the bundles on a pit's floor
	if not Storage.is_pit(e):
		var item := str(e["item"]["item"])
		var r := clampf(float(Storage.cdef(item).get("model", [0.18, 0.3])[0]), 0.1, 0.35)
		half = Vector2(r, r * 0.75 if bool(Storage.cdef(item).get("box", false)) else r)
	var snow := MeshInstance3D.new()
	snow.name = "Snow"
	snow.mesh = StoreVoxels.snow_bank(level, half.x, half.y)
	if Storage.is_pit(e):
		snow.position.y = 0.04   # on the lining (PieceMeshes.store_mesh), not through it
	root.add_child(snow)


## Placed storage: a basket or box sized by its container "model" (radius
## and height in metres), its surface art from assets/textures/storage/
## <item>.png wrapped round it (flat colour if there is none).
static func _storage_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	_snow(e, root)
	# Bark boxes and lined pits have their own built models.
	if Storage.is_pit(e) or String(e["item"]["item"]) == "bark_box":
		return PieceMeshes.store_mesh(ev, e, root, mi, mat)
	var item: String = e["item"]["item"]
	if Storage.rack_of(e) != "":
		# Clothes and tool racks: a pole frame with what is stored on it (RackModels).
		root.rotation.y = float(e.get("yaw", 0.0))
		root.add_child(RackModels.build(e))
		mi.mesh = null
		return null
	if Canoes.is_canoe(e):
		# A dugout canoe (Canoes): the hollowed log, eased along under its
		# rider or behind whoever drags it, like a hauler.
		root.rotation.y = float(e.get("yaw", 0.0))
		ev._animals[e["id"]] = true
		ev._hauler_look[e["id"]] = HaulerMeshes._hauler_state(ev, e)
		if Rafts.is_raft(e):
			root.add_child(RaftMeshes.node(e))   # a log raft (Kyle, 2026-12-24)
		elif HideBoats.is_hide_boat(e):
			root.add_child(HideBoatMeshes.node(e))   # a hide boat
		else:
			root.add_child(CanoeMeshes.node(e))
		LiftViews.add_cargo(root, e)   # baskets and boxes set aboard (Lifting)
		mi.mesh = null
		return null
	if not Haulers.is_hauler(e) and _pack_storage(ev, e, root, mi):
		return null
	if item == "raised_cache":
		return _raised_cache_mesh(ev, e, root, mi, mat)
	if Haulers.is_hauler(e):
		root.rotation.y = float(e.get("yaw", 0.0))
		ev._animals[e["id"]] = true   # eased along like an animal while dragged
		ev._hauler_look[e["id"]] = HaulerMeshes._hauler_state(ev, e)
		if Carts.is_cart(e):
			root.add_child(CartModels.node(e))
			mi.mesh = null
			return null
		if e.has("log"):
			HaulerMeshes._hauler_log(ev, e["log"], root)
		LiftViews.add_cargo(root, e)   # baskets and boxes set on it (Lifting)
		return HaulerMeshes._travois_mesh(ev, e, root, mi, mat) if item == "travois" else HaulerMeshes._sledge_mesh(ev, e, root, mi, mat)
	# A basket or sack with a voxel item model stands as that model (Block,
	# question 961), like the hives and bags.
	if ev._voxel_placed(item, root, mi):
		return null
	var md: Array = Storage.cdef(item).get("model", [0.18, 0.3])
	var r := float(md[0])
	var h := float(md[1])
	if PotModels.has_shape(str(Storage.cdef(item).get("shape", ""))):
		# A clay storage jar: the box jar with a bark or clay lid over its mouth.
		mi.mesh = PotModels.mesh(str(Storage.cdef(item)["shape"]))
		mat.albedo_color = EntityViews.item_color(e["item"])
		var lid := MeshInstance3D.new()
		if (e["item"] as Dictionary).has("lid"):   # closed with a clay lid (question 445)
			lid.mesh = PotModels.mesh("lid")
			lid.scale = Vector3(0.75, 0.75, 0.75)
			lid.position.y = 0.42
			var lc := EntityViews.item_color(e["item"]["lid"])
			lid.material_override = ev._surf("detail.soft", lc, lc * 1.2, 4.0)
		else:   # a square of bark tied over its mouth
			var lm := BoxMesh.new()
			lm.size = Vector3(0.18, 0.015, 0.18)
			lid.mesh = lm
			lid.position.y = 0.4275
			lid.material_override = ev._surf("bark.birch", Color(0.86, 0.84, 0.76), Color(0.85, 0.85, 0.85), 4.0)
		root.add_child(lid)
		return ev._surf("detail.soft", mat.albedo_color, mat.albedo_color * 1.2, 4.0)
	if bool(Storage.cdef(item).get("box", false)):
		var b := BoxMesh.new()
		b.size = Vector3(r * 2.0, h, r * 1.4)
		mi.mesh = b
	else:
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r * 0.85
		m.height = h
		m.radial_segments = 12
		m.rings = 1
		mi.mesh = m
	mi.position.y = h * 0.5
	mat.albedo_color = EntityViews.item_color(e["item"])
	var path := "res://assets/textures/storage/%s.png" % item
	if ResourceLoader.exists(path):
		mat.albedo_color = Color.WHITE
		mat.albedo_texture = load(path)
		mat.uv1_scale = Vector3(maxf(1.0, roundf(TAU * r / 0.4)), 1.0, 1.0)
		if bool(Storage.cdef(item).get("box", false)):
			mat.uv1_scale = Vector3(3.0, 2.0, 1.0)   # BoxMesh lays its six faces out 3 x 2
	return null


## Placed storage from Block's item pack (`item.<id>` in data/textures.json),
## at the pack's own size; a raised cache shows a bundle on its platform while
## it holds anything. False when the container has no pack model.
static func _pack_storage(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D) -> bool:
	var m := BlockTextures.model("item." + str(e["item"]["item"]))
	if m.is_empty():
		return false
	var inst := ModelMeshes.instance(str((m["near"] as Array)[0]))
	if inst == null:
		return false
	mi.mesh = null
	root.add_child(inst)
	if str(e["item"]["item"]) == "raised_cache" and Storage.used(e) > 0:
		var bundle := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, 0.16, 0.26)
		bundle.mesh = bm
		bundle.position = Vector3(0, ModelMeshes.top_of(inst) * EntityViews.RAISED_CACHE_DECK + 0.08, 0)
		bundle.material_override = ev._surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.6, 0.52, 0.4), 6.0)
		root.add_child(bundle)
	return true


## A raised food cache: three poles lashed at the top, a woven withy
## platform hung high inside them, and a bundle on it while food is stored.
static func _raised_cache_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var pole := ev._surf("bark.pine", Color(0.55, 0.45, 0.3), Color.WHITE, 6.0)
	var top := Vector3(0, 2.3, 0)
	for i in 3:
		var ang := TAU * float(i) / 3.0
		root.add_child(EntityViews._stick_between(Vector3(cos(ang) * 0.7, 0.0, sin(ang) * 0.7), top, 0.035, pole))
	var b := BoxMesh.new()
	b.size = Vector3(0.6, 0.05, 0.6)
	mi.mesh = b
	mi.position = Vector3(0, 1.75, 0)
	mat.albedo_color = Color(0.55, 0.5, 0.32)
	if Storage.used(e) > 0:
		var bundle := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.3
		bundle.mesh = sm
		bundle.position = Vector3(0, 1.92, 0)
		bundle.material_override = ev._surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.6, 0.52, 0.4), 6.0)
		root.add_child(bundle)
	return ev._surf("surface.weave", mat.albedo_color, Color.WHITE, 6.0)


## A drying rack: two A-frame legs, a crossbar, and the bark hung over it.
static func _rack_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	mat.albedo_color = Color(0.55, 0.45, 0.32)
	if FishFrames.is_frame(e):
		FishFrameViews.build(e, root)   # a fish frame (Kyle, 2026-12-24)
		return
	var hung := bool(e.get("hung", false))
	# The poles (or the cord from a beam) in voxel cubes (Block, question 961).
	var frame := MeshInstance3D.new()
	frame.mesh = StoreVoxels.drying_rack(hung)
	root.add_child(frame)
	# Each hung piece is drawn as what it is, left to right along the bar.
	var span := 0.17 if hung else 0.42
	var x := -span + 0.02
	var row := 0
	for st in e["stacks"]:
		var item := String(st["item"])
		var look := _rack_look(ev, item)
		var size: Vector3 = look[0]
		for k in int(st["count"]):
			if x + size.x > span:
				x = -span + 0.02
				row += 1
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = size
			b.mesh = bm
			b.material_override = look[1]
			b.position = Vector3(x + size.x * 0.5, 0.85 - 0.02 - size.y * 0.5, 0.035 * row)
			b.rotation.y = 0.12 if k % 2 == 0 else -0.08
			root.add_child(b)
			x += size.x + 0.012


## How one piece on a drying rack looks: [size, material]. Fish hang split
## open, meat in strips, roots and nettle in small bundles, pelts and hides
## as sheets over the bar; dried food darker, smoked browner.
static func _rack_look(ev: EntityViews, item: String) -> Array:
	var tint := Color.WHITE
	if item.contains("smoked"):
		tint = Color(0.62, 0.5, 0.38)
	elif item.contains("dried") or item.contains("dry"):
		tint = Color(0.72, 0.64, 0.56)
	if item.contains("fish"):
		return [Vector3(0.07, 0.24, 0.012), ev._surf("surface.skin_trout", Color(0.5, 0.48, 0.38), Color(0.74, 0.68, 0.52) * tint, 7.0)]
	if item.contains("meat"):
		return [Vector3(0.05, 0.2, 0.01), ev._surf("surface.flesh", Color(0.45, 0.2, 0.18), Color(0.6, 0.53, 0.5) * tint, 6.0)]
	if item.contains("cattail"):
		return [Vector3(0.04, 0.2, 0.03), ev._surf("detail.wood", Color(0.66, 0.58, 0.46), Color(0.7, 0.62, 0.5) * tint, 8.0)]
	if item.contains("nettle"):
		return [Vector3(0.07, 0.18, 0.03), ev._surf("surface.tinder", Color(0.3, 0.42, 0.2), Color(0.34, 0.46, 0.24) * tint, 8.0)]
	if item.contains("wolf") and item.contains("pelt"):
		return [Vector3(0.36, 0.5, 0.015), ev._surf("surface.fur_wolf", Color(0.42, 0.4, 0.37), Color(0.72, 0.7, 0.68), 3.5)]
	if item.contains("pelt"):
		return [Vector3(0.14, 0.3, 0.012), ev._surf("surface.fur_hare", Color(0.55, 0.47, 0.36), Color.WHITE, 7.0)]
	if item.contains("hide") or item.contains("rawhide") or item.contains("leather"):
		return [Vector3(0.3, 0.42, 0.01), ev._surf("detail.soft", Color(0.7, 0.6, 0.46), Color(0.8, 0.68, 0.5), 4.0)]
	return [Vector3(0.06, 0.3, 0.01), ev._surf("bark.birch", Color(0.88, 0.86, 0.8), Color(0.85, 0.85, 0.85), 4.0)]
