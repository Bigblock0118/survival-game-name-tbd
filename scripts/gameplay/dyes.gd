class_name Dyes
extends RefCounted
## Berry stains and dyes on cloth (asked for by Block, 2026-12-21: question
## 1496 "straining stains the cloth red or purple, which later counts as a
## dyed cloth", questions 1463 and 1497 "berry juice as a pigment for cloth
## dye"). Static helpers, called through the authority.
##
## A dyed stack carries `dye` (a colour name from data/survival.json "dyes")
## and `dye_how` ("stained" by straining mash through it, "dyed" by dipping
## it in juice). Only items with "dyeable": true take one: woven cloth and
## the cloth garments, bags and blankets. Stacks with different dyes stay
## apart (Inventory.same_kind). The look (icon, ground model, held and worn
## model) comes from a look key "<item>~dye:<colour>:<how>" that
## StoneLooks resolves like a stone's, tinting cloth that is light and keeping
## each cell's shade (`recolour`, `icon`).
## A liquid in hydration "liquids" with "dye": "<colour>" dyes (berry juice
## red, elderberry juice purple).

const SPEC := "dye:"


static func cfg() -> Dictionary:
	return Survival.cfg("dyes")


static func dyeable(item_id: String) -> bool:
	return bool(GameData.item(item_id).get("dyeable", false))


## The colour a stack is dyed ("" for none).
static func of(st: Dictionary) -> String:
	return str(st.get("dye", ""))


## Colour of a dye by name (a first-draft red when the name is unknown).
static func colour(name: String) -> Color:
	var c: Array = (cfg().get("colours", {}) as Dictionary).get(name, [0.6, 0.15, 0.2])
	return Color(float(c[0]), float(c[1]), float(c[2]))


## The dye a liquid kind gives ("" for none).
static func of_liquid(kind: String) -> String:
	return str((Liquids.defs().get(kind, {}) as Dictionary).get("dye", ""))


## " [stained purple]" or " [dyed red]" for a dyed stack, "" otherwise.
static func tag(st: Dictionary) -> String:
	if not st.has("dye"):
		return ""
	return " [%s %s]" % [str(st.get("dye_how", "dyed")), str(st["dye"]).replace("_", " ")]


## True when two stacks have the same dye (and how it got there).
static func same(a: Dictionary, b: Dictionary) -> bool:
	return str(a.get("dye", "")) == str(b.get("dye", "")) and str(a.get("dye_how", "")) == str(b.get("dye_how", ""))


## The look key of a dyed stack of `item_id`: "<item>~dye:<colour>:<how>".
static func look_key(item_id: String, st: Dictionary) -> String:
	return "%s%s%s%s:%s" % [item_id, StoneLooks.SEP, SPEC, of(st), str(st.get("dye_how", "dyed"))]


static func is_spec(part: String) -> bool:
	return part.begins_with(SPEC)


## How far a dye takes the cloth's own colour: a stain is paler than a dip.
static func strength(how: String) -> float:
	return float((cfg().get("strength", {}) as Dictionary).get(how, 0.5))


