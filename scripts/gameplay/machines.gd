class_name Machines
extends RefCounted
## Machines driven by a mill's power through shafts, gears and rope belts
## (DriveTrain; asked for by Block, 2026-12-21: "add mechanical systems for
## crafting cordage, rope, threshing and crushing with the rotational power
## added"). Each is the powered form of work done by hand, and makes the
## same things from the same items:
## - the stamp mill (Block, question 1521): cams on its shaft lift heavy
##   stamps shod with stone and let them drop on what the crushing stone
##   crushes (each item's "crushes_into": ore, rubble, bone, shells);
## - the threshing drum with its winnowing fan (Block, question 1523): the
##   drum beats ears as threshing on a floor does ("threshes_into", grain in
##   the husk and straw) and the fan on the same shaft blows the chaff off as
##   winnowing does ("winnows_into"), so clean grain comes out;
## - the rope walk (Block, question 1522): a jack at the head of a clear
##   straight walk twists the strands as they are walked out and lays them
##   into twine or rope ("lays" in data/survival.json "machines"); the longer
##   the walk, the more it lays at a time;
## - the saw mill (Block, question 1473: a water-powered saw for planks): a
##   crank works a sash saw up and down, and raw timber ("saws_into") rides
##   through it into planks of the same wood;
## - the trip hammer (Block, question 1473; Block, 2026-12-22: it both
##   crushes ore and hammers copper): cams press a long helve's tail down and
##   let its stone head fall on an anvil; it crushes what the stamp mill does
##   ("crushes_into"), and re-edges a worn copper tool put on its anvil as the
##   tool's hand re-edge does (its "reedge_" repair recipe: durability back,
##   the copper hammered harder, brittle past brittle_over; `_reedged`);
##   it draws a copper ingot into a bar and beats a bar into sheet (each
##   item's "draws_into"; Block, question 1901 (b); `drawn`); and it does
##   the opening hammer stages of a cast piece's recipe, so its maker starts
##   past them (Block, question 1901 (c); `hammered`, `start_hammered`);
## - the mill bellows (Block, question 1473: bellows for furnaces): cams on
##   its shaft work two leather bellows in turn, and while it turns it keeps
##   the fire or furnace in front of its nozzles blasting as hand pumping
##   does (`Smelting.blasting`), topped up to keep_h ahead, so a furnace
##   holds its heat with no one at the bellows. It takes nothing in, asks for
##   power only while that fire burns (`lit`, read in its step), and takes
##   its power from the ends of its cam shaft, across the way it blows;
## - the wooden fan (Block, question 99805 (b), 2026-12-27: cranked by hand
##   or belted to a mill shaft so no one has to crank): a drum of vanes on an
##   axle blowing through a spout into the fire in front of it, a blast as
##   hot as pot bellows'. Belted to the mill it works as the bellows do;
##   holding E cranks it by hand (`crank`). The iron fan (asked for by
##   Block, 2026-12-27: "make metal blower as well") is the same kind with a
##   riveted iron case: its blast runs iron_c hotter still (`iron_fan`,
##   Smelting.target_c).
## A machine takes its power from a shaft, gear box, pulley or mill beside
## it (`ports`), asks for up to its kind's max_w while it has work, stalls
## below min_w, and does a batch whenever kj_per_kg of work a kilogram of
## the batch has reached it. Stepped in the curing pass like the mills
## (Gathering.cure_entity), so it catches up when a player comes back.
##
## An entity {"type": "machine", "kind", "pos" (its foot), "yaw" (the walk's
## way for a rope walk), "stack" (the machine item), "load" (one kind of
## stack, or {}), "mid" (threshed grain waiting for the fan, or {}), "work"
## (joules into the current batch), "done" (stacks made), "w" (watts reaching
## it, for the look and the target box), and for a rope walk "walk" (metres
## of clear walk), and for the bellows "lit" (a fire burns in front of it)}.
## Host only; clients draw the replicated entity.

const TYPE := "machine"
const ITEMS := {"stamp_mill": "stamp_mill", "threshing_drum": "thresher", "rope_walk_jack": "rope_walk", "saw_mill": "saw", "mill_bellows": "bellows", "trip_hammer": "trip_hammer", "fan_blower": "fan", "iron_fan": "fan", "belt_conveyor": "conveyor", "bucket_elevator": "elevator", "powered_winch": "winch", "edge_runner": "edge_runner", "power_lathe": "lathe", "fulling_mill": "fulling", "noria": "noria"}
const BLOWERS := ["bellows", "fan"]   # kinds that blow into the fire in front of them
const CARRIERS := ["conveyor", "elevator"]   # kinds that move what they hold on (Chutes.carry; automation, Block, 2026-12-28)
const CRANK_COAST_S := 1.5   # real seconds a hand cranked fan is seen turning after its last turn


static func cfg(kind := "") -> Dictionary:
	var c := GameData.survival_cfg("machines")
	return c if kind == "" else (c.get(kind, {}) as Dictionary)


static func is_machine_item(item_id: String) -> bool:
	return ITEMS.has(item_id)


static func is_machine(e: Dictionary) -> bool:
	return str(e.get("type", "")) == TYPE


static func kind_name(kind: String) -> String:
	return {"stamp_mill": "Stamp mill", "thresher": "Threshing drum", "rope_walk": "Rope-making frame", "saw": "Saw mill", "bellows": "Mill bellows", "trip_hammer": "Trip hammer", "fan": "Wooden fan", "conveyor": "Belt conveyor", "elevator": "Bucket elevator", "winch": "Powered winch", "edge_runner": "Edge runner", "lathe": "Powered lathe", "fulling": "Fulling mill", "noria": "Water lifter"}.get(kind, "Machine")


