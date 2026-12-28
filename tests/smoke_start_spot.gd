extends RefCounted
## Where a new world starts (StartSpot; Block, 2026-12-28: "Always begin close
## to water, sticks, tinder and shelter materials").

## A seed whose first clear grass has no dead log or nettles near it, and one
## whose first clear grass has everything.
const LACKING := 20261215
const ENOUGH := 6


static func run(t) -> void:
	print("-- the start of a new world has water, sticks, tinder and shelter materials near")
	_counting(t)
	for s in [LACKING, ENOUGH]:
		_pick(t, s)
	Climate.set_seed(t.world.world_seed)   # the test world's weather again


## What counts as near: enough of a thing, within its reach.
static func _counting(t) -> void:
	var found := {}
	for k in StartSpot.NEEDS:
		found[k] = PackedVector3Array([Vector3(0.0, float(StartSpot.NEEDS[k][1]), 20.0)])
	t.check(StartSpot.met(found, Vector3.ZERO).size() == StartSpot.NEEDS.size(), "everything 20 m off is near")
	t.check(StartSpot.met(found, Vector3(0, 0, -40)).is_empty(), "nothing 60 m off is")
	found["sticks"] = PackedVector3Array([Vector3(0.0, 4.0, 5.0), Vector3(0.0, 3.0, 8.0)])
	t.check(not StartSpot.met(found, Vector3.ZERO).has("sticks"), "seven dry sticks are too few")
	found["sticks"].append(Vector3(1.0, 1.0, 9.0))
	t.check(StartSpot.met(found, Vector3.ZERO).has("sticks"), "eight are enough")


static func _pick(t, s: int) -> void:
	var w := VoxelWorld.new()
	var span := WorldGenerator.SPAN_REGIONS
	w.set_span(span, span, span, span)
	w.keep_m = 1.0   # only the start's own region
	w.generate(s, true, [WorldStart.SPAWN_HINT])
	var ents := EntityManager.new()
	GeneratedEntities.spawn_all(w, ents)
	var first := WorldStart.find_spawn(w, ents)
	var sp := StartSpot.choose(w, ents)
	var lacked := StartSpot.NEEDS.size() - StartSpot.met(StartSpot.survey(w, ents, first), first).size()
	var has := StartSpot.met(StartSpot.survey(w, ents, sp), sp)
	t.check(has.size() == StartSpot.NEEDS.size(), "seed %d starts with everything near (%s)" % [s, ", ".join(has)])
	t.check(Vector2(sp.x - first.x, sp.z - first.z).length() <= float(StartSpot.SEARCH_M) + 0.5, "seed %d starts close to the first pick" % s)
	if s == ENOUGH:
		t.check(lacked == 0 and sp == first, "seed %d keeps its first pick, which lacks nothing" % s)
	else:
		t.check(lacked > 0 and sp != first, "seed %d moves off a first pick that lacks %d things" % [s, lacked])
		var p: Variant = WorldStart.clear_grass(w, ents, floori(sp.x), floori(sp.z))
		t.check(p != null and (p as Vector3) == sp, "seed %d starts on clear grass" % s)
	t.check(StartSpot.choose(w, ents) == sp, "seed %d picks the same spot again" % s)
	ents.free()
	w.free()
