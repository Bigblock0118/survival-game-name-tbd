extends RefCounted
## Smoke checks for the weapons, shields and armour (Weapons, Guard; asked for
## by Kyle, 2026-12-28; docs/design/weapons.md): each is made from its recipe,
## metal edges hit harder, short weapons reach less far, a war club staggers,
## a raised shield and worn armour soften blows and wear out, and the sling
## shoots stones picked from a gravel bed. Found by smoke_test.gd itself.

const NEW := ["war_club", "hide_shield", "wooden_shield", "copper_spear", "copper_dagger", "bronze_sword", "copper_halberd",
	"sling", "padded_tunic", "hide_armour"]
const KIT := {"hammer": "hammerstone", "": ToolDefs.HAND, "carve": "chert_flake", "stitch": "bone_awl", "knap": "hammerstone"}


static func run(t) -> void:
	print("-- weapons, shields and armour")
	var a: GameAuthority = t.authority
	var site: Vector3i = t.main_site
	t.check(site != Vector3i(-1, -1, -1), "found a flat site for the weapon tests")
	if site == Vector3i(-1, -1, -1):
		return
	var errors: Array[String] = []
	Guard.validate(GameData._db(), errors)
	t.check(errors.is_empty(), "the shields' and armour's numbers pass their check (%s)" % ", ".join(errors))
	var p1: Dictionary = a.players[1]
	var saved := {"pos": p1["pos"], "yaw": p1.get("yaw", 0.0), "vitals": (p1["vitals"] as Dictionary).duplicate(true)}
	var gy: int = a.world.surface_block_y(site.x + 1, site.z + 1) + 1
	var at := Vector3(site.x + 1.5, gy, site.z + 1.5)
	t._stand(at)
	_models(t)
	var was: int = a.world.get_block(site.x, site.y, site.z)
	a.world.set_block(site.x, site.y, site.z, VoxelDefs.GRANITE)   # metal is hammered on stone
	_made(t, a, site)
	a.world.set_block(site.x, site.y, site.z, was)
	_edges(t, a)
	_reach(t, a, at)
	_stagger(t, a, at)
	_shield(t, a, at)
	_armour(t, a, at)
	_pvp(t, a, at)
	_sling(t, a, at)
	_gravel(t, a, site)
	t._clear_inv()
	p1["guard"] = false
	p1["yaw"] = saved["yaw"]
	p1["vitals"] = saved["vitals"]
	t._stand(saved["pos"])


static func _models(t) -> void:
	for id in Weapons.HELD:
		var n := HeldModels.build(id, PlayerModel.material)
		t.check(n != null and n.get_child_count() > 0, "the %s has its model in the hand" % id)
		if n != null:
			n.free()
	for id in ["copper_spear", "copper_dagger", "copper_halberd"]:
		var cu: Array = VoxelItems.cells(id)["c"]
		var bz: Array = VoxelItems.cells(id + "~bronze")["c"]
		t.check(cu != bz, "a bronze %s is drawn in bronze" % id)
	# One-sided heads face ahead, in your own hands and in another player's (Kyle, 2026-12-28).
	for id: String in (GameData.motions()["fp_head_turn"] as Dictionary):
		var own := HeldModels.build(id, PlayerModel.material)
		ActionMotions.turn_head(own, id)
		var ahead: Vector3 = (own.get_child(0) as Node3D).basis * Vector3.LEFT
		var holder := Node3D.new()
		var theirs := HeldModels.build(id, PlayerModel.material)
		ActionMotions.turn_head(theirs, id, holder)
		var other: Vector3 = (theirs.get_child(0) as Node3D).basis * Vector3.LEFT
		t.check(ahead.is_equal_approx(-other) and bool(holder.get_meta("head_turned")), "the %s's head faces ahead of whoever holds it (%s, %s)" % [id, ahead, other])
		if id == "copper_halberd":   # its blade is drawn out to -x
			t.check(ahead.z < -0.9 and other.z > 0.9, "the halberd's blade points forward, not back at its bearer (%s, %s)" % [ahead, other])
		own.free()
		theirs.free()
		holder.free()
	for id in ["padded_tunic", "hide_armour"]:
		t.check(PlayerModel.has_model(id), "the %s shows on the body" % id)


