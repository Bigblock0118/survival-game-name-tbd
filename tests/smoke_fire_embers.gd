extends RefCounted
## Smoke checks for wind-blown embers (Block, 2026-12-20, question 1132;
## FireEmbers): a big fire throws embers downwind only in a strong wind,
## they light what is flammable where they land, beyond the fire's own reach,
## grass fires and campfires never throw them, and wet ground doesn't catch.
## Own file so parallel branches don't collide in smoke_test.gd; run from
## there with `t` = the smoke test.

const MINUTE := 1.0 / 60.0


static func run(t, site: Vector3i) -> void:
	print("-- Fire spread: wind-blown embers")
	var a: GameAuthority = t.authority
	var w: VoxelWorld = t.world
	var sc: Dictionary = FireSpread.cfg()
	var ec: Dictionary = FireEmbers.cfg()
	var saved_dry := float(sc["fixed_dryness"])
	var saved := ec.duplicate(true)
	_clear_wild(a)

	# Only in a strong wind, more the stronger it blows.
	t.check(FireEmbers.rate(float(ec["min_wind"]) * 0.5) == 0.0 and FireEmbers.rate(1.0) > FireEmbers.rate(0.7)
		and FireEmbers.rate(0.7) > 0.0, "embers fly only in a strong wind, more as it rises")
	var wdir := Vector2(1, 0)
	var far_ok := true
	for i in 20:
		var l := FireEmbers.landing(Vector3.ZERO, wdir, 1.0, float(i) / 19.0, 1.0 - float(i) / 19.0)
		if l.x < float(ec["min_m"]) - 0.01 or l.x > float(ec["max_m"]) + 0.01 or absf(l.y) > float(ec["side_frac"]) * l.x + 0.01:
			far_ok = false
	t.check(far_ok, "embers land downwind, %s to %s out at full wind" % [Units.length(float(ec["min_m"])), Units.length(float(ec["max_m"]))])

	# A burning built piece upwind of a wattle panel, in a gale, dry.
	sc["fixed_dryness"] = 1.0
	ec["per_hour"] = 1000000.0   # an ember every step
	ec["catch_mult"] = 100.0     # and it always catches where it lands
	ec["side_frac"] = 0.0
	ec["min_m"] = 5.0
	ec["max_m"] = 5.0
	var y := site.y + 1
	var src := Fires.make_fire(Vector3(site.x - 0.5, y, site.z + 0.5))
	src["wild"] = "block"
	src["key"] = "b:test_embers"
	src["stage"] = "fuel"
	src["burn_h"] = 1.0
	src["heat_v"] = 60.0
	var sid := a.entities.add(src, false)
	var se := a.entities.get_entity(sid)
	var b := Vector3i(site.x + 4, y, site.z)
	w.set_block(b.x, b.y, b.z, BlockRegistry.state_of("wattle_wall", {"facing": "north"}))
	var burning := FireSpread.burning_keys(a)
	var nid := FireEmbers.throw(a, se, wdir, 0.2, MINUTE, 1, burning, {})
	t.check(nid < 0, "no embers fly in a light wind")
	nid = FireEmbers.throw(a, se, wdir, 1.0, MINUTE, 2, burning, {})
	var ne := a.entities.get_entity(nid) if nid >= 0 else {}
	t.check(not ne.is_empty() and FireSpread.is_wild(ne) and (ne["pos"] as Vector3).distance_to(Vector3(b.x + 0.5, (ne["pos"] as Vector3).y, b.z + 0.5)) < 0.8,
		"in a gale an ember flies 5 m downwind and lights what it lands on (%s)" % [ne.get("key", "nothing")])
	t.check(nid >= 0 and burning.has(str(ne.get("key", ""))), "what the ember lit counts as burning, so it never catches twice")
	if nid >= 0:
		a.entities.remove(nid)

	# Wet ground doesn't catch; grass fires and campfires throw nothing.
	sc["fixed_dryness"] = 0.0
	burning = FireSpread.burning_keys(a)
	t.check(FireEmbers.throw(a, se, wdir, 1.0, MINUTE, 3, burning, {}) < 0, "an ember landing on wet ground goes out")
	sc["fixed_dryness"] = 1.0
	se["wild"] = "grass"
	t.check(FireEmbers.throw(a, se, wdir, 1.0, MINUTE, 4, burning, {}) < 0, "a grass fire throws no embers")
	var camp := Fires.make_fire(Vector3(site.x - 0.5, y, site.z + 1.5))
	camp["stage"] = "fuel"
	t.check(FireEmbers.source_mult(camp) == 0.0, "a campfire in its pit throws no embers (Kyle, question 521)")
	a.entities.remove(sid)

	t.check(FireEmbers.source_mult({"wild": "tree"}) >= FireEmbers.source_mult({"wild": "woodpile"}),
		"a burning tree throws embers at least as readily as a woodpile")

	w.set_block(b.x, b.y, b.z, VoxelDefs.AIR)
	_clear_wild(a)
	for k in saved:
		ec[k] = saved[k]
	sc["fixed_dryness"] = saved_dry
	if a.has_meta(FireEmbers.TELL_META):
		a.remove_meta(FireEmbers.TELL_META)


static func _clear_wild(a: GameAuthority) -> void:
	for f in a.entities.typed("fire"):
		if FireSpread.is_wild(f):
			a.entities.remove(int(f["id"]))
