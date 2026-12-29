class_name FireMeshes
## How EntityViews draws fires, wild fires and set-down torches and lamps:
## the stone ring or Block's fireplace pack, the lay, pots and stones on it,
## flames, smoke, coals and the fire's light. Moved out of entity_views.gd
## by the second code review (Block, 2026-12-18), like PieceMeshes. Each
## takes the EntityViews it builds for (`ev`) for its shared materials.

## A torch pushed into the ground (upright, its foot sunk a little) or a fat
## lamp set down, with its flame and light when lit (Lights, LightViews).
static func _light_mesh(ev: EntityViews, e: Dictionary, root: Node3D) -> void:
	var st: Dictionary = e["stack"]
	var model := HeldModels.build(str(st["item"]), PlayerModel.material)
	if model == null:
		return
	model.rotation = Vector3.ZERO
	model.position.y = 0.16 if Lights.is_torch(str(st["item"])) else 0.022
	# Keeping layer 1 as well would still let the flame shadow its own model.
	for part in model.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).layers = LightViews.PLACED_LAYER
	root.add_child(model)
	LightViews.set_lit(LightViews.anchor(model), Lights.glow_of(st))


## Material for fire_flame.gdshader: kind 0 flame, 1 smoke, 2 glowing coals.
## `heat`: FireHeat.look of the fire's heat (0.5, a wood fire, as drawn before).
static func _flame_material(ev: EntityViews, kind: int, seed: float, strength: float, heat := 0.5) -> ShaderMaterial:
	if ev._flame_shader == null:
		ev._flame_shader = load(EntityViews.FLAME_SHADER)
	var m := ShaderMaterial.new()
	m.shader = ev._flame_shader
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("heat", heat)
	if kind < 2:
		m.render_priority = 1
	return m


## A fire: a ring of stones, the wood laid or burning on it, a flame (or a
## glow for embers) and a light whose radius follows the stage (fire.json).
static func _fire_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	mat.albedo_color = Color(0.2, 0.18, 0.16)   # ash bed (the root mesh)
	if FireSpread.is_wild(e):
		_wild_fire_mesh(ev, e, root)
		return
	var sm := ev._surf("surface.stone", Color(0.45, 0.44, 0.42), Color(0.85, 0.85, 0.85), 4.0)
	# Block's fireplace pack: the ring, ash and wood that fit this stage
	# (FireModels.parts); the built ring below only when the pack is missing.
	var look := FireModels.parts(e)
	var pack := FireModels.build(look)
	if pack != null:
		root.add_child(pack)
	else:
		_fire_ring(ev, root, sm)
	_fire_rest(ev, e, root, sm, look, pack != null)


## The built stone ring and ash bed (used when the fire pack is missing).
static func _fire_ring(_ev: EntityViews, root: Node3D, _sm: Material) -> void:
	root.add_child(VoxelShapes.cached_node("fire.ring", _ring_mesh))


## The built ring in voxel cubes: an ash bed and seven stones round it.
static func _ring_mesh() -> Mesh:
	var g := VoxelShapes.new(0.02, true)
	g.tube(Vector3(0, 0, 0), Vector3(0, 0.02, 0), 0.29, 0.27, ASH_TONES)
	for k in 7:
		var ang := k * TAU / 7.0
		g.ball(Vector3(cos(ang) * 0.3, 0.03, sin(ang) * 0.3), 0.075, STONE_TONES, Vector3(1.0, 0.67, 0.85))
	return g.mesh()


