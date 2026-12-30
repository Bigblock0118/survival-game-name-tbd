class_name Smelting
extends RefCounted
## Crucible smelting and casting (M9, copper). Numbers in data/metal.json
## "smelting". Block's answers (2026-12-18): smelting is one step, malachite
## and charcoal melt straight down to pourable copper (question 651);
## malachite grains, picked ore and native copper go in, crushed ore is
## washed first (question 653, mining's 605); copper needs no added air, so a
## charcoal fire melts it slowly and bellows only speed it up (question 650);
## moulds are carved sandstone or pit-fired clay, and the mould's quality
## feeds the cast (question 652).
##
## The crucible sits in a fire entity as e["crucible"]:
##   {"st": the crucible stack, "charge": [{"item", "cu", "q", "h"}],
##    "pool": copper smelted but short of a whole lot, "pool_q",
##    "cu_kg": molten or set copper (whole lots), "cu_q", "t": degrees C}
## Block (question 631): general tools take 0.5 kg of copper; a crucible
## holds 2.5 kg at most, and copper runs together in 0.5 kg lots
## ("lot_kg"), so there is never an odd, unusable amount.
## and e["blast_until"] (game hours) after a bellows pump.
##
## Bronze (Block asked for the Bronze Age, 2026-12-23; questions 3460 and
## 3461): pieces of tin (a tin ingot cut into 5, metal.json smelting
## "alloy") melt into the bath as soon as the crucible is warm and are kept
## apart as "sn_kg"; "cu_kg" + "sn_kg" is the pourable melt, "cu_q" its
## quality. Once tin is at least min_tin of the bath it is bronze: it melts
## lower, casts as the bronze material, and its tin share sets the cast's
## quality (q_by_tin: best near one part tin to nine of copper).
##
## Arsenical copper (question 332): picked grey ore brings copper and arsenic
## (the Arsenic helper); with enough of it and not enough tin, the bath is
## arsenical copper.


static func cfg() -> Dictionary:
	return GameData.metal_cfg("smelting")


static func is_crucible(item_id: String) -> bool:
	return GameData.item(item_id).has("crucible")


static func is_mould(item_id: String) -> bool:
	return GameData.item(item_id).has("mould")


static func is_bellows(item_id: String) -> bool:
	return item_id == "leather_bellows"


static func crucible_of(e: Dictionary) -> Dictionary:
	return e.get("crucible", {})


static func holds_kg(cr: Dictionary) -> float:
	return float(GameData.item(str(cr["st"]["item"])).get("crucible", {}).get("holds_kg", 0.5))


## The metal the crucible holds and will hold once its charge has melted.
static func charge_kg(cr: Dictionary) -> float:
	var kg := bath_kg(cr) + float(cr.get("pool", 0.0))
	for c in cr.get("charge", []):
		kg += float(c["cu"]) + float(c.get("sn", 0.0))
	return kg


## The melted metal ready to pour (copper lots and the tin melted into them).
static func bath_kg(cr: Dictionary) -> float:
	return float(cr.get("cu_kg", 0.0)) + float(cr.get("sn_kg", 0.0))


static func alloy() -> Dictionary:
	return cfg().get("alloy", {})


## The tin a charge item gives (kg); 0 when it isn't tin.
static func tin_of(item_id: String) -> float:
	return float((alloy().get("charge", {}) as Dictionary).get(item_id, 0.0))


## The share of tin in the bath (0 for plain copper).
static func tin_share(cr: Dictionary) -> float:
	var kg := bath_kg(cr)
	return 0.0 if kg <= 0.0001 else float(cr.get("sn_kg", 0.0)) / kg


## "bronze" once the bath has enough tin, "arsenical_copper" with enough
## arsenic and no such tin, else "copper".
static func melt_material(cr: Dictionary) -> String:
	if tin_share(cr) + 0.0001 >= float(alloy().get("min_tin", 0.03)) and float(cr.get("sn_kg", 0.0)) > 0.0:
		return str(alloy().get("metal", "bronze"))
	if Arsenic.enough(Arsenic.share(cr)):
		return Arsenic.metal()
	return "copper"


## The heat the bath melts at: bronze melts below copper.
static func melt_point(cr: Dictionary) -> float:
	var m := float(cfg()["melt_c"])
	var mat := melt_material(cr)
	if mat == "copper":
		return m
	if mat == Arsenic.metal():
		return m - Arsenic.melt_drop(cr)
	return m - float(alloy().get("melt_drop_c", 0.0)) * tin_share(cr)


