class_name CookViews
extends RefCounted
## Food cooking on a fire drawn where it cooks (asked for by Block,
## 2026-12-20: "all food models should display either on a spit or on the
## stones around it"). Foods listed in fire.json `cook_on_spit` (fish, meat)
## hang on a green-wood spit over the flames, resting in two forked sticks
## outside the ring; every other cookable food (roots, flatbread dough,
## shellfish, grubs, eggs) lies on the ring stones, sat on the highest stone
## under it so nothing floats. Each portion is its voxel item model, raw
## until halfway (Fires.sear_at()), then browning, then its cooked model; dough
## shows as a pale flatbread. Any number of portions fits: the spit spaces
## them along its length (turned across it, then smaller, when crowded) and
## the stones share two arcs either side of the spit.
##
## Look only: it reads the fire entity's `cook` list, which co-op already
## sends with the fire, and the fire is redrawn only when a portion is put
## on, browns, cooks or is taken off (Fires.cook_looks). Meshes are shared
## per look (VoxelItems.tinted_mesh), the spit is one cached mesh, and
## nothing is drawn past DRAW_M. FireMeshes._fire_rest calls build().

const SPIT_Y := 0.5        # height of the spit above the pit floor, m
const POST_X := 0.6        # the forked sticks stand this far either side
const SPAN := 0.84         # length of spit the food hangs along, m
const GAP := 0.03          # space between portions on the spit, m
const STONE_R := 0.38      # food on the ring sits this far from the middle
const ARC_FROM := 25.0     # each arc of stones runs from this angle (deg)...
const ARC_TO := 155.0      # ...to this one, clear of the spit's posts
const DRAW_M := 40.0       # food on a fire is drawn up to this far away
const LIGHT_Y := 0.5       # the firelight's height over the pit floor...
const LIGHT_Y_SPIT := 0.3  # ...and under the spit while food hangs on it
## Colours food browns toward, and raw dough's pale cream.
const SEAR := Color8(122, 70, 34)
const SEAR_AMOUNT := 0.4
const CHAR := Color8(36, 30, 26)   # cooked food left on the fire (question 1292)
const CHAR_AMOUNT := 0.75
const DOUGH := Color8(206, 188, 144)
const DOUGH_AMOUNT := 0.5
const META := "survival_cook_views"


## The raw food an item on a fire came from (a cooked one maps back through
## `cooks_into`), so a portion keeps its spot when it cooks.
static func raw_of(item_id: String) -> String:
	if GameData.item(item_id).has("cooks_into"):
		return item_id
	var back: Dictionary = _cache().get("raw", {})
	if back.is_empty():
		for k in GameData.items():
			var into := str(GameData.item(k).get("cooks_into", ""))
			if into != "":
				back[into] = k
		_cache()["raw"] = back
	return str(back.get(item_id, item_id))


## True when item_id (raw or cooked) is drawn on the spit.
static func on_spit(item_id: String) -> bool:
	return (Fires.cfg().get("cook_on_spit", []) as Array).has(raw_of(item_id))


## What a portion looks like: {"model": item whose voxel model is drawn,
## "tint", "amount"} (raw dough is its flatbread, pale; browning food its
## raw model moved toward SEAR; charred food its cooked model toward CHAR).
static func look_of(ck: Dictionary) -> Dictionary:
	var item := str(ck.get("item", ""))
	var look := Fires.cook_look(ck)
	var d := GameData.item(item)
	if look == 3:
		return {"model": item, "tint": CHAR, "amount": CHAR_AMOUNT}
	if look < 2 and bool(d.get("dough", false)) and d.has("cooks_into"):
		return {"model": str(d["cooks_into"]), "tint": DOUGH, "amount": DOUGH_AMOUNT * (0.55 if look == 1 else 1.0)}
	if look == 1:
		return {"model": item, "tint": SEAR, "amount": SEAR_AMOUNT}
	return {"model": item, "tint": Color.WHITE, "amount": 0.0}


## Where each portion on fire `e` is drawn, in the fire's own frame:
## [{"i": index in e["cook"], "spot": "spit"|"stone", "model", "tint",
## "amount", "xf": Transform3D of the model, "size": its bounds}]. `ring`
## is the stone ring's height field (ring_heights), {} for the built ring.
static func layout(e: Dictionary, ring: Dictionary = {}) -> Array[Dictionary]:
	var spit: Array[Dictionary] = []
	var stones: Array[Dictionary] = []
	var cook: Array = e.get("cook", [])
	for i in cook.size():
		var ck: Dictionary = cook[i]
		var p := look_of(ck)
		p["i"] = i
		p["size"] = bounds(str(p["model"]))
		if on_spit(str(ck.get("item", ""))):
			p["spot"] = "spit"
			spit.append(p)
		else:
			p["spot"] = "stone"
			stones.append(p)
	_lay_spit(spit)
	_lay_stones(stones, ring)
	var out: Array[Dictionary] = []
	out.append_array(spit)
	out.append_array(stones)
	return out


