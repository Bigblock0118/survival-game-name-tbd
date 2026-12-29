class_name RackModels
extends RefCounted
## The clothes rack and the tool rack set down as placed storage (asked for
## by Block): a pole frame with what is stored on it drawn on it, so a rack
## shows at a glance what hangs there. Built facing +Z, the side toward the
## player who set it up (the entity's yaw turns it). Look only: nothing here
## reads or changes game state beyond the entity it is given.
##
## Clothes rack: two stakes with a pole lashed across their tops. Each
## garment hangs over the bar in the chunky box style of PlayerModel and in
## the same look (fur by species, leather, rough fibre), laid out left to
## right in slot order and pressed closer together when the bar is full.
##
## Tool rack: two stakes with a high bar to lean on and a low pegged bar.
## Long tools and weapons lean in their HeldModels model, foot on the low bar
## and head against the high one; short ones (a flake, an awl) hang from the
## high bar on a cord; arrows and darts stand as a bundle.

const CLOTHES_BAR_Y := 1.4
const CLOTHES_HALF := 0.85        ## half the bar's length
const TOOL_HIGH_Y := 1.15
const TOOL_LOW_Y := 0.18
const TOOL_HALF := 0.8
const SHORT_TOOL_M := 0.35        ## tools shorter than this hang instead of leaning

## Small pieces (hats, mitts, shoes, belts) hang from pegs on the stakes'
## outer sides instead of the bar: x out from the stake, height.
const SMALL_SLOTS := ["shoes", "gloves", "hat", "belt", "face", "pouch"]
const PEG_Y := [1.18, 0.86, 0.54]

## Width of each worn slot's garment along the bar.
const WIDTHS := {"shirt": 0.42, "jacket": 0.5, "pants": 0.34, "shoes": 0.22, "gloves": 0.22, "hat": 0.22, "belt": 0.12, "face": 0.18, "pouch": 0.14, "back": 0.38}

const POLE := ["bark.pine", Color(0.55, 0.45, 0.3), Color(0.82, 0.78, 0.72)]
## The frames' poles, pegs and lashings are voxel cubes this size (Block,
## 2026-12-20, question 961), in the racks' and loom's voxel item colours.
const CELL := 0.02
const POLE_TONES := [Color8(118, 88, 60), Color8(98, 72, 50), Color8(118, 88, 60), Color8(140, 106, 72)]
const PEELED_TONES := [Color8(196, 160, 110), Color8(176, 140, 96)]
const CORD_TONES := [Color8(196, 164, 112), Color8(164, 132, 86)]

## The warp-weighted loom (Looms): two uprights leaning back a little, the
## cloth beam across their tops, a heddle bar and shed rod across the warp,
## and the warp threads hanging to a row of clay loom weights.
const LOOM_HALF := 0.75
const LOOM_BEAM_Y := 1.75
const LOOM_LEAN := 0.22          ## how far back the tops lean (m)
const LOOM_WEIGHT_Y := 0.32      ## where the weights hang
const LOOM_WEIGHTS := 8


static func thread_look(material_id: String) -> Array:
	return PlayerModel.cloth_look(material_id)


