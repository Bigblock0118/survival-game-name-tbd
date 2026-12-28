extends RefCounted
## Smoke checks for a waterfall's sheet against the water's flow map (Kyle,
## 2026-12-25: a river's step drawn with no falling sheet until "it fixed it
## self" a few seconds later). The map says where the sea is, and the water
## shader hides the sides of sea water the tide has drawn down; the map is
## made a little behind the player, so it could say "sea" over a river. The
## shader now takes no water above the sea's height for the sea, which holds
## only while no waterfall lands on water at the sea's height: checked here.


static func run(t) -> void:
	print("-- waterfalls and the flow map: a river above the sea is never drawn as sea")
	var src := FileAccess.get_file_as_string("res://scripts/world/water.gdshader")
	var guard := src.find("if (world_pos.y > sea_top + 0.3 && COLOR.g <= 0.5) {\n\t\ttide_a = 1.0;")
	var read := src.find("float tide_a = textureLod(flow, map_uv, 0.0).a;")
	var used := src.find("float sea = clamp((1.0 - tide_a)")
	t.check(read >= 0 and guard > read and used > guard,
		"the water shader takes water above the sea's height for fresh, before the tide, the salt colour and the waves are worked out")
	var w := VoxelWorld.new()
	w.set_span(2, 2, 4, 4)
	w.generate(int(t.world.world_seed), true, [Vector3(500, 0, 500)])
	# The sea's surface as the shader knows it, and a fall's foot (on its
	# pool's surface, a block's top).
	var sea_top := Basins.SEA_LEVEL + 1.0 - ChunkMesher.WATER_DROP
	var low := INF
	for f: Dictionary in w.fall_feet:
		low = minf(low, (f["pos"] as Vector3).y - ChunkMesher.WATER_DROP)
	t.check(not w.fall_feet.is_empty() and low > sea_top + 0.3,
		"every waterfall lands above the sea's height, so all of its sheet is kept (%d falls, the lowest pool %.2f m over the sea)" % [w.fall_feet.size(), low - sea_top])
	w.free()
