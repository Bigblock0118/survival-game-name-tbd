class_name Skills
extends RefCounted
## Skill from practice (static, data-driven: data/recipes.json "skill").
## Each player has experience per kind of work, keyed by the crafting tool
## the work needs: "knap", "carve", or "" (assembly by hand). The authority
## keeps it in players[id]["skills"], so it is saved with the player and kept
## through death. A level from 0 to 100 grows quickly at first and slowly
## later: 100 x xp / (xp + half_xp).


static func cfg() -> Dictionary:
	return GameData.skill_cfg()


## "knap" / "carve" / "" for a recipe or a stage (anything with a "tool").
static func kind_of(r: Dictionary) -> String:
	if r.get("kind", "") == "weave":
		return str(r.get("skill", "weave"))   # cord twisted by hand is spinning work (Block, question 1493)
	if r.has("skill"):
		return str(r["skill"])   # a kind of work named outright (coil-built pottery: "pottery")
	var t := str(r.get("tool", ""))
	match t:
		"brush", "stitch":
			return "scrape"   # brushing and stitching hides are hide work too
		"flake":
			return "knap"     # pressure flaking is knapping
		"groove":
			return "carve"    # grooving bone and antler with a burin is carving
		"hew":
			return "chop"     # hewing with an axe or adze is one skill (Hewing)
		"forge":
			return "hammer"   # hot forging is metalwork, as cold hammering is (question 3465)
		"saw":
			return "chop"     # sawing timber into planks is woodwork, like hewing (question 3469)
	return t


static func kind_name(kind: String) -> String:
	return str(cfg()["names"].get(kind, kind))


static func xp(player: Dictionary, kind: String) -> float:
	return float((player.get("skills", {}) as Dictionary).get(kind, 0.0))


static func level_for_xp(x: float) -> float:
	var half := float(cfg()["half_xp"])
	return 100.0 * x / (x + half) if x > 0.0 else 0.0


static func level(player: Dictionary, kind: String) -> float:
	return level_for_xp(xp(player, kind))


static func add(player: Dictionary, kind: String, amount: float) -> void:
	if not player.has("skills"):
		player["skills"] = {}
	player["skills"][kind] = xp(player, kind) + amount


## Fracture chance multiplier at this level (fewer slips with practice).
static func fracture_mult(lv: float) -> float:
	return 1.0 - float(cfg()["fracture_cut"]) * clampf(lv, 0.0, 100.0) / 100.0


## Multiplier on the quality cost of each mistake.
static func mistake_mult(lv: float) -> float:
	return 1.0 - float(cfg()["mistake_cut"]) * clampf(lv, 0.0, 100.0) / 100.0


## Process modifier on the finished piece's quality.
static func quality_mod(lv: float) -> float:
	return 1.0 + float(cfg()["quality_bonus"]) * clampf(lv, 0.0, 100.0) / 100.0


## "Knapping 23: fractures 89%, mistakes cost 91%, quality 101%".
static func summary(kind: String, lv: float) -> String:
	var bits := PackedStringArray()
	if kind == "knap":
		bits.append("fractures %s" % Percent.of(fracture_mult(lv)))
	if kind != "":
		bits.append("mistakes cost %s" % Percent.of(mistake_mult(lv)))
	bits.append("quality %s" % Percent.of(quality_mod(lv)))
	return "%s %d: %s" % [kind_name(kind), roundi(lv), ", ".join(bits)]
