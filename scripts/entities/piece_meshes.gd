class_name PieceMeshes
## Meshes for placed pieces drawn by EntityViews: traps, kept beehives, the
## compost bin, mortars, pit liners, bark buckets, log troughs and the M4
## food stores. Moved out of entity_views.gd (Q531, code health review,
## decided by Block 2026-12-18) so that file stops growing with every new
## piece. Each takes the EntityViews it builds for (`ev`) for its shared
## surface materials (`ev._surf`) and water surfaces; put a new placed
## piece's mesh here, or in its own helper like this one.

## A birch-bark bucket set down (water carriers): a tall bark body, its
## water level and a bent withy handle over the top.
static func bucket_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var m := CylinderMesh.new()
	m.top_radius = 0.15
	m.bottom_radius = 0.13
	m.height = 0.32
	m.radial_segments = 10
	mi.mesh = m
	mi.position.y = 0.16
	mat.albedo_color = Color(0.86, 0.84, 0.76)
	var wooden := str(e["stack"]["item"]) == "log_pail"   # hollowed from a log (question 253)
	if wooden:
		m.top_radius = 0.16
		m.bottom_radius = 0.15
		mat.albedo_color = Color(0.62, 0.48, 0.31)
	var fill := Liquids.amount(e["stack"]) / maxf(Liquids.capacity(e["stack"]), 0.001)
	if fill > 0.01:
		var wm := CylinderMesh.new()
		wm.top_radius = 0.135
		wm.bottom_radius = 0.135
		wm.height = 0.01
		ev._water_surface(e, root, wm, 0.02 + 0.28 * fill)
	var handle := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.135
	tm.outer_radius = 0.15
	tm.rings = 16
	tm.ring_segments = 4
	handle.mesh = tm
	handle.rotation = Vector3(PI * 0.5, 0, 0)
	handle.position.y = 0.32
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.47, 0.38, 0.24)
	handle.material_override = hm
	root.add_child(handle)
	if wooden:
		return ev._surf("surface.wood", mat.albedo_color, Color(0.85, 0.85, 0.85), 4.0)
	return ev._surf("bark.birch", mat.albedo_color, Color(0.85, 0.85, 0.85), 4.0)

## A hollowed log trough set down (water carriers): a long half log lying
## along x with its hollow and water level.
static func trough_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	# A dugout trough hollowed where its log lay (Hollowing) keeps the log's
	# length, thickness and direction; the hewn trough is 1 m along x.
	var length := float(e.get("length", 1.0))
	var r := float(e.get("radius", 0.21))
	var h := r * 1.4
	if e.has("dir"):
		var d: Vector3 = e["dir"]
		root.rotation.y = atan2(-d.z, d.x)
	var m := BoxMesh.new()
	m.size = Vector3(length, h, r * 2.0)
	mi.mesh = m
	mi.position.y = h * 0.5
	mat.albedo_color = Color(0.6, 0.47, 0.3)
	var hollow := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(length - 0.16, 0.02, r * 1.45)
	hollow.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.5, 0.38, 0.24) if not e.has("dir") else Color(0.33, 0.26, 0.19)
	hollow.material_override = hmat
	hollow.position.y = h + 0.005
	root.add_child(hollow)
	var fill := Liquids.amount(e["stack"]) / maxf(Liquids.capacity(e["stack"]), 0.001)
	if fill > 0.01:
		var wm := BoxMesh.new()
		wm.size = Vector3(length - 0.16, 0.01, r * 1.45)
		ev._water_surface(e, root, wm, h + 0.01 + 0.005 * fill)
	return ev._surf("bark.oak", mat.albedo_color, Color(0.85, 0.85, 0.85), 3.0)