## The lay, tinder, tools, pot and stones on a fire, then its flames, smoke
## and light while it burns.
static func _fire_rest(ev: EntityViews, e: Dictionary, root: Node3D, _sm: Material, look: Dictionary, packed: bool) -> void:
	var stage: String = e["stage"]
	# The lay: each piece of wood as a short stick leaning into a small teepee
	# inside the ring (kindling thin, fuel thicker). Burning wood is charred,
	# and by the embers stage it has collapsed into a low heap of coals.
	var radii: Array[float] = []
	for st in e.get("lay", []):
		var iid := String((st as Dictionary).get("item", ""))
		radii.append(0.012 if iid in ["kindling", "stick", "wood_scraps"] else 0.024)
	if stage in ["kindling", "fuel"] and radii.size() < 3:
		radii.append_array([0.014, 0.014, 0.014])
	var loaded := Fires.fuel_band(e) == 2   # well loaded: a teepee of charred wood on it (question 2302)
	if loaded:
		while radii.size() < 6:
			radii.append(0.024)
	radii.sort()   # alternate thin and thick round the circle so the teepee stays even
	var mixed: Array[float] = []
	while not radii.is_empty():
		mixed.append(radii.pop_front())
		if not radii.is_empty():
			mixed.append(radii.pop_back())
	radii = mixed
	var n := mini(radii.size(), 9) if bool(look["sticks"]) or not packed or loaded else 0
	if n > 0:
		var charred := stage in ["kindling", "fuel", "embers"]
		var lay_key := "fire.lay.%s.%s" % [stage if stage == "embers" else ("char" if charred else "wood"), str(radii.slice(0, n))]
		root.add_child(VoxelShapes.cached_node(lay_key, _lay_mesh.bind(stage, radii.slice(0, n), charred)))
	if not (e.get("tinder", {}) as Dictionary).is_empty():   # a loose nest of tinder in the middle
		var t := VoxelShapes.cached_node("fire.tinder", _tinder_mesh)
		t.position.y = 0.03
		root.add_child(t)
	for i in FireHardening.list(e).size():   # digging sticks with their points in the embers
		var hs := VoxelShapes.cached_node("fire.hardening", _hardening_mesh)
		hs.rotation = Vector3(0, i * 1.2, PI * 0.42)
		hs.position = Vector3(0.3 - 0.1 * i, 0.12, 0.1 * i)
		root.add_child(hs)
	_fire_rest_pots(ev, e, root)
	CookViews.build(e, root, str(look["file"]) if packed else "")   # food on the spit and the ring stones
	_fire_rest_burning(ev, e, root, stage, packed)


## The lay as voxel sticks (Block, question 961): each piece of wood a short
## stick leaning into a small teepee, or collapsed in the middle as embers.
static func _lay_mesh(stage: String, radii: Array, charred: bool) -> Mesh:
	var g := VoxelShapes.new(0.012, true)
	var tones: Array = CHAR_TONES if charred else WOOD_TONES
	var n := radii.size()
	for k in n:
		var rk := float(radii[k])
		var ang := k * TAU / maxf(1.0, n) + 0.3 + 0.25 * float(k % 2)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var a: Vector3
		var b: Vector3
		if stage == "embers":   # collapsed: short charred pieces lying in the middle
			a = dir * 0.15 + Vector3(0, 0.03, 0)
			b = -dir.rotated(Vector3.UP, 0.6) * 0.05 + Vector3(0, 0.03 + 0.012 * (k % 3), 0)
		else:
			var spread := 0.2 if rk > 0.02 else 0.15
			a = dir * spread + Vector3(0, rk, 0)
			b = dir * 0.015 + Vector3(0, 0.32 if rk > 0.02 else 0.25, 0)
		g.rod(a, b, rk, tones, 0.85)
	return g.mesh()


const WOOD_TONES := [Color8(176, 136, 92), Color8(160, 122, 82), Color8(196, 160, 112)]
const CHAR_TONES := [Color8(58, 44, 36), Color8(84, 62, 46), Color8(46, 36, 30)]
const TINDER_TONES := [Color8(209, 189, 140), Color8(190, 170, 120), Color8(222, 204, 160)]
const GRASS_TONES := [Color8(140, 140, 76), Color8(166, 158, 102), Color8(150, 156, 84)]
const STONE_TONES := [Color8(164, 162, 156), Color8(140, 138, 132), Color8(114, 112, 108)]
const HOT_TONES := [Color8(190, 76, 38), Color8(214, 104, 56), Color8(170, 66, 34)]
const ASH_TONES := [Color8(70, 64, 58), Color8(88, 82, 76), Color8(56, 52, 48)]


