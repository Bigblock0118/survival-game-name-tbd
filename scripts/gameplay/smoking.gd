class_name Smoking
extends RefCounted
## Smoking food over a campfire (M4 preservation, decided by Block: "smoking
## food over a campfire, with racks and suitable fuel"). A drying rack set up
## within smoke.radius_m of a fire that is burning or glowing (kindling, fuel or
## embers) is in its smoke. Food with "smokes_into" hanging there smokes
## instead of drying: after "smoke_h" game hours in smoke it becomes the smoked
## item, which keeps far longer than dried food. While in smoke it spoils at
## smoke.spoil_mult. The fuel matters: the fire's last wood (e["wood"]) sets the
## smoked food's quality from smoke.wood_quality by wood group (hardwood clean,
## resinous softwood bitter and sooty). Numbers in data/fire.json "smoke".


static func cfg() -> Dictionary:
	return Fires.cfg().get("smoke", {})


static func smokes(item_id: String) -> bool:
	return GameData.item(item_id).has("smokes_into")


static func smoke_hours(item_id: String) -> float:
	return float(GameData.item(item_id).get("smoke_h", 24.0))


## The fire whose smoke reaches pos, or {}.
static func fire_at(a: GameAuthority, pos: Vector3) -> Dictionary:
	for f in a.entities.near(pos, float(cfg()["radius_m"]), "fire"):
		if f["stage"] in ["kindling", "fuel", "embers"] and Fires.smoke_thickness(f) >= 0.5:
			return f   # a fire mostly on charcoal gives too little smoke (question 287)
	return {}


## Quality (0-100) the smoke of this fire gives: by its wood's group.
static func smoke_quality(f: Dictionary) -> float:
	var wq: Dictionary = cfg()["wood_quality"]
	var mat := str(f.get("wood", ""))
	var grp := str(GameData.material(mat).get("group", "")) if mat != "" else ""
	return float(wq.get(grp, wq.get("default", 70.0)))


## Smoke one portion by dt hours. Returns true when it finished.
static func advance(st: Dictionary, dt: float, q: float) -> bool:
	var done := float(st.get("smoke", 0.0)) + dt
	# The quality is the time-weighted mean of the smoke it got.
	st["smoke_q"] = (float(st.get("smoke_q", q)) * float(st.get("smoke", 0.0)) + q * dt) / maxf(done, 0.0001)
	st["smoke"] = done
	if done < smoke_hours(st["item"]):
		return false
	var f := Spoilage.frac(st)
	var sq := float(st["smoke_q"])
	ItemDefs.retype(st, GameData.item(st["item"])["smokes_into"])
	for k in ["smoke", "smoke_q", "dry", "spoil"]:
		st.erase(k)
	if f >= 1.0:
		st["spoil"] = f   # smoking doesn't save food already spoiling
	var old := float(st.get("q", Quality.NONE))
	st["q"] = sq if old < 0.0 else minf(old, sq)
	return true


static func line(st: Dictionary) -> String:
	if not smokes(st["item"]) or float(st.get("smoke", 0.0)) <= 0.0:
		return ""
	var need := smoke_hours(st["item"])
	return "Smoking %d%% (about %d game hours more in smoke); becomes %s" % [
		int(100.0 * float(st["smoke"]) / need), ceili(maxf(0.0, need - float(st["smoke"]))),
		ItemDefs.item_name(GameData.item(st["item"])["smokes_into"]).to_lower()]