## A rawhide liner pegged into a pit (M4.1 leftovers): a hide bowl filling
## the pit from its floor (the entity's pos) up to the rim, with pegs at the
## rim and the water level inside.
static func liner_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var depth := HotStones.PIT_DEPTH_M
	var m := CylinderMesh.new()
	m.top_radius = 0.24
	m.bottom_radius = 0.16
	m.height = depth
	m.radial_segments = 12
	m.cap_top = false
	mi.mesh = m
	mi.position.y = depth * 0.5
	mat.albedo_color = Color(0.8, 0.7, 0.5)
	var peg_mat := StandardMaterial3D.new()
	peg_mat.albedo_color = Color(0.55, 0.42, 0.28)
	for k in 4:
		var peg := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.015
		pm.bottom_radius = 0.008
		pm.height = 0.12
		peg.mesh = pm
		var ang := k * PI * 0.5 + 0.4
		peg.position = Vector3(cos(ang) * 0.27, depth + 0.03, sin(ang) * 0.27)
		peg.material_override = peg_mat
		root.add_child(peg)
	var cap := WaterContainers.capacity(e["stack"]["item"])
	var fill := WaterContainers.water_l(e["stack"]) / cap if cap > 0.0 else 0.0
	if fill > 0.01:
		var w := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		var r := lerpf(0.16, 0.24, fill)
		wm.top_radius = r
		wm.bottom_radius = r
		wm.height = 0.01
		w.mesh = wm
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.85, 0.88, 0.9) if HotStones.boiling(e) else Color(0.2, 0.3, 0.35)
		w.material_override = wmat
		w.position.y = 0.02 + (depth - 0.04) * fill
		root.add_child(w)
	var surf := ev._surf("surface.hide", mat.albedo_color, Color(0.9, 0.82, 0.68), 3.0)
	# The inside of the bowl: the same cylinder mirrored, so its inner faces
	# face the viewer looking down into the pit.
	var inner := MeshInstance3D.new()
	inner.mesh = m
	inner.scale = Vector3(-0.98, 1.0, 0.98)
	inner.position.y = depth * 0.5
	inner.material_override = surf
	root.add_child(inner)
	return surf

## A stone mortar: a squat, slightly tapered stone with a darker worn
## hollow; food in it shows as a heap of meal (coarse while still loaded,
## fine and pale once ground).
static func mortar_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.21
	cyl.bottom_radius = 0.25
	cyl.height = 0.2
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.position = Vector3(0, 0.1, 0)
	mat.albedo_color = Color(0.58, 0.56, 0.53)
	# Rounded rim so the top doesn't read as a sawn disc.
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.15
	rm.outer_radius = 0.215
	rm.rings = 16
	rm.ring_segments = 8
	rim.mesh = rm
	rim.scale = Vector3(1, 0.55, 1)
	rim.position = Vector3(0, 0.2, 0)
	rim.material_override = ev._surf("surface.stone", mat.albedo_color, EntityViews.STONE_TINT, 4.0)
	root.add_child(rim)
	# The ground-down hollow: smoother and darker than the outside.
	var hollow := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.155
	hc.bottom_radius = 0.155
	hc.height = 0.01
	hc.radial_segments = 16
	hollow.mesh = hc
	hollow.material_override = ev._surf("surface.stone", Color(0.3, 0.29, 0.28), EntityViews.STONE_TINT.darkened(0.45), 6.0)
	hollow.position = Vector3(0, 0.198, 0)
	root.add_child(hollow)
	var ground := not (e["done"] as Array).is_empty()
	if Mortars.loaded(e) > 0 or ground:
		var heap := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.11
		sm.height = 0.06
		heap.mesh = sm
		var tint := Color(0.8, 0.74, 0.6) if ground else Color(0.5, 0.38, 0.24)
		heap.material_override = ev._surf("detail.soft" if ground else "detail.stone", tint, tint, 3.0)
		heap.position = Vector3(0, 0.2, 0)
		root.add_child(heap)
	return ev._surf("surface.stone", mat.albedo_color, EntityViews.STONE_TINT, 3.0)