static func _lum(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


## Colour `c` as dyed by `spec` ("dye:<colour>:<how>"): the dye at the colour's
## own lightness, mixed in by strength.
static func recolour(c: Color, spec: String) -> Color:
	var p := spec.split(":")
	if p.size() < 2:
		return c
	var target := colour(p[1])
	var s := strength(p[2] if p.size() > 2 else "dyed")
	var k := clampf(_lum(c) / 0.74, 0.3, 1.25)
	var dyed := Color(minf(1.0, target.r * k), minf(1.0, target.g * k), minf(1.0, target.b * k), c.a)
	return c.lerp(dyed, s)


## Icon `base` dyed by the look key's spec.
static func icon(key: String, base: Texture2D) -> Texture2D:
	if base == null:
		return null
	var spec := StoneLooks.split(key)[1]
	var img := base.get_image()
	if img == null:
		return base
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a >= 0.05:
				img.set_pixel(x, y, recolour(p, spec))
	return ImageTexture.create_from_image(img)


## The look of a worn cloth garment ([layer, colour, tint], PlayerModel) dyed.
static func dye_look(look: Array, spec: String) -> Array:
	return [look[0], recolour(look[1], spec), recolour(look[2], spec)]


# --- staining by straining --------------------------------------------------------

## Mash strained through a cloth stains one of the player's cloths with the
## juice's colour (question 1496). Returns the colour, or "" when nothing was
## newly stained (no cloth carried, one already that colour, or no dye in the juice).
static func stain_cloth(a: GameAuthority, pid: int, liquid_kind: String, strainer_item: String) -> String:
	var dye := of_liquid(liquid_kind)
	if dye == "" or not dyeable(strainer_item):
		return ""
	var inv := a.inventory(pid)
	var pick := ""
	var plain := ""
	for pair in Inventory.stacks(inv):
		var st: Dictionary = pair[1]
		if str(st["item"]) != strainer_item:
			continue
		if of(st) == dye:
			return ""   # already that colour
		if of(st) == "" and plain == "":
			plain = str(pair[0])
		elif pick == "":
			pick = str(pair[0])
	var addr := plain if plain != "" else pick
	if addr == "":
		return ""
	_dye_one(a, pid, addr, dye, "stained")
	return dye


## One piece of the stack at `addr` takes the dye; it merges into a stack that
## has the same dye, or stands alone.
static func _dye_one(a: GameAuthority, pid: int, addr: String, dye: String, how: String) -> void:
	var inv := a.inventory(pid)
	var piece := Inventory.remove(inv, addr, 1)
	if piece.is_empty():
		return
	piece["dye"] = dye
	piece["dye_how"] = how
	if a.give_stack(pid, piece) <= 0:
		a._spawn_item(piece, a.players[pid]["pos"])
	a.inventory_changed.emit(pid)


# --- dipping in juice -------------------------------------------------------------

## Would right-clicking `item` onto entity `v` dip it?
static func wants(item: String, v: Dictionary) -> bool:
	if not dyeable(item) or v.get("type", "") != "vessel":
		return false
	var vs: Dictionary = v.get("stack", {})
	return WaterContainers.holds_water(str(vs.get("item", ""))) and of_liquid(Liquids.kind(vs)) != ""


## Why `st` can't be dipped in vessel `v` ("" when it can).
static func refuse(st: Dictionary, v: Dictionary) -> String:
	var vs: Dictionary = v["stack"]
	var what := ItemDefs.item_name(str(vs["item"])).to_lower()
	var dye := of_liquid(Liquids.kind(vs))
	if JarLids.has_lid(vs):
		return JarLids.refuse(vs)
	if of(st) == dye and str(st.get("dye_how", "")) == "dyed":
		return "The %s is already dyed %s." % [ItemDefs.item_name(str(st["item"])).to_lower(), dye.replace("_", " ")]
	if Liquids.amount(vs) < float(cfg().get("dip_l", 0.05)) - 0.0001:
		return "There isn't enough %s in the %s to dye anything." % [Liquids.name_of(vs), what]
	return ""


## Dip one piece of the held stack in the vessel's juice: it comes out dyed.
static func dip(a: GameAuthority, pid: int, id: int, v: Dictionary, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st == null:
		return a._fail(pid, "Nothing selected.")
	if not a._in_reach(pid, v["pos"]):
		return a._fail(pid, "Too far away.")
	var why := refuse(st, v)
	if why != "":
		return a._fail(pid, why)
	var vs: Dictionary = v["stack"]
	var dye := of_liquid(Liquids.kind(vs))
	var item := str(st["item"])
	var litres := float(cfg().get("dip_l", 0.05))
	var left := Liquids.amount(vs) - litres
	if left <= 0.0001:
		Liquids.empty(vs)
	else:
		vs["water_l"] = left
	_dye_one(a, pid, addr, dye, "dyed")
	a.entities.changed(id)
	a.feedback.emit(pid, "You soak the %s in the %s: it comes out dyed %s." % [
		ItemDefs.item_name(item).to_lower(), Liquids.name_of(vs), dye.replace("_", " ")])
	return {"ok": true, "action": "dye", "id": id, "dye": dye, "position": v["pos"]}


# --- right click (RmbTable) ----------------------------------------------


static func rmb_dip() -> RmbRow:
	# Cloth dipped in berry juice (Q1497).
	return RmbRow.make("dye.dip",
		func(c: RmbClick) -> bool: return Dyes.wants(c.item, c.e),
		func(c: RmbClick) -> Dictionary: return Dyes.dip(c.a, c.pid, c.id, c.e, c.addr)).at("vessel")