## Every recipe of the pack, worked from its materials to the finished thing.
static func _made(t, a: GameAuthority, site: Vector3i) -> void:
	for rid in ["war_club", "hide_shield", "wooden_shield", "sling", "padded_tunic", "hide_armour",
			"spear_mould", "dagger_mould", "halberd_mould", "sword_mould",
			"unfired_spear_mould", "unfired_dagger_mould", "unfired_halberd_mould", "unfired_sword_mould"]:
		var r := _work(t, a, site, rid)
		t.check(r.get("completed", false) and str((r.get("output", {}) as Dictionary).get("item", "")) == str(GameData.recipe(rid)["output"]),
			"the %s recipe makes it (%s)" % [rid, r.get("reason", "")])
	for rid in ["copper_spear", "copper_dagger", "copper_halberd", "bronze_sword"]:
		var r := _work(t, a, site, rid)
		t.check(r.has("prepared"), "the hammered %s head comes back ready to haft (%s)" % [rid, r.get("reason", "")])
		a.give(1, "chert_flake", 1)
		r = load("res://tests/hand_join_helper.gd").make(t, a, rid)
		t.check(r.get("completed", false) and str((r.get("output", {}) as Dictionary).get("item", "")) == rid, "and hafted in the hands it is a %s (%s)" % [rid, r.get("reason", "")])
		t._clear_inv()
		t._hold(rid)
		var worn = Inventory.held(a.inventory(1))
		Durability.init(worn)
		var full := int(worn["dur"])
		worn["dur"] = 5
		var rr := _lay(t, a, site, "reedge_" + rid, rid)
		t.check(rr.get("completed", false) and int((rr.get("output", {}) as Dictionary).get("dur", 0)) > full / 2, "a worn %s is re-edged under the hammer (%s)" % [rid, rr.get("reason", "")])
	var casts := {"spear": "cast_spear_point", "dagger": "cast_dagger_blade", "halberd": "cast_halberd_blade", "sword": "cast_sword_blade"}
	for k in casts:
		var m := GameData.item(k + "_mould")
		var fired := str((GameData.item("unfired_%s_mould" % str(k))["greenware"] as Dictionary)["fires_into"])
		t.check(GameData.has_item(casts[k]) and str((m["mould"] as Dictionary)["casts"]) == casts[k] and fired == k + "_mould", "the %s mould casts its part, and the clay one fires into it" % k)
	t.check((GameData.item("sword_mould")["mould"] as Dictionary)["metals"] == ["bronze"], "a sword is cast in bronze only")
	t._clear_inv()


static func _work(t, a: GameAuthority, site: Vector3i, rid: String) -> Dictionary:
	t._clear_inv()
	var r := GameData.recipe(rid)
	var input := str(r["input"])
	if input.begins_with("cast_"):
		a.give_stack(1, Quality.make_stack(input, 1, [{"material": "bronze" if rid == "bronze_sword" else "copper", "condition": "cast", "q": 60.0}]))
	else:
		a.give(1, input, 1)
	for s in r["stages"]:
		if not s.get("optional", false):
			for it in s.get("uses", {}):
				a.give(1, str(it), int(s["uses"][it]))
	return _lay(t, a, site, rid, input)


static func _lay(t, a: GameAuthority, site: Vector3i, rid: String, input: String) -> Dictionary:
	t._select(input)
	var tgt: Dictionary = t._top_target(site)
	tgt["lay"] = true
	t.tick(5000)
	var wid := int(a.request_place(1, "", tgt).get("id", -1))
	if wid < 0:
		return {"reason": "not laid down"}
	var c := a.request_craft_choose(1, wid, rid)
	if not c.get("ok", false):
		a.entities.remove(wid)
		return c
	var out: Dictionary = t._work_with(wid, KIT)
	if not a.entities.get_entity(wid).is_empty():
		a.entities.remove(wid)
	return out


static func _arm(t, a: GameAuthority, item: String, material := "") -> void:
	t._clear_inv()
	t._hold(item)
	if material != "":
		var st: Dictionary = Inventory.held(a.inventory(1))
		var made := Quality.make_stack(item, 1, [{"material": material, "condition": "work_hardened", "q": 60.0}])
		st["state"] = made["state"]