static func loaded(e: Dictionary) -> int:
	return int((e.get("load", {}) as Dictionary).get("count", 0))


## The sides a machine takes its power from: all four, but a rope walk's
## jack not from its walk, and the bellows only from the ends of their cam
## shaft (across the way they blow).
static func ports(e: Dictionary) -> Array:
	var kind := str(e.get("kind", ""))
	if DriveJoins.turns(e):
		return DriveTrain.axis_dirs(str(e["axis"]))   # only at its shaft's ends, in line (DriveJoins; Block, 2026-12-28)
	if kind != "rope_walk" and not kind in BLOWERS:
		return DriveTrain.DIRS
	var w := walk_dir(e)
	var out := []
	for d in DriveTrain.DIRS:
		if d != w and (kind == "rope_walk" or d != -w):
			out.append(d)
	return out


## The way a rope walk runs from its jack, or the bellows blow, as a block step.
static func walk_dir(e: Dictionary) -> Vector2i:
	var yaw := float(e.get("yaw", 0.0))
	var v := Vector2(sin(yaw), cos(yaw))
	if absf(v.x) >= absf(v.y):
		return Vector2i(signi(roundi(v.x)), 0)
	return Vector2i(0, signi(roundi(v.y)))


## [min_w, max_w] the machine asks for: its kind's numbers while it has a
## batch it can do, nothing when idle (thrown out of gear).
static func demand(e: Dictionary) -> Array:
	if str(e.get("kind", "")) == Winches.KIND:
		return Winches.demand(e)
	if str(e.get("kind", "")) == Norias.KIND:
		return Norias.demand(e)
	if str(e.get("kind", "")) in BLOWERS and bool(e.get("lit", false)):
		var bc := cfg(str(e["kind"]))
		return [float(bc.get("min_w", 20.0)), float(bc.get("max_w", 250.0))]
	if str(e.get("kind", "")) in CARRIERS:
		if loaded(e) <= 0:
			return [0.0, 0.0]
	elif batch(e).is_empty():
		return [0.0, 0.0]
	var c := cfg(str(e.get("kind", "")))
	return [float(c.get("min_w", 20.0)), float(c.get("max_w", 500.0))]


## The item's entry for what this kind of machine does to it, or {}.
static func entry(kind: String, item_id: String) -> Dictionary:
	var d := GameData.item(item_id)
	match kind:
		"stamp_mill":
			return d.get("crushes_into", {})
		"thresher":
			if d.has("threshes_into"):
				return d["threshes_into"]
			return d.get("winnows_into", {})
		"rope_walk":
			return (cfg("rope_walk").get("lays", {}) as Dictionary).get(item_id, {})
		"saw":
			return d.get("saws_into", {})
		EdgeRunners.KIND:
			return EdgeRunners.entry(item_id)
		FullingMills.KIND:
			return FullingMills.entry(item_id)
		"trip_hammer":
			if d.has("crushes_into"):
				return d["crushes_into"]
			if d.has("draws_into"):
				return d["draws_into"]
			var rid := reedge_recipe(item_id)
			if rid != "":
				return {"item": item_id, "count": 1, "takes": 1, "reedge": rid}
			var hr := hammer_recipe(item_id)
			return {} if hr == "" else {"item": item_id, "count": 1, "takes": 1, "hammer": hr}
	return {}


## The repair recipe that re-edges copper tool `item_id` with a hammer
## ("reedge_<id>"), or "".
static func reedge_recipe(item_id: String) -> String:
	var rid := "reedge_" + item_id
	var r := GameData.recipe(rid)
	if r.is_empty() or str(r.get("kind", "")) != "repair" or str(r.get("input", "")) != item_id or str(r.get("skill", "")) != "hammer":
		return ""
	return rid


## The recipe whose opening hammer stages the trip hammer can do for a cast
## copper piece `item_id` (Block, question 1901 (c)): the one thing made from
## it (repairs aside), when that begins with hammering and nothing added; "".
static func hammer_recipe(item_id: String) -> String:
	if not ColdWork._has_metal(item_id):
		return ""
	var found := ""
	for rid in GameData.recipes_for_input(item_id):
		if str(GameData.recipe(rid).get("kind", "")) == "repair":
			continue
		if found != "":
			return ""   # more than one thing to make from it: the smith chooses by hand
		found = rid
	if found == "" or int(hammer_stages(found)[0]) == 0:
		return ""
	return found


## The opening stages of recipe `rid` that are only hammering:
## [how many, the blows among them that work the copper harder].
static func hammer_stages(rid: String) -> Array:
	var n := 0
	var blows := 0
	for sg: Dictionary in Crafting.stages(GameData.recipe(rid)):
		if str(sg.get("tool", "")) != "hammer" or not (sg.get("uses", {}) as Dictionary).is_empty() or bool(sg.get("optional", false)):
			break
		n += 1
		if bool(sg.get("work", false)):
			blows += int(sg.get("hits", 1))
	return [n, blows]


## A cast piece back from the trip hammer with its recipe's hammer stages
## done (`hammered`: the recipe; `hammer_tq`: the machine's quality, as a
## hammer's would count; `work`: the blows, as by hand).
static func hammered(st: Dictionary, rid: String, tq: float) -> Dictionary:
	var out := st.duplicate(true)
	if str(out.get("hammered", "")) == rid:
		return out
	out["hammered"] = rid
	out["hammer_tq"] = tq
	out["work"] = int(out.get("work", 0)) + int(hammer_stages(rid)[1])
	return out


