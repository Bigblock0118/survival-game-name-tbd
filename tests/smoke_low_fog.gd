extends RefCounted
## Low's short view keeps Medium's fog, not a thicker one (Kyle, 2026-12-25):
## fog thins as the view grows past `fog.min_view_m` and stays at that
## thickness below it.
static func run(t) -> void:
	print("-- low fog: short views keep Medium's fog")
	var fc: Dictionary = SkyLight.cfg()["fog"]
	var min_v := float(fc["min_view_m"])
	var at_min := WorldLighting.fog_density_for(min_v)
	t.check(is_equal_approx(WorldLighting.fog_density_for(96.0), at_min), "Low (96 m) fog no thicker than at min_view_m")
	t.check(is_equal_approx(WorldLighting.fog_density_for(64.0), at_min), "shortest view fog no thicker than at min_view_m")
	t.check(WorldLighting.fog_density_for(300.0) < at_min, "High's longer view still has thinner fog")
	t.check(is_equal_approx(at_min, float(fc["density_per_view"]) / min_v), "fog at min_view_m is density_per_view over it")
