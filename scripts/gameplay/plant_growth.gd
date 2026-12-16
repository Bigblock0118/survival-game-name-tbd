class_name PlantGrowth
extends RefCounted
## Growth stages of wild plant patches (asked for by Block; first draft).
## A patch grows over game time from when it was picked ("picked_h") or sown
## by the world generator ("sown_h"); one with neither has been growing since
## long before the game began. Growth g counts regrow_days: 1.0 is grown (it
## can be gathered, as before), and stages in data/plants.json "stages" are
## [name, g at which it starts]. Until there are seasons, a grown patch goes
## round its later stages (flowering, seeding) every "cycle" units of g and
## back to plain leaf. Size and look vary per stand, from its position.
## Visual stage and size are read by EntityViews; GameAuthority only asks
## ready() before a patch can be gathered.

const DEFAULT_STAGES := [["mature", 0.0]]


static func _grow_h(d: Dictionary) -> float:
	return maxf(1.0, float(d.get("regrow_days", 3.0)) * 24.0)


## 0-1 hash for this stand, from where it stands (stable across saves).
static func stand_hash(e: Dictionary, salt: int = 0) -> float:
	var p: Vector3 = e["pos"]
	return WorldGenerator.hash3(floori(p.x * 2.0), 811 + salt, floori(p.z * 2.0), 7919)


## How far the patch has grown, in regrow periods (1.0 = grown). Patches that
## were never picked or sown are well past grown, at a point of their cycle
## that differs per stand.
static func growth(e: Dictionary, hours: float) -> float:
	var d := GameData.plant(e.get("species", ""))
	var start = e.get("picked_h", e.get("sown_h"))
	var g := 0.0
	if start == null:
		g = 1.0 + stand_hash(e) * float(d.get("cycle", 1.0)) + hours / _grow_h(d)
	else:
		# regrow_mult: bees nearby pollinated it, so it grows back sooner (Bees).
		g = (hours - float(start)) / (_grow_h(d) * float(e.get("regrow_mult", 1.0)))
	return maxf(0.0, g)


## Whether the patch has grown enough to gather (picked patches use their
## regrow time, as before; patches sown young need to grow up first).
static func ready(e: Dictionary, hours: float) -> bool:
	return growth(e, hours) >= 1.0 - 0.0001


## Growth folded into the patch's cycle: past 1 + cycle it starts again at 1.
static func cycled(d: Dictionary, g: float) -> float:
	var cyc := float(d.get("cycle", 0.0))
	if cyc <= 0.0 or g < 1.0:
		return g
	return 1.0 + fposmod(g - 1.0, cyc)


## The stand's full height in metres: height_m, or a per-stand value between
## the two numbers of a [min, max] height_m (cattails: 2-3 m).
static func full_height(e: Dictionary) -> float:
	var hm = GameData.plant(e.get("species", "")).get("height_m", 0.6)
	if hm is Array:
		return lerpf(float(hm[0]), float(hm[1]), stand_hash(e, 3))
	return float(hm) * (0.85 + 0.3 * stand_hash(e, 3))


## How tall the stand is now: it starts at a fifth of full height and
## reaches it at "full_at" (growth; default 1, when it's grown).
static func height(e: Dictionary, hours: float) -> float:
	var d := GameData.plant(e.get("species", ""))
	var g := growth(e, hours)
	var full_at := float(d.get("full_at", 1.0))
	return full_height(e) * lerpf(0.2, 1.0, clampf(g / full_at, 0.0, 1.0))


## The stage name for this patch now. A stage marked as needing a height
## ("flowering" for cattails, flower_min_height_m) waits until the stand is
## that tall: until then it stays in the stage before.
static func stage(e: Dictionary, hours: float) -> String:
	var d := GameData.plant(e.get("species", ""))
	var stages: Array = d.get("stages", DEFAULT_STAGES)
	var g := cycled(d, growth(e, hours))
	var out := String(stages[0][0])
	var min_h := float(d.get("flower_min_height_m", 0.0))
	for s in stages:
		if g + 0.0001 < float(s[1]):
			break
		if String(s[0]) == "flowering" and min_h > 0.0 and height(e, hours) < min_h:
			break
		out = String(s[0])
	return out


## Index into the stage's look variants (0 or 1 today), per stand.
static func variant(e: Dictionary, count: int) -> int:
	return mini(count - 1, int(stand_hash(e, 5) * count))


## Whether the patch can flower at its full height (cattails under 2 m can't).
static func can_flower(e: Dictionary) -> bool:
	var min_h := float(GameData.plant(e.get("species", "")).get("flower_min_height_m", 0.0))
	return full_height(e) >= min_h


## A world-generation patch that starts young: sown some way into its growth
## so that a new world has every stage in it (sown_h is in game hours).
static func sow_young(e: Dictionary, frac: float) -> Dictionary:
	var d := GameData.plant(e.get("species", ""))
	e["sown_h"] = GameClock.START_HOUR - clampf(frac, 0.0, 0.99) * _grow_h(d)
	return e


## Words for a patch that isn't grown yet, for refusals.
static func too_young_text(e: Dictionary, hours: float) -> String:
	var d := GameData.plant(e.get("species", ""))
	var left := (1.0 - growth(e, hours)) * _grow_h(d)
	return "%s: still young. It's ready in about %s." % [str(d.get("name", e.get("species", ""))), Fires.game_time(maxf(0.0, left))]