## Metal bites deeper than stone, whatever the tool.
static func _edges(t, a: GameAuthority) -> void:
	_arm(t, a, "stone_knife")
	var stone := Weapons.edge_mult(a, 1, "stone_knife")
	_arm(t, a, "copper_knife", "copper")
	var cu := Weapons.edge_mult(a, 1, "copper_knife")
	_arm(t, a, "copper_knife", "bronze")
	var bz := Weapons.edge_mult(a, 1, "copper_knife")
	t.check(stone == 1.0 and cu > stone and bz > cu, "a copper edge hits harder than stone and bronze harder still (%.2f, %.2f, %.2f)" % [stone, cu, bz])
	t.check(Hunting.damage("hafted_stone_axe", "strike", 50.0) > Hunting.damage("club", "strike", 50.0) \
		and Hunting.swing_seconds("hafted_stone_axe", 50.0) > Hunting.swing_seconds("club", 50.0), "an axe hits harder than a club, and slower")
	t.check(Hunting.damage("stone_knife", "strike", 50.0) < Hunting.damage("club", "strike", 50.0) \
		and Hunting.swing_seconds("stone_knife", 50.0) < Hunting.swing_seconds("club", 50.0), "a knife hits weaker than a club, and faster")
	t.check(Durability.base_of("copper_spear") > 2 * Durability.base_of("stone_tipped_spear"), "a metal spear outlasts a stone one")


static func _animal(a: GameAuthority, species: String, p: Vector3) -> Dictionary:
	var id: int = a.entities.add(Animals.make(species, p))
	return a.entities.get_entity(id)


static func _aim(a: GameAuthority, e: Dictionary) -> Vector3:
	return (Animals.aabb_of(e).get_center() - a._eye(1)).normalized()


## A knife is short, a halberd long.
static func _reach(t, a: GameAuthority, at: Vector3) -> void:
	t.check(Thrust.reach_m("stone_knife") < Thrust.reach_m("hafted_stone_axe") and Thrust.reach_m("hafted_stone_axe") < Thrust.reach_m("bronze_sword") \
		and Thrust.reach_m("bronze_sword") < Thrust.reach_m("copper_halberd") and Thrust.reach_m("copper_halberd") < Thrust.reach_m("copper_spear"),
		"reach grows from knife to axe, sword, halberd and spear")
	var e := _animal(a, "aurochs", at + Vector3(4.4, 0, 0))
	var hp := float(e["hp"])
	_arm(t, a, "copper_knife", "copper")
	t.tick(5000)
	t.check(not a.request_swing(1, {"kind": "entity", "id": int(e["id"])}).get("ok", false) and float(e["hp"]) == hp, "a knife can't strike an animal three metres off")
	t.tick(5000)
	t.check(a.request_thrust(1, _aim(a, e)).get("missed", false), "swung at it from there, it meets nothing")
	_arm(t, a, "copper_halberd", "copper")
	t.tick(5000)
	var r := a.request_thrust(1, _aim(a, e))
	t.check(r.get("hit", false) and str(r.get("action", "")) == "blow" and float(e["hp"]) < hp, "a halberd reaches it (%s)" % r.get("reason", ""))
	a.entities.remove(int(e["id"]))


static func _stagger(t, a: GameAuthority, at: Vector3) -> void:
	_arm(t, a, "war_club")
	var e := _animal(a, "boar", at + Vector3(2.2, 0, 0))
	t.tick(5000)
	var r := a.request_thrust(1, _aim(a, e))
	t.check(r.get("staggered", false) and Weapons.staggered(a, e), "a war club staggers a boar")
	var was: Vector3 = e["pos"]
	Animals.step(a, e, 0.5)
	t.check((e["pos"] as Vector3).is_equal_approx(was), "it stands reeling")
	var h := a.clock.hours
	a.clock.hours += Weapons.stagger_hours("war_club") * 1.1
	t.check(not Weapons.staggered(a, e) and not e.has(Weapons.UNTIL), "and finds its feet again")
	a.clock.hours = h
	a.entities.remove(int(e["id"]))
	var big := _animal(a, "aurochs", at + Vector3(2.6, 0, 0))
	t.tick(5000)
	r = a.request_thrust(1, _aim(a, big))
	t.check(r.get("hit", false) and not r.has("staggered"), "an aurochs shrugs it off")
	a.entities.remove(int(big["id"]))
	_arm(t, a, "club")
	var b2 := _animal(a, "boar", at + Vector3(2.2, 0, 0))
	t.tick(5000)
	t.check(not a.request_thrust(1, _aim(a, b2)).has("staggered"), "a plain club doesn't stagger")
	a.entities.remove(int(b2["id"]))


