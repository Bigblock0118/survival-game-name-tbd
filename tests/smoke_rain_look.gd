extends RefCounted
## Smoke checks for how rain looks (Block, 2026-12-29: "rain needs to look
## better"; RainLook): drips off roof edges and not off the ground, far rain
## only while it rains and not down a cave, and the haze it brings. Look only.


static func _scan(look: RainLook, w: VoxelWorld, cam: Vector3, precip: float) -> void:
	for i in 400:
		look.update(precip, Vector2.ZERO, cam, w, 0.02)
		if precip <= 0.0 or (look._next < 0 and i > 0):
			return


## The drips of the last scan that hang over the roof put at `site`.
static func _over(look: RainLook, w: VoxelWorld, site: Vector3i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in RainLook.edges(w, look._cols, look._centre):
		var at: Vector3 = d["at"]
		if absf(at.x - (site.x + 0.5)) < 2.0 and absf(at.z - (site.z + 0.5)) < 2.0:
			out.append(d)
	return out


static func run(t) -> void:
	print("-- rain look")
	var w: VoxelWorld = t.world
	var site: Vector3i = t.main_site
	var cam := Vector3(site.x + 0.5, site.y + 2.6, site.z + 0.5)
	var look := RainLook.new()
	t.root.add_child(look)
	_scan(look, w, cam, 0.9)
	t.check(look.rings[0].visible and _over(look, w, site).is_empty(), "it rains into the distance, and open ground drips nowhere")
	var plank := BlockRegistry.state_of("plank_block")
	var roof: Array[Vector3i] = []
	var before: Array[int] = []
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var b := site + Vector3i(dx, 4, dz)
			roof.append(b)
			before.append(w.get_block(b.x, b.y, b.z))
			w.set_block(b.x, b.y, b.z, plank)
	_scan(look, w, cam, 0.9)
	_scan(look, w, cam, 0.9)   # a scan under way when the roof went up is followed by another
	var drips := _over(look, w, site)
	t.check(drips.size() == 12 * RainLook.DRIPS_PER_EDGE, "a 3 by 3 roof drips off its twelve outer sides (%d drips)" % drips.size())
	var right := not drips.is_empty()
	for d in drips:
		right = right and is_equal_approx((d["at"] as Vector3).y, float(site.y + 4)) and float(d["fall"]) >= RainLook.DRIP_DROP_M
	t.check(right, "from the roof's underside, down to what is beside it")
	t.check(look.drips.visible, "and the drips are drawn")
	look.open_sky = 0.0
	_scan(look, w, cam, 0.9)
	t.check(not look.rings[0].visible, "no far rain down a cave")
	_scan(look, w, cam, 0.0)
	t.check(not look.drips.visible and not look.rings[1].visible, "and none of it once the rain stops")
	for i in roof.size():
		w.set_block(roof[i].x, roof[i].y, roof[i].z, before[i])
	look.free()
	var sky := WorldLighting.new()
	var air := func(rain: float, cave: float) -> float:
		sky.env.fog_density = 0.01
		sky.rain_haze = rain
		sky.cave_sky = cave
		sky._rain()
		return sky.env.fog_density
	t.check(air.call(1.0, 1.0) > air.call(0.4, 1.0) and air.call(0.4, 1.0) > 0.01, "the harder it rains the thicker the air")
	t.check(is_equal_approx(air.call(0.0, 1.0), 0.01) and is_equal_approx(air.call(1.0, 0.0), 0.01), "dry air and cave air are left alone")
	sky.free()