## The bounds of an item's model (a small lump when it has none), scaled as
## ground items are (GroundLook), so small foods read at a glance.
static func bounds(model: String) -> AABB:
	var b := VoxelItems.box_bounds(model)
	if b.size == Vector3.ZERO:
		b = AABB(Vector3(-0.05, 0.0, -0.04), Vector3(0.1, 0.05, 0.08))
	var s := GroundLook.scale_for(maxf(b.size.x, maxf(b.size.y, b.size.z)))
	return AABB(b.position * s, b.size * s)


## Spit portions along x, their middles on the spit: lengthwise while they
## fit, turned across it when not, and smaller if even that is too long.
static func _lay_spit(parts: Array[Dictionary]) -> void:
	if parts.is_empty():
		return
	var across := false
	var total := _row_length(parts, false)
	if total > SPAN:
		across = true
		total = _row_length(parts, true)
	var fit := minf(1.0, SPAN / total)
	var x := -total * fit * 0.5
	for p in parts:
		var b: AABB = p["size"]
		var long_x := b.size.x >= b.size.z
		# Turn the model so its long side runs along the spit (or across it).
		var yaw := 0.0 if long_x != across else PI * 0.5
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * fit * _scale_of(p))
		var w := (b.size.z if long_x == across else b.size.x) * fit
		var mid := b.get_center() / _scale_of(p)   # model space
		var at := Vector3(x + w * 0.5, SPIT_Y, 0.0)
		p["xf"] = Transform3D(basis, at - basis * mid)
		x += w + GAP * fit


static func _row_length(parts: Array[Dictionary], across: bool) -> float:
	var t := 0.0
	for p in parts:
		var b: AABB = p["size"]
		var long_x := b.size.x >= b.size.z
		t += b.size.z if long_x == across else b.size.x
	return t + GAP * float(parts.size() - 1)


## The GroundLook scale bounds() applied to a portion's model.
static func _scale_of(p: Dictionary) -> float:
	var raw := VoxelItems.box_bounds(str(p["model"]))
	if raw.size == Vector3.ZERO:
		return 1.0
	return GroundLook.scale_for(maxf(raw.size.x, maxf(raw.size.y, raw.size.z)))


## Stone portions round the ring: half on the arc in front of the spit,
## half behind, each along the ring (its long side on the stones) and
## resting on the highest stone under it.
static func _lay_stones(parts: Array[Dictionary], ring: Dictionary) -> void:
	var n := parts.size()
	if n == 0:
		return
	var front := ceili(n / 2.0)
	var span := deg_to_rad(ARC_TO - ARC_FROM)
	for k in n:
		var p: Dictionary = parts[k]
		var in_front := k < front
		var j := k if in_front else k - front
		var cnt := front if in_front else n - front
		var ang := deg_to_rad(ARC_FROM) + span * (float(j) + 0.5) / float(cnt)
		if not in_front:
			ang += PI
		var b: AABB = p["size"]
		var s := _scale_of(p)
		# Crowded arcs shrink their portions so neighbours don't overlap.
		var room := STONE_R * span / float(cnt)
		var fit := minf(1.0, room / maxf(0.01, maxf(b.size.x, b.size.z) + GAP))
		var long_x := b.size.x >= b.size.z
		var yaw := -ang - PI * 0.5 + (0.0 if long_x else PI * 0.5) + 0.22 * sin(float(p["i"]) * 2.7)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s * fit)
		var mid := b.get_center() / s
		var foot := Vector3(mid.x, b.position.y / s, mid.z)   # middle of its underside, model space
		var at := Vector3(cos(ang) * STONE_R, 0.0, sin(ang) * STONE_R)
		at.y = rest_height(ring, at, basis, b.size / s)
		p["xf"] = Transform3D(basis, at - basis * foot)


## The highest stone (or ash) under a footprint `size` (model space) turned
## by basis and centred at `at`: what a portion laid there rests on.
static func rest_height(ring: Dictionary, at: Vector3, basis: Basis, size: Vector3) -> float:
	var top := 0.0
	var steps := 4
	for u in steps + 1:
		for v in steps + 1:
			var off := Vector3((float(u) / steps - 0.5) * size.x, 0.0, (float(v) / steps - 0.5) * size.z)
			var q := at + basis * off
			top = maxf(top, ring_top(ring, q.x, q.z))
	return top