## A compost bin (Compost, Q128): a ring of stakes woven round with withies,
## open at the top, with a dark heap inside that rises as it fills and goes
## crumbly brown once it has rotted.
static func compost_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var r := 0.36
	var h := 0.42
	# The floor of the bin, then the woven wall as 12 thin panels (seen from
	# inside and out: the bin is open at the top).
	var floor_m := CylinderMesh.new()
	floor_m.top_radius = r
	floor_m.bottom_radius = r
	floor_m.height = 0.02
	floor_m.radial_segments = 12
	mi.mesh = floor_m
	mi.position = Vector3(0, 0.01, 0)
	mat.albedo_color = Color(0.5, 0.42, 0.28)
	var weave := ev._surf("surface.weave", mat.albedo_color, Color(0.78, 0.7, 0.56), 6.0)
	for i in 12:
		var ang := TAU * (float(i) + 0.5) / 12.0
		var pan := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(2.0 * r * sin(PI / 12.0) + 0.01, h, 0.03)
		pan.mesh = pb
		pan.material_override = weave
		pan.position = Vector3(cos(ang) * r, h * 0.5, sin(ang) * r)
		pan.rotation.y = -ang + PI * 0.5
		root.add_child(pan)
	var stake_m := ev._surf("surface.wood", Color(0.52, 0.42, 0.28), Color(0.8, 0.72, 0.6), 4.0)
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var st := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.045, h + 0.12, 0.045)
		st.mesh = sb
		st.material_override = stake_m
		st.position = Vector3(cos(ang) * (r + 0.01), (h + 0.12) * 0.5, sin(ang) * (r + 0.01))
		root.add_child(st)
	var units := Compost.held_units(e)
	if units > 0:
		var fill := clampf(float(units) / float(Compost.cfg().get("capacity", 48)), 0.1, 1.0)
		var heap := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = r * 0.85
		hm.bottom_radius = r * 0.95
		hm.height = h * fill
		hm.radial_segments = 12
		heap.mesh = hm
		heap.position = Vector3(0, h * fill * 0.5, 0)
		var rotted := Compost.ready_count(e) > 0 and (e.get("loads", []) as Array).is_empty()
		var tint := Color(0.26, 0.19, 0.12) if rotted else Color(0.42, 0.4, 0.22)
		heap.material_override = ev._surf("detail.soft" if rotted else "detail.fibre", tint, tint, 4.0)
		root.add_child(heap)
	return weave

