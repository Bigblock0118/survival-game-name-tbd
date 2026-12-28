extends RefCounted
## Smoke checks for T-0221 (Units sweep): confirm fixed guide pages,
## feedback hints, and target box lines switch cleanly to US units and back.
## Auto-discovered by smoke_test.gd via static func run(t).


static func run(t) -> void:
	print("-- Units sweep (US vs metric display)")
	var a: GameAuthority = t.authority
	var was_us: bool = Units.imperial()

	# 1. Fixed guide pages (data/guide.json: wild_plants and sea).
	Units.set_imperial(true, false)
	var plants_us: String = GuideBook.plain("entry:wild_plants")
	var sea_us: String = GuideBook.plain("entry:sea")
	t.check(plants_us.contains("%s to %s tall" % [Units.length(2.0, 0), Units.length(3.0, 0)])
		and plants_us.contains("ft") and not plants_us.contains("2-3 m"),
		"wild_plants guide page shows cattail height in US ft")
	t.check(sea_us.contains("only %s or so under the water" % Units.length(1.0, 0))
		and sea_us.contains("ft") and not sea_us.contains("only a metre"),
		"sea guide page shows skerry reef depth in US ft")

	Units.set_imperial(false, false)
	var plants_m: String = GuideBook.plain("entry:wild_plants")
	var sea_m: String = GuideBook.plain("entry:sea")
	t.check(plants_m.contains("2 m to 3 m tall") and not plants_m.contains("2-3 m"),
		"wild_plants guide page shows cattail height in metric m")
	t.check(sea_m.contains("only 1 m or so under the water"),
		"sea guide page shows skerry reef depth in metric m")

	# 2. Fixed player hint / feedback message (HiveRaiders.set_upright).
	var raised_m: float = float(HiveRaiders.cfg().get("raised_m", 1.0))
	var msgs: Array[String] = []
	var on_fb := func(_pid: int, text: String) -> void:
		msgs.append(text)
	a.feedback.connect(on_fb)
	var hive_id: int = a.entities.add({
		"type": "beehive", "pos": Vector3.ZERO, "bees": true,
		"combs": 1, "combs_h": a.clock.hours, "tipped": true, "raised": false,
	})
	var hive: Dictionary = a.entities.get_entity(hive_id)

	Units.set_imperial(true, false)
	msgs.clear()
	HiveRaiders.set_upright(a, 1, hive_id, hive)
	var msg_us: String = msgs[0] if not msgs.is_empty() else ""
	t.check(msg_us.contains("%s off the ground" % Units.length(raised_m, 0))
		and msg_us.contains("ft") and not msg_us.contains("a metre"),
		"set_upright hint shows raised height in US ft (%s)" % msg_us)

	Units.set_imperial(false, false)
	hive["tipped"] = true
	msgs.clear()
	HiveRaiders.set_upright(a, 1, hive_id, hive)
	var msg_m: String = msgs[0] if not msgs.is_empty() else ""
	t.check(msg_m.contains("%s off the ground" % Units.length(raised_m, 0))
		and msg_m.contains("m off the ground") and not msg_m.contains("a metre"),
		"set_upright hint shows raised height in metric m (%s)" % msg_m)

	a.feedback.disconnect(on_fb)
	a.entities.remove(hive_id)

	# 3. Target box lines (TreeHints.fallen_log length and FireHints / StorageHints).
	var ctx := HintCtx.new()
	ctx.bind(a, a.entities, a.world, a.clock, 1)
	var log_e: Dictionary = {
		"type": "log", "species": "oak", "condition": "green",
		"length": 3.0, "buck": 0,
	}

	Units.set_imperial(true, false)
	var b_us := HintBox.new()
	TreeHints.fallen_log(ctx, log_e, b_us)
	t.check(b_us.title.contains(Units.length(3.0)) and b_us.title.contains("ft"),
		"fallen log target box shows length in US ft (%s)" % b_us.title)

	Units.set_imperial(false, false)
	var b_m := HintBox.new()
	TreeHints.fallen_log(ctx, log_e, b_m)
	t.check(b_m.title.contains(Units.length(3.0)) and b_m.title.contains("m)"),
		"fallen log target box shows length in metric m (%s)" % b_m.title)

	# Restore the units setting for any later smoke steps.
	Units.set_imperial(was_us, false)