## The rack for storage entity `e` (Storage.rack_of: "clothes", "tools", "loom" or "wheel").
static func build(e: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Rack"
	var kind := Storage.rack_of(e)
	var items: Array = []
	for st in Storage.contents(e):
		if st != null:
			items.append(st)
	if kind == "clothes":
		_clothes_frame(root)
		_hang_clothes(root, items)
	elif kind == "loom":
		loom(root, e.get("web", {}), items.size())
	elif kind == "wheel":
		SpinningWheelModel.build(root, e, items)   # the great wheel (question 1490)
	elif kind == "treadle_wheel":
		SpinningWheelModel.build_treadle(root, e, items)   # the iron-age treadle wheel (question 1562)
	else:
		_tool_frame(root)
		_lean_tools(root, items)
	return root


## Half extents of a rack's footprint (along its bar, across it) and height,
## for aiming at it (EntityManager.aabb_of through Storage).
static func size_of(kind: String) -> Vector3:
	if kind == "loom":
		return Vector3(LOOM_HALF + 0.05, LOOM_BEAM_Y + 0.12, 0.3)
	if kind == "wheel":
		return SpinningWheelModel.size()
	if kind == "treadle_wheel":
		return SpinningWheelModel.treadle_size()
	return Vector3(CLOTHES_HALF + 0.05, CLOTHES_BAR_Y + 0.1, 0.22) if kind == "clothes" else Vector3(TOOL_HALF + 0.05, TOOL_HIGH_Y + 0.15, 0.3)


# --- frames ----------------------------------------------------------------------

static func _clothes_frame(root: Node3D) -> void:
	root.add_child(VoxelShapes.cached_node("rack.clothes", _clothes_frame_mesh))


## The clothes rack's poles in voxel cubes (Block, question 961).
static func _clothes_frame_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	for x in [-CLOTHES_HALF + 0.08, CLOTHES_HALF - 0.08]:
		g.rod(Vector3(x, -0.05, 0), Vector3(x, CLOTHES_BAR_Y + 0.08, 0), 0.03, POLE_TONES)
		# The fork at the top that the bar rests in.
		g.rod(Vector3(x, CLOTHES_BAR_Y - 0.02, 0), Vector3(x + 0.07, CLOTHES_BAR_Y + 0.12, 0.02), 0.013, POLE_TONES)
		var out := signf(x)
		for y in PEG_Y:
			g.rod(Vector3(x, y, 0), Vector3(x + out * 0.13, y + 0.04, 0), 0.01, PEELED_TONES)
	g.rod(Vector3(-CLOTHES_HALF, CLOTHES_BAR_Y + 0.03, 0), Vector3(CLOTHES_HALF, CLOTHES_BAR_Y + 0.03, 0), 0.022, POLE_TONES)
	for x in [-CLOTHES_HALF + 0.08, CLOTHES_HALF - 0.08]:
		_vlash(g, Vector3(x, CLOTHES_BAR_Y, 0))
	return g.mesh()


static func _tool_frame(root: Node3D) -> void:
	root.add_child(VoxelShapes.cached_node("rack.tools", _tool_frame_mesh))


## The tool rack's poles in voxel cubes (Block, question 961).
static func _tool_frame_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	for x in [-TOOL_HALF + 0.06, TOOL_HALF - 0.06]:
		g.rod(Vector3(x, -0.05, -0.08), Vector3(x, TOOL_HIGH_Y + 0.12, -0.08), 0.03, POLE_TONES)
	g.rod(Vector3(-TOOL_HALF, TOOL_HIGH_Y, -0.05), Vector3(TOOL_HALF, TOOL_HIGH_Y, -0.05), 0.022, POLE_TONES)
	g.rod(Vector3(-TOOL_HALF, TOOL_LOW_Y, -0.05), Vector3(TOOL_HALF, TOOL_LOW_Y, -0.05), 0.024, POLE_TONES)
	# Six pegs along the low bar, sticking out toward the front, that hold
	# the tools' feet in place.
	for i in 6:
		var x := -TOOL_HALF + 0.2 + (2.0 * TOOL_HALF - 0.4) * float(i) / 5.0
		g.rod(Vector3(x, TOOL_LOW_Y, -0.04), Vector3(x, TOOL_LOW_Y + 0.05, 0.12), 0.009, PEELED_TONES)
	for x in [-TOOL_HALF + 0.06, TOOL_HALF - 0.06]:
		_vlash(g, Vector3(x, TOOL_HIGH_Y, -0.08))
		_vlash(g, Vector3(x, TOOL_LOW_Y, -0.08))
	return g.mesh()


## A few turns of cord where a bar crosses a stake.
static func _vlash(g: VoxelShapes, at: Vector3) -> void:
	g.box(at - Vector3(0.04, 0.025, 0.04), at + Vector3(0.04, 0.025, 0.04), CORD_TONES)


# --- clothes ---------------------------------------------------------------------

## Garments over the bar, left to right in slot order; small pieces on the
## stakes' pegs (left stake top to bottom, then the right), and on the bar
## once the pegs are taken.
static func _hang_clothes(root: Node3D, items: Array) -> void:
	if items.is_empty():
		return
	var on_bar: Array = []
	var peg := 0
	for i in items.size():
		var st: Dictionary = items[i]
		if hang_slot(str(st["item"])) in SMALL_SLOTS and peg < 2 * PEG_Y.size():
			var side := -1.0 if peg < PEG_Y.size() else 1.0
			var g := garment(st)
			g.position = Vector3(side * (CLOTHES_HALF - 0.08 + 0.11), float(PEG_Y[peg % PEG_Y.size()]) + 0.03, 0)
			g.name = "hung_%d" % i
			root.add_child(g)
			peg += 1
		else:
			on_bar.append([i, st])
	if on_bar.is_empty():
		return
	var widths: Array[float] = []
	var total := 0.0
	for pair in on_bar:
		var st: Dictionary = pair[1]
		var w := float(WIDTHS.get(hang_slot(str(st["item"])), 0.25))
		widths.append(w)
		total += w + 0.04
	var span := 2.0 * CLOTHES_HALF - 0.3
	var squeeze := minf(1.0, span / maxf(0.01, total))
	var x := -span * 0.5 * minf(1.0, total / span)
	for k in on_bar.size():
		var w := widths[k] * squeeze + 0.04 * squeeze
		# Crowded garments overlap like real ones, every other one a layer out.
		var at := Vector3(x + w * 0.5, CLOTHES_BAR_Y, (0.012 if squeeze >= 1.0 else 0.04) * (1 if k % 2 == 0 else -1))
		var g := garment(on_bar[k][1])
		g.position = at
		g.name = "hung_%d" % int(on_bar[k][0])
		root.add_child(g)
		x += w


## One garment as it hangs over a bar, its top at the origin. Public so a
## preview or a peg can draw a garment the same way.
static func garment(st: Dictionary) -> Node3D:
	var item := str(st["item"])
	var slot := hang_slot(item)
	var m := PlayerModel.material(look_of(st))
	var trim := PlayerModel.material(PlayerModel.CORD_DARK)
	var g := Node3D.new()
	match slot:
		"shirt":
			_box(g, Vector3(0, -0.26, 0), Vector3(0.34, 0.5, 0.06), m)
			for s in [-1.0, 1.0]:
				_box(g, Vector3(s * 0.2, -0.2, 0), Vector3(0.1, 0.36, 0.05), m, Vector3(0, 0, s * 0.14))
			_box(g, Vector3(0, -0.5, 0), Vector3(0.35, 0.04, 0.065), trim)
		"jacket":
			_box(g, Vector3(0, -0.36, 0), Vector3(0.46, 0.7, 0.07), m)
			_box(g, Vector3(0, -0.03, 0), Vector3(0.5, 0.1, 0.11), m)   # the shaggy mantle over the bar
			_box(g, Vector3(0, -0.06, 0.06), Vector3(0.03, 0.06, 0.02), PlayerModel.material(PlayerModel.BONE))
		"pants":
			_box(g, Vector3(0, -0.04, 0), Vector3(0.32, 0.08, 0.06), trim)
			for s in [-1.0, 1.0]:
				_box(g, Vector3(s * 0.085, -0.36, 0), Vector3(0.14, 0.58, 0.05), m)
		"shoes", "gloves":
			var sz := Vector3(0.09, 0.1, 0.2) if slot == "shoes" else Vector3(0.09, 0.15, 0.045)
			for s in [-1.0, 1.0]:
				_box(g, Vector3(s * 0.055, -0.06, 0), Vector3(0.012, 0.12, 0.012), trim)
				_box(g, Vector3(s * 0.055, -0.12 - sz.y * 0.5, 0), sz, m)
		"hat":
			_box(g, Vector3(0, -0.06, 0), Vector3(0.012, 0.12, 0.012), trim)
			_box(g, Vector3(0, -0.2, 0), Vector3(0.2, 0.15, 0.2), m)
		"belt":
			for z in [-0.03, 0.03]:
				_box(g, Vector3(0, -0.2, z), Vector3(0.045, 0.38, 0.014), m)
			_box(g, Vector3(0, 0.0, 0), Vector3(0.045, 0.02, 0.07), m)
		"pouch":
			var pm := PlayerModel.material(_carrier_look(item))
			_box(g, Vector3(0, -0.06, 0), Vector3(0.012, 0.12, 0.012), trim)
			_box(g, Vector3(0, -0.17, 0), Vector3(0.12, 0.1, 0.05), pm)
			_box(g, Vector3(0, -0.13, 0.026), Vector3(0.124, 0.045, 0.008), pm)   # the flap
		"back":
			# An empty basket hung by its straps from the bar, in the same look
			# as worn on the back (PlayerModel._back_item).
			var bm := PlayerModel.material(_carrier_look(item))
			var sz := Vector3(0.34, 0.48, 0.28) if item == "withy_pack_basket" else Vector3(0.3, 0.38, 0.24)
			for sx in [-0.09, 0.09]:
				_box(g, Vector3(sx, -0.08, 0.02), Vector3(0.03, 0.18, 0.012), trim)
			var top := -0.15
			_box(g, Vector3(0, top - sz.y * 0.5, 0.02 + sz.z * 0.5), sz, bm)
			_box(g, Vector3(0, top - 0.015, 0.02 + sz.z * 0.5), Vector3(sz.x + 0.024, 0.035, sz.z + 0.024), trim)   # rim
			_box(g, Vector3(0, top - sz.y + 0.02, 0.02 + sz.z * 0.5), Vector3(sz.x + 0.014, 0.024, sz.z + 0.014), trim)
		_:
			_box(g, Vector3(0, -0.1, 0), Vector3(0.16, 0.18, 0.04), m)
	return g


## The look of a pouch or basket on the rack: birch bark, woven grass, withy or leather.
static func _carrier_look(item: String) -> Array:
	if item.begins_with("grass_"):
		return PlayerModel.GRASS
	if item.begins_with("withy_"):
		return PlayerModel.WITHY
	if item.begins_with("leather_"):
		return PlayerModel.HIDE
	return ["bark.birch", Color(0.82, 0.8, 0.74), Color(0.72, 0.7, 0.65)]


## Where a stack hangs on the clothes rack: its wear slot, "pouch" for a belt
## pouch, "back" for a worn basket (Block, question 490).
static func hang_slot(item: String) -> String:
	if GameData.item(item).has("pouch"):
		return "pouch"
	return Clothing.slot_of(item)


## The look of a garment (PlayerModel looks): fur by the species of its hide,
## leather, rough fibre, else its own colour.
static func look_of(st: Dictionary) -> Array:
	var item := str(st["item"])
	var parts: Array = st.get("state", {}).get("parts", [])
	var mat_id := str(parts[0].get("material", "")) if not parts.is_empty() else ""
	if PlayerModel.FUR_LOOKS.has(mat_id):
		return PlayerModel.FUR_LOOKS[mat_id]
	if PlayerModel.LEATHER_LOOKS.has(mat_id):
		return PlayerModel.LEATHER_LOOKS[mat_id]
	if item.begins_with("cloth_"):
		return PlayerModel.cloth_look(mat_id)   # woven cloth by its fibre (question 332)
	if item.begins_with("rough_fibre"):
		return PlayerModel.FIBRE
	if item == "cord_belt":
		return PlayerModel.CORD
	if item == "leather_belt":
		return PlayerModel.HIDE
	return ["", EntityViews.item_color(st), Color(1, 1, 1)]


# --- tools -----------------------------------------------------------------------

## Tools in slot order across the rack: long ones lean, short ones hang,
## ammunition stands in a bundle.
static func _lean_tools(root: Node3D, items: Array) -> void:
	if items.is_empty():
		return
	var n := items.size()
	var span := 2.0 * TOOL_HALF - 0.3
	for i in n:
		var st: Dictionary = items[i]
		var x := -span * 0.5 + span * (float(i) + 0.5) / float(n)
		var node := tool_on_rack(st)
		node.position.x = x
		node.name = "hung_%d" % i
		root.add_child(node)


## One stored tool, weapon or bundle of ammunition as it stands on the rack
## (x = 0 at its place along the bars).
static func tool_on_rack(st: Dictionary) -> Node3D:
	var item := str(st["item"])
	var holder := Node3D.new()
	if str(GameData.item(item).get("category", "")) == "ammo":
		_ammo_bundle(holder, st)
		return holder
	var model := HeldModels.build(item, PlayerModel.material)
	if model == null:
		# No model: a plain shaft in the item's colour.
		var m := PlayerModel.material(["", EntityViews.item_color(st), Color(1, 1, 1)])
		_box(holder, Vector3(0, TOOL_LOW_Y + 0.35, 0.06), Vector3(0.04, 0.7, 0.03), m, Vector3(-0.12, 0, 0))
		return holder
	model.rotation = Vector3.ZERO
	var b := bounds(model)
	if b.size.y < SHORT_TOOL_M:
		# Hung from the high bar on a short cord, head down.
		var cord := PlayerModel.material(HeldModels.CORD)
		_box(holder, Vector3(0, TOOL_HIGH_Y - 0.05, 0.0), Vector3(0.008, 0.1, 0.008), cord)
		model.rotation = Vector3(PI, 0, 0)
		model.position = Vector3(-b.get_center().x, TOOL_HIGH_Y - 0.1 + b.position.y, b.get_center().z)
		holder.add_child(model)
		return holder
	# Leaning: foot on the low bar in front of the pegs, shaft back against
	# the high bar.
	var tilt := -atan2(0.22, TOOL_HIGH_Y - TOOL_LOW_Y)
	var lean := Node3D.new()
	lean.position = Vector3(0, TOOL_LOW_Y - 0.12, 0.14)
	lean.rotation = Vector3(tilt, 0, 0)
	model.position = Vector3(-b.get_center().x, -b.position.y, -b.get_center().z)
	lean.add_child(model)
	holder.add_child(lean)
	return holder


## Arrows or darts standing in a bundle against the high bar, up to six
## shafts, fletched at the top.
static func _ammo_bundle(holder: Node3D, st: Dictionary) -> void:
	var shaft := PlayerModel.material(HeldModels.PEELED)
	var feather := PlayerModel.material(["", Color(0.82, 0.8, 0.74), Color(1, 1, 1)])
	var tie := PlayerModel.material(HeldModels.CORD)
	var n := clampi(int(st.get("count", 1)), 1, 6)
	var long := 0.8 if str(st["item"]) == "arrow" else 1.1
	for k in n:
		var dx := (float(k) - (n - 1) * 0.5) * 0.022
		var foot := Vector3(dx, TOOL_LOW_Y - 0.12, 0.12 + 0.01 * (k % 2))
		var top := Vector3(dx * 1.6, TOOL_LOW_Y - 0.12 + long, -0.02)
		_stick(holder, foot, top, 0.006, shaft)
		_box(holder, top - Vector3(0, 0.08, 0), Vector3(0.002, 0.1, 0.03), feather)
	_box(holder, Vector3(0, TOOL_LOW_Y + 0.25, 0.08), Vector3(0.05 + 0.02 * n, 0.02, 0.03), tie)


## The bounding box of a built model in its own space (its MeshInstance3D
## children, transforms composed without being in the tree).
static func bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [[node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var n: Node = pair[0]
		var xf: Transform3D = pair[1]
		if n is Node3D and n != node:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var bb := xf * (n as MeshInstance3D).mesh.get_aabb()
			if first:
				out = bb
				first = false
			else:
				out = out.merge(bb)
		for c in n.get_children():
			stack.append([c, xf])
	return out


# --- pieces ----------------------------------------------------------------------

static func _box(parent: Node3D, at: Vector3, sz: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## A square shaft from a to b, 2r across (arrow and dart shafts in a bundle).
static func _stick(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var cm := BoxMesh.new()
	cm.size = Vector3(r * 2.0, a.distance_to(b), r * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	parent.add_child(mi)
	return mi



# --- the loom ---------------------------------------------------------------------

## The loom frame with its warp and weights, the cloth woven so far (`web`:
## {"share", "mat"}, Looms) rolled down from the beam, and a ball of thread on
## the foot of each upright for spare thread kept on it.
static func loom(root: Node3D, web: Dictionary, spare: int) -> void:
	var top_z := -LOOM_LEAN
	# A point on the warp plane at height y (it leans back with the uprights).
	var plane := func(y: float) -> float: return lerpf(0.0, top_z, clampf(y / LOOM_BEAM_Y, 0.0, 1.0))
	var hy := 1.05
	root.add_child(VoxelShapes.cached_node("rack.loom", _loom_frame_mesh))
	var mat := str(web.get("mat", "nettle"))
	var thread := PlayerModel.material(thread_look(mat))
	# The warp: threads in groups, one group to each weight.
	var span := 2.0 * (LOOM_HALF - 0.14)
	var wtop := LOOM_BEAM_Y - 0.03
	var wbot := LOOM_WEIGHT_Y + 0.16   # each group ends in a tie down to its weight
	var mid := (wtop + wbot) * 0.5
	var slope := atan2(-top_z, LOOM_BEAM_Y)
	for i in LOOM_WEIGHTS * 3:
		var x := -span * 0.5 + span * (float(i) + 0.5) / float(LOOM_WEIGHTS * 3)
		_box(root, Vector3(x, mid, plane.call(mid)), Vector3(0.006, wtop - wbot, 0.006), thread, Vector3(slope, 0, 0))
	# A short fringe of warp ends hanging over the beam.
	for i in LOOM_WEIGHTS * 3:
		var x := -span * 0.5 + span * (float(i) + 0.5) / float(LOOM_WEIGHTS * 3)
		_box(root, Vector3(x, wtop - 0.06, plane.call(wtop - 0.06) + 0.03), Vector3(0.018, 0.1, 0.012), thread).name = "fringe"
	var weight_mesh := PotModels.build_boxes(PotModels.BOXES["loom_weight"])
	var clay := PlayerModel.material(["", Color(0.4, 0.18, 0.1), Color(1, 1, 1)])
	for i in LOOM_WEIGHTS:
		var x := -span * 0.5 + span * (float(i) + 0.5) / float(LOOM_WEIGHTS)
		var ty := LOOM_WEIGHT_Y + 0.11
		_box(root, Vector3(x, ty, plane.call(ty)), Vector3(0.008, 0.1, 0.008), thread).name = "tie"
		var mi := MeshInstance3D.new()
		mi.mesh = weight_mesh
		mi.material_override = clay
		mi.position = Vector3(x, LOOM_WEIGHT_Y - 0.06, plane.call(LOOM_WEIGHT_Y) + (0.012 if i % 2 == 0 else -0.012))
		mi.rotation = Vector3(PI * 0.5, 0, 0)   # hung by the hole
		mi.name = "weight_%d" % i
		root.add_child(mi)
	# The cloth woven so far, from the beam down (a warp-weighted loom is woven top down).
	var share := clampf(float(web.get("share", 0.0)), 0.0, 1.0)
	if not web.is_empty() and not bool(web.get("up", false)):   # an upright web is drawn by its workpiece (question 1001)
		var full := (wtop - 0.05) - (hy + 0.1)
		var h := maxf(0.04, full * share)
		var cy := wtop - 0.05 - h * 0.5
		var c := _box(root, Vector3(0, cy, plane.call(cy) + 0.008), Vector3(span + 0.04, h, 0.012), PlayerModel.material(thread_look(mat)), Vector3(slope, 0, 0))
		c.name = "cloth"
		_box(root, Vector3(0, wtop - 0.02, top_z + 0.02), Vector3(span + 0.06, 0.05, 0.05), PlayerModel.material(thread_look(mat)))   # rolled on the beam
	# Spare thread kept on the loom: balls at the foot of the uprights.
	for i in mini(spare, 4):
		var side := -1.0 if i % 2 == 0 else 1.0
		var ball := _box(root, Vector3(side * (LOOM_HALF - 0.05), 0.04 + 0.08 * float(i / 2), 0.13), Vector3(0.08, 0.08, 0.08), thread)
		ball.name = "spare_%d" % i


## The loom's uprights, beam, heddle bar, shed rod, caps and lashings in
## voxel cubes (Block, question 961).
static func _loom_frame_mesh() -> Mesh:
	var g := VoxelShapes.new(CELL)
	var top_z := -LOOM_LEAN
	var plane := func(y: float) -> float: return lerpf(0.0, top_z, clampf(y / LOOM_BEAM_Y, 0.0, 1.0))
	for x in [-LOOM_HALF + 0.05, LOOM_HALF - 0.05]:
		g.rod(Vector3(x, -0.05, 0.04), Vector3(x, LOOM_BEAM_Y + 0.12, top_z - 0.02), 0.035, POLE_TONES)
	g.rod(Vector3(-LOOM_HALF - 0.04, LOOM_BEAM_Y, top_z), Vector3(LOOM_HALF + 0.04, LOOM_BEAM_Y, top_z), 0.04, POLE_TONES)   # cloth beam
	# Squared caps on the post tops and the beam ends (Block's reference sheet, 2026-12-18).
	for x in [-LOOM_HALF + 0.05, LOOM_HALF - 0.05]:
		var c := Vector3(x, LOOM_BEAM_Y + 0.15, top_z - 0.02)
		g.box(c - Vector3(0.05, 0.035, 0.05), c + Vector3(0.05, 0.035, 0.05), POLE_TONES)
		_vlash(g, Vector3(x, LOOM_BEAM_Y, top_z))
	for x in [-LOOM_HALF - 0.07, LOOM_HALF + 0.07]:
		var c := Vector3(x, LOOM_BEAM_Y, top_z)
		g.box(c - Vector3(0.035, 0.055, 0.055), c + Vector3(0.035, 0.055, 0.055), POLE_TONES)
	var hy := 1.05
	g.rod(Vector3(-LOOM_HALF + 0.05, hy, plane.call(hy) + 0.07), Vector3(LOOM_HALF - 0.05, hy, plane.call(hy) + 0.07), 0.018, PEELED_TONES)   # heddle bar
	var sy := 0.78
	g.rod(Vector3(-LOOM_HALF + 0.05, sy, plane.call(sy) - 0.03), Vector3(LOOM_HALF - 0.05, sy, plane.call(sy) - 0.03), 0.022, PEELED_TONES)   # shed rod
	return g.mesh()