## A workpiece made from a hammered piece starts past the stages the trip
## hammer did (Crafting.choose, before any work).
static func start_hammered(wp: Dictionary, rid: String) -> void:
	var src: Dictionary = wp.get("src", {})
	if str(src.get("hammered", "")) != rid:
		return
	var n := int(hammer_stages(rid)[0])
	wp["stage"] = n
	wp["hits"] = 0
	wp["work"] = int(src.get("work", 0))
	var tq := []
	for _i in n:
		tq.append(float(src.get("hammer_tq", 50.0)))
	wp["stage_tq"] = tq


static func accepts(kind: String, item_id: String) -> bool:
	if kind in CARRIERS:
		return not GameData.item(item_id).is_empty() and not GameData.item(item_id).has("container")
	if kind == EdgeRunners.KIND:
		return EdgeRunners.accepts(item_id)   # grog too, into its own side
	return not entry(kind, item_id).is_empty()


## What a kind of machine works, for its refusal line and the guide.
static func takes_line(kind: String) -> String:
	return str(cfg(kind).get("takes_line", "It can't work that."))


## Ropes or twines laid at a time on a walk of `walk_m`.
static func lays_at_once(walk_m: float) -> int:
	return maxi(1, floori(walk_m / maxf(0.5, float(cfg("rope_walk").get("rope_m", 4.0)))))


## The next batch the machine would do: {"takes", "joules", "entry"}, or {}
## when the hopper has too little for one.
static func batch(e: Dictionary) -> Dictionary:
	var load: Dictionary = e.get("load", {})
	if load.is_empty():
		return {}
	var kind := str(e.get("kind", ""))
	var en := Lathes.entry(e, str(load["item"])) if kind == Lathes.KIND else entry(kind, str(load["item"]))
	if en.is_empty():
		return {}
	var c := cfg(kind)
	var takes := maxi(1, int(en.get("takes", 1)))
	var sets := 1
	if kind == "rope_walk":
		sets = mini(lays_at_once(float(e.get("walk", 0.0))), loaded(e) / takes)
	if loaded(e) < takes * sets or sets < 1:
		return {}
	if kind == EdgeRunners.KIND and not EdgeRunners.can_do(e, en):
		return {}   # no grog for the clay yet, or its catch pot is full
	if kind == Lathes.KIND and not Lathes.can_do(e, en):
		return {}   # no sharp chisel in its slide rest, or not enough of what the craft adds
	if kind == FullingMills.KIND and not FullingMills.can_do(e):
		return {}   # too little water in its trough
	var kg := float(GameData.item(str(load["item"])).get("weight", 0.05)) * takes * sets
	var share := 1.0
	if kind == "thresher" and not GameData.item(str(load["item"])).has("threshes_into"):
		share = float(c.get("fan_share", 0.2))   # already threshed: only the fan works
	var j := kg * float(c.get("kj_per_kg", 50.0)) * 1000.0 * share + float(c.get("lay_kj", 0.0)) * 1000.0
	if en.has("reedge") or en.has("hammer"):
		j = float(c.get("reedge_kj", 30.0)) * 1000.0
	elif kind == "trip_hammer" and GameData.item(str(load["item"])).has("draws_into"):
		j = float(c.get("draw_kj", 40.0)) * 1000.0 * sets
	elif kind == EdgeRunners.KIND:
		j = EdgeRunners.joules(en, kg)
	elif kind == Lathes.KIND:
		j = Lathes.joules(en)
	elif kind == FullingMills.KIND:
		j = FullingMills.joules()
	return {"takes": takes * sets, "sets": sets, "joules": maxf(1.0, j), "entry": en}


# --- working -------------------------------------------------------------

