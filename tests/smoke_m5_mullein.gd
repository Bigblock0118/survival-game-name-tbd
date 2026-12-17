extends RefCounted
## Smoke checks for the mullein torch (M5 leftovers; Block's fourth torch kind,
## question 15): great mullein as a wild plant (leaves for tinder, the dried
## stalk once it has gone to seed), and the mullein torch made from the stalk.
## Own file; run from smoke_test.gd with `t` = the smoke test.


static func run(t) -> void:
	print("-- M5 mullein and the mullein torch")
	var a: GameAuthority = t.authority
	t.check(GameData.plant("mullein").get("where", "") == "meadow", "great mullein is a meadow wild plant")
	for item in ["mullein_leaves", "mullein_stalk", "mullein_torch"]:
		t.check(GameData.items().has(item) and BlockTextures.icon(item) != null, "%s exists with an icon" % item)
	for st in ["young", "mature", "flowering", "seeding"]:
		t.check(BlockTextures.entity_layer("plant.mullein_" + st) >= 0, "mullein has a %s look" % st)
	t.check(float(GameData.item("mullein_torch")["light"]["burn_h"]) > 0.0 and HeldModels.has_model("mullein_torch"), "the mullein torch burns and has a held model")
	t.check(GameData.recipes().has("mullein_torch") and GameData.recipes().has("mullein_torch_pitch") and GameData.recipes().has("tinder_from_mullein"),
		"the stalk dips into a torch in fat or pitch, and the leaves make tinder")
	# A seeding patch gives a dried stalk with its leaves.
	var e := {"type": "plant", "species": "mullein", "pos": Vector3.ZERO, "sown_h": a.clock.hours - 24.0 * 4 * 1.75}
	var sd := Farming.wild_seeds(e, a.clock.hours)
	t.check(str(sd.get("item", "")) == "mullein_stalk", "a mullein gone to seed gives a dried stalk (%s, stage %s)" % [sd, PlantGrowth.stage(e, a.clock.hours)])
	var ey := {"type": "plant", "species": "mullein", "pos": Vector3.ZERO, "sown_h": a.clock.hours - 24.0 * 4 * 0.6}
	t.check(Farming.wild_seeds(ey, a.clock.hours).is_empty(), "a mullein rosette gives no stalk")
	var n := 0
	for p in t.entities.of_type("plant"):
		if str(p.get("species", "")) == "mullein":
			n += 1
	t.check(n > 0, "the world has mullein stands (%d)" % n)
