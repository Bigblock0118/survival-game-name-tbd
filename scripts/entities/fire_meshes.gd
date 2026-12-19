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
	root.add_child(model)
	LightViews.set_lit(LightViews.anchor(model), Lights.glow_of(st))


## Material for fire_flame.gdshader: kind 0 flame, 1 smoke, 2 glowing coals.
static func _flame_material(ev: EntityViews, kind: int, seed: float, strength: float) -> ShaderMaterial:
	if ev._flame_shader == null:
		ev._flame_shader = load(EntityViews.FLAME_SHADER)
	var m := ShaderMaterial.new()
	m.shader = ev._flame_shader
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("strength", strength)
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
static func _fire_ring(ev: EntityViews, root: Node3D, sm: Material) -> void:
	var stone := EntityViews._shape_mesh("rock")
	var bed := MeshInstance3D.new()   # the ash bed inside the ring
	var bm := CylinderMesh.new()
	bm.top_radius = 0.27
	bm.bottom_radius = 0.29
	bm.height = 0.02
	bm.radial_segments = 12
	bed.mesh = bm
	bed.material_override = ev._surf("surface.ash", Color(0.2, 0.18, 0.16), Color(0.55, 0.53, 0.5), 3.0)
	bed.position.y = 0.01
	root.add_child(bed)
	for k in 7:
		var r := MeshInstance3D.new()
		r.mesh = stone
		r.material_override = sm
		var ang := k * TAU / 7.0
		r.position = Vector3(cos(ang) * 0.3, 0.03, sin(ang) * 0.3)
		r.rotation.y = ang
		root.add_child(r)


## The lay, tinder, tools, pot and stones on a fire, then its flames, smoke
## and light while it burns.
static func _fire_rest(ev: EntityViews, e: Dictionary, root: Node3D, sm: Material, look: Dictionary, packed: bool) -> void:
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
	radii.sort()   # alternate thin and thick round the circle so the teepee stays even
	var mixed: Array[float] = []
	while not radii.is_empty():
		mixed.append(radii.pop_front())
		if not radii.is_empty():
			mixed.append(radii.pop_back())
	radii = mixed
	var n := mini(radii.size(), 9) if bool(look["sticks"]) or not packed else 0
	var wm: Material
	if stage in ["kindling", "fuel", "embers"]:
		wm = ev._surf("surface.char", Color(0.32, 0.22, 0.14), Color.WHITE, 6.0)
	else:
		wm = ev._surf("surface.wood", Color(0.55, 0.42, 0.28), Color(0.75, 0.68, 0.6), 6.0)
	for k in n:
		var ang := k * TAU / maxf(1.0, n) + 0.3 + 0.25 * float(k % 2)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var a: Vector3
		var b: Vector3
		if stage == "embers":   # collapsed: short charred pieces lying in the middle
			a = dir * 0.15 + Vector3(0, 0.03, 0)
			b = -dir.rotated(Vector3.UP, 0.6) * 0.05 + Vector3(0, 0.03 + 0.012 * (k % 3), 0)
		else:
			var spread := 0.2 if radii[k] > 0.02 else 0.15
			a = dir * spread + Vector3(0, radii[k], 0)
			b = dir * 0.015 + Vector3(0, 0.32 if radii[k] > 0.02 else 0.25, 0)
		root.add_child(EntityViews._stick_between(a, b, radii[k], wm))
	if not (e.get("tinder", {}) as Dictionary).is_empty():   # a loose nest of tinder in the middle
		var t := MeshInstance3D.new()
		var nest := SphereMesh.new()
		nest.radius = 0.08
		nest.height = 0.07
		nest.radial_segments = 8
		nest.rings = 4
		t.mesh = nest
		t.material_override = ev._surf("surface.tinder", Color(0.82, 0.74, 0.55), Color(0.85, 0.85, 0.85), 4.0)
		t.position.y = 0.03
		root.add_child(t)
	for i in FireHardening.list(e).size():   # digging sticks with their points in the embers
		var hs := MeshInstance3D.new()
		hs.mesh = EntityViews._shape_mesh("rod")
		hs.material_override = ev._surf("surface.wood", Color(0.5, 0.4, 0.28), Color(0.8, 0.72, 0.62), 6.0)
		hs.rotation = Vector3(0, i * 1.2, PI * 0.42)
		hs.position = Vector3(0.3 - 0.1 * i, 0.12, 0.1 * i)
		root.add_child(hs)
	if Boiling.has_pot(e) and Boiling.fireproof(e["pot"]["stack"]):   # a fired clay pot sat in the fire
		var cp := MeshInstance3D.new()
		cp.mesh = PotModels.mesh("pot")
		var pc := EntityViews.item_color(e["pot"]["stack"])
		cp.material_override = ev._surf("detail.soft", pc, pc * 1.2, 4.0)
		cp.position.y = 0.03
		root.add_child(cp)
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
			var gm := MeshInstance3D.new()
			var gs := SphereMesh.new()
			gs.radius = 0.13
			gs.height = 0.16
			gs.radial_segments = 8
			gs.rings = 4
			gm.mesh = gs
			gm.position = fp.position + Vector3(0, -0.1, 0)
			gm.material_override = ev._surf("surface.tinder", Color(0.55, 0.55, 0.3), Color(0.65, 0.62, 0.4), 4.0)
			root.add_child(gm)
	for i in (e.get("stones", []) as Array).size():   # stones heating in it
		var stm := MeshInstance3D.new()
		stm.mesh = EntityViews._shape_mesh("rock")
		stm.scale = Vector3.ONE * 0.7
		if bool(e["stones"][i]["hot"]):
			stm.material_override = ev._surf("surface.stone", Color(0.75, 0.3, 0.15), Color(1.0, 0.45, 0.3), 4.0)
		else:
			stm.material_override = sm
		stm.position = Vector3(-0.12 + 0.08 * (i % 4), 0.05, -0.06 + 0.12 * (i / 4))
		root.add_child(stm)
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
		cm.mesh = PotModels.mesh("crucible")
		var cc := EntityViews.item_color(cru["st"])
		var hot := clampf((float(cru.get("t", 20.0)) - 500.0) / 700.0, 0.0, 1.0)
		var glow := cc.lerp(Color(1.0, 0.55, 0.2), hot)
		cm.material_override = ev._surf("detail.soft", glow, glow * (1.2 + hot), 4.0)
		cm.position.y = 0.05
		root.add_child(cm)
	if not stage in Fires.BURNING and stage != "embers":
		return
	var big := {"tinder": 0.35, "kindling": 0.6, "fuel": 1.0, "embers": 0.0}.get(stage, 0.0) as float
	var seed := float(int(e["id"]) % 97)
	var fx := packed and FireModels.has_fx()
	# Glowing coals under the flames (the whole fire once it is down to embers);
	# the pack's models bring their own ember bed from kindling on.
	if not packed or stage == "tinder":
		_fire_coals(ev, root, stage, seed)
	if big > 0.0 and fx:
		_pack_flames(ev, root, big, seed)
	elif big > 0.0:
		_drawn_flames(ev, root, big, seed)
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


