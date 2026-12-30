extends RefCounted
## Smoke checks for the dreary look (Block, 2026-12-28; DrearyDays,
## dreary.gdshaderinc): it follows the cloud and the season, clear days have
## none of it, and flames, embers, blood, ripe food and fresh metal keep their
## colour. Look only.

## The world's shaders that leave colour alone, and why. Every other one under
## scripts/ calls dreary_look or dreary_keep, itself or in a file it includes.
const KEEPS := {
	"fire_flame": "flames and embers keep their colour", "hot_metal": "glowing metal keeps its colour",
	"heat_shimmer": "bends the picture behind it", "underwater_light": "light on what is drawn already",
	"clouds": "grey, coloured by the sky", "rain_streak": "grey", "underwater_streak": "nothing reaches under water",
	"snow_layer": "white", "snow_trail": "white", "snow_billow": "white",
	"contact_shade": "a shadow", "wet_look": "a shadow", "footprints": "marks in the ground's own colour",
	"step_rim": "an outline to aim by",
}


static func _mid(season: int) -> float:
	var h := 0.0
	while Calendar.season_index(h) != season or absf(Calendar.season_frac(h) - 0.5) > 0.05:
		h += 6.0
	return h


static func run(t) -> void:
	print("-- dreary days")
	var fall := _mid(2)
	var c := DrearyDays.cfg()
	t.check(DrearyDays.strength(0.0, fall) == 0.0 and DrearyDays.strength(float(c["from_cloud"]), fall) == 0.0,
		"a clear or fair autumn day isn't dreary")
	t.check(DrearyDays.strength(1.0, fall) > 0.95 and DrearyDays.strength(1.0, _mid(3)) > 0.95, "an overcast autumn or winter day is")
	var summer := DrearyDays.strength(1.0, _mid(1))
	t.check(summer > 0.0 and summer < 0.6, "an overcast summer day is less so (%.2f)" % summer)
	var jump := 0.0
	var h := 0.0
	while h < Calendar.year_days() * 24.0:
		jump = maxf(jump, absf(DrearyDays.season_share(h + 1.0) - DrearyDays.season_share(h)))
		h += 1.0
	t.check(jump < 0.02, "and no hour of the year jumps from one to the other (%.4f at most)" % jump)
	t.check(DrearyDays.look(0.0) == DrearyDays.NO_LOOK, "without it nothing changes colour")
	var red := DrearyDays.tone(Color(0.8, 0.2, 0.2), 1.0)
	t.check(red.r - red.g < 0.45 and red.r > red.g and red.b < red.g, "at full strength a red loses about half its colour and leans brown")
	# What keeps its colour (Block).
	for id: String in ["raspberries", "meat_raw", "copper_axe", "cast_axe_head", "bronze_saw", "native_copper", "copper_axe~bronze", "fire.campfire_burning#Ember bed"]:
		t.check(DrearyDays.keep_of(id) == DrearyDays.KEPT, "%s keeps its colour" % id)
	for id: String in ["firewood", "copper_ore", "ingot_mould", "fire.campfire_burning#Charred logs", "plant.raspberry_mature_1", "stone_axe"]:
		t.check(DrearyDays.keep_of(id) == DrearyDays.DRAINED, "%s doesn't" % id)
	t.check(DrearyDays.keep_of("plant.raspberry_fruiting_1") == DrearyDays.NOT_GREENS, "a bush in fruit keeps its berries' colour, not its leaves'")
	t.check(_keep(VoxelItems.mesh("raspberries")) == 1.0 and _keep(VoxelItems.mesh("plant.raspberry_fruiting_1")) == 0.5
		and _keep(VoxelItems.mesh("firewood")) == 0.0, "and their models' materials are told so")
	var seen := 0
	for p: String in _shaders("res://scripts"):
		var src := FileAccess.get_file_as_string(p)
		if not src.contains("shader_type spatial"):
			continue
		seen += 1
		var id := p.get_file().get_basename()
		var drains := _full(src).contains("ALBEDO = dreary_")
		if drains == KEEPS.has(id):
			t.check(false, "%s %s" % [p.get_file(), "is named as keeping its colour but drains it" if drains else "neither drains its colour nor is named in KEEPS"])
	t.check(seen > 25, "every shader in the world drains its colour on a dreary day or is named as keeping it (%d)" % seen)
	t.check(ProjectSettings.has_setting("shader_globals/dreary"), "the dreary shader global is declared in project.godot")
	# The light: the sky and haze lose their colour, and none of it underground.
	var noon := floorf(fall / 24.0) * 24.0 + 12.0
	var plain := SkyLight.state(noon, 1.0, 1.0)
	var dull := SkyLight.state(noon, 1.0, 1.0, NAN, 1.0)
	t.check((dull["sky_top"] as Color).b < (plain["sky_top"] as Color).b and (dull["fog"] as Color).b < (dull["fog"] as Color).r, "the sky and haze turn from blue-grey to a dirty grey")
	var wl := WorldLighting.new()
	t.get_root().add_child(wl)
	wl.apply_graphics(160.0, true, 60.0, true, 50.0)
	wl.dreary = 1.0
	wl.update(noon, Vector3(0, 90, 0), 0.0)
	t.check(wl.env.adjustment_brightness < 1.0, "a dreary day is a little darker")
	wl.cave_sky = 0.0
	wl.update(noon, Vector3(0, 40, 0), 0.0)
	t.check(wl.env.adjustment_brightness == 1.0, "deep in a cave the weather changes nothing")
	wl.cave_sky = 1.0
	wl.dreary = 0.0
	# The haze over the sky leaves the stars as they were (Kyle: finding the way).
	var fc: Dictionary = SkyLight.cfg()["fog"]
	wl.update(noon + 12.0, Vector3(0, 90, 0), 0.0)
	var at_night := wl.env.fog_sky_affect
	wl.update(noon, Vector3(0, 90, 0), 0.0)
	t.check(is_equal_approx(at_night, float(fc["sky_affect_night"])) and is_equal_approx(wl.env.fog_sky_affect, float(fc["sky_affect"])), "the haze lies over the day's sky and leaves the stars clear")
	RenderingServer.global_shader_parameter_set("dreary", DrearyDays.NO_LOOK)
	wl.queue_free()


static func _keep(m: Mesh) -> float:
	var sm := m.surface_get_material(0) as ShaderMaterial
	var v: Variant = sm.get_shader_parameter("keep")
	return 0.0 if v == null else float(v)


static func _shaders(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_shaders(dir.path_join(d)))
	return out


## A shader's text with what it includes, but for the dreary functions themselves.
static func _full(src: String) -> String:
	var out := src
	for line: String in src.split("\n"):
		if line.begins_with("#include") and not line.contains("dreary.gdshaderinc"):
			out += _full(FileAccess.get_file_as_string(line.get_slice("\"", 1)))
	return out
