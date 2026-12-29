extends RefCounted
## Every way to die gives its own advice (Block, 2026-12-28).

static func run(t) -> void:
	var causes: Array[String] = ["hypothermia", "thirst", "starvation", "illness", "drowning", "burns", "fall", "heatstroke"]
	for c in PlayerSurvival.HARM_NAMES:
		causes.append(str(c))
	var species: Dictionary = GameData.animals_cfg("species")
	for id in species:
		var s: Dictionary = species[id]
		if float(s.get("bite_damage", 0.0)) > 0.0 or s.has("stings"):
			causes.append(str(id))
	for c in causes:
		t.check(DeathScreen.TIPS.has(c), "a death by %s has its own tip" % c)
	var pvp := DeathScreen.tip_for(Pvp.CAUSE + "Kyle")
	t.check(pvp == DeathScreen.PVP_TIP and pvp != "", "a death by another player has a tip")
	t.check(DeathScreen.tip_for("test") == "", "an unknown cause has none")