## A kept hive standing upright. The log hive is a hollowed length of raw
## timber in its own bark; the bark hive a roll of birch bark with an
## overlapping seam. Both carry a birch-bark lid lashed down with spruce root
## and a dark entrance at the foot; an occupied hive has bees about the door
## and a honey-stained entrance.
static func hive_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var st: Dictionary = e["stack"]
	if str(GameData.item(str(st["item"])).get("beehive", {}).get("look", "")) == "tube":
		# A fired clay tube hive (question 244) lying on its side, its open
		# end stopped with a clay plug that has the entrance hole.
		mi.mesh = PotModels.mesh("tube")
		mi.rotation = Vector3(0, 0, PI * 0.5)
		mi.position = Vector3(0.225, 0.115, 0)
		mat.albedo_color = Color(0.72, 0.5, 0.36)
		var plug := MeshInstance3D.new()
		var pm := BoxMesh.new()   # square, like the box-model tube
		pm.size = Vector3(0.02, 0.19, 0.19)
		plug.mesh = pm
		plug.position = Vector3(-0.215, 0.115, 0)
		var plm := StandardMaterial3D.new()
		plm.albedo_color = Color(0.6, 0.42, 0.3)
		plug.material_override = plm
		root.add_child(plug)
		var hole := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.012, 0.03, 0.05)
		hole.mesh = hm
		hole.position = Vector3(-0.228, 0.07, 0)
		var holm := StandardMaterial3D.new()
		holm.albedo_color = Color(0.3, 0.2, 0.07) if bool(e.get("bees", false)) else Color(0.06, 0.045, 0.03)
		hole.material_override = holm
		root.add_child(hole)
		return null
	var log_hive := str(st["item"]) == "log_hive"
	var species := "oak"
	for p: Dictionary in st.get("parts", []):
		if BlockTextures.entity_layer("bark." + str(p.get("material", ""))) >= 0:
			species = str(p["material"])
			break
	var r := 0.17 if log_hive else 0.14
	var h := 0.55 if log_hive else 0.5
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r * (1.04 if log_hive else 1.0)
	cyl.height = h
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.position = Vector3(0, h * 0.5, 0)
	mat.albedo_color = Color(0.45, 0.35, 0.24) if log_hive else Color(0.86, 0.82, 0.72)
	var body: Material
	if log_hive:
		body = ev._surf("bark." + species, mat.albedo_color, Color(0.74, 0.68, 0.6), 7.0)
	else:
		body = ev._surf("bark.birch", mat.albedo_color, Color(0.7, 0.67, 0.6), 5.0)
	var lid_bark := ev._surf("bark.birch", Color(0.84, 0.8, 0.7), Color(0.66, 0.63, 0.57), 5.0)
	var root_cord := ev._surf("surface.tinder", Color(0.5, 0.36, 0.24), Color(0.6, 0.44, 0.32), 10.0)
	# Lid: a bark disc a little wider than the body.
	var lid := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = r * 1.12
	lm.bottom_radius = r * 1.14
	lm.height = 0.025
	lm.radial_segments = 14
	lid.mesh = lm
	lid.position = Vector3(0, h + 0.012, 0)
	lid.rotation.y = 0.4
	lid.material_override = lid_bark
	root.add_child(lid)
	if log_hive:
		# Two root lashings cross the lid and run down the sides to a band.
		for a: float in [0.0, PI * 0.5]:
			var strap := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(r * 2.26, 0.012, 0.014)
			strap.mesh = sm
			strap.position = Vector3(0, h + 0.03, 0)
			strap.rotation.y = a
			strap.material_override = root_cord
			root.add_child(strap)
			for side: float in [-1.0, 1.0]:
				var drop := MeshInstance3D.new()
				var dm2 := BoxMesh.new()
				dm2.size = Vector3(0.012, 0.13, 0.014)
				drop.mesh = dm2
				drop.position = Vector3(cos(a) * side * (r + 0.008), h - 0.04, -sin(a) * side * (r + 0.008))
				drop.material_override = root_cord
				root.add_child(drop)
		var band := MeshInstance3D.new()
		var bt := TorusMesh.new()
		bt.inner_radius = r * 1.02
		bt.outer_radius = r * 1.02 + 0.014
		band.mesh = bt
		band.position = Vector3(0, h - 0.1, 0)
		band.material_override = root_cord
		root.add_child(band)
	else:
		# The overlapping seam of the rolled bark, and two root lashings.
		var seam := MeshInstance3D.new()
		var sem := BoxMesh.new()
		sem.size = Vector3(0.06, h * 0.98, 0.016)
		seam.mesh = sem
		seam.position = Vector3(r * 0.5, h * 0.5, r * 0.87)
		seam.rotation.y = PI / 6.0
		seam.material_override = body
		root.add_child(seam)
		for y: float in [0.12, h - 0.1, h + 0.006]:
			var band := MeshInstance3D.new()
			var bt := TorusMesh.new()
			var br := r * (1.12 if y > h else 1.01)
			bt.inner_radius = br
			bt.outer_radius = br + 0.013
			band.mesh = bt
			band.position = Vector3(0, y, 0)
			band.material_override = root_cord
			root.add_child(band)
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.07, 0.04, 0.012)
	door.mesh = dm
	var doorm := StandardMaterial3D.new()
	doorm.albedo_color = Color(0.06, 0.045, 0.03)
	doorm.roughness = 1.0
	var bees := bool(e.get("bees", false))
	if bees:
		doorm.albedo_color = Color(0.3, 0.2, 0.07)   # busy, honey-stained entrance
		doorm.roughness = 0.5
	door.material_override = doorm
	door.position = Vector3(0, 0.07, r + 0.001)
	root.add_child(door)
	if bees:
		var bee_mat := StandardMaterial3D.new()
		bee_mat.albedo_color = Color(0.2, 0.15, 0.06)
		var bee_mesh := BoxMesh.new()
		bee_mesh.size = Vector3(0.009, 0.007, 0.014)
		for i in 6:
			var bee := MeshInstance3D.new()
			bee.mesh = bee_mesh
			bee.material_override = bee_mat
			var ang := -0.9 + 0.36 * i
			bee.position = Vector3(sin(ang) * (r + 0.05 + 0.03 * (i % 3)), 0.06 + 0.035 * ((i * 7) % 4), cos(ang) * (r + 0.05 + 0.03 * (i % 3)))
			bee.rotation.y = ang * 2.0
			root.add_child(bee)
	return body