static func _tinder_mesh() -> Mesh:
	var g := VoxelShapes.new(0.015, true)
	g.ball(Vector3.ZERO, 0.08, TINDER_TONES, Vector3(1.0, 0.44, 1.0))
	return g.mesh()


## A digging stick 0.9 m long along y, its point at -y.
static func _hardening_mesh() -> Mesh:
	var g := VoxelShapes.new(0.015, true)
	g.rod(Vector3(0, 0.45, 0), Vector3(0, -0.45, 0), 0.025, WOOD_TONES, 0.4)
	return g.mesh()


## A stone the size of the old rock shape (about 15 cm), cold or glowing hot.
static func _stone_mesh(hot: bool) -> Mesh:
	var g := VoxelShapes.new(0.02, true)
	g.ball(Vector3.ZERO, 0.075, HOT_TONES if hot else STONE_TONES, Vector3(1.0, 0.67, 0.85))
	return g.mesh()


## A lump of iron ore roasting in a fire: rusty brown, then cracked dark red
## once roasted (OreRoasting, question 98703).
static func _ore_mesh(roasted: bool) -> Mesh:
	var g := VoxelShapes.new(0.02, true)
	var tones := [Color8(110, 40, 30), Color8(92, 32, 26), Color8(130, 52, 34), Color8(60, 24, 20)] if roasted \
		else [Color8(132, 82, 52), Color8(118, 72, 46), Color8(146, 92, 58)]
	g.ball(Vector3(0, 0.04, 0), 0.055, tones, Vector3(1.0, 0.75, 0.85))
	return g.mesh()


## A lump of limestone in a kiln's chamber, or the quicklime it burns into.
static func _lime_mesh(burned: bool) -> Mesh:
	var g := VoxelShapes.new(0.02, true)
	var tones := [Color8(236, 234, 226), Color8(226, 224, 214), Color8(244, 242, 236)] if burned \
		else [Color8(190, 184, 164), Color8(176, 170, 150), Color8(200, 194, 176)]
	g.ball(Vector3(0, 0.05, 0), 0.07, tones, Vector3(1.0, 0.7, 0.85))
	return g.mesh()


## A heap of glowing coals: a low dome on y = 0.
static func _coal_mesh(embers: bool) -> Mesh:
	var g := VoxelShapes.new(0.02, true)
	var r := 0.13 if embers else 0.09
	var h := 0.035 if embers else 0.02
	g.ball(Vector3.ZERO, r, Color.WHITE, Vector3(1.0, h / r, 1.0))
	return g.mesh()


## Cut grass packed round a pot in a firing pit.
static func _packing_mesh() -> Mesh:
	var g := VoxelShapes.new(0.02, true)
	g.ball(Vector3.ZERO, 0.13, GRASS_TONES, Vector3(1.0, 0.62, 1.0))
	return g.mesh()