## Work for the hours since the machine was last stepped. True if anything
## the players see changed (a batch made, the power started, stopped or
## moved a lot).
static func step(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	DriveTrain.dry(a, id, e)
	if hours <= 0.0:
		return false
	if str(e.get("kind", "")) in BLOWERS:
		return _blow(a, id, e, hours)
	if str(e.get("kind", "")) in CARRIERS:
		return Chutes.carry(a, id, e, hours)
	if str(e.get("kind", "")) == Winches.KIND:
		return Winches.step(a, id, e, hours)
	if str(e.get("kind", "")) == Norias.KIND:
		return Norias.step(a, id, e, hours)
	if str(e.get("kind", "")) == "trip_hammer" and Bloomery.is_iron(e.get("load", {})) and Forge.blown_near(a, e["pos"], float(Forge.cfg()["trip_m"])).is_empty():
		if float(e.get("w", 0.0)) != 0.0:
			e["w"] = 0.0
			return true
		return false   # iron is drawn only hot from a blown forge beside it (question 99807)
	Mortars.step_food(a, e, hours, a.clock.hours)   # grain waiting keeps spoiling
	if str(e.get("kind", "")) == EdgeRunners.KIND and EdgeRunners.pour(a, e):
		a.entities.changed(id)   # oil ran on from its catch pot into the vessel at its spout
	if str(e.get("kind", "")) == FullingMills.KIND and FullingMills.fill(a, e):
		a.entities.changed(id)   # water beside it ran into its trough, or it was moved away from it
	if batch(e).is_empty():
		if float(e.get("w", 0.0)) != 0.0:
			e["w"] = 0.0
			return true
		return false
	var joules := DriveTrain.energy_j(a, id, hours)
	var old := float(e.get("w", 0.0))
	var w := DriveTrain.share_now(a, id)
	e["w"] = w
	var shown := (w > 0.0) != (old > 0.0) or absf(w - old) > float(Mills.cfg().get("redraw_share", 0.2)) * maxf(old, 1.0)
	if joules <= 0.0:
		return shown
	e["work"] = float(e.get("work", 0.0)) + joules
	var made := 0
	for _i in 4096:
		var b := batch(e)
		if b.is_empty() or float(e["work"]) < float(b["joules"]):
			break
		e["work"] = float(e["work"]) - float(b["joules"])
		_do_batch(e, b)
		made += 1
	if batch(e).is_empty():
		e["work"] = 0.0
		_flush_mid(e)
		if float(e.get("w", 0.0)) != 0.0:
			e["w"] = 0.0
			shown = true
	return shown or made > 0


## Copper stock drawn under the trip hammer (Block, question 1901 (b): an
## ingot into a bar, a bar into sheet): the same metal at the same quality,
## hammered work-hardened.
static func drawn(st: Dictionary, item_id: String) -> Dictionary:
	var mp := ColdWork.metal_part(st)
	var mat := str(mp.get("material", "copper"))
	var cond := "annealed" if mat == "wrought_iron" else "work_hardened"   # iron is drawn hot (question 99807), copper cold
	var out := Quality.make_stack(item_id, 1, [{"material": "copper" if mat == "" else mat, "condition": cond, "q": clampf(float(st.get("q", 1.0)), 1.0, 100.0)}])
	if st.has("tin"):
		out["tin"] = st["tin"]   # drawn bronze keeps its tin share (question 3467)
	if st.has("arsenic"):
		out["arsenic"] = st["arsenic"]
	return out


## A copper tool re-edged under the trip hammer as by hand (recipe `rid`):
## durability back with the recipe's quality loss, and the copper hammered
## harder by the blows of its "work" stages (ColdWork), brittle past its
## brittle_over until it is annealed.
static func _reedged(st: Dictionary, rid: String) -> Dictionary:
	var r := GameData.recipe(rid)
	var out := Crafting.repaired(st, float(r.get("quality_loss", 0.0)))
	var blows := 0
	for sg: Dictionary in Crafting.stages(r):
		if bool(sg.get("work", false)):
			blows += int(sg.get("hits", 1))
	var work := int(st.get("work", 0)) + blows
	var cond := ColdWork.condition_for(work, str(ColdWork.metal_part(st).get("condition", "")) == "annealed")
	out["work"] = work
	for p in ColdWork.metal_parts(out):
		p["condition"] = cond
	if cond == "brittle":
		out["q"] = maxf(1.0, float(out["q"]) * (1.0 - float(ColdWork.cfg().get("brittle_loss", 0.12))))
	return out


## The bellows' step: note whether a fire burns in front of them, and while
## the power reaching them keeps them working, keep that fire's blast up to
## keep_h ahead (as four pumps by hand would).
static func _blow(a: GameAuthority, id: int, e: Dictionary, hours: float) -> bool:
	var f := fire_in_front(a, e)
	var lit := not f.is_empty() and str(f["stage"]) in ["kindling", "fuel", "embers"]
	var shown := lit != bool(e.get("lit", false))
	e["lit"] = lit
	if bool(e.get("cranked", false)) and a.clock.hours > float(e.get("crank_until", 0.0)):
		e.erase("cranked")   # let go: it runs down
		e.erase("crank_until")
		shown = true
	if not lit:
		if float(e.get("w", 0.0)) != 0.0:
			e["w"] = 0.0
			shown = true
		return shown
	var joules := DriveTrain.energy_j(a, id, hours)
	var old := float(e.get("w", 0.0))
	var w := DriveTrain.share_now(a, id)
	e["w"] = w
	shown = shown or (w > 0.0) != (old > 0.0) or absf(w - old) > float(Mills.cfg().get("redraw_share", 0.2)) * maxf(old, 1.0)
	if joules > 0.0 or w > 0.0:
		var now := a.clock.hours
		var until := now + float(cfg(str(e["kind"])).get("keep_h", 0.32))
		if _keep_blown(e, f, until):
			a.entities.changed(int(f["id"]))
	return shown


## Keep fire `f`'s blast going until `until`, as hot as blower `e` blows. True
## if anything moved. Each time is kept on its own: mill bellows at the same
## fire keep only its blast ahead, not a fan's heat.
static func _keep_blown(e: Dictionary, f: Dictionary, until: float) -> bool:
	var marks: Array[String] = ["blast_until"]
	if str(e["kind"]) == "fan":
		marks.append("hot_until")   # the fan blows as hot as pot bellows (PotBellows.hot)
		if is_iron_fan(e):
			marks.append("fan_until")   # the iron fan hotter still (Smelting.target_c)
	var moved := false
	for k in marks:
		if float(f.get(k, 0.0)) < until - 0.01:
			f[k] = until
			moved = true
	return moved


## The fire (or furnace) the bellows' nozzles blow into: the one on the
## block in front of them, or {}.
static func fire_in_front(a: GameAuthority, e: Dictionary) -> Dictionary:
	var d := walk_dir(e)
	var p: Vector3 = e["pos"]
	var at := Vector3(floorf(p.x) + d.x + 0.5, p.y, floorf(p.z) + d.y + 0.5)
	var best := {}
	var best_d := INF
	for f: Dictionary in a.entities.near(at, 0.9, "fire"):
		var dd := absf(float((f["pos"] as Vector3).y) - p.y)
		if dd < 1.0 and dd < best_d:
			best_d = dd
			best = f
	return best


static func _do_batch(e: Dictionary, b: Dictionary) -> void:
	var load: Dictionary = e["load"]
	var one := Inventory._piece(load, 1)
	load["count"] = int(load["count"]) - int(b["takes"])
	if int(load["count"]) <= 0:
		e["load"] = {}
	var en: Dictionary = b["entry"]
	var kind := str(e.get("kind", ""))
	if kind == EdgeRunners.KIND:
		EdgeRunners.made(e, en, int(b["sets"]))
		return
	if kind == Lathes.KIND:
		Lathes.made(e, one, en)
		return
	if kind == FullingMills.KIND:
		FullingMills.made(e, one, en)
		return
	var n := int(en.get("count", 1)) * int(b["sets"])
	var out := {}
	if en.has("reedge"):
		Mortars._put_done(e, _reedged(one, str(en["reedge"])))
		return
	if en.has("hammer"):
		Mortars._put_done(e, hammered(one, str(en["hammer"]), float((e.get("stack", {}) as Dictionary).get("q", 50.0))))
		return
	if kind == "trip_hammer" and GameData.item(str(one["item"])).has("draws_into"):
		Mortars._put_done(e, drawn(one, str(en["item"])))
		return
	if kind == "rope_walk":
		out = Quality.make_stack(str(en["item"]), n, [{"material": _fibre(one), "condition": _fibre_condition(one)}])
	elif kind == "saw":
		out = Quality.make_stack(str(en["item"]), n, [{"material": _fibre(one), "condition": _wood_condition(one)}])   # planks of the timber's wood
	else:
		out = Quality.make_stack(str(en["item"]), n)
	if Spoilage.is_spoiling(one) and Spoilage.perishable(str(en["item"])):
		out["spoil"] = Spoilage.frac(one)
	Domestication.copy_line(one, out)
	if kind == "thresher" and GameData.item(str(en["item"])).has("winnows_into"):
		_add_mid(e, out)   # the fan takes it next
	else:
		Mortars._put_done(e, out)
	for also in (en.get("also", {}) as Dictionary):
		var ap := [{"material": _fibre(one), "condition": _wood_condition(one)}] if kind == "saw" else []
		Mortars._put_done(e, Quality.make_stack(str(also), int(en["also"][also]) * int(b["sets"]), ap))
	if kind == "thresher":
		_winnow(e)


## Threshed grain waits for the fan until there is enough for a winnowing.
static func _add_mid(e: Dictionary, st: Dictionary) -> void:
	var mid: Dictionary = e.get("mid", {})
	if mid.is_empty() or not Inventory.same_kind(mid, st):
		_flush_mid(e)
		e["mid"] = st
	else:
		Inventory._merge(mid, st, int(st["count"]))


## The fan blows the chaff off the threshed grain (its winnows_into).
static func _winnow(e: Dictionary) -> void:
	var mid: Dictionary = e.get("mid", {})
	if mid.is_empty():
		return
	var en: Dictionary = GameData.item(str(mid["item"])).get("winnows_into", {})
	if en.is_empty():
		_flush_mid(e)
		return
	var takes := maxi(1, int(en.get("takes", 1)))
	var sets := int(mid["count"]) / takes
	if sets <= 0:
		return
	mid["count"] = int(mid["count"]) - sets * takes
	var out := Quality.make_stack(str(en["item"]), int(en.get("count", 1)) * sets)
	if Spoilage.is_spoiling(mid) and Spoilage.perishable(str(en["item"])):
		out["spoil"] = Spoilage.frac(mid)
	Domestication.copy_line(mid, out)
	Mortars._put_done(e, out)
	for also in (en.get("also", {}) as Dictionary):
		Mortars._put_done(e, Quality.make_stack(str(also), int(en["also"][also]) * sets))
	if int(mid["count"]) <= 0:
		e["mid"] = {}


## Threshed grain too little for the fan goes out with the rest.
static func _flush_mid(e: Dictionary) -> void:
	var mid: Dictionary = e.get("mid", {})
	if not mid.is_empty() and int(mid.get("count", 0)) > 0:
		Mortars._put_done(e, mid)
	e["mid"] = {}


## The fibre a cord is twisted from (its first part's material).
static func _fibre(st: Dictionary) -> String:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	if not parts.is_empty():
		return str((parts[0] as Dictionary).get("material", ""))
	var defs: Array = GameData.item(str(st["item"])).get("parts", [])
	return str((defs[0] as Dictionary).get("default", "")) if not defs.is_empty() else ""


static func _fibre_condition(st: Dictionary) -> String:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	if not parts.is_empty():
		return str((parts[0] as Dictionary).get("condition", "retted"))
	return "retted"


## The condition of the wood a piece of timber is (green, seasoned...).
static func _wood_condition(st: Dictionary) -> String:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	if not parts.is_empty():
		return str((parts[0] as Dictionary).get("condition", "green"))
	var defs: Array = GameData.item(str(st["item"])).get("parts", [])
	return str((defs[0] as Dictionary).get("default_condition", "green")) if not defs.is_empty() else "green"


# --- placing -------------------------------------------------------------

## Where a machine set down at `target` would stand, or why it can't
## (Systems.plan_item). Read only.
static func plan_at(a: GameAuthority, pid: int, item: String, target: Dictionary) -> Dictionary:
	if target.get("kind", "") != "voxel" or target.get("normal", Vector3i.ZERO) != Vector3i(0, 1, 0):
		return Systems.no("Set it down on top of the ground.")
	var kind: String = ITEMS[item]
	if kind == Norias.KIND:
		return Norias.plan_at(a, pid, target)   # over a channel, its spout on a bank (automation slice 7)
	var mc: Vector3i = target["micro"]
	var top := float(mc.y + 1) * VoxelDefs.MICRO_SIZE
	var c := Vector3i(mc.x >> 1, roundi(top), mc.z >> 1)
	var pos := Vector3(c.x + 0.5, top, c.z + 0.5)
	if not a._in_reach(pid, pos):
		return Systems.no("Too far away.")
	if not DriveTrain.at_cell(a, c).is_empty():
		return Systems.no("There's a piece there already.")
	var y0 := floori(top / VoxelDefs.MICRO_SIZE + 0.01)
	var tall := int(cfg(kind).get("height_cells", 4))
	for my in range(y0, y0 + tall):
		for dx in 2:
			for dz in 2:
				if a.world.get_micro(c.x * 2 + dx, my, c.z * 2 + dz) != VoxelDefs.AIR:
					return Systems.no("No room for the %s here." % kind_name(kind).to_lower())
	if not PlacedThings.is_free(a, pos, 0.8):   # one list for every placed thing (Block, question 1651)
		return Systems.no("There's something there already.")
	var look: Vector3 = pos - (a.players[pid]["pos"] as Vector3)
	var yaw := atan2(look.x, look.z)
	if kind in BLOWERS:
		yaw = _face_fire(a, pos, look)
		if is_nan(yaw):
			return Systems.no("Set the %s down beside a fire or furnace: it blows into the block in front of it." % kind_name(kind).to_lower())
	var e := {"type": TYPE, "kind": kind, "pos": pos, "yaw": yaw, "load": {}, "mid": {}, "work": 0.0, "done": [], "w": 0.0}
	if kind in BLOWERS:
		e["axis"] = "x" if absf(sin(yaw)) < 0.5 else "z"   # the cam shaft (the fan's axle) runs across the way they blow
		e["lit"] = false
	elif kind != "rope_walk":
		e["axis"] = DriveJoins.machine_axis(a, pid, c, pos)   # its shaft lines up with the drive beside it, a shaft or mill first
	if kind in CARRIERS:
		e["yaw"] = _snap_yaw(yaw)   # carries away from the player, one block's way
	if kind == Winches.KIND:
		var hid := Winches.hoist_for(a, pos)
		if hid == 0:
			return Systems.no("Set the winch down beside a hoist's pulley, at the top, so its drum can wind the hoist's rope.")
		e["hoist"] = hid
		e["call"] = ""
	if kind == "rope_walk":
		e["yaw"] = _snap_yaw(yaw)
		var walk := _walk_length(a, c, walk_dir(e))
		var need := float(cfg("rope_walk").get("walk_min_m", 4.0))
		if walk < need:
			return Systems.no("A rope-making frame needs %s of clear, level ground in front of it." % Units.length(need, 0))
		e["walk"] = walk
	return {"why": "", "e": e, "turn": DriveViews.turn_of(e)}


## Right-click a machine item onto the top of the ground or a floor.
static func set_down(a: GameAuthority, pid: int, addr: String, target: Dictionary) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null or not is_machine_item(st["item"]):
		return a._fail(pid, "")
	var p := plan_at(a, pid, str(st["item"]), target)
	if str(p["why"]) != "":
		return a._fail(pid, str(p["why"]))
	var e: Dictionary = p["e"]
	var kind := str(e["kind"])
	e["stack"] = Inventory.remove(a.inventory(pid), addr, 1)
	a.inventory_changed.emit(pid)
	var id := a.entities.add(e, true)
	var net := DriveTrain.net_for(a, id)
	var linked := not net.is_empty() and not (net["sources"] as Array).is_empty()
	var line := "You set the %s down." % kind_name(kind).to_lower()
	if kind == "bellows":
		line = "You set the bellows down with their nozzles to the fire."
	if kind == "fan" and is_iron_fan(e):
		line = "You set the iron fan down with its spout to the fire. Hold E to crank it, or belt it to a mill shaft so it turns by itself."
	elif kind == "fan":
		line = "You set the fan down with its spout to the fire. Hold E to crank it, or belt it to a mill shaft so it turns by itself."
	if kind == Winches.KIND:
		line = "You set the winch beside the hoist and lead its rope round the drum. E throws its lever; a pull on the rope below tugs its cord."
	if kind == "rope_walk":
		line = "You set the frame at the head of a %s walk: it lays %d at a time." % [Units.length(float(e["walk"]), 0), lays_at_once(float(e["walk"]))]
	var why := "" if linked else DriveJoins.why_unjoined(a, e)
	a.feedback.emit(pid, line + (" It's in gear with the mill's drive." if linked else (" It isn't joined: %s." % why if why != "" else " Join it to a mill with a shaft, gear box or belt at its shaft's end.")))
	return {"ok": true, "action": "set_machine", "id": id, "kind": kind, "linked": linked}


## The yaw that points bellows at `pos` into a fire on a block beside it,
## the one most in the way the player looks; NAN when there is none.
static func _face_fire(a: GameAuthority, pos: Vector3, look: Vector3) -> float:
	var lv := Vector2(look.x, look.z).normalized()
	var best := NAN
	var best_dot := -INF
	for d: Vector2i in DriveTrain.DIRS:
		var at := Vector3(floorf(pos.x) + d.x + 0.5, pos.y, floorf(pos.z) + d.y + 0.5)
		var found := false
		for f: Dictionary in a.entities.near(at, 0.9, "fire"):
			if absf(float((f["pos"] as Vector3).y) - pos.y) < 1.0:
				found = true
		if not found:
			continue
		var dot := Vector2(d).dot(lv)
		if dot > best_dot:
			best_dot = dot
			best = atan2(float(d.x), float(d.y))
	return best


static func _snap_yaw(yaw: float) -> float:
	return roundf(yaw / (PI * 0.5)) * PI * 0.5


## Metres of clear, level walk from the jack's cell `c` along `d`: air at
## head height, ground under it within half a block of the jack's.
static func _walk_length(a: GameAuthority, c: Vector3i, d: Vector2i) -> float:
	var most := int(cfg("rope_walk").get("walk_max_m", 24.0))
	var n := 0
	for k in range(1, most + 1):
		var x := c.x + d.x * k
		var z := c.z + d.y * k
		if a.world.get_block(x, c.y, z) != VoxelDefs.AIR or a.world.get_block(x, c.y + 1, z) != VoxelDefs.AIR:
			break
		if a.world.get_block(x, c.y - 1, z) == VoxelDefs.AIR:
			break
		n = k
	return float(n)


# --- using ---------------------------------------------------------------

## Right-click work onto a machine: as much as its hopper holds.
static func add(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, a._closest_on(pid, EntityManager.aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var kind := str(e.get("kind", ""))
	var item: String = st["item"]
	if kind == EdgeRunners.KIND and EdgeRunners.is_grog(item):
		return EdgeRunners.add_grog(a, pid, id, e, addr)
	if not accepts(kind, item):
		return a._fail(pid, takes_line(kind))
	if kind == FullingMills.KIND and FullingMills.refuse(st) != "":
		return a._fail(pid, FullingMills.refuse(st))
	if kind == "trip_hammer" and Bloomery.is_iron(st) and Forge.blown_near(a, e["pos"], float(Forge.cfg()["trip_m"])).is_empty():
		return a._fail(pid, "Iron goes under the trip hammer only hot: keep a forge hearth burning with a blower going right beside it.")   # question 99807
	var load: Dictionary = e["load"]
	if not load.is_empty() and (load["item"] != item or not Inventory.same_kind(load, st)):
		return a._fail(pid, "Let the %s finish first, or take it out (E)." % ItemDefs.item_name(load["item"]).to_lower())
	var room := int(cfg(kind).get("hopper", 64)) - loaded(e)
	if room <= 0:
		return a._fail(pid, "It's full.")
	var piece := Inventory.remove(inv, addr, mini(room, int(st["count"])))
	a.inventory_changed.emit(pid)
	if load.is_empty():
		e["load"] = piece
		e["work"] = 0.0
	else:
		Inventory._merge(load, piece, int(piece["count"]))
	e["w"] = DriveTrain.share_now(a, id)
	a.entities.changed(id)
	var pace := "It isn't turning now." if float(e["w"]) <= 0.0 else "It's working (%s)." % Units.power(float(e["w"]))
	if batch(e).is_empty() and not kind in CARRIERS:
		pace = "That isn't enough for one go yet."
	a.feedback.emit(pid, "You put %d %s in (%d in it). %s" % [int(piece["count"]), ItemDefs.item_name(item).to_lower(), loaded(e), pace])
	return {"ok": true, "action": "fill_machine", "id": id, "count": int(piece["count"])}


## E on a machine: what it made first, then what waits for the fan, then
## what is left in the hopper, then the empty machine itself.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if str(e.get("kind", "")) == Winches.KIND:
		return Winches.lever(a, pid, id, e)
	var done: Array = e["done"]
	if not done.is_empty():
		var st: Dictionary = done[done.size() - 1]
		var n := a.give_stack(pid, st)
		if n <= 0:
			return a._fail(pid, a._room_for(pid, st["item"]))
		st["count"] = int(st["count"]) - n
		if int(st["count"]) <= 0:
			done.remove_at(done.size() - 1)
		a.entities.changed(id)
		return {"ok": true, "action": "take_made", "item": st["item"], "count": n}
	for key in ["mid", "load", "grog", "extra", "chisel"]:   # grog: an edge runner's other side; extra, chisel: a lathe's (Lathes)
		var held: Dictionary = e.get(key, {})
		if held.is_empty():
			continue
		var n2 := a.give_stack(pid, held)
		if n2 <= 0:
			return a._fail(pid, a._room_for(pid, held["item"]))
		held["count"] = int(held["count"]) - n2
		if int(held["count"]) <= 0:
			e[key] = {}
			if key == "load":
				e["work"] = 0.0
		a.entities.changed(id)
		return {"ok": true, "action": "take_back", "count": n2}
	if str(e.get("kind", "")) == EdgeRunners.KIND and EdgeRunners.refuse_take(e) != "":
		return a._fail(pid, EdgeRunners.refuse_take(e))
	var ms: Dictionary = e["stack"]
	if a.give_stack(pid, ms.duplicate(true)) == 0:
		return a._fail(pid, a._room_for(pid, ms["item"]))
	a.entities.remove(id)
	return {"ok": true, "action": "take_machine", "item": ms["item"]}


## The box the crosshair and reach use (a rope walk's walk is open ground).
static func aabb_of(e: Dictionary) -> AABB:
	if str(e.get("kind", "")) == Norias.KIND:
		return Norias.aabb_of(e)
	var p: Vector3 = e["pos"]
	var h := float(cfg(str(e.get("kind", ""))).get("height_cells", 4)) * VoxelDefs.MICRO_SIZE
	return AABB(p - Vector3(0.45, 0, 0.45), Vector3(0.9, h, 0.9))


## Player-facing lines: the name, the power reaching it, the hopper, what's made.
static func describe(e: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var kind := str(e.get("kind", ""))
	out.append("Iron fan" if is_iron_fan(e) else kind_name(kind))
	var w := float(e.get("w", 0.0))
	out.append("working, %s reaching it" % Units.power(w) if w > 0.0 else "still: no power reaching it")
	if kind in BLOWERS:
		if w > 0.0:
			out[1] = "blowing, %s reaching it" % Units.power(w)
		elif not bool(e.get("lit", false)):
			out[1] = "still: no fire burning in front of it"
		elif bool(e.get("cranked", false)):
			out[1] = "blowing, cranked by hand"
		elif kind == "fan":
			out[1] = "still: hold E to crank it, or belt it to a mill shaft"
		return out
	if kind == Norias.KIND:
		out.resize(1)
		out.append_array(Norias.describe(e))
		return out
	if kind == "rope_walk":
		out.append("%s walk, %d at a time" % [Units.length(float(e.get("walk", 0.0)), 0), lays_at_once(float(e.get("walk", 0.0)))])
	var load: Dictionary = e.get("load", {})
	out.append("empty: right-click work into it" if load.is_empty() else "%s in it" % Inventory.label(load).to_lower())
	var mid: Dictionary = e.get("mid", {})
	if not mid.is_empty():
		out.append("at the fan: %s" % Inventory.label(mid).to_lower())
	for d in e.get("done", []):
		out.append("made: %s" % Inventory.label(d).to_lower())
	if kind == EdgeRunners.KIND:
		out.append_array(EdgeRunners.describe(e))
	if kind == Lathes.KIND:
		out.append_array(Lathes.describe(e))
	if kind == FullingMills.KIND:
		out.append_array(FullingMills.describe(e))
	return out


## What the shared dispatchers call for a powered machine (Systems,
## question 1603). Its right-click hint is DriveTrain's (PowerHints.rmb).
static func system_hooks() -> Dictionary:
	return {
		"types": {TYPE: {
			"aabb": aabb_of,
			"interact": interact,
			"take_up": true,
			"takes": true,
			"step": step,
			"take_up_if": take_up_if,
			"take_step": take_step,
			"hold_e": crank,
			"use_on": _use_on,
			"hint": PowerHints.fill_machine,
			"mesh": DriveViews.mesh_for,
			"restyle": DriveViews.restyle,
			"redraw": true,
		}},
		"place_item": [is_machine_item, set_down],
		"plan_item": plan_at,
		"views": [DriveViews],
	}


## One step of hold E: the winch is taken up whole (its E is the lever);
## every other machine as its E.
static func take_step(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if str(e.get("kind", "")) == Winches.KIND:
		return Winches.take_down(a, pid, id, e)
	return interact(a, pid, id, e)


## True for a fan with a riveted iron case (its stack is an iron_fan).
static func is_iron_fan(e: Dictionary) -> bool:
	return str((e.get("stack", {}) as Dictionary).get("item", "")) == "iron_fan"


## True while an iron fan keeps the fire `f` blasting (`a` may be null: no).
static func iron_fan_blowing(a: GameAuthority, f: Dictionary) -> bool:
	return a != null and a.clock != null and float(f.get("fan_until", 0.0)) > a.clock.hours


## Hold E picks a machine up, except a wooden fan with a fire burning in
## front of it: holding E cranks it then (`crank`).
static func take_up_if(e: Dictionary) -> bool:
	return not (str(e.get("kind", "")) == "fan" and bool(e.get("lit", false)))


## One turn of the fan's crank by hand (Block, question 99805 (b)): keeps the
## fire in front blasting, as hot as pot bellows, hand_keep_h ahead.
static func crank(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if str(e.get("kind", "")) != "fan":
		return a._fail(pid, "")
	if not a._in_reach(pid, a._closest_on(pid, aabb_of(e))):
		return a._fail(pid, "Too far away.")
	var f := fire_in_front(a, e)
	var lit := not f.is_empty() and str(f["stage"]) in ["kindling", "fuel", "embers"]
	if lit != bool(e.get("lit", false)):
		e["lit"] = lit
		a.entities.changed(id)
	if not lit:
		return a._fail(pid, "There's nothing burning in front of the spout to blow on. Hold E to pick the fan up.")
	if not a._rate_ok(pid, PotBellows.stroke_s() * 0.8):
		return {"ok": false, "reason": "rate"}
	var until := a.clock.hours + float(cfg("fan").get("hand_keep_h", 0.02))
	var first := not PotBellows.hot(a, f)
	f["blast_until"] = maxf(float(f.get("blast_until", 0.0)), until)
	f["hot_until"] = maxf(float(f.get("hot_until", 0.0)), until)
	if is_iron_fan(e):
		f["fan_until"] = maxf(float(f.get("fan_until", 0.0)), until)
	a.entities.changed(int(f["id"]))
	e["crank_until"] = a.clock.hours + CRANK_COAST_S * 24.0 / GameClock.REAL_SECONDS_PER_DAY
	if not bool(e.get("cranked", false)):
		e["cranked"] = true   # it is seen turning (DriveViews.machine_rate) until _blow stops it
		a.entities.changed(id)
	if first:
		a.feedback.emit(pid, "You turn the crank and the fan hums: a steady blast roars through the spout and the coals go white.")
	return {"ok": true, "action": "crank_fan", "id": id, "fire": int(f["id"])}


## Something right-clicked onto a machine: work into it.
static func _use_on(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String, _st: Dictionary, _target: Dictionary) -> Dictionary:
	var runner := str(e.get("kind", "")) == EdgeRunners.KIND
	if runner and EdgeRunners.scoops(e, _st):
		return EdgeRunners.draw(a, pid, id, e, addr)   # scoop its catch pot, before greasing with oil already held
	if DriveTrain.lubricant(_st):
		return DriveTrain.grease(a, pid, id, addr, _st)
	if runner and WaterContainers.holds_water(str(_st["item"])) and not EdgeRunners.accepts(str(_st["item"])):
		return EdgeRunners.draw(a, pid, id, e, addr)   # says why it can't scoop
	if str(e.get("kind", "")) == Lathes.KIND:
		return Lathes.add(a, pid, id, e, addr)   # its pattern peg, slide rest, blanks and extra
	if str(e.get("kind", "")) == FullingMills.KIND and FullingMills.pours(_st):
		return FullingMills.pour_in(a, pid, id, e, addr)   # water into its trough
	return add(a, pid, id, e, addr)