## The cast quality multiplier for a bath this share tin (q_by_tin; 1 for
## plain copper).
static func tin_q(share: float) -> float:
	var pts: Array = alloy().get("q_by_tin", [])
	if pts.is_empty() or share + 0.0001 < float(alloy().get("min_tin", 0.03)):
		return 1.0
	if share <= float(pts[0][0]):
		return float(pts[0][1])
	for i in range(1, pts.size()):
		var a: Array = pts[i - 1]
		var b: Array = pts[i]
		if share <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (share - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001))
	return float(pts[pts.size() - 1][1])


## How the mix reads to the player: "about 1 part tin to 9 of copper: a
## good bronze" (hidden values must be readable).
static func mix_text(cr: Dictionary) -> String:
	var share := tin_share(cr)
	if share <= 0.0:
		return ""
	var word := ""
	for m in alloy().get("mix", []):
		if share <= float(m["max"]) + 0.0001:
			word = str(m["text"])
			break
	var n := roundi((1.0 - share) / maxf(share, 0.0001))
	return "about 1 part tin to %d of copper: %s" % [n, word] if n >= 1 else "more tin than copper: %s" % word


## "bronze", "arsenical copper" or "copper": what the player is told the bath is.
static func metal_word(cr: Dictionary) -> String:
	return metal_name(melt_material(cr))


## A metal material's name in a sentence.
static func metal_name(mat: String) -> String:
	return str(GameData.material(mat).get("name", mat)).to_lower()


static func lot_kg() -> float:
	return float(cfg().get("lot_kg", 0.5))


static func molten(cr: Dictionary) -> bool:
	return not cr.is_empty() and float(cr.get("cu_kg", 0.0)) > 0.0 and float(cr.get("t", 0.0)) >= melt_point(cr)


## Whether a right-click of this item on this fire is smelting work.
static func wants(item_id: String, e: Dictionary, st: Dictionary) -> bool:
	if e.get("type", "") != "fire":
		return false
	if is_crucible(item_id) or is_mould(item_id) or is_bellows(item_id):
		return true
	if crucible_of(e).is_empty():
		return false
	if MeltControl.wants_skim(item_id, e):
		return true   # a stick rakes the dross off the melt (question 4411)
	# A finished bronze tool would otherwise fall through to copper annealing.
	if ToolDefs.is_tool_item(item_id) and remelt_metal(st) != "":
		return true
	return (cfg()["charge"] as Dictionary).has(item_id) or tin_of(item_id) > 0.0 or (cfg()["refuse"] as Dictionary).has(item_id)