## The top of the ring, ash or scorched ground at (x, z) in the fire's frame.
static func ring_top(ring: Dictionary, x: float, z: float) -> float:
	if ring.is_empty():   # the built ring (no fireplace pack): seven low stones
		var r := Vector2(x, z).length()
		return 0.08 if r > 0.22 and r < 0.38 else (0.02 if r <= 0.22 else 0.0)
	var v: float = ring["v"]
	var h: Dictionary = ring["h"]
	return float(h.get(Vector2i(floori(x / v), floori(z / v)), 0.0))


## Height field of a campfire model's stones and ash (the parts every
## campfire has, FireModels.BASE): Vector2i cell -> top in metres, cached.
static func ring_heights(file: String) -> Dictionary:
	var key := "fire." + file
	var c := _cache()
	if c.has(key):
		return c[key]
	var v := VoxelItems.scene_cell(key)
	var h := {}
	if v > 0.0:
		for part in FireModels.BASE:
			for cell in VoxelItems.part_cells(key, part):
				var k := Vector2i(int(cell[0]), int(cell[2]))
				h[k] = maxf(float(h.get(k, 0.0)), (float(cell[1]) + 1.0) * v)
	var out := {} if h.is_empty() else {"v": v, "h": h}
	c[key] = out
	return out


## Height of fire `e`'s light over its pit floor: below the spit while
## fish or meat hangs on it, so the food is lit from the flames under it
## instead of hiding the light inside itself (Kyle, 2026-12-22).
static func light_y(e: Dictionary) -> float:
	for ck in e.get("cook", []):
		if ck is Dictionary and on_spit(str(ck.get("item", ""))):
			return LIGHT_Y_SPIT
	return LIGHT_Y


## Draws the food on fire `e` (and the spit when anything hangs on it)
## under root. `file` is the campfire model drawn ("" for the built ring).
static func build(e: Dictionary, root: Node3D, file: String) -> void:
	var cook: Array = e.get("cook", [])
	if cook.is_empty():
		return
	var parts := layout(e, ring_heights(file) if file != "" else {})
	var spit := false
	for p in parts:
		var m := VoxelItems.tinted_mesh(str(p["model"]), p["tint"], float(p["amount"]))
		var mi := MeshInstance3D.new()
		mi.name = "Cook_%d" % int(p["i"])
		if m == null:
			mi.mesh = _lump_mesh()
			mi.material_override = VoxelItems.material(EntityViews.item_color({"item": p["model"]}), 0.1)
		else:
			mi.mesh = m
		mi.transform = p["xf"]
		mi.visibility_range_end = DRAW_M
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # sat in the firelight: its shadow would black out the room
		root.add_child(mi)
		spit = spit or p["spot"] == "spit"
	if spit:
		var s := VoxelShapes.cached_node("cook.spit", _spit_mesh)
		s.name = "Spit"
		s.visibility_range_end = DRAW_M
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(s)


## A small lump for a food with no voxel model (its colour comes from the item).
static func _lump_mesh() -> Mesh:
	var c := _cache()
	if not c.has("lump"):
		var b := BoxMesh.new()
		b.size = Vector3(0.1, 0.05, 0.08)
		var arr := b.get_mesh_arrays()
		for i in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			arr[Mesh.ARRAY_VERTEX][i] += Vector3(0, 0.025, 0)
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		c["lump"] = m
	return c["lump"]


const GREEN_WOOD := [Color8(178, 150, 104), Color8(164, 138, 94), Color8(150, 128, 86)]
const POST_WOOD := [Color8(140, 108, 72), Color8(124, 96, 64), Color8(154, 120, 82)]


## The spit: a peeled green-wood rod along x at SPIT_Y, sat in the forks of
## two sticks pushed into the ground outside the ring.
static func _spit_mesh() -> Mesh:
	var g := VoxelShapes.new(0.012, true)
	g.rod(Vector3(-POST_X - 0.07, SPIT_Y, 0), Vector3(POST_X + 0.07, SPIT_Y, 0), 0.011, GREEN_WOOD)
	for sx in [-1.0, 1.0]:
		var x: float = POST_X * sx
		g.rod(Vector3(x, 0.0, 0), Vector3(x, SPIT_Y - 0.03, 0), 0.016, POST_WOOD, 0.8)
		for sz in [-1.0, 1.0]:
			g.rod(Vector3(x, SPIT_Y - 0.035, 0), Vector3(x + 0.01 * sx, SPIT_Y + 0.05, 0.035 * sz), 0.009, POST_WOOD)
	return g.mesh()


static func _cache() -> Dictionary:
	if not Engine.has_meta(META):
		Engine.set_meta(META, {})
	return Engine.get_meta(META)
