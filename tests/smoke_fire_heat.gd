extends RefCounted
## Smoke checks for a fire's heat shown as colour and a number (Block,
## question 3535: both): the heat in degrees by stage, charcoal, the bellows
## and banking, agreeing with what a crucible in it moves toward (Smelting);
## the number in the target box through Units; the crucible's number; the
## flame colour, light colour and heat shimmer in the view. Own file so
## parallel branches don't collide in smoke_test.gd; run from there with `t`
## = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- Fire heat: colour and number (question 3535)")
	var a: GameAuthority = t.authority
	var sc := Smelting.cfg()
	var hc := FireHeat.cfg()
	var at := Vector3(site.x + 0.5, a.world.ground_height_at(site.x + 0.5, site.z + 0.5, site.y + 4.0), site.z + 0.5)
	var fid := a.entities.add(Fires.make_fire(at), true)
	var e: Dictionary = a.entities.get_entity(fid)

	# The heat by stage.
	t.check(not FireHeat.hot(e) and is_equal_approx(FireHeat.temp_c(a, e), float(sc["ambient_c"])) and FireHeat.describe(e) == "",
		"a fire pit that isn't lit has no heat of its own and no heat line")
	e["stage"] = "tinder"
	t.check(is_equal_approx(FireHeat.temp_c(a, e), float(hc["tinder_c"])), "burning tinder is %s" % Units.temp(FireHeat.temp_c(a, e), 0))
	e["stage"] = "fuel"
	e["burn_h"] = 1.0
	e["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	e["coal"] = 0.0
	t.check(is_equal_approx(FireHeat.temp_c(a, e), float(sc["wood_c"])) and is_equal_approx(FireHeat.temp_c(a, e), Smelting.target_c(a, e)),
		"a wood fire is %s, what a crucible in it moves toward" % Units.temp(FireHeat.temp_c(a, e), 0))
	e["coal"] = 1.0
	var coal_c := FireHeat.temp_c(a, e)
	t.check(is_equal_approx(coal_c, float(sc["charcoal_c"])), "a fire on charcoal is hotter: %s" % Units.temp(coal_c, 0))
	e["blast_until"] = a.clock.hours + 1.0
	var blast_c := FireHeat.temp_c(a, e)
	t.check(blast_c > coal_c and is_equal_approx(blast_c, Smelting.target_c(a, e)),
		"the bellows blast it hotter still: %s" % Units.temp(blast_c, 0))
	e.erase("blast_until")
	e["coal"] = 0.0
	e["stage"] = "embers"
	t.check(is_equal_approx(FireHeat.temp_c(a, e), float(sc["embers_c"])), "embers are %s" % Units.temp(FireHeat.temp_c(a, e), 0))
	e["banked"] = true
	t.check(is_equal_approx(FireHeat.temp_c(a, e), float(hc["banked_c"])) and FireHeat.colour_words(FireHeat.temp_c(a, e)).contains("not glowing"),
		"banked under ash they are %s and don't glow" % Units.temp(FireHeat.temp_c(a, e), 0))
	e.erase("banked")

	# Kept on the fire, rounded, so the view and co-op read it.
	e["stage"] = "fuel"
	e.erase("heat_c")
	t.check(not FireHeat.note(a, e) and is_equal_approx(float(e.get("heat_c", -1.0)), float(sc["wood_c"])),
		"the host keeps the heat on the fire (heat_c); the first note of a heat the fire already showed redraws nothing")
	t.check(not FireHeat.note(a, e), "and it changes (and the fire is redrawn) only when the heat does")
	e["coal"] = 0.5
	t.check(FireHeat.note(a, e) and is_equal_approx(fmod(float(e["heat_c"]), float(hc["round_c"])), 0.0),
		"more charcoal moves it, kept to the nearest %s" % Units.temp_diff(float(hc["round_c"]), 0))
	e["coal"] = 0.0
	e["stage"] = "out"
	t.check(FireHeat.note(a, e) and not e.has("heat_c"), "a fire that goes out drops it")
	e["stage"] = "kindling"
	Fires.step_all(a, 1.0 / 60.0)
	t.check(e.has("heat_c"), "stepping a lit fire sets its heat (%s)" % str(e.get("heat_c", "none")))

	# The number in the target box, through Units, with the colour words.
	var was := Units.imperial()
	Units.set_imperial(false, false)
	e["stage"] = "fuel"
	e["burn_h"] = 1.0
	FireHeat.note(a, e)
	var box := "\n".join(Fires.describe(e))
	t.check(box.contains("Flames: about 900 °C, glowing bright orange."), "the target box gives the fire's heat as a number and a colour:\n%s" % box)
	t.check(box.contains("Warmth: "), "and the warmth beside it on its own line")
	Units.set_imperial(true, false)
	box = "\n".join(Fires.describe(e))
	t.check(box.contains("Flames: about 1652 °F") and not box.contains("°C"), "in US units it reads °F only:\n%s" % box)
	Units.set_imperial(false, false)
	e["stage"] = "embers"
	FireHeat.note(a, e)
	box = "\n".join(Fires.describe(e))
	t.check(box.contains("Embers: about 750 °C, glowing cherry red."), "embers read as embers:\n%s" % box)
	t.check(FireHeat.words(763.0) == "about 760 °C, glowing cherry red", "hot metal reads the same way (%s)" % FireHeat.words(763.0))
	e["stage"] = "fuel"
	e["crucible"] = {"st": Quality.make_stack("crucible"), "charge": [], "cu_kg": 0.0, "cu_q": 50.0, "pool": 0.0, "pool_q": 50.0, "t": 1092.0, "set_h": 0.0}
	box = "\n".join(Fires.describe(e))
	t.check(box.contains("A crucible sits in it, about 1090 °C, glowing yellow-white."), "a crucible in it gives its own heat as a number:\n%s" % box)
	e.erase("crucible")
	t.check(GuideBook.auto("fire_temps").contains(Units.temp(float(sc["wood_c"]), 0)) and GuideBook.plain("entry:fire_keeping").contains("How hot it is"),
		"the field guide's fire page gives the heats from the data")
	Units.set_imperial(was, false)

	# The look: flame colour, light colour and shimmer by heat.
	var lc: Dictionary = hc["look_c"]
	t.check(is_equal_approx(FireHeat.look(float(lc["wood_c"])), 0.5) and is_equal_approx(FireHeat.look(float(lc["cool_c"])), 0.0)
		and is_equal_approx(FireHeat.look(float(lc["hot_c"])), 1.0), "a wood fire keeps its look (0.5), cooler is redder (0), hotter yellow-white (1)")
	t.check(FireHeat.light_colour(float(lc["wood_c"])).is_equal_approx(Color(1.0, 0.62, 0.3)) and FireHeat.light_colour(750.0).g < 0.62
		and FireHeat.light_colour(1150.0).b > 0.3, "firelight is redder from embers and whiter from a hot fire")
	t.check(FireHeat.shimmer(float(hc["banked_c"])) == 0.0 and FireHeat.shimmer(float(hc["tinder_c"])) == 0.0
		and FireHeat.shimmer(900.0) > 0.0 and FireHeat.shimmer(1150.0) > FireHeat.shimmer(900.0), "the air shimmers over a hot fire, more the hotter, not over banked embers or tinder")
	_views(t, at)
	a.entities.remove(fid)


## EntityViews draws the flames in the fire's colour and the shimmer over it.
static func _views(t, at: Vector3) -> void:
	var ents := EntityManager.new()
	var views := EntityViews.new(ents)
	t.get_root().add_child(ents)
	t.get_root().add_child(views)
	var f := Fires.make_fire(at)
	f["stage"] = "fuel"
	f["burn_h"] = 1.0
	f["heat_v"] = float(Fires.cfg()["ref_heat_value"])
	f["coal"] = 1.0
	f["heat_c"] = 1150.0
	var id := ents.add(f, false)
	var node: Node3D = views._nodes.get(id)
	var shim := _shimmers(views, node)
	var heats := _flame_heats(node)
	t.check(shim.size() == 1 and shim[0].visible and is_equal_approx(float(shim[0].get_instance_shader_parameter("amount")), FireHeat.shimmer(1150.0)),
		"a hot fire is drawn with one heat shimmer over it (%d)" % shim.size())
	t.check(not heats.is_empty() and heats.all(func(h: float) -> bool: return is_equal_approx(h, FireHeat.look(1150.0))),
		"its flames and coals are coloured by its heat (%s)" % str(heats))
	views.set_heat_shimmer(false)
	t.check(not shim[0].visible if shim.size() > 0 else false, "with Bloom off the shimmer is hidden (question 3740)")
	views.set_heat_shimmer(true)
	var g := ents.get_entity(id)
	g["stage"] = "embers"
	g["banked"] = true
	g["heat_c"] = float(FireHeat.cfg()["banked_c"])
	ents.changed(id)
	node = views._nodes.get(id)
	t.check(_shimmers(views, node).is_empty(), "banked embers have no shimmer")
	views.queue_free()
	ents.queue_free()


static func _shimmers(views: EntityViews, node: Node3D) -> Array:
	var out := []
	if node == null:
		return out
	for n in node.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).material_override == views._shimmer_mat and views._shimmer_mat != null:
			out.append(n)
	return out


static func _flame_heats(node: Node3D) -> Array:
	var out := []
	if node == null:
		return out
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var m := (n as MeshInstance3D).material_override as ShaderMaterial
		if m != null and m.shader != null and m.shader.resource_path == EntityViews.FLAME_SHADER:
			out.append(float(m.get_shader_parameter("heat")))
	return out