static func _fire_coals(ev: EntityViews, root: Node3D, stage: String, seed: float) -> void:
	var coals := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.13 if stage == "embers" else 0.09
	dome.height = 0.07 if stage == "embers" else 0.04
	dome.radial_segments = 12
	dome.rings = 4
	coals.mesh = dome
	coals.material_override = _flame_material(ev, 2, seed, 1.0 if stage == "embers" else 0.7)
	coals.position.y = 0.02
	coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(coals)


## Flame tongues from the pack's flipbook: a few camera-facing quads of
## different heights round the middle, each at its own frame.
static func _pack_flames(ev: EntityViews, root: Node3D, big: float, seed: float) -> void:
	var tongues := 1 + roundi(big * 2.0)
	for k in tongues:
		var fl := MeshInstance3D.new()
		var q := QuadMesh.new()
		var hgt := (0.8 - 0.22 * float(k % 3)) * (0.35 + 0.65 * big)
		q.size = Vector2(hgt * 0.8, hgt)
		fl.mesh = q
		var m := _flame_material(ev, 3, seed + k * 7.3, big)
		m.set_shader_parameter("flipbook", FireModels.flame_texture())
		m.set_shader_parameter("fps", 16.0 + 4.0 * float(k % 2))
		fl.material_override = m
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := k * 2.4
		var off := 0.0 if k == 0 else 0.07
		fl.position = Vector3(cos(ang) * off, 0.05 + q.size.y * 0.5, sin(ang) * off)
		root.add_child(fl)


## Flame tongues drawn by the shader alone (when the fire pack is missing).
static func _drawn_flames(ev: EntityViews, root: Node3D, big: float, seed: float) -> void:
	var tongues := 2 + roundi(big * 3.0)
	for k in tongues:
		var fl := MeshInstance3D.new()
		var q := QuadMesh.new()
		var hgt := (0.75 - 0.25 * float(k % 3)) * big
		q.size = Vector2(0.32 * (0.6 + 0.4 * big), maxf(0.15, hgt))
		fl.mesh = q
		fl.material_override = _flame_material(ev, 0, seed + k * 7.3, big)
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


static func _fire_light(ev: EntityViews, e: Dictionary, root: Node3D, stage: String) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.omni_range = Fires.light_m(e)
	light.light_energy = 0.6 if stage == "embers" else 1.6
	light.shadow_enabled = ev.light_shadows
	light.shadow_blur = 2.0
	light.add_to_group(EntityViews.FIRELIGHT_GROUP)
	light.position.y = 0.5
	root.add_child(light)
	# Flicker: a loop of small random changes in brightness (look only).
	var base := light.light_energy
	var tw := light.create_tween().set_loops()
	for i in 6:
		tw.tween_property(light, "light_energy", base * randf_range(0.75, 1.15), randf_range(0.06, 0.16))
