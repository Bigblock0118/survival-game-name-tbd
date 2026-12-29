extends RefCounted
## A freed authority's hook on a world's filled columns reads as gone. As a
## lambda it still read as valid, and a later step failed calling it.


static func run(t) -> void:
	var w := VoxelWorld.new()
	var ents := EntityManager.new()
	var clock := GameClock.new()
	var a := GameAuthority.new()
	a.setup(w, ents, clock)
	t.check(w.on_filled.is_valid(), "an authority hooks its world's filled columns")
	a.free()
	t.check(not w.on_filled.is_valid(), "a freed authority's column hook is not called again")
	ents.free()
	clock.free()
	w.free()