## A pot, pots being fired, stones heating, a furnace's lining and a
## crucible on the fire.
static func _fire_rest_pots(ev: EntityViews, e: Dictionary, root: Node3D) -> void:
	if Boiling.has_pot(e) and Boiling.fireproof(e["pot"]["stack"]):   # a fired clay pot sat in the fire
		var cp := MeshInstance3D.new()
		cp.mesh = PotModels.mesh("pot")
		var pc := EntityViews.item_color(e["pot"]["stack"])
		cp.material_override = ev._surf("detail.soft", pc, pc * 1.2, 4.0)
		cp.position.y = 0.03
		root.add_child(cp)
		var inside := PotContents.node(e["pot"], Boiling.boiling(e))   # water, broth or stew in its neck
		if inside != null:
			inside.position.y = 0.03
			root.add_child(inside)
	elif Boiling.has_pot(e):
		var pm := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.22, 0.14, 0.16)
		pm.mesh = box
		pm.material_override = ev._surf("bark.birch", Color(0.86, 0.84, 0.76), Color(0.85, 0.85, 0.85), 4.0)
		pm.position.y = 0.12
		root.add_child(pm)
	var pots := Pottery.pieces(e)
	for i in pots.size():   # pots set in the pit to be fired, mouth down, packed in grass
		var fp := MeshInstance3D.new()
		var st: Dictionary = pots[i]["stack"]
		var fired := str(pots[i].get("fired", ""))
		fp.mesh = PotModels.mesh(EntityViews.shape_of(st["item"]) if PotModels.has_shape(EntityViews.shape_of(st["item"])) else "pot")
		var col := EntityViews.item_color(st)
		if fired == "fired":
			col = EntityViews.item_color({"item": Pottery.gdef(st["item"]).get("fires_into", st["item"])})
		elif fired == "cracked":
			col = Color(0.45, 0.34, 0.28)
		fp.material_override = ev._surf("detail.soft", col, col * 1.2, 4.0)
		var ang := TAU * float(i) / maxf(1.0, pots.size()) + 0.4
		fp.position = Vector3(cos(ang) * 0.14, 0.24, sin(ang) * 0.14) if pots.size() > 1 else Vector3(0, 0.24, 0)
		fp.rotation = Vector3(PI, ang, 0.0)   # turned mouth down, as pots are set in a firing
		fp.scale = Vector3.ONE * 0.85
		root.add_child(fp)
		if bool(pots[i].get("packed", false)) and fired == "":
			var gm := VoxelShapes.cached_node("fire.packing", _packing_mesh)
			gm.position = fp.position + Vector3(0, -0.1, 0)
			root.add_child(gm)
	for i in (e.get("stones", []) as Array).size():   # stones heating in it
		var hot := bool(e["stones"][i]["hot"])
		var stm := VoxelShapes.cached_node("fire.stone.hot" if hot else "fire.stone", _stone_mesh.bind(hot))
		stm.scale = Vector3.ONE * 0.7
		stm.position = Vector3(-0.12 + 0.08 * (i % 4), 0.05, -0.06 + 0.12 * (i / 4))
		root.add_child(stm)
	var bm := BloomeryModels.node(e)
	if bm != null:   # a bloomery's clay shaft round the pit (Block, 2026-12-27)
		root.add_child(bm)
	var fm := ForgeModels.node(e)
	if fm != null:   # a forge hearth round the pit (question 99801)
		root.add_child(fm)
	for i in OreRoasting.pieces(e).size():   # iron ore roasting in the fire (question 98703)
		var roasted := (OreRoasting.pieces(e)[i] as Dictionary).has("done")
		var om := VoxelShapes.cached_node("fire.ore.roasted" if roasted else "fire.ore", _ore_mesh.bind(roasted))
		om.position = Vector3(-0.1 + 0.1 * (i % 3), 0.06, 0.08 - 0.12 * (i / 3))
		om.rotation.y = 0.7 * float(i)
		root.add_child(om)
	OvenModels.add_to(root, e)   # a clay oven over the pit, and the bread on its floor (question 2213)
	var km := KilnModels.node(e)
	if km != null:   # an updraft kiln built round the pit, and what is in its chamber
		root.add_child(km)
		var ch := Kiln.chamber(e)
		for i in ch.size():
			var cs: Dictionary = ch[i]["stack"]
			var cf := str(ch[i].get("fired", ""))
			if bool(ch[i].get("lime", false)):
				var lm := VoxelShapes.cached_node("kiln.lime" if cf == "lime" else "kiln.limestone", _lime_mesh.bind(cf == "lime"))
				lm.position = KilnModels.slot(i)
				root.add_child(lm)
				continue
			var kp := MeshInstance3D.new()
			kp.mesh = PotModels.mesh(EntityViews.shape_of(cs["item"]) if PotModels.has_shape(EntityViews.shape_of(cs["item"])) else "pot")
			var kc := EntityViews.item_color(cs)
			if cf == "fired":
				kc = EntityViews.item_color({"item": Pottery.gdef(cs["item"]).get("fires_into", cs["item"])})
			elif cf == "cracked":
				kc = Color(0.45, 0.34, 0.28)
			kp.material_override = ev._surf("detail.soft", kc, kc * 1.2, 4.0)
			kp.position = KilnModels.slot(i)
			kp.scale = Vector3.ONE * 0.7
			root.add_child(kp)
	if Furnace.lined(e):   # a bowl furnace: the fireclay lining set into the pit (M9)
		var fl := CopperModels.build("furnace_lining")
		fl.scale = Vector3.ONE * 1.6
		root.add_child(fl)
		if Furnace.has_tuyere(e):
			var tu := CopperModels.build("tuyere")
			tu.rotation.y = PI * 0.5
			tu.position = Vector3(0.3, 0.1, 0.0)
			root.add_child(tu)
		if not ShaftFurnace.shaft_of(e).is_empty():
			var sf := CopperModels.build("furnace_shaft")
			sf.scale = Vector3.ONE * 1.6
			sf.position.y = 0.27
			root.add_child(sf)
	var cru := Smelting.crucible_of(e)
	if not cru.is_empty():   # the crucible bedded in the coals, glowing as it heats
		var cm := MeshInstance3D.new()
		cm.mesh = PotModels.mesh("large_crucible" if str(cru["st"]["item"]) == "large_crucible" else "crucible")
		var cc := EntityViews.item_color(cru["st"])
		var hot := clampf((float(cru.get("t", 20.0)) - 500.0) / 700.0, 0.0, 1.0)
		hot = roundf(hot * 7.0) / 7.0   # eight shared glow levels including cold and molten
		var glow := cc.lerp(Color(1.0, 0.55, 0.2), hot)
		cm.material_override = ev._surf("detail.soft", glow, glow * (1.2 + hot), 4.0)
		cm.position.y = 0.05
		root.add_child(cm)



