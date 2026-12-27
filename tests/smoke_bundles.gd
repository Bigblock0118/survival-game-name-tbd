extends RefCounted
## Smoke checks for Block's 2026-12-19 playtest note "sticks should have less
## variables so collecting them doesn't clog the inventory" (Block chose
## "bundle by dryness" on a card, question 820): sticks of any tree stack
## together, one stack each for green, dry and punky wood, and the stack keeps
## a tally of its sticks so fire, drills and crafting still see each stick's
## tree and state (Bundles). Kept in its own file; run from smoke_test.gd
## with `t` = the smoke test.


static func run(t, site: Vector3i) -> void:
	print("-- sticks bundle by dryness")
	t.check(Bundles.on("stick") and Bundles.on("firewood") and Bundles.on("kindling") and Bundles.on("wood_scraps")
		and not Bundles.on("billet"), "sticks, firewood, kindling and scraps bundle; raw timber doesn't (Block, question 821)")
	var inv0 := Inventory.create()
	Inventory.add(inv0, Gathering.stack_of("kindling", "oak", "seasoned", 3))
	Inventory.add(inv0, Gathering.stack_of("kindling", "pine", "deadwood", 2))
	Inventory.add(inv0, Gathering.stack_of("firewood", "birch", "seasoned", 2))
	Inventory.add(inv0, Gathering.stack_of("firewood", "elm", "seasoned", 2))
	t.check(Inventory.stacks(inv0).size() == 2 and Inventory.count_item(inv0, "kindling") == 5 and Inventory.count_item(inv0, "firewood") == 4,
		"dry kindling of two trees shares a slot, and so does dry firewood")
	t.check(Bundles.dryness("deadwood") == "dry" and Bundles.dryness("seasoned") == "dry"
		and Bundles.dryness("green") == "green" and Bundles.dryness("punky") == "punky",
		"dead and seasoned wood are both dry; green and rotting stay apart")

	# --- Gathering a mixed wood: one stack per dryness, not per tree.
	var inv := Inventory.create()
	inv["back"][0] = Quality.make_stack("bark_basket")
	var kinds := [["birch", "deadwood", 3], ["oak", "deadwood", 2], ["yew", "seasoned", 1], ["pine", "deadwood", 2],
		["hazel", "green", 2], ["spruce", "green", 1], ["birch", "punky", 1]]
	var total := 0
	for k in kinds:
		var n: int = k[2]
		t.check(Inventory.add(inv, Gathering.stack_of("stick", k[0], k[1], n)) == n, "picked up %d %s %s sticks" % [n, k[1], k[0]])
		total += n
	var sticks := []
	for pair in Inventory.stacks(inv):
		if str(pair[1]["item"]) == "stick":
			sticks.append(pair[1])
	t.check(sticks.size() == 3 and Inventory.count_item(inv, "stick") == total,
		"7 kinds of stick from 6 trees fill 3 slots: dry, green and rotting (%d slots)" % sticks.size())
	var dry := {}
	for st in sticks:
		if Bundles.dryness_of(st) == "dry":
			dry = st
	t.check(int(dry.get("count", 0)) == 8 and Bundles.mixed(dry) and Bundles.kinds(dry).get("birch/deadwood", 0) == 3
		and Bundles.kinds(dry).get("yew/seasoned", 0) == 1, "the dry bundle remembers 3 birch, 2 oak, 1 yew and 2 pine")
	var qsum := 0.0
	for k in Bundles.kinds(dry):
		qsum += Bundles.kind_q("stick", k) * int(Bundles.kinds(dry)[k])
	t.check(absf(float(dry["q"]) - qsum / 8.0) < 0.01, "the bundle's quality is its sticks' average (%.1f)" % float(dry["q"]))
	t.check(Inventory.label(dry).contains("dry, mixed wood"), "the slot reads as dry mixed wood: %s" % Inventory.label(dry))
	var lines := "\n".join(Quality.describe(dry))
	t.check(lines.contains("Bundle: 3 birch") and lines.contains("yew"), "inspect lists the sticks by tree")
	t.check(Fires.stack_dry(dry), "a dry bundle counts as dry wood for fire and the drills")

	# --- Sticks leave in a fixed order; the tally always matches the count.
	var front := Bundles.front_key(dry)
	var addr := ""
	for pair in Inventory.stacks(inv):
		if pair[1] == dry:
			addr = pair[0]
	var one := Inventory.remove(inv, addr, 1)
	t.check(Bundles.front_key(one) == front and not one.has("mix") and int(dry["count"]) == 7,
		"one stick off the bundle is a single real stick of the front kind (%s)" % front)
	t.check(absf(float(one["q"]) - Bundles.kind_q("stick", front)) < 0.01, "and it has that stick's own quality")
	var three := Inventory.remove(inv, addr, 3)
	var left := Bundles.kinds(dry)
	var gone := Bundles.kinds(three)
	var sum := 0
	for k in left:
		sum += int(left[k])
	t.check(sum == 4 and int(three["count"]) == 3 and int(left.get("birch/deadwood", 0)) + int(gone.get("birch/deadwood", 0)) + int(front == "birch/deadwood") == 3,
		"taking 3 more splits the tally exactly between the two stacks")
	# Putting them back merges the tally again.
	t.check(Inventory.add(inv, three) == 3 and Inventory.add(inv, one) == 1 and int(dry["count"]) == 8
		and int(Bundles.kinds(dry).get("birch/deadwood", 0)) == 3, "putting them back restores the bundle")
	# Code that only changes "count" can't break it: the tally is scaled.
	var odd := dry.duplicate(true)
	odd["count"] = 4
	var sc := Bundles.kinds(odd)
	var scs := 0
	for k in sc:
		scs += int(sc[k])
	t.check(scs == 4, "a bundle whose count was cut elsewhere still reads 4 sticks")

	# --- Stack limit and a full bundle spilling into a new slot keep the order.
	var inv2 := Inventory.create()
	var lim: int = Inventory.stack_limit("stick")
	var big := Gathering.stack_of("stick", "oak", "deadwood", lim - 6)
	t.check(Inventory.add(inv2, big) == lim - 6, "%d oak sticks go in" % (lim - 6))
	var mixed := Gathering.stack_of("stick", "birch", "seasoned", 9)
	t.check(Inventory.add(inv2, mixed) == 9 and Inventory.count_item(inv2, "stick") == lim + 3, "9 birch top the bundle up to %d and start another" % lim)
	var n_full := 0
	var birch_all := 0
	for pair in Inventory.stacks(inv2):
		var st: Dictionary = pair[1]
		if int(st["count"]) == lim:
			n_full += 1
		birch_all += int(Bundles.kinds(st).get("birch/seasoned", 0))
	t.check(n_full == 1 and birch_all == 9, "the overflow keeps every birch stick counted (%d)" % birch_all)

	# --- Moving part of a bundle between slots.
	var inv3 := Inventory.create()
	Inventory.add(inv3, Gathering.stack_of("stick", "elm", "deadwood", 2))
	Inventory.add(inv3, Gathering.stack_of("stick", "willow", "deadwood", 4))
	var a0 := ""
	for pair in Inventory.stacks(inv3):
		a0 = pair[0]
	t.check(Inventory.move(inv3, a0, "hotbar:5", 3) == "", "split 3 sticks into an empty slot")
	var s5: Dictionary = Inventory.get_slot(inv3, "hotbar:5")
	var s0: Dictionary = Inventory.get_slot(inv3, a0)
	t.check(int(s5["count"]) == 3 and int(s0["count"]) == 3
		and int(Bundles.kinds(s5).get("elm/deadwood", 0)) + int(Bundles.kinds(s0).get("elm/deadwood", 0)) == 2,
		"both halves together still hold the 2 elm sticks")
	t.check(Inventory.move(inv3, "hotbar:5", a0) == "" and int(Inventory.get_slot(inv3, a0)["count"]) == 6
		and int(Bundles.kinds(Inventory.get_slot(inv3, a0)).get("willow/deadwood", 0)) == 4, "and merge back whole")

	# --- Green bundles season in a woodpile and join the dry wood.
	var pile := Woodpiles.make_pile(Vector3.ZERO)
	var green := Gathering.stack_of("stick", "hazel", "green", 2)
	Inventory._merge(green, Gathering.stack_of("stick", "spruce", "green", 1), 1)
	Woodpiles._put(pile, green)
	Woodpiles._put(pile, Gathering.stack_of("stick", "oak", "deadwood", 1))
	t.check((pile["stacks"] as Array).size() == 2, "green and dry sticks lie apart on the pile")
	Woodpiles.cure(pile, 400.0)
	t.check((pile["stacks"] as Array).size() == 1 and int(pile["stacks"][0]["count"]) == 4
		and int(Bundles.kinds(pile["stacks"][0]).get("hazel/seasoned", 0)) == 2 and int(Bundles.kinds(pile["stacks"][0]).get("spruce/seasoned", 0)) == 1,
		"seasoned, every stick turns dry and the bundles join, still by tree")

	# --- Laying a stick to carve takes the best one from the bundle.
	var a: GameAuthority = t.authority
	t.check(Bundles.best_for_crafting(dry) == "yew/seasoned", "a seasoned yew stick is the best for carving in the dry bundle")
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the carving test")
	if site == Vector3i(-1, -1, -1):
		return
	var saved_pos: Vector3 = a.players[1]["pos"]
	a.survival_frozen = true
	t._clear_inv()
	t._stand(Vector3(site.x + 0.5, site.y + 1, site.z + 0.5) + Vector3(0, 0, -1.2))
	a.give_stack(1, Gathering.stack_of("stick", "pine", "deadwood", 3))
	a.give_stack(1, Gathering.stack_of("stick", "yew", "deadwood", 1))
	var stick_slots := 0
	for pair in Inventory.stacks(a.inventory(1)):
		if str(pair[1]["item"]) == "stick":
			stick_slots += 1
	t.check(a.count_item(1, "stick") == 4 and stick_slots == 1, "pine and yew sticks share one slot")
	t._select("stick")
	var r: Dictionary = a.request_place(1, "", t._top_target(site))
	var wp: Dictionary = t.entities.get_entity(int(r.get("id", -1)))
	t.check(not wp.is_empty() and str(wp["src"]["state"]["parts"][0]["material"]) == "yew",
		"laid down to carve, the yew stick comes out of the bundle (%s)" % r.get("reason", ""))
	var held = Inventory.held(a.inventory(1))
	t.check(held != null and int(held["count"]) == 3 and not (held as Dictionary).has("mix")
		and str(held["state"]["parts"][0]["material"]) == "pine", "the 3 pine sticks are left")
	if not wp.is_empty():
		t.entities.remove(int(r["id"]))
	_worst_first(t, site)
	_shave_mixed(t, site)
	t._clear_inv()
	a.players[1]["pos"] = saved_pos
	a.survival_frozen = false


