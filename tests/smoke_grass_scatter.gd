extends RefCounted
## Smoke checks for patchier, more random tall grass (Block, 2026-12-18):
## the share of grass blocks carrying a stand ranges from near bare (lone
## tufts on single blocks) to thick, changes over a few metres as well as
## across wide swaths, and each stand's clump size and spot on its block
## vary but stay inside it. Own file so parallel branches don't collide in
## smoke_test.gd; run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- tall grass: patchier and more random")
	var ws: int = t.world.world_seed
	var thin := 0
	var thick := 0
	var mid := 0
	var n := 0
	var jumps := 0
	var pairs := 0
	for z in range(0, 1024, 3):
		for x in range(0, 1024, 3):
			var d := TallGrass.local_density(ws, x, z)
			n += 1
			if d < 0.2:
				thin += 1
			elif d > 0.85:
				thick += 1
			else:
				mid += 1
			# Over 6 m the share often changes a lot: small clumps and gaps.
			if absf(TallGrass.local_density(ws, x + 6, z) - d) > 0.2:
				jumps += 1
			pairs += 1
	# Near-bare share lowered from 0.05 when Kyle made grass denser (question 460).
	# Between share lowered from 0.5 when Block asked for more sparse areas (2026-12-20): clearings take ground from the middle.
	t.check(float(thin) / n > 0.03 and float(thick) / n > 0.08 and float(mid) / n > 0.35,
		"tall grass ranges from near-bare ground with lone tufts to thick stands (thin %.3f, thick %.2f, between %.2f)" % [float(thin) / n, float(thick) / n, float(mid) / n])
	t.check(float(jumps) / pairs > 0.15, "grass thickness changes within a few metres, not only across wide swaths (%.2f)" % [float(jumps) / pairs])
	# Lone stands: on thin ground, stands with no neighbour carrying one.
	var lone := 0
	for z in range(0, 512):
		for x in range(0, 512):
			if TallGrass.local_density(ws, x, z) < 0.3 and TallGrass.grows_at(ws, x, z):
				var any := false
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if TallGrass.grows_at(ws, x + o.x, z + o.y):
						any = true
				if not any:
					lone += 1
	t.check(lone > 200, "thin ground carries lone tufts on single blocks (%d)" % lone)
	# Clumps: full-size and centred on every grass block, so neighbours meet
	# (Kyle's choice, agreed by Block, question 461).
	var inside := true
	var full := true
	for z in range(0, 300, 2):
		for x in range(0, 300, 2):
			var f := TallGrass.fill_at(ws, x, z)
			var size := float(f[0])
			var off := Vector2(float(f[1]), float(f[2])).length()
			inside = inside and size > 0.0 and size <= 1.0 and off + 0.445 * size <= 0.4451
			full = full and is_equal_approx(size, 1.0) and off < 0.001
	t.check(inside, "every grass clump stays inside its own block")
	t.check(full, "every grass clump is full-size and centred, reaching the clumps beside it (question 461)")