static func _hold_off(a: GameAuthority, item: String) -> Dictionary:
	var st := Quality.make_stack(item, 1)
	Durability.init(st)
	a.inventory(1)["offhand"][0] = st
	return st


static func _bitten(a: GameAuthority, e: Dictionary) -> float:
	var v := a.vitals(1)
	v["health"] = 100.0
	Animals.bite(a, 1, e)
	return 100.0 - Survival.health(v)


static func _shield(t, a: GameAuthority, at: Vector3) -> void:
	_arm(t, a, "club")
	a.players[1]["yaw"] = -PI * 0.5   # facing +x
	var wolf := _animal(a, "wolf", at + Vector3(1.2, 0, 0))
	var bare := _bitten(a, wolf)
	var st := _hold_off(a, "hide_shield")
	t.tick(5000)
	t.check(is_equal_approx(_bitten(a, wolf), bare), "a shield that isn't raised stops nothing")
	var pace := a.speed_factor(1)
	t.check(a.request_guard(1, true).get("guard", false) and Guard.is_up(a, 1), "right click raises the shield")
	t.check(a.speed_factor(1) < pace, "walking behind it is slow")
	var dur := int(st["dur"])
	var hide := _bitten(a, wolf)
	t.check(hide < bare * 0.5 and hide > 0.0 and int(st["dur"]) < dur, "raised, it takes most of a wolf's bite and wears (%.1f of %.1f)" % [hide, bare])
	a.players[1]["yaw"] = PI * 0.5
	t.check(is_equal_approx(_bitten(a, wolf), bare), "a bite from behind gets past it")
	a.players[1]["yaw"] = -PI * 0.5
	_hold_off(a, "wooden_shield")
	t.check(_bitten(a, wolf) < hide, "a wooden shield stops more")
	t.tick(5000)
	a.request_thrust(1, Vector3(1, 0, 0))
	t.check(not Guard.is_up(a, 1), "your own blow opens the guard")
	t.tick(5000)
	t.check(Guard.is_up(a, 1), "and it closes again")
	var last := _hold_off(a, "hide_shield")
	last["dur"] = 1
	_bitten(a, wolf)
	t.check(Guard.shield(a, 1) == null and not Guard.is_up(a, 1), "a worn-out shield breaks under a blow")
	_hold_off(a, "hide_shield")
	a.inventory(1)["hotbar"][Inventory.selected(a.inventory(1))] = Quality.make_stack("stone_tipped_spear", 1)
	t.check(not a.request_guard(1, true).get("guard", true), "a spear takes both hands: no shield with it")
	a.inventory(1)["hotbar"][Inventory.selected(a.inventory(1))] = Quality.make_stack("copper_dagger", 1)
	t.check(Guard.wants(a, 1, {}, false) and not Guard.wants(a, 1, {}, true), "right click raises it beside a dagger; Shift+right click is the old right click")
	a.inventory(1)["hotbar"][Inventory.selected(a.inventory(1))] = Quality.make_stack("throwing_stick", 1)
	t.check(not Guard.wants(a, 1, {}, false), "a throwing stick is still thrown")
	t.check(ReplicaAuthority.FORWARDED.has("request_guard"), "co-op clients can raise a shield")
	a.entities.remove(int(wolf["id"]))
	a.request_guard(1, false)


static func _armour(t, a: GameAuthority, at: Vector3) -> void:
	_arm(t, a, "club")
	var worn: Array = a.inventory(1)["worn"]
	var kept := worn.duplicate()
	for i in worn.size():
		worn[i] = null
	var wolf := _animal(a, "wolf", at + Vector3(1.2, 0, 0))
	var bare := _bitten(a, wolf)
	var tunic := Quality.make_stack("padded_tunic", 1)
	Durability.init(tunic)
	var full := int(tunic["dur"])
	worn[Inventory.WORN_SLOTS.find("shirt")] = tunic
	var one := _bitten(a, wolf)
	worn[Inventory.WORN_SLOTS.find("jacket")] = Quality.make_stack("hide_armour", 1)
	var both := _bitten(a, wolf)
	t.check(one < bare and both < one and both >= bare * (1.0 - float(Guard.cfg()["armour_most"])) - 0.01, "a padded tunic softens a bite, hide armour over it more (%.1f, %.1f, %.1f)" % [bare, one, both])
	t.check(int(tunic["dur"]) < full, "blows wear the armour")
	for i in worn.size():
		worn[i] = kept[i]
	a.entities.remove(int(wolf["id"]))