## A set trap: a snare (stake and cord noose), a deadfall (a flat stone
## propped on a figure-4 of sticks), a basket fish trap (woven withies with a
## dark funnel mouth), a gorge line (stake and line into the water), a
## fishing net (float line, mesh and sinkers) or a pit cover (stick lattice
## under leaf litter). A
## catch lies beside it as the animal's carcass model.
static func trap_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var body: Material = null
	var stick := ev._surf("bark.pine", Color(0.55, 0.44, 0.3), Color.WHITE, 6.0)
	var cord := ev._surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.6, 0.52, 0.4), 10.0)
	match str(e["kind"]):
		"fish_trap":
			var c := CylinderMesh.new()
			c.top_radius = 0.12
			c.bottom_radius = 0.22
			c.height = 0.8
			c.radial_segments = 14
			mi.mesh = c
			mi.rotation.z = PI * 0.5
			mat.albedo_color = Color(0.55, 0.5, 0.32)
			body = ev._surf("surface.weave", mat.albedo_color, Color.WHITE, 6.0)
			var mouth := MeshInstance3D.new()
			var mm := CylinderMesh.new()
			mm.top_radius = 0.04
			mm.bottom_radius = 0.2
			mm.height = 0.25
			mouth.mesh = mm
			mouth.rotation.z = PI * 0.5
			mouth.position = Vector3(0.28, 0, 0)
			var dm := StandardMaterial3D.new()
			dm.albedo_color = Color(0.16, 0.13, 0.1)
			mouth.material_override = dm
			root.add_child(mouth)
			root.add_child(EntityViews._stick_between(Vector3(-0.44, -0.25, 0), Vector3(-0.44, 0.35, 0), 0.02, stick))
		"fishing_net":
			# A set net: a float line with birch-bark floats, knotted cord
			# mesh hanging below it, stone sinkers along the foot.
			var top := BoxMesh.new()
			top.size = Vector3(1.6, 0.014, 0.014)
			mi.mesh = top
			mat.albedo_color = Color(0.62, 0.58, 0.44)
			body = cord
			var drop := 0.5
			var foot := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(1.6, 0.012, 0.012)
			foot.mesh = fm
			foot.position = Vector3(0, -drop, 0)
			foot.material_override = cord
			root.add_child(foot)
			# Diamond mesh: crossing diagonals between float line and foot line.
			var net_cord := ev._surf("surface.tinder", Color(0.55, 0.5, 0.4), Color(0.62, 0.58, 0.48), 12.0)
			var cells := 16
			var w := 1.6 / cells
			for i in cells:
				var x0 := -0.8 + w * i
				# Each column of meshes zig-zags down: diamonds a cell wide.
				for k in 4:
					var y0 := -drop * k / 4.0
					var y1 := -drop * (k + 1) / 4.0
					var xa := x0 if k % 2 == 0 else x0 + w
					var xb := x0 + w if k % 2 == 0 else x0
					root.add_child(EntityViews._stick_between(Vector3(xa, y0, 0), Vector3(xb, y1, 0), 0.003, net_cord))
					root.add_child(EntityViews._stick_between(Vector3(xb, y0, 0), Vector3(xa, y1, 0), 0.003, net_cord))
			var float_bark := ev._surf("bark.birch", Color(0.84, 0.8, 0.7), Color(0.76, 0.73, 0.67), 8.0)
			for i in 5:
				var fl := MeshInstance3D.new()
				var flm := CylinderMesh.new()
				flm.top_radius = 0.028
				flm.bottom_radius = 0.028
				flm.height = 0.09
				flm.radial_segments = 8
				fl.mesh = flm
				fl.rotation.z = PI * 0.5
				fl.position = Vector3(-0.7 + 0.35 * i, 0.012, 0)
				fl.material_override = float_bark
				root.add_child(fl)
			var sinker := ev._surf("surface.stone", Color(0.5, 0.48, 0.46), EntityViews.STONE_TINT, 6.0)
			for i in 4:
				var sk := MeshInstance3D.new()
				var skm := SphereMesh.new()
				skm.radius = 0.035
				skm.height = 0.05
				skm.radial_segments = 8
				skm.rings = 4
				sk.mesh = skm
				sk.position = Vector3(-0.6 + 0.4 * i, -drop - 0.02, 0)
				sk.material_override = sinker
				root.add_child(sk)
		"pit_cover":
			# A lattice of sticks laid over the pit mouth, hidden under a
			# scatter of leaf litter.
			var leaves := BoxMesh.new()
			leaves.size = Vector3(0.96, 0.015, 0.96)
			mi.mesh = leaves
			mi.position = Vector3(0, -0.006, 0)
			mat.albedo_color = Color(0.36, 0.3, 0.2)
			body = ev._surf("surface.tinder", mat.albedo_color, Color(0.46, 0.38, 0.26), 3.0)
			for i in 3:
				var o := -0.32 + 0.32 * i
				root.add_child(EntityViews._stick_between(Vector3(-0.55, -0.028, o + 0.03 * (i - 1)), Vector3(0.55, -0.028, o - 0.04 * (i - 1)), 0.014, stick))
				root.add_child(EntityViews._stick_between(Vector3(o - 0.03, -0.05, -0.55), Vector3(o + 0.05, -0.05, 0.55), 0.014, stick))
			var litter := ev._surf("surface.tinder", Color(0.45, 0.36, 0.22), Color(0.56, 0.44, 0.28), 5.0)
			for i in 6:
				var clump := MeshInstance3D.new()
				var cm := BoxMesh.new()
				cm.size = Vector3(0.22 + 0.05 * (i % 3), 0.012, 0.16 + 0.04 * (i % 2))
				clump.mesh = cm
				clump.position = Vector3(-0.3 + 0.3 * (i % 3) + 0.05 * (i % 2), 0.008 + 0.002 * i, -0.2 + 0.4 * (i / 3) + 0.06 * (i % 3 - 1))
				clump.rotation.y = 0.5 * i
				clump.material_override = litter
				root.add_child(clump)
		"box_trap":
			# A long plank box, its drop door held up on a figure-4 trigger;
			# shut (and the animal unseen inside) once it has caught.
			var bx := BoxMesh.new()
			bx.size = Vector3(0.75, 0.3, 0.32)
			mi.mesh = bx
			mi.position = Vector3(0, 0.15, 0)
			mat.albedo_color = Color(0.6, 0.48, 0.32)
			body = ev._surf("surface.wood", mat.albedo_color, Color(0.8, 0.72, 0.62), 4.0)
			var shut := str(e.get("catch", "")) != ""
			var door := MeshInstance3D.new()
			var dm := BoxMesh.new()
			dm.size = Vector3(0.03, 0.3, 0.32)
			door.mesh = dm
			door.material_override = body
			if shut:
				door.position = Vector3(0.39, 0.15, 0)
			else:
				door.position = Vector3(0.39, 0.42, 0)
			root.add_child(door)
			var dark := MeshInstance3D.new()
			var km := BoxMesh.new()
			km.size = Vector3(0.01, 0.24, 0.26)
			dark.mesh = km
			dark.position = Vector3(0.376, 0.15, 0)
			var kmat := StandardMaterial3D.new()
			kmat.albedo_color = Color(0.12, 0.1, 0.08)
			dark.material_override = kmat
			if not shut:
				root.add_child(dark)
			root.add_child(EntityViews._stick_between(Vector3(0.39, 0.3, 0.0), Vector3(0.39, 0.62, 0.0), 0.008, cord))
			root.add_child(EntityViews._stick_between(Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.5, 0.0), 0.01, stick))
			root.add_child(EntityViews._stick_between(Vector3(-0.12, 0.31, 0.0), Vector3(0.39, 0.62, 0.0), 0.009, stick))
		"deadfall":
			# The propped stone: a broad flat slab, or a smaller lump of rubble.
			var kept: Array = e.get("kept", [])
			var slab := not kept.is_empty() and str((kept[0] as Dictionary)["item"]) == "sandstone_slab"
			var b := BoxMesh.new()
			b.size = Vector3(0.6, 0.1, 0.45) if slab else Vector3(0.4, 0.08, 0.3)
			mi.mesh = b
			mat.albedo_color = Color(0.62, 0.52, 0.4) if slab else Color(0.55, 0.53, 0.5)
			body = ev._surf("surface.stone", mat.albedo_color, EntityViews.STONE_TINT, 4.0)
			if e.has("log"):
				# A felled log as the weight (question 801): its far end on the
				# ground, the near end propped over the trigger, or fallen flat.
				var lg: Dictionary = e["log"]
				var lr := clampf(float(lg.get("radius", 0.15)), 0.06, 0.35)
				var ld: Vector3 = lg.get("dir", Vector3(1, 0, 0))
				ld.y = 0.0
				ld = ld.normalized() if ld.length() > 0.01 else Vector3(1, 0, 0)
				var fallen := Traps.is_sprung(e)
				var near := Vector3(0, lr + (0.1 if str(e.get("catch", "")) != "" else 0.0) if fallen else lr + 0.2, 0) - ld * 0.15
				var far := near + ld * float(lg.get("length", 2.0))
				far.y = lr
				mi.mesh = null
				body = ev._surf("bark." + str(lg.get("species", "pine")), Color(0.45, 0.36, 0.26), Color.WHITE, 4.0)
				root.add_child(EntityViews._stick_between(near, far, lr, body))
			if Traps.is_sprung(e):
				# Fallen: the stone lies flat (tipped up over a catch under its
				# far edge) and the trigger sticks lie scattered.
				var has_catch := str(e.get("catch", "")) != ""
				mi.position = Vector3(0, 0.1 if has_catch else 0.05, 0.08)
				mi.rotation.x = -0.18 if has_catch else 0.0
				root.add_child(EntityViews._stick_between(Vector3(-0.3, 0.01, -0.2), Vector3(-0.1, 0.01, -0.28), 0.01, stick))
				root.add_child(EntityViews._stick_between(Vector3(0.18, 0.01, -0.22), Vector3(0.36, 0.01, -0.12), 0.009, stick))
				root.add_child(EntityViews._stick_between(Vector3(0.3, 0.01, 0.02), Vector3(0.34, 0.01, 0.3), 0.008, stick))
			else:
				mi.position = Vector3(0, 0.12, -0.04)
				mi.rotation.x = 0.55
				# Figure-4 trigger under the raised edge: upright, diagonal, bait bar.
				root.add_child(EntityViews._stick_between(Vector3(0.0, 0.0, 0.1), Vector3(0.0, 0.2, 0.1), 0.01, stick))
				root.add_child(EntityViews._stick_between(Vector3(-0.12, 0.02, 0.02), Vector3(0.02, 0.24, 0.12), 0.009, stick))
				root.add_child(EntityViews._stick_between(Vector3(-0.16, 0.06, 0.06), Vector3(0.14, 0.06, 0.06), 0.008, stick))
				if str(e.get("bait", "")) != "":
					# Bait on the end of the bait bar: green for greens and seeds, red for meat.
					var bait := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = Vector3(0.05, 0.035, 0.05)
					bait.mesh = bm
					bait.position = Vector3(0.14, 0.075, 0.06)
					var bmat := StandardMaterial3D.new()
					bmat.albedo_color = Color(0.62, 0.22, 0.18) if Traps.bait_group(str(e["kind"]), str(e["bait"])) == "meat" else Color(0.42, 0.56, 0.22)
					bait.material_override = bmat
					root.add_child(bait)
		"gorge_line":
			var c := CylinderMesh.new()
			c.top_radius = 0.015
			c.bottom_radius = 0.02
			c.height = 0.5
			mi.mesh = c
			mi.position = Vector3(0, 0.25, 0)
			mi.rotation.z = -0.35
			mat.albedo_color = Color(0.55, 0.44, 0.3)
			body = stick
			root.add_child(EntityViews._stick_between(Vector3(0.18, 0.46, 0), Vector3(0.55, -0.3, 0.0), 0.003, cord))
		_:
			# Snare: a stake with a cord noose held open beside it.
			var c := CylinderMesh.new()
			c.top_radius = 0.015
			c.bottom_radius = 0.02
			c.height = 0.35
			mi.mesh = c
			mi.position = Vector3(0, 0.17, 0)
			mat.albedo_color = Color(0.55, 0.44, 0.3)
			body = stick
			root.add_child(EntityViews._stick_between(Vector3(0, 0.3, 0), Vector3(0.1, 0.18, 0), 0.004, cord))
			var loop := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.07
			tm.outer_radius = 0.078
			tm.rings = 16
			tm.ring_segments = 4
			loop.mesh = tm
			loop.rotation.z = PI * 0.5
			loop.position = Vector3(0.1, 0.1, 0)
			loop.material_override = cord
			root.add_child(loop)
	if str(e.get("catch", "")) != "" and str(e["kind"]) != "box_trap":
		var cm := AnimalModels.build({"type": "carcass", "species": e["catch"], "step": 0, "spoil": 0.0})
		if cm != null:
			cm.position = Vector3(0.0, 0.0, 0.35)
			root.add_child(cm)
	return body

