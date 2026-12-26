extends RefCounted
## Smoke checks for chum (asked for by Kyle, 2026-12-24: fish traps with chum
## bait): raw fish or fish skins pounded in the mortar into chum, which baits
## a set basket fish trap or net so every fish it catches comes more often
## for a day. Own file so parallel branches don't collide in smoke_test.gd;
## run from there with `t` = the smoke test.


static func run(t) -> void:
	print("-- chum: pounded fish baits basket traps and nets")
	var a: GameAuthority = t.authority
	t.check(GameData.items().has("fish_chum") and BlockTextures.icon("fish_chum") != null and VoxelItems.has_model("fish_chum"),
		"chum is an item with its icon and ground model")
	t.check(Mortars.grinds("fish_raw") and str(GameData.item("fish_raw")["grinds_into"]) == "fish_chum"
		and Mortars.grinds("fish_skin") and int(GameData.item("fish_skin").get("grind_takes", 1)) == 4,
		"the mortar pounds raw fish, or four fish skins, into chum")
	t.check(not GameData.item("fish_chum").has("food"), "chum isn't food")
	for kind in ["fish_trap", "fishing_net"]:
		t.check(Traps.takes_bait(kind, "fish_chum") and not Traps.takes_bait(kind, "fish_raw"), "a %s takes chum as bait" % kind)
	t.check(not Traps.takes_bait("deadfall", "fish_chum"), "chum isn't deadfall bait")
	# Baited, every fish the trap catches comes bait_mult times as often; stale or none, as before.
	var kc := Traps.kind_cfg("fish_trap")
	var plain: Dictionary = kc["catch"]
	var bm := float(kc["bait_mult"])
	var e := {"type": "trap", "kind": "fish_trap", "pos": Vector3.ZERO, "rolled_h": 10.0, "catch": "", "caught_h": -1.0}
	var un := Traps.baited_catch(e, plain)
	t.check(t._approx(float(un["eel"]), float(plain["eel"]), 0.0001), "an unbaited basket trap catches as before")
	e["bait"] = "fish_chum"
	e["bait_until_h"] = 20.0
	var on := Traps.baited_catch(e, plain)
	var all_up := bm > 1.0
	for sp in plain:
		all_up = all_up and t._approx(float(on[sp]), float(plain[sp]) * bm, 0.0001)
	t.check(all_up, "chum draws every fish the basket trap catches, %.1f times as often" % bm)
	e["rolled_h"] = 30.0
	var stale := Traps.baited_catch(e, plain)
	t.check(t._approx(float(stale["eel"]), float(plain["eel"]), 0.0001), "spent chum draws nothing more")
	# Right-clicking chum onto a set basket trap baits it with one.
	var keep_pos: Vector3 = a.players[1]["pos"]
	t._clear_inv()
	var tid := a.entities.add({"type": "trap", "kind": "fish_trap", "pos": keep_pos + Vector3(1.0, 0.0, 0.0), "rolled_h": a.clock.hours,
		"catch": "", "caught_h": -1.0}, true)
	a.give_stack(1, Quality.make_stack("fish_chum", 2))
	t._select("fish_chum")
	var r: Dictionary = a.request_place(1, "", {"kind": "entity", "id": tid})
	var te: Dictionary = a.entities.get_entity(tid)
	t.check(r.get("action", "") == "bait_trap" and str(te.get("bait", "")) == "fish_chum" and a.count_item(1, "fish_chum") == 1,
		"right-clicking chum onto a set basket trap baits it with one (%s)" % r.get("reason", ""))
	t.check(t._approx(float(te["bait_until_h"]) - a.clock.hours, float(kc["bait_hours"]), 0.01) and float(kc["bait_hours"]) <= 24.0,
		"chum lasts about a day in the water")
	a.entities.remove(tid)
	t._clear_inv()