## Flames, coals, smoke and light while the fire burns.
static func _fire_rest_burning(ev: EntityViews, e: Dictionary, root: Node3D, stage: String, packed: bool) -> void:
	if not stage in Fires.BURNING and stage != "embers":
		return
	if Fires.banked(e):   # banked under ash: no glow or smoke, a glimmer of light (question 2301)
		_fire_light(ev, e, root, stage)
		return
	var big := {"tinder": 0.35, "kindling": 0.6, "fuel": 1.0, "embers": 0.0}.get(stage, 0.0) as float
	if Fires.fuel_band(e) == 0:   # nearly burned out: lower flames (question 2302)
		big *= float(Fires.cfg()["fuel_look"]["low_flame"])
	var seed := float(int(e["id"]) % 97)
	var fx := packed and FireModels.has_fx()
	var heat_c := FireHeat.shown_c(e)   # its heat as colour and shimmer (question 3535)
	var hk := FireHeat.look(heat_c)
	# Glowing coals under the flames (the whole fire once it is down to embers);
	# the pack's models bring their own ember bed from kindling on.
	if not packed or stage == "tinder":
		_fire_coals(ev, root, stage, seed, hk)
	elif heat_c >= HOT_COALS_C:
		# A fire hotter than a wood fire: a glowing bed in its heat's colour
		# over the pack's own (Block, 2026-12-28).
		_hot_bed(ev, root, seed, hk)
	if big > 0.0 and fx:
		_pack_flames(ev, root, big, seed, hk)
	elif big > 0.0:
		_drawn_flames(ev, root, big, seed, hk)
	_shimmer(ev, root, heat_c, big)
	if fx:   # smoke puffs rising, and sparks off a fire on its fuel
		var sp := FireModels.smoke(1.0 - big * 0.6 if stage != "embers" else 0.3, seed)
		sp.position.y = 0.3 + 0.3 * big
		root.add_child(sp)
		if stage == "fuel":
			var sk := FireModels.sparks(seed)
			sk.position.y = 0.25
			root.add_child(sk)
	else:
		_drawn_smoke(ev, root, big, seed)
	_fire_light(ev, e, root, stage)