## A bark box or a lined storage pit (placed storage). Box: a birch-bark box with an overhanging lid tied down by
## two cord bands (a dark pitch line along the lid seam once sealed). Pit: a
## lining of overlapping bark sheets or a mat of cut grass on the pit floor,
## with a few wrapped bundles of food on it when stocked.
static func store_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mi: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var bm := BoxMesh.new()
	mi.mesh = bm
	var cord := ev._surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.56, 0.47, 0.36), 8.0)
	if not Storage.is_pit(e):
		bm.size = Vector3(0.34, 0.2, 0.26)
		mi.position = Vector3(0, 0.1, 0)
		mat.albedo_color = Color(0.84, 0.8, 0.7)
		var bark := ev._surf("bark.birch", mat.albedo_color, Color(0.76, 0.73, 0.67), 4.0)
		var lid := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.37, 0.045, 0.29)
		lid.mesh = lm
		lid.position = Vector3(0, 0.222, 0)
		lid.material_override = bark
		root.add_child(lid)
		for x: float in [-0.1, 0.1]:
			var band := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.018, 0.255, 0.3)
			band.mesh = cm
			band.position = Vector3(x, 0.125, 0)
			band.material_override = cord
			root.add_child(band)
		if bool((e["item"] as Dictionary).get("sealed", false)):
			var seam := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.35, 0.014, 0.27)
			seam.mesh = sm
			seam.position = Vector3(0, 0.193, 0)
			var pm := StandardMaterial3D.new()
			pm.albedo_color = Color(0.22, 0.14, 0.07)
			pm.roughness = 0.35
			seam.material_override = pm
			root.add_child(seam)
		return bark
	# Pit lining on the pit floor.
	var used := Storage.used(e)
	var stocked := used > 0
	var lining: Material
	if e["pit"] == "birch_bark":
		mat.albedo_color = Color(0.86, 0.84, 0.76)
		lining = ev._surf("bark.birch", mat.albedo_color, Color(0.74, 0.71, 0.65), 4.0)
		bm.size = Vector3(0.44, 0.02, 0.44)
		mi.position = Vector3(0, 0.01, 0)
		# Overlapping sheets, each a little turned.
		for i in 3:
			var sh := MeshInstance3D.new()
			var shm := BoxMesh.new()
			shm.size = Vector3(0.3, 0.012, 0.2)
			sh.mesh = shm
			sh.position = Vector3(-0.07 + 0.07 * i, 0.024 + 0.006 * i, -0.11 + 0.11 * i)
			sh.rotation.y = [0.3, -0.2, 0.15][i]
			sh.material_override = lining
			root.add_child(sh)
	else:
		mat.albedo_color = Color(0.6, 0.62, 0.36)
		lining = ev._surf("surface.tinder", mat.albedo_color, Color(0.5, 0.56, 0.34), 6.0)
		bm.size = Vector3(0.46, 0.04, 0.46)
		mi.position = Vector3(0, 0.02, 0)
	if stocked:
		var wrap := ev._surf("surface.tinder", Color(0.5, 0.42, 0.3), Color(0.55, 0.48, 0.38), 6.0)
		for i in mini(4, used + 1):
			var b := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.07
			sp.height = 0.08
			b.mesh = sp
			b.position = Vector3([-0.1, 0.09, -0.06, 0.1][i], 0.07, [-0.08, -0.06, 0.1, 0.09][i])
			b.material_override = wrap
			root.add_child(b)
	return lining


