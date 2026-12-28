extends RefCounted
## Use the same known floodplain as smoke_floodplain, in a fresh region.
const REGION := preload("res://tests/smoke_floodplain.gd").REGION


static func run(t) -> void:
	var w := VoxelWorld.new()
	t.root.add_child(w)
	w.set_span(4, 2, 4, 2)
	w.keep_m = 10.0
	var at := Vector3(REGION.x + 0.5, 0, REGION.y + 0.5) * WorldGenerator.REGION
	w.generate(t.world.world_seed, true, [at])
	var east := REGION + Vector2i.RIGHT
	t.check(not w.gen.is_built(east), "east region starts unbuilt")
	w.gen.build_region(east, true)
	var first := _plants(w)
	var reverse := VoxelWorld.new()
	t.root.add_child(reverse)
	reverse.set_span(4, 2, 4, 2)
	reverse.keep_m = 10.0
	reverse.generate(t.world.world_seed, true, [at + Vector3.RIGHT * WorldGenerator.REGION])
	t.check(not reverse.gen.is_built(REGION), "east built before floodplain")
	reverse.gen.build_region(REGION, true)
	t.check(not first.is_empty() and first == _plants(reverse), "same reeds and rushes with neighbour first or last")
	reverse.gen.wait_workers()
	reverse.queue_free()
	var found := Floodplains.nearest(w, Vector2(at.x, at.z))
	t.check(found.x != INF, "the floodplain jump finds the oxbow region")
	var marsh := {}
	for e in w.generated_entities:
		if e["type"] != "plant" or e["species"] not in ["rushes", "reeds"]:
			continue
		var p: Vector3 = e["pos"]
		var bank := Vector2i(floori(p.x), floori(p.z))
		if not WorldGenerator.on_floodplain(w, bank.x, bank.y):
			continue
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var water := bank + d
			if w.water_surface(water.x, water.y) >= 0 and w.flow_at(water.x, water.y) == Vector2.ZERO:
				marsh[e["species"]] = true
				break
	for species in ["rushes", "reeds"]:
		t.check(marsh.has(species), "%s grow beside still oxbow water on the floodplain" % species)
	w.queue_free()


static func _plants(w: VoxelWorld) -> Dictionary:
	var result := {}
	var bounds := Rect2i(REGION * WorldGenerator.REGION, Vector2i.ONE * WorldGenerator.REGION)
	for plant: Dictionary in w.generated_entities:
		if plant["type"] == "plant" and plant["species"] in ["rushes", "reeds"]:
			var p: Vector3 = plant["pos"]
			if bounds.has_point(Vector2i(floori(p.x), floori(p.z))):
				result[p] = plant["species"]
	return result