## Against another player: the shield takes the blow, a war club holds back their next one.
static func _pvp(t, a: GameAuthority, at: Vector3) -> void:
	var was := Pvp.is_on(a)
	Pvp.set_on(a, true)
	var other := NetSync.join_player(a, "WeaponTester", at + Vector3(2.2, 0, 0))
	a.update_player_position(other, at + Vector3(2.2, 0, 0))
	a.vitals(other)["health"] = 100.0
	_arm(t, a, "war_club")
	t.tick(5000)
	var dir := (Pvp.body_box(a, other).get_center() - a._eye(1)).normalized()
	var r := a.request_thrust(1, dir)
	var hurt := 100.0 - Survival.health(a.vitals(other))
	t.check(r.get("staggered", false) and not a._rate_ok(other, 0.5), "a war club holds back the struck player's next swing")
	a.vitals(other)["health"] = 100.0
	var st := Quality.make_stack("wooden_shield", 1)
	a.inventory(other)["offhand"][0] = st
	a.players[other]["yaw"] = PI * 0.5   # facing back at player 1
	t.tick(9000)
	a.request_guard(other, true)
	r = a.request_thrust(1, dir)
	t.check(r.get("blocked", false) and not r.has("staggered") and 100.0 - Survival.health(a.vitals(other)) < hurt * 0.4, "their raised shield takes the blow")
	a.players.erase(other)
	Pvp.set_on(a, was)


static func _sling(t, a: GameAuthority, at: Vector3) -> void:
	_arm(t, a, "sling")
	a.give(1, "sling_stone", 3)
	var e := _animal(a, "hare" if not Animals.spec("hare").is_empty() else "wolf", at + Vector3(6.0, 0, 0))
	t.tick(9000)
	var dir := _aim(a, e)
	var r := Hunting.throw(a, 1, dir, 0.0)
	t.check(r.get("ok", false) and r.get("hit", false) and str(r.get("action", "")) == "shoot" and Inventory.count_item(a.inventory(1), "sling_stone") == 2, "a sling shoots one stone and hits (%s)" % r.get("reason", ""))
	t.check(Hunting.hit_chance("sling", 25.0, false) < Hunting.hit_chance("bow", 25.0, false), "it is harder to aim than a bow")
	if not a.entities.get_entity(int(e["id"])).is_empty():
		a.entities.remove(int(e["id"]))
	if r.has("carcass"):
		a.entities.remove(int(r["carcass"]))


## Natural gravel gives stones; gravel tipped out again never does.
static func _gravel(t, a: GameAuthority, site: Vector3i) -> void:
	t._clear_inv()
	var mc := Vector3i(site.x * 2, a.world.surface_block_y(site.x, site.z) * 2 + 2, site.z * 2)
	var kept := a.world.get_micro(mc.x, mc.y, mc.z)
	var got := {VoxelDefs.GRAVEL: 0, VoxelDefs.LOOSE_GRAVEL: 0}
	for m: int in got:
		for i in 12:
			a.world.set_micro(mc.x, mc.y, mc.z, m)
			a.clock.hours += 0.05
			for k in 12:
				t.tick(5000)
				if a.request_scoop(1, {"kind": "voxel", "micro": mc}).get("completed", false):
					break
		got[m] = Inventory.count_item(a.inventory(1), "sling_stone")
		t._clear_inv()
	a.world.set_micro(mc.x, mc.y, mc.z, kept)
	t.check(int(got[VoxelDefs.GRAVEL]) > 0 and int(got[VoxelDefs.LOOSE_GRAVEL]) == 0, "a natural gravel bed gives sling stones, tipped gravel none (%d, %d)" % [got[VoxelDefs.GRAVEL], got[VoxelDefs.LOOSE_GRAVEL]])