## A plank sluice in a stream (Sluices): a trough of three boards, head into
## the current, with stick riffles across the bottom, and gravel (green when
## it is crushed ore) behind them while it washes.
static func sluice_mesh(ev: EntityViews, e: Dictionary, root: Node3D, mat: StandardMaterial3D) -> void:
	mat.albedo_color = Color(0.5, 0.4, 0.28)
	var f: Array = e.get("facing", [0.0, 1.0])
	root.rotation.y = atan2(float(f[0]), float(f[1]))
	var wm := ev._surf("surface.wood", Color(0.62, 0.5, 0.34), Color(0.9, 0.86, 0.8))
	var boards := [[Vector3(0, 0.06, 0), Vector3(0.36, 0.03, 1.2)], [Vector3(-0.19, 0.14, 0), Vector3(0.03, 0.2, 1.2)],
		[Vector3(0.19, 0.14, 0), Vector3(0.03, 0.2, 1.2)], [Vector3(0, 0.16, -0.58), Vector3(0.36, 0.2, 0.03)]]
	for b in boards:
		var m := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = b[1]
		m.mesh = bx
		m.position = b[0]
		m.material_override = wm
		root.add_child(m)
	var bark := ev._surf("bark.birch", Color(0.45, 0.36, 0.26), Color.WHITE, 2.0)
	for k in 4:
		var r := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.34, 0.025, 0.025)
		r.mesh = rb
		r.position = Vector3(0, 0.09, -0.3 + k * 0.22)
		r.material_override = bark
		root.add_child(r)
	if int(e.get("loads", 0)) + int(e.get("ore_loads", 0)) > 0 or int(e.get("grains", 0)) > 0:
		var g := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = Vector3(0.33, 0.03, 0.5)
		g.mesh = gb
		g.position = Vector3(0, 0.09, -0.25)
		var ore := int(e.get("ore_loads", 0)) > 0
		g.material_override = ev._surf("surface.stone", Color(0.42, 0.5, 0.4) if ore else Color(0.5, 0.48, 0.44), Color(0.7, 0.85, 0.72) if ore else Color(0.75, 0.73, 0.7))
		root.add_child(g)