## A spot set alight by a spreading fire (FireSpread): flames only, no ring
## or lay, as tall as its flame_m (a burning tree's run up its trunk). Only
## some grass patches carry a light, so a wide grass fire doesn't add
## hundreds of lights.
static func _wild_fire_mesh(ev: EntityViews, e: Dictionary, root: Node3D) -> void:
	var stage := str(e["stage"])
	if not stage in Fires.BURNING:
		return
	var seed := float(int(e["id"]) % 97)
	var flame := maxf(0.3, float(e.get("flame_m", 1.0)))
	var fx := FireModels.has_fx()
	var levels := maxi(1, int(ceil(flame / 1.2)))
	for i in levels:
		var g := Node3D.new()
		var s := flame / float(levels) * 1.4
		g.scale = Vector3(s, s, s)
		g.position.y = float(i) * flame / float(levels)
		if fx:
			_pack_flames(ev, g, 1.0, seed + i * 11.0)
		else:
			_drawn_flames(ev, g, 1.0, seed + i * 11.0)
		root.add_child(g)
	if fx:
		var sp := FireModels.smoke(0.8, seed)
		sp.position.y = flame + 0.2
		root.add_child(sp)
	else:
		var sm := Node3D.new()
		sm.position.y = flame * 0.6
		_drawn_smoke(ev, sm, 1.0, seed)
		root.add_child(sm)
	if str(e.get("wild", "")) != "grass" or int(e["id"]) % 5 == 0:
		_fire_light(ev, e, root, stage)


## Above this a fire's coals are drawn in its heat's colour, degrees C.
const HOT_COALS_C := 1000.0


static func _fire_coals(ev: EntityViews, root: Node3D, stage: String, seed: float, hk := 0.5) -> void:
	var embers := stage == "embers"
	var coals := VoxelShapes.cached_node("fire.coals.embers" if embers else "fire.coals", _coal_mesh.bind(embers))
	coals.material_override = _flame_material(ev, 2, seed, 1.0 if stage == "embers" else 0.7, hk)
	coals.position.y = 0.02
	coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(coals)


## The glowing bed of a hot fire, wide enough to cover the pack's embers.
static func _hot_bed(ev: EntityViews, root: Node3D, seed: float, hk: float) -> void:
	var bed := VoxelShapes.cached_node("fire.coals.hot", _hot_coal_mesh)
	bed.material_override = _flame_material(ev, 2, seed, 1.0, hk)
	bed.position.y = 0.11
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bed)