static func use(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	var item: String = st["item"]
	if is_bellows(item):
		return pump(a, pid, id, e)
	if is_mould(item):
		return pour(a, pid, id, e, addr)
	if is_crucible(item):
		return set_in(a, pid, id, e, addr)
	if MeltControl.wants_skim(item, e):
		return MeltControl.skim(a, pid, id, e, addr)
	return add_charge(a, pid, id, e, addr)


static func set_in(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	if not crucible_of(e).is_empty():
		return a._fail(pid, "There's already a crucible in this fire.")
	if not ShaftFurnace.shaft_of(e).is_empty():
		return a._fail(pid, "This is a shaft furnace: the ore goes straight in, no crucible. Lift the shaft off (E, once it's cool) to use a crucible.")
	var inv := a.inventory(pid)
	var st: Dictionary = (Inventory.get_slot(inv, addr) as Dictionary).duplicate(true)
	st["count"] = 1
	var cu := float(st.get("cu_kg", 0.0))
	var cq := float(st.get("cu_q", 50.0))
	var pool := float(st.get("pool", 0.0))
	var pq := float(st.get("pool_q", 50.0))
	var sn := float(st.get("sn_kg", 0.0))
	var dross := float(st.get("dross_kg", 0.0))
	var ars := float(st.get("as_kg", 0.0))
	for k in ["cu_kg", "cu_q", "pool", "pool_q", "sn_kg", "dross_kg", "as_kg"]:
		st.erase(k)
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	e["crucible"] = {"st": st, "charge": [], "cu_kg": cu, "cu_q": cq, "pool": pool, "pool_q": pq, "t": float(cfg()["ambient_c"]), "set_h": a.clock.hours}
	if sn > 0.0:
		e["crucible"]["sn_kg"] = sn
	if dross > 0.0:
		e["crucible"]["dross_kg"] = dross   # ore copper set in it unskimmed (question 4411)
	Arsenic.add(e["crucible"], ars)
	a.entities.changed(id)
	a.feedback.emit(pid, "You bed the crucible down in the fire. Right-click malachite grains, picked ore or native copper onto the fire to load it, and keep the fire fed with charcoal: only a charcoal fire gets hot enough to melt copper.")
	return {"ok": true, "action": "set_crucible", "id": id}


## The quality a charge piece brings to the copper. Ore and nuggets are raw
## material with no quality of their own (Quality.NONE), which counts as 50,
## the middle, not as -1: before this, copper smelted from them came out at
## quality 0 and every casting at under half its mould's quality.
static func charge_q(st: Dictionary) -> float:
	var q := float(st.get("q", Quality.NONE))
	return q if q >= 0.0 else 50.0


static func add_charge(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var c := cfg()
	var inv := a.inventory(pid)
	var st: Dictionary = Inventory.get_slot(inv, addr)
	var item: String = st["item"]
	if ToolDefs.is_tool_item(item) and remelt_metal(st) != "":
		return a._fail(pid, "A finished %s tool cannot go into the crucible. Use an ingot, bar or sheet." % metal_name(remelt_metal(st)))
	if Bloomery.is_iron(st):
		return a._fail(pid, "Iron won't melt in a crucible: no fire you can build gets it that hot. Work it hot at the anvil stone instead.")   # the bloomery, 2026-12-27
	if tin_of(item) <= 0.0 and (c["refuse"] as Dictionary).has(item):
		return a._fail(pid, str(c["refuse"][item]))
	var cr := crucible_of(e)
	var sn := tin_of(item)
	var cu := 0.0 if sn > 0.0 else float(c["charge"][item])
	var bz := remelt_metal(st)
	var ars := Arsenic.of_item(item)
	if bz == str(alloy().get("metal", "bronze")):
		sn = cu * tin_in(st)   # bronze stock melts back with its own tin (Block, question 3467)
		cu -= sn
	elif bz == Arsenic.metal():
		ars = cu * Arsenic.in_stock(st)   # and arsenical stock with its own arsenic
	if charge_kg(cr) + cu + sn > holds_kg(cr) + 0.0001:
		return a._fail(pid, "The crucible is full: it holds %s of metal." % Units.mass(holds_kg(cr)))
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var ch := {"item": item, "cu": cu, "q": charge_q(st), "h": 0.0}
	if sn > 0.0:
		ch["sn"] = sn
	if ars > 0.0:
		ch["as"] = ars
	if bz != "":
		ch["metal"] = bz
		var one := st.duplicate(true)
		one["count"] = 1
		ch["stack"] = one   # given back as it was if lifted out unmelted
	(cr["charge"] as Array).append(ch)
	a.entities.changed(id)
	if bz != "":
		a.feedback.emit(pid, "Into the crucible: %s. It melts down as %s once the crucible is as hot as molten copper, %s and all." % [
			ItemDefs.stack_name(st).to_lower(), metal_name(bz), "arsenic" if bz == Arsenic.metal() else "tin"])
		return {"ok": true, "action": "charge", "id": id}
	if sn > 0.0:
		var will := _tin_after(cr)
		a.feedback.emit(pid, "Into the crucible: %s. It melts into the copper as soon as the crucible is hot. With what is in it now that makes %s of tin to %s of copper, %s." % [
			ItemDefs.item_name(item).to_lower(), Units.mass(will[1]), Units.mass(will[0]), _mix_of(will[0], will[1])])
		return {"ok": true, "action": "charge", "id": id}
	var n := floori((charge_kg(cr) + 0.0001) / lot_kg())
	a.feedback.emit(pid, "Into the crucible: %s. Enough for %d cast%s of %s, and %d%% of the next (%s of copper at most).%s" % [
		ItemDefs.item_name(item).to_lower(), n, "" if n == 1 else "s", Units.mass(lot_kg()),
		roundi(100.0 * fmod(charge_kg(cr) + 0.0001, lot_kg()) / lot_kg()), Units.mass(holds_kg(cr)), tin_note(cr) + Arsenic.note(cr)])
	return {"ok": true, "action": "charge", "id": id}


## Copper loaded after tin changes the mix, so each copper piece says it again
## (the second Stone Age playtest, 2026-12-24: the mix was told only when the
## tin went in, as 1 part tin to 1 of copper, and next at the melt). "" with
## no tin in the crucible or its charge.
static func tin_note(cr: Dictionary) -> String:
	var will := _tin_after(cr)
	if float(will[1]) <= 0.0:
		return ""
	return "  With the tin in it that makes %s of tin to %s of copper, %s." % [Units.mass(will[1]), Units.mass(will[0]), _mix_of(will[0], will[1])]


## The metal a piece of stock melts back as when it isn't copper ("" for
## copper, ore or tin): a bronze or arsenical copper ingot, bar or sheet
## (Block, question 3467).
static func remelt_metal(st: Dictionary) -> String:
	for p in ColdWork.metal_parts(st):   # not the bronze wire round a stone axe
		var m := str(p.get("material", ""))
		if StoneLooks.is_metal(m) and (m == str(alloy().get("metal", "bronze")) or m == Arsenic.metal()):
			return m
	return ""


## The share of tin a piece of bronze stock melts back with: the share it
## was poured at ("tin" on the stack, kept through forging and stacking), or
## metal.json smelting alloy "remelt_tin" for a piece with none recorded.
static func tin_in(st: Dictionary) -> float:
	if st.has("tin"):
		return clampf(float(st["tin"]), 0.0, 1.0)
	return float(alloy().get("remelt_tin", 0.1))


## A bronze piece run into the bath: its copper and its tin, at its quality.
static func _melt_bronze(cr: Dictionary, ch: Dictionary) -> void:
	var got := float(ch["cu"]) + float(ch.get("sn", 0.0))
	var bath := bath_kg(cr)
	cr["cu_q"] = (float(cr.get("cu_q", 50.0)) * bath + float(ch["q"]) * got) / maxf(bath + got, 0.0001)
	cr["cu_kg"] = float(cr.get("cu_kg", 0.0)) + float(ch["cu"])
	if float(ch.get("sn", 0.0)) > 0.0:
		cr["sn_kg"] = float(cr.get("sn_kg", 0.0)) + float(ch["sn"])
	Arsenic.add(cr, float(ch.get("as", 0.0)))


## A charge piece taken back out unmelted: bronze stock comes back as it went in.
static func _unmelted(ch: Dictionary) -> Dictionary:
	if ch.has("stack"):
		return (ch["stack"] as Dictionary).duplicate(true)
	return Quality.make_stack(str(ch["item"]), 1)


## [copper kg, tin kg] the crucible will hold once its charge has melted.
static func _tin_after(cr: Dictionary) -> Array:
	var cu := float(cr.get("cu_kg", 0.0)) + float(cr.get("pool", 0.0))
	var sn := float(cr.get("sn_kg", 0.0))
	for ch in cr.get("charge", []):
		cu += float(ch["cu"])
		sn += float(ch.get("sn", 0.0))
	return [cu, sn]


## The mix text for cu kg of copper and sn kg of tin.
static func _mix_of(cu: float, sn: float) -> String:
	if cu <= 0.0001:
		return "with no copper for it yet"
	return mix_text({"cu_kg": cu, "sn_kg": sn})


## A bellows pump: the fire burns hotter for pump_h game hours.
static func pump(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	if not str(e["stage"]) in ["kindling", "fuel", "embers"]:
		return a._fail(pid, "There's nothing burning to blow on.")
	var ht := a.held_tool(pid)
	if not a._rate_ok(pid, 0.6):
		return {"ok": false, "reason": "rate"}
	var now := a.clock.hours
	e["blast_until"] = maxf(float(e.get("blast_until", 0.0)), now) + float(cfg()["pump_h"]) * clampf(float(ht[1]) / 50.0, 0.6, 1.2)
	e["blast_until"] = minf(float(e["blast_until"]), now + float(cfg()["pump_h"]) * 4.0)
	var out := {"ok": true, "action": "pump", "id": id}
	a._wear_held(pid, ht[0], -1, out)
	a.entities.changed(id)
	a.feedback.emit(pid, "You pump the bellows: the fire roars white-hot under the blast.")
	return out


static func blasting(a: GameAuthority, e: Dictionary) -> bool:
	return a != null and a.clock != null and float(e.get("blast_until", 0.0)) > a.clock.hours


## How much faster the blast burns the fire's fuel.
static func burn_mult(a: GameAuthority, e: Dictionary) -> float:
	if Bloomery.complete(e):
		return 1.0   # a bloomery's own air sets how fast it burns (Bloomery.burn_mult)
	return (float(cfg()["blast_burn"]) if blasting(a, e) else 1.0) * Furnace.burn_mult(e)


## The heat the crucible moves toward in this fire.
static func target_c(a: GameAuthority, e: Dictionary) -> float:
	var c := cfg()
	var t := float(c["ambient_c"])
	match str(e["stage"]):
		"kindling", "fuel":
			t = CoalFuel.fuel_c(e, c) + Furnace.heat_bonus(e)   # (coke burns hotter: question 100603)
		"embers":
			t = float(c["embers_c"])
	if blasting(a, e) and t > float(c["ambient_c"]):
		t += float(c["blast_c"]) * Furnace.blast_mult(e)
		if PotBellows.hot(a, e):
			t += PotBellows.hot_c()   # pot bellows blow hotter than a hand bellows (Block, question 3972)
		if Machines.iron_fan_blowing(a, e):
			t += float(Machines.cfg("fan").get("iron_c", 80.0))   # the iron fan hotter still (Block, 2026-12-27)
	return t


static func step(a: GameAuthority, e: Dictionary, dt: float) -> Array:
	var out := []
	var cr := crucible_of(e)
	if cr.is_empty() or dt <= 0.0:
		return out
	var c := cfg()
	var was_molten := molten(cr)
	var was_t := float(cr["t"])
	var tt := target_c(a, e)
	var tau := (float(c["blast_tau_h"]) if blasting(a, e) else float(c["tau_h"])) * Furnace.tau_mult(e)
	cr["t"] = tt + (float(cr["t"]) - tt) * exp(-dt / maxf(tau, 0.01))
	var melt := float(c["melt_c"])
	if float(cr["t"]) >= float(alloy().get("tin_melt_c", 250.0)):
		# Tin melts long before copper: its pieces run into the bath at once.
		var tc: Array = cr["charge"]
		for i in range(tc.size() - 1, -1, -1):
			var tch: Dictionary = tc[i]
			if float(tch.get("sn", 0.0)) <= 0.0 or float(tch.get("cu", 0.0)) > 0.0:
				continue   # copper, or a bronze piece (it melts at copper's heat)
			var bath := bath_kg(cr)
			var got := float(tch["sn"])
			cr["cu_q"] = (float(cr.get("cu_q", 50.0)) * bath + float(tch["q"]) * got) / maxf(bath + got, 0.0001)
			cr["sn_kg"] = float(cr.get("sn_kg", 0.0)) + got
			tc.remove_at(i)
	if float(cr["t"]) >= melt:
		var reducing := float(e.get("coal", 0.0)) >= float(c["reduce_coal"]) and str(e["stage"]) in ["kindling", "fuel"]
		var charge: Array = cr["charge"]
		for i in range(charge.size() - 1, -1, -1):
			var ch: Dictionary = charge[i]
			if ch.has("metal"):
				_melt_bronze(cr, ch)   # bronze stock: already metal, straight into the bath
				charge.remove_at(i)
				continue
			if float(ch.get("sn", 0.0)) > 0.0:
				continue
			var native := str(ch["item"]) == "native_copper"
			if not native and not reducing:
				if not bool(cr.get("warned", false)):
					cr["warned"] = true
					out.append("The ore in the crucible won't give up its copper: it needs a deep bed of glowing charcoal around it, not wood.")
				continue
			ch["h"] = float(ch["h"]) + dt
			if float(ch["h"]) < float(c["smelt_h"]):
				continue
			var got := float(ch["cu"])
			var had := float(cr.get("pool", 0.0))
			cr["pool_q"] = (float(cr.get("pool_q", 50.0)) * had + float(ch["q"]) * CoalFuel.sulphur_mult(e) * got) / maxf(had + got, 0.0001)   # (raw coal's sulphur)
			cr["pool"] = had + got
			MeltControl.add_dross(cr, str(ch["item"]), got)   # ore leaves dross on the melt (question 4411)
			Arsenic.add(cr, float(ch.get("as", 0.0)))   # grey ore brings its arsenic
			charge.remove_at(i)
		# Whole lots of the pool run together into molten copper (question 631).
		while float(cr.get("pool", 0.0)) + 0.0001 >= lot_kg():
			var cu0 := float(cr.get("cu_kg", 0.0))
			var b0 := bath_kg(cr)
			cr["cu_q"] = (float(cr.get("cu_q", 50.0)) * b0 + float(cr.get("pool_q", 50.0)) * lot_kg()) / (b0 + lot_kg())
			cr["cu_kg"] = cu0 + lot_kg()
			cr["pool"] = maxf(0.0, float(cr["pool"]) - lot_kg())
	out.append_array(Arsenic.fumes(a, e, cr, dt, was_t))
	if float(cr["t"]) < float(c["lift_c"]):
		cr.erase("fired")   # cooled right down: the next heat is a new firing
	if float(cr["t"]) >= melt and not bool(cr.get("fired", false)):
		cr["fired"] = true   # each firing up to melting heat wears a furnace lining
		var worn := Furnace.wear_firing(a, e)
		if worn != "":
			out.append(worn)
	if float(cr["t"]) >= melt and not bool(cr.get("tried", false)):
		cr["tried"] = true
		if _cracks(e, cr):
			e.erase("crucible")
			out.append("The crucible cracked in the heat: what it held is lost in the ashes.%s" % (
				"  A soft-fired crucible cracks far more often: fire them hot, on charcoal or seasoned wood." if bool(cr["st"].get("fire_soft", false)) else ""))
			return out
	if molten(cr) and not was_molten:
		var how := "" if tin_share(cr) <= 0.0 else ", " + mix_text(cr)
		if melt_material(cr) == Arsenic.metal():
			how = ", " + Arsenic.mix_text(Arsenic.share(cr))
		out.append("The %s in the crucible is molten (%s%s). Hold a mould and right-click the fire to pour it." % [metal_word(cr), Units.mass(bath_kg(cr)), how])
		if MeltControl.dross_share(cr) > 0.0:
			out.append("Dross from the ore floats on the melt: right-click a stick onto the fire to skim it off before you pour.")
	elif was_molten and not molten(cr):
		out.append("The %s in the crucible has cooled and set." % metal_word(cr))
	return out


## Whether the crucible cracks as it first comes up to melting heat
## (question 632: soft-fired ones crack more often).
static func crack_chance(st: Dictionary) -> float:
	var ck: Dictionary = cfg().get("crack", {})
	if bool(st.get("fire_soft", false)):
		return float(ck.get("soft", 0.0))
	if bool(st.get("fire_hard", false)):
		return float(ck.get("hard", 0.0))
	return float(ck.get("normal", 0.0))


static func _cracks(e: Dictionary, cr: Dictionary) -> bool:
	var p := e["pos"] as Vector3
	var roll := WorldGenerator.hash3(int(p.x * 7.0), int(float(cr.get("set_h", 0.0)) * 60.0), int(p.z * 7.0), 6521)
	return roll < crack_chance(cr["st"])


## Pour the molten copper into the held mould.
static func pour(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var c := cfg()
	var cr := crucible_of(e)
	if cr.is_empty():
		return a._fail(pid, "There's no crucible in this fire to pour from.")
	if not molten(cr):
		if float(cr.get("cu_kg", 0.0)) <= 0.0:
			return a._fail(pid, "There's no copper melted in the crucible yet: copper runs together %s at a time.%s" % [Units.mass(lot_kg()), _contents(cr)])
		return a._fail(pid, "The %s isn't molten: the crucible is %s. Keep the charcoal burning%s." % [metal_word(cr), FireHeat.words(float(cr["t"])), "" if a.count_item(pid, "leather_bellows") > 0 else ", or work it with bellows"])
	var share := tin_share(cr)
	if share > float(alloy().get("max_tin", 1.0)) + 0.0001:
		return a._fail(pid, "There's far too much tin in the crucible (%s): a casting would shatter like glass. Melt more copper into it." % mix_text(cr))
	var inv := a.inventory(pid)
	var heavy := SmithTongs.heavy(cr)
	var tg := pour_tongs(inv, heavy)
	if bool(c.get("pour_tongs", {}).get("needs", false)) and tg == "":
		if heavy and pour_tongs(inv) != "":
			return a._fail(pid, "The large crucible is too heavy for wooden tongs: lift it with metal tongs, copper- or bronze-jawed or a smith's tongs.")   # question 4410
		return a._fail(pid, "You need tongs to lift the hot crucible and pour: wooden tongs will do, though the heat chars them.")
	var ms: Dictionary = Inventory.get_slot(inv, addr)
	var md: Dictionary = GameData.item(str(ms["item"]))["mould"]
	var need := float(md["kg"])
	var only: Array = md.get("metals", [])
	if not only.is_empty() and not only.has(melt_material(cr)):
		return a._fail(pid, str(md.get("refuse", "Only %s will do for that mould." % ", ".join(only))))   # the bronze sickle (Block, question 3468)
	var needs: Dictionary = md.get("needs", {})
	for nid in needs:
		if a.count_item(pid, str(nid)) < int(needs[nid]):
			return a._fail(pid, str(md.get("needs_text", "That mould needs %s before you pour." % ItemDefs.item_name(str(nid)).to_lower())))   # a core and cord for each pour (Block, question 3960)
	if bath_kg(cr) + 0.0001 < need:
		return a._fail(pid, "Not enough %s for that mould: it takes %s and the crucible holds %s. Smelt more into it." % [metal_word(cr), Units.mass(need), Units.mass(bath_kg(cr))])
	var mq := float(ms.get("q", 50.0))
	var q := lerpf(float(cr.get("cu_q", 50.0)), mq, float(c["mould_share"])) * Classes.mult(a, pid, "cast_q")   # a smith's pour (Classes)
	var metal := melt_material(cr)
	q *= tin_q(share)   # bronze is best near one part tin to nine of copper
	var ars := Arsenic.share(cr)
	var over := MeltControl.over_c(cr)
	var heat_mult := MeltControl.heat_q(over)
	var dross_mult := MeltControl.dross_q(cr)
	q *= heat_mult * dross_mult   # pouring heat and dross left on the melt (question 4411)
	var tin_bronze := metal == str(alloy().get("metal", "bronze"))
	if tin_bronze:
		q *= float(alloy().get("q_mult", 1.0))
	elif metal == Arsenic.metal():
		q *= Arsenic.quality_mult(ars)
	var word := metal_word(cr)
	var mix := mix_text(cr)
	if metal == Arsenic.metal():
		mix = Arsenic.mix_text(ars)
	var cast := Quality.make_stack(str(md["casts"]), 1, [{"material": metal, "condition": "cast", "q": clampf(q, 1.0, 100.0)}])
	if tin_bronze:
		cast["tin"] = share   # its tin share, kept to melt it down again (question 3467)
	elif metal == Arsenic.metal():
		cast["arsenic"] = ars
	MeltControl.pour_took(cr, need)
	cr["cu_kg"] = maxf(0.0, float(cr["cu_kg"]) - need * (1.0 - share))
	cr["sn_kg"] = maxf(0.0, float(cr.get("sn_kg", 0.0)) - need * share)
	if float(cr["cu_kg"]) < 0.001:
		cr["cu_kg"] = 0.0
	if float(cr["sn_kg"]) < 0.001 or float(cr["cu_kg"]) <= 0.0:
		cr.erase("sn_kg")   # no copper left for the last of the tin to stay in
	Arsenic.took(cr, need * (1.0 - share), ars)
	for nid in needs:
		Inventory.take_item(inv, str(nid), int(needs[nid]))   # the core breaks out and the cord comes off with the casting
	var clay := _mould_material(ms) == "clay"
	var cracked := clay and WorldGenerator.hash3(id, int(a.clock.hours * 60.0), roundi(float(cr["cu_kg"]) * 1000.0), 6511) < float(c["clay_crack"])
	var res := {"ok": true, "action": "pour", "id": id, "output": cast}
	var msg := "You pour the %s into the mould. It sets into a %s." % [word, ItemDefs.stack_name(cast).to_lower()]
	if share > 0.0 or metal == Arsenic.metal():
		msg += "  The melt is %s." % mix
	if heat_mult < 0.999:
		msg += "  It was poured %s." % MeltControl.heat_text(over)
	if dross_mult < 0.999:
		msg += "  Dross went in with it: skim the melt with a stick first next time."
	if cracked:
		Inventory.remove(inv, addr, 1)
		res["mould_cracked"] = true
		msg += "  The clay mould cracked in the heat."
	elif Durability.wear(ms, 1.0):
		Inventory.remove(inv, addr, 1)
		res["mould_worn"] = true
		msg += "  The mould is worn out."
	if tg != "" and bool(c.get("pour_tongs", {}).get("needs", false)):
		var ts: Dictionary = Inventory.get_slot(inv, tg)
		var tname := ItemDefs.item_name(str(ts["item"])).to_lower()
		if Durability.wear(ts, float(c["pour_tongs"]["wear"].get(str(ts["item"]), 1.0))):
			Inventory.remove(inv, tg, 1)
			res["tongs_burnt"] = true
			msg += "  The %s are charred through." % tname
	_give(a, pid, cast, e["pos"])
	Journal.note(a, pid, "casting")   # the first casting poured (the spawn-to-bronze path page, 2026-12-24)
	if share > 0.0:
		Journal.note(a, pid, "bronze")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	if bath_kg(cr) > 0.0:
		msg += "  %s of %s is left in the crucible." % [Units.mass(bath_kg(cr)), metal_word(cr)]
	a.feedback.emit(pid, msg)
	return res


## The tongs used to lift the crucible to pour: the address of the carried
## tongs that the heat wears least ("" if none; question 657).
static func pour_tongs(inv: Dictionary, heavy := false) -> String:
	var wear: Dictionary = cfg().get("pour_tongs", {}).get("wear", {})
	var best := ""
	var bw := INF
	for pair in Inventory.with_belt(inv):
		var ad := str(pair[0])
		var st: Dictionary = pair[1]
		if not ToolDefs.tool_data(str(st["item"])).has("tongs"):
			continue
		if heavy and not SmithTongs.lifts_heavy(str(st["item"])):
			continue   # the large crucible needs metal tongs (question 4410)
		var w := float(wear.get(str(st["item"]), 1.0))
		if w < bw:
			bw = w
			best = ad
	return best


static func _mould_material(st: Dictionary) -> String:
	for p in st.get("state", {}).get("parts", []):
		return str(p.get("material", ""))
	return ""


## E on a fire with a crucible: lift it out once it has cooled.
static func interact(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var cr := crucible_of(e)
	if cr.is_empty():
		return {}
	if float(cr["t"]) >= float(cfg()["lift_c"]):
		a.feedback.emit(pid, "The crucible is %s.%s  Let the fire die and the crucible cool before you lift it out." % [FireHeat.words(float(cr["t"])), _contents(cr)])
		return {"ok": true, "action": "inspect"}
	var st: Dictionary = (cr["st"] as Dictionary).duplicate(true)
	if float(cr.get("cu_kg", 0.0)) > 0.0:
		st["cu_kg"] = cr["cu_kg"]
		st["cu_q"] = cr.get("cu_q", 50.0)
	if float(cr.get("sn_kg", 0.0)) > 0.0:
		st["sn_kg"] = cr["sn_kg"]   # tin melted into it: bronze set in the crucible
	if float(cr.get("dross_kg", 0.0)) > 0.0:
		st["dross_kg"] = cr["dross_kg"]   # unskimmed ore copper (question 4411)
	if float(cr.get("pool", 0.0)) > 0.0001:
		st["pool"] = cr["pool"]   # partly smelted charge, short of a whole lot
		st["pool_q"] = cr.get("pool_q", 50.0)
	if float(cr.get("as_kg", 0.0)) > 0.0:
		st["as_kg"] = cr["as_kg"]
	var word := metal_word(cr)
	if a.give_stack(pid, st) == 0:
		return a._fail(pid, a._room_for(pid, str(st["item"])))
	for ch in cr["charge"]:
		_give(a, pid, _unmelted(ch), e["pos"])
	e.erase("crucible")
	a.inventory_changed.emit(pid)
	a.entities.changed(id)
	a.feedback.emit(pid, "You lift the crucible out of the ashes.%s" % ("" if not st.has("cu_kg") else "  The %s set inside it melts again the next time it's fired." % word))
	return {"ok": true, "action": "take_crucible"}


## The colour a crucible glows at this heat; FireHeat.words puts the number with it (question 3535).
static func glow(t: float) -> String:
	for g in cfg()["glow"]:
		if t >= float(g["min"]):
			return str(g["text"])
	return "cool"


static func _contents(cr: Dictionary) -> String:
	var parts := PackedStringArray()
	if (cr["charge"] as Array).size() > 0:
		parts.append("%d piece%s loaded" % [(cr["charge"] as Array).size(), "" if (cr["charge"] as Array).size() == 1 else "s"])
	if float(cr.get("cu_kg", 0.0)) > 0.0:
		parts.append("%s of %s, %s" % [Units.mass(bath_kg(cr)), metal_word(cr), "molten" if molten(cr) else "set"])
		if float(cr.get("sn_kg", 0.0)) > 0.0:
			parts.append(mix_text(cr))
		elif melt_material(cr) == Arsenic.metal():
			parts.append(Arsenic.mix_text(Arsenic.share(cr)))
	elif float(cr.get("sn_kg", 0.0)) > 0.0:
		parts.append("%s of tin waiting for copper" % Units.mass(float(cr["sn_kg"])))
	if float(cr.get("pool", 0.0)) > 0.0001:
		parts.append("smelted ore for %d%% of the next %s" % [roundi(100.0 * float(cr["pool"]) / lot_kg()), Units.mass(lot_kg())])
	return "" if parts.is_empty() else "  It holds " + " and ".join(parts) + "."


## A line for the fire's inspect text.
static func describe(e: Dictionary) -> String:
	var cr := crucible_of(e)
	if cr.is_empty():
		return ""
	return "A crucible sits in it, %s.%s%s%s" % [FireHeat.words(float(cr["t"])), _contents(cr), MeltControl.describe(cr), too_cool(e)]


## A burning fire that can't bring its crucible up to melting heat says so
## (the second Stone Age playtest, 2026-12-24: wood with a little charcoal held
## the crucible about 1030 °C, under copper's 1085 °C, with no word why).
## Read without the bellows: a blast lasts only moments, and pumping is part
## of the advice. "" when the fire will get there, or nothing waits to melt.
static func too_cool(e: Dictionary) -> String:
	var cr := crucible_of(e)
	if cr.is_empty() or not str(e.get("stage", "")) in ["kindling", "fuel"] or molten(cr):
		return ""
	var waits := float(cr.get("cu_kg", 0.0)) > 0.0
	for ch in cr.get("charge", []):
		if float(ch.get("cu", 0.0)) > 0.0:
			waits = true
	if not waits:
		return ""
	var need := melt_point(cr)
	if target_c(null, e) >= need:
		return ""
	return "  This fire can't get the crucible hot enough to melt the %s (%s): add charcoal, or pump the bellows." % [metal_word(cr), Units.temp(need, 0)]


static func _give(a: GameAuthority, pid: int, st: Dictionary, pos: Vector3) -> void:
	var n := int(st.get("count", 1))
	var got := a.give_stack(pid, st)
	if got < n:
		var rest := st.duplicate(true)
		rest["count"] = n - got
		a._spawn_item(rest, pos)


# --- right click (RmbTable) ----------------------------------------------


static func rmb_use() -> RmbRow:
	# Crucible, charge, mould or bellows (M9).
	return RmbRow.make("smelting.use",
		func(c: RmbClick) -> bool: return Smelting.wants(c.item, c.e, c.st),
		func(c: RmbClick) -> Dictionary: return Smelting.use(c.a, c.pid, c.id, c.e, c.addr)).at("fire")