## Fires and woodpiles take the worst stick for carving off a bundle first,
## keeping the good ones for crafting (decided by Kyle, question 822).
static func _worst_first(t, site: Vector3i) -> void:
	var a: GameAuthority = t.authority
	var probe := Gathering.stack_of("stick", "yew", "deadwood", 2)
	Inventory._merge(probe, Gathering.stack_of("stick", "pine", "deadwood", 3), 3)
	var vals := Bundles.craft_values(probe)
	t.check(Bundles.front_key(probe) == "yew/deadwood" and float(vals["pine/deadwood"]) < float(vals["yew/deadwood"])
		and Bundles.worst_for_crafting(probe) == "pine/deadwood" and Bundles.best_for_crafting(probe) == "yew/deadwood",
		"in a bundle of yew and pine sticks, pine is the worst for carving and yew the best")
	var single := Gathering.stack_of("stick", "yew", "deadwood", 2)
	t.check(not Bundles.worst_to_front(single) and Bundles.worst_for_crafting(Gathering.stack_of("billet", "oak", "green", 1)) == "",
		"a bundle of one kind (and wood that doesn't bundle) is left as it is")
	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("stick", "yew", "deadwood", 2))
	a.give_stack(1, Gathering.stack_of("stick", "pine", "deadwood", 3))
	t._select("stick")
	var held = Inventory.held(a.inventory(1))
	t.check(held != null and Bundles.front_key(held) == "yew/deadwood" and int(held["count"]) == 5, "the yew sticks are at the front of the held bundle")
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	var fid := a.entities.add(Fires.make_fire(at), true)
	var fire: Dictionary = a.entities.get_entity(fid)
	var r: Dictionary = Fires.add(a, 1, fid, fire, t._addr_of("stick"))
	var lay: Array = fire["lay"]
	t.check(r.get("ok", false) and lay.size() == 1 and str(lay[0]["material"]) == "pine",
		"put on a fire, a pine stick goes first, not the yew at the front (%s)" % r.get("reason", ""))
	held = Inventory.held(a.inventory(1))
	t.check(held != null and int(held["count"]) == 4 and int(Bundles.kinds(held).get("yew/deadwood", 0)) == 2,
		"and both yew sticks stay in the bundle")
	a.entities.remove(fid)
	var pid := a.entities.add(Woodpiles.make_pile(at), true)
	var pile: Dictionary = a.entities.get_entity(pid)
	for i in 2:
		r = Woodpiles.add(a, 1, pid, pile, t._addr_of("stick"))
	var stacks: Array = pile["stacks"]
	t.check(r.get("ok", false) and stacks.size() == 1 and int(stacks[0]["count"]) == 2 and not (stacks[0] as Dictionary).has("mix")
		and str(stacks[0]["state"]["parts"][0]["material"]) == "pine", "a woodpile takes the pine sticks first too")
	held = Inventory.held(a.inventory(1))
	t.check(held != null and int(held["count"]) == 2 and str(held["state"]["parts"][0]["material"]) == "yew" and not (held as Dictionary).has("mix"),
		"leaving the two yew sticks for carving")
	a.entities.remove(pid)
	# Laying a stick to carve still brings the best one, even after a fire took the worst.
	t._clear_inv()
	a.give_stack(1, Gathering.stack_of("stick", "yew", "deadwood", 1))
	a.give_stack(1, Gathering.stack_of("stick", "pine", "deadwood", 2))
	t._select("stick")
	held = Inventory.held(a.inventory(1))
	Bundles.worst_to_front(held)
	t.check(Bundles.front_key(held) == "pine/deadwood" and Bundles.best_for_crafting(held) == "yew/deadwood",
		"with the worst at the front, carving still finds the best stick")

## Shaving kindling works the front stick, leaving the exact unworked tally.
static func _shave_mixed(t, site: Vector3i) -> void:
	t._clear_inv()
	var a: GameAuthority = t.authority
	var at := Vector3(site.x + 0.5, site.y + 1, site.z + 0.5)
	t._stand(at + Vector3(0, 0, -1.2))
	var mixed := Gathering.stack_of("stick", "pine", "seasoned", 2)
	Bundles.merge(mixed, Gathering.stack_of("stick", "oak", "seasoned", 2), 2)
	var mix_id := a._spawn_item(mixed, at)
	var first := Bundles.front_key(mixed)
	var remaining := Bundles.kinds(mixed)
	remaining[first] = int(remaining[first]) - 1
	var r := {}
	for i in Firewood.swings_needed("chert_flake", "kindle"):
		r = t._swing("chert_flake", t._fire_at(mix_id))
	t.check(r.get("completed", false) and Bundles.kinds(a.entities.get_entity(mix_id)) == remaining,
		"shaving one stick from a mixed pile removes exactly that species and condition")
	a.entities.remove(mix_id)
