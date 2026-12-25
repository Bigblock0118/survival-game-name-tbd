extends RefCounted
## A material with two look variants (sand, grass, dirt, granite) picks one
## per block by ChunkMesher._hash: at random, not alternating block by block.
## The old hash's low bit was the parity of x + y + z, so flat sand drew as a
## checkerboard (Kyle, 2026-12-25: the sea bed).


static func run(t) -> void:
	print("-- texture variants: no checkerboard")
	var ones := 0
	var same := 0
	var n := 0
	for z in range(-40, 40):
		for x in range(-40, 40):
			var v := ChunkMesher._hash(x, 70, z) % 2
			ones += v
			same += 1 if v == ChunkMesher._hash(x + 1, 70, z) % 2 else 0
			n += 1
	var share := float(ones) / n
	var like := float(same) / n
	t.check(share > 0.4 and share < 0.6, "two variants are used about evenly (%.2f of blocks take the second)" % share)
	t.check(like > 0.35 and like < 0.65, "side by side blocks don't alternate variants (%.2f pick the same)" % like)
	t.check(ChunkMesher._hash(-5, -3, -7) >= 0, "a block's hash is never negative, below the world's origin too")
