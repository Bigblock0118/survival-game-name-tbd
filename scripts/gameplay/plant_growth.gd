class_name PlantGrowth
extends RefCounted
## Growth stages of wild plant patches (asked for by Block; first draft).
## A patch grows over game time from when it was picked ("picked_h") or sown
## by the world generator ("sown_h"); one with neither has been growing since
## long before the game began. Growth g counts regrow_days: 1.0 is grown (it
## can be gathered, as before), and stages in data/plants.json "stages" are
## [name, g at which it starts]. Growth runs by the season (Climate: nothing
## grows in winter). With seasons (question 66), a grown patch shows its
## seasonal stages (flowering, seeding) by the month (data/climate.json
## "plants" months, or the species' own "months"); in a fixed climate
## (tests) it still goes round them every "cycle" units of g, as before
## seasons. Size and look vary per stand, from its position.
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
	if bool(e.get("crop", false)) and e.has("g") and not e.has("picked_h"):
		return maxf(0.0, float(e["g"]))   # crops keep their own growth (Farming.step)
	var start = e.get("picked_h", e.get("sown_h"))
	var g := 0.0
	if start == null:
		g = 1.0 + stand_hash(e) * float(d.get("cycle", 1.0)) + hours / _grow_h(d)
	else:
		# regrow_mult: bees nearby pollinated it, so it grows back sooner (Bees).
		g = Climate.growing_hours(float(start), hours) / (_grow_h(d) * float(e.get("regrow_mult", 1.0)))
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


## The growth the stand looks as grown as. A species with "picked_keeps"
## (berry bushes, Block 2026-12-21) keeps the size and leaves of a grown
## bush while its picked fruit grows back, instead of starting over small.
static func look_growth(e: Dictionary, d: Dictionary, g: float) -> float:
	if d.has("picked_keeps") and e.has("picked_h"):
		return maxf(g, float(d["picked_keeps"]))
	return g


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
	var g := look_growth(e, d, growth(e, hours))
	var full_at := float(d.get("full_at", 1.0))
	return full_height(e) * lerpf(0.2, 1.0, clampf(g / full_at, 0.0, 1.0))


## The stage name for this patch now. A stage marked as needing a height
## ("flowering" for cattails, flower_min_height_m) waits until the stand is
## that tall: until then it stays in the stage before.
static func stage(e: Dictionary, hours: float) -> String:
	var d := GameData.plant(e.get("species", ""))
	if d.has("left_stage") and e.has("left"):
		return str(d["left_stage"])   # some eggs still in the nest (the pack was full)
	var stages: Array = d.get("stages", DEFAULT_STAGES)
	if not Climate.is_fixed() and not bool(e.get("crop", false)):
		return seasonal_stage(e, d, stages, hours)
	var g := cycled(d, look_growth(e, d, growth(e, hours)))
	var out := String(stages[0][0])
	var min_h := float(d.get("flower_min_height_m", 0.0))
	for s in stages:
		if g + 0.0001 < float(s[1]):
			break
		if String(s[0]) == "flowering" and min_h > 0.0 and height(e, hours) < min_h:
			break
		out = String(s[0])
	return out


## The months (0-11 from early spring) each seasonal stage shows in: the
## species' own "months", else data/climate.json "plants" months.
static func stage_months(d: Dictionary) -> Dictionary:
	return d.get("months", Climate.cfg("plants")["months"])


## Is month m within [first, last] (which may wrap past late winter)?
static func in_months(m: int, r: Array) -> bool:
	var a := int(r[0])
	var b := int(r[1])
	return (m >= a and m <= b) if a <= b else (m >= a or m <= b)


## Stage with seasons (question 66): stages that have months (flowering,
## seeding) show only in those months once the patch is grown; otherwise the
## patch shows the last stage it has grown into without them.
static func seasonal_stage(e: Dictionary, d: Dictionary, stages: Array, hours: float) -> String:
	var g := growth(e, hours)
	var gl := look_growth(e, d, g)
	var months := stage_months(d)
	var out := String(stages[0][0])
	for s in stages:
		if months.has(String(s[0])):
			continue
		if gl + 0.0001 < float(s[1]):
			break
		out = String(s[0])
	if g + 0.0001 < 1.0:
		return out
	var m := Calendar.month(hours)
	var min_h := float(d.get("flower_min_height_m", 0.0))
	for s in stages:
		var nm := String(s[0])
		if not months.has(nm) or not in_months(m, months[nm]):
			continue
		if nm == "flowering" and min_h > 0.0 and height(e, hours) < min_h:
			continue
		out = nm   # later seasonal stages win (seeding over flowering)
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


## Whether the patch is in the stage its fruit is taken in ("gives_stage",
## berry bushes: only the fruiting stage), or has no such stage to wait for.
static func fruit_ready(e: Dictionary, hours: float) -> bool:
	var want := str(GameData.plant(e.get("species", "")).get("gives_stage", ""))
	return want == "" or stage(e, hours) == want


## "Raspberry canes: no ripe fruit now. It ripens in mid spring to late summer."
## for a grown patch that isn't in its fruit stage.
static func unripe_text(e: Dictionary) -> String:
	var d := GameData.plant(e.get("species", ""))
	var want := str(d.get("gives_stage", ""))
	var name := str(d.get("name", e.get("species", "")))
	var r = stage_months(d).get(want, null)
	if r == null:
		return "%s: nothing to take yet." % name
	if d.has("unripe"):   # its own words: "no eggs now. The birds lay in %s." (seabird nests)
		return "%s: %s" % [name, str(d["unripe"]) % month_range_text(r)]
	return "%s: nothing ripe now. The fruit comes in %s." % [name, month_range_text(r)]


## "mid summer to late summer" for a [first, last] month range.
static func month_range_text(r: Array) -> String:
	var a := Calendar.month_label(int(r[0]))
	var b := Calendar.month_label(int(r[1]))
	return a if a == b else "%s to %s" % [a, b]