static func _hot_coal_mesh() -> Mesh:
	# Lumps spread over the bed, with gaps the pack's embers show through.
	var g := VoxelShapes.new(0.015, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 30:
		var k := (i + 0.5) / 30.0
		var at := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * sqrt(k) * 0.17
		at.y = rng.randf_range(-0.012, 0.018) + 0.02 * (1.0 - k)
		g.ball(at, rng.randf_range(0.022, 0.034), Color.WHITE, Vector3(1.0, 0.8, 1.0))
	return g.mesh()


## Flame tongues from the pack's flipbook: a few camera-facing quads of
## different heights round the middle, each at its own frame.
static func _pack_flames(ev: EntityViews, root: Node3D, big: float, seed: float, hk := 0.5) -> void:
	var tongues := 1 + roundi(big * 2.0)
	for k in tongues:
		var fl := MeshInstance3D.new()
		var q := QuadMesh.new()
		var hgt := (0.8 - 0.22 * float(k % 3)) * (0.35 + 0.65 * big)
		q.size = Vector2(hgt * 0.8, hgt)
		fl.mesh = q
		var m := _flame_material(ev, 3, seed + k * 7.3, big, hk)
		m.set_shader_parameter("flipbook", FireModels.flame_texture())
		m.set_shader_parameter("fps", 16.0 + 4.0 * float(k % 2))
		fl.material_override = m
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := k * 2.4
		var off := 0.0 if k == 0 else 0.07
		fl.position = Vector3(cos(ang) * off, 0.05 + q.size.y * 0.5, sin(ang) * off)
		root.add_child(fl)


## Flame tongues drawn by the shader alone (when the fire pack is missing).
static func _drawn_flames(ev: EntityViews, root: Node3D, big: float, seed: float, hk := 0.5) -> void:
	var tongues := 2 + roundi(big * 3.0)
	for k in tongues:
		var fl := MeshInstance3D.new()
		var q := QuadMesh.new()
		var hgt := (0.75 - 0.25 * float(k % 3)) * big
		q.size = Vector2(0.32 * (0.6 + 0.4 * big), maxf(0.15, hgt))
		fl.mesh = q
		fl.material_override = _flame_material(ev, 0, seed + k * 7.3, big, hk)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := k * 2.4
		var off := 0.0 if k == 0 else 0.06
		fl.position = Vector3(cos(ang) * off, 0.04 + q.size.y * 0.5, sin(ang) * off)
		root.add_child(fl)


## Smoke rising above it: thin over a full fire, thicker from tinder and embers.
static func _drawn_smoke(ev: EntityViews, root: Node3D, big: float, seed: float) -> void:
	var smoke := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.9, 1.6)
	smoke.mesh = sq
	smoke.material_override = _flame_material(ev, 1, seed, 0.6 if big >= 1.0 else 0.9)
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position.y = (0.15 + 0.4 * big) + sq.size.y * 0.5
	root.add_child(smoke)


## Heat haze over a fire hot enough (FireHeat.shimmer; question 3535): one
## shared quad mesh and material, how strong in an instance uniform, drawn
## only within shimmer.draw_m of the camera and while Bloom is on (question
## 3740). It sits from just over the ring to above the flames.
static func _shimmer(ev: EntityViews, root: Node3D, heat_c: float, big: float) -> void:
	var amount := FireHeat.shimmer(heat_c)
	if amount <= 0.0:
		return
	if ev._shimmer_mat == null:
		ev._shimmer_mat = ShaderMaterial.new()
		ev._shimmer_mat.shader = load(EntityViews.SHIMMER_SHADER)
		ev._shimmer_mat.render_priority = 0   # under the flames (theirs is 1), so they stay on top
	var mi := MeshInstance3D.new()
	mi.mesh = VoxelShapes.cached("fire.shimmer", _shimmer_quad)
	mi.material_override = ev._shimmer_mat
	mi.set_instance_shader_parameter("amount", amount)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(FireHeat.cfg()["shimmer"]["draw_m"])
	mi.position.y = 0.25 + 0.35 * big + 0.8   # the quad's middle: its foot just over the ring
	mi.visible = ev.heat_shimmer
	mi.add_to_group(EntityViews.SHIMMER_GROUP)
	root.add_child(mi)


static func _shimmer_quad() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 1.6)
	return q


static func _fire_light(ev: EntityViews, e: Dictionary, root: Node3D, stage: String) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3) if FireSpread.is_wild(e) else FireHeat.light_colour(FireHeat.shown_c(e))   # redder from embers, whiter from a hot fire (question 3535)
	light.omni_range = Fires.light_m(e)
	light.light_energy = 0.25 if Fires.banked(e) else (0.6 if stage == "embers" else (1.0 if Fires.fuel_band(e) == 0 else 1.6))
	light.shadow_enabled = ev.light_shadows
	light.shadow_blur = 2.0
	light.add_to_group(EntityViews.FIRELIGHT_GROUP)
	light.position.y = CookViews.light_y(e)
	root.add_child(light)
	# Flicker: a loop of small random changes in brightness (look only).
	var base := light.light_energy
	var tw := light.create_tween().set_loops()
	for i in 6:
		tw.tween_property(light, "light_energy", base * randf_range(0.75, 1.15), randf_range(0.06, 0.16))
