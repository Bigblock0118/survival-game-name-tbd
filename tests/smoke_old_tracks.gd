extends RefCounted
## A separate authority keeps the shared smoke world's clock, animals and
## replicated trail log untouched. Read a flat strip of already loaded land.


static func run(t) -> void:
	var site: Vector3i = t._find_flat_site()
	t.check(site.x >= 0, "flat grass for the old tracks")
	if site.x < 0:
		return
	var fixed := Climate.is_fixed()
	Climate.set_fixed(false)
	Snow.reset()
	var a := GameAuthority.new()
	a.world = t.world
	a.clock = GameClock.new()
	a.entities = EntityManager.new()
	a.trails = Trails.new_state()
	Trails.track_changes(a.trails)
	var pos := Vector3(site.x + 5.5, site.y + 1.0, site.z + 0.5)
	_winter(a, pos)
	for animal in ["trout", "duck", "grouse"]:
		Animals.add_wild(a, Animals.make(animal, pos), Vector3.LEFT)
	t.check(Footprints.all(a).is_empty(), "no approach trail for fish or birds")
	var id := Animals.add_wild(a, Animals.make("red_deer", pos), Vector3.LEFT)
	t.check(a.entities.entities[id].pos == pos, "the wild deer appears at the end of the trail")
	var prints := Footprints.all(a)
	var count := int(Footprints.cfg()["approach_prints"])
	t.check(prints.size() == count, "the deer leaves %d old prints in snow (got %d)" % [count, prints.size()])
	var previous := INF
	for x in range(site.x - 1, site.x + 5):
		var key := Vector2i(x, site.z)
		if not prints.has(key):
			continue
		var age := Footprints.age_h(a, prints[key])
		var text := Footprints.reading(a, Vector3i(x, site.y, site.z))
		t.check(age >= 3.0 and age < previous and text == "Red deer tracks in the snow, a few hours old, heading east",
			"prints get younger toward the deer: %s (%.1f h)" % [text, age])
		t.check(a.trails._net.prints.has(key), "the host notes this print for co-op")
		previous = age
	var near := pos + Vector3.LEFT
	Footprints.lay(a, "fox", pos, near)
	Animals.add_wild(a, Animals.make("red_deer", pos), Vector3.LEFT)
	var k := Vector2i(floori(near.x), floori(near.z))
	t.check(prints.has(k) and prints[k][Footprints.WALKER] == "fox", "an arrival keeps fresher steps")
	a.clock.hours += float(Footprints.cfg().life_h.snow)
	Footprints.fade(a)
	t.check(prints.is_empty(), "the old tracks expire through normal fading")
	a.entities.free()
	a.clock.free()
	a.free()
	Climate.set_fixed(fixed)
	Snow.reset()


static func _winter(a: GameAuthority, pos: Vector3) -> void:
	var age := float(Footprints.cfg()["approach_oldest_h"])
	var show := float(Snow.cfg()["show_cm"])
	var bury := float(Footprints.cfg()["bury_cm"])
	for h in range(8, ceili(Calendar.year_days() * 24) + 8):
		var depth := Snow.lying_cm(a.world, pos, h)
		if depth < show + 1.0:
			continue
		var stable := true
		for i in ceili(age) + 1:
			var later := Snow.lying_cm(a.world, pos, h + i)
			if later < show or absf(later - depth) >= bury * 0.35:
				stable = false
				break
		if stable:
			a.clock.hours = h + age
			return
