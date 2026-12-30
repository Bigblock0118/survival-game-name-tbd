class_name Embers
extends RefCounted
## Carrying embers (Milestone 4, from the wild plants Block decided on): horse-
## hoof fungus grows on birches, mostly dead fallen ones. E knocks it off;
## the soft inner layer, cut out and pounded, is amadou. Right-click amadou
## onto a burning or glowing fire and it catches a smouldering ember, which
## keeps for a few game hours in the pack. Right-click the smouldering amadou
## onto laid tinder and it lights without a drill. Expired embers go out
## (lazily when used, and on the curing pass). Called through the authority.
## Numbers in data/items.json (horse_hoof_fungus "fungus", amadou "ember").

const SALT := 91


static func fungus_cfg() -> Dictionary:
	return GameData.item("horse_hoof_fungus").get("fungus", {})


static func ember_cfg() -> Dictionary:
	return GameData.item("amadou").get("ember", {})


static func is_amadou(item_id: String) -> bool:
	return item_id == "amadou"


static func is_ember(item_id: String) -> bool:
	return item_id == "smouldering_amadou"


# --- fungus on birches -----------------------------------------------------------

static func hosts(e: Dictionary) -> bool:
	return e.get("type", "") in ["tree", "log"] and e.get("species", "") == fungus_cfg().get("species", "")


## Fungus brackets on this birch now. Untouched birches get a stable count
## from their entity id: dead fallen logs carry them often, standing trees
## rarely. Knocked-off brackets don't grow back (they take years).
static func fungus_left(e: Dictionary) -> int:
	if not hosts(e):
		return 0
	if e.has("fungus"):
		return int(e["fungus"])
	var c := fungus_cfg()
	var chance := float(c["chance_log"]) if e["type"] == "log" and e.get("condition", "") in ["deadwood", "punky"] else float(c["chance_tree"])
	var h := WorldGenerator.hash3(int(e.get("id", 0)), SALT, 0, 0)
	if h >= chance:
		return 0
	return 1 + int(h / chance * float(c["per_host"])) % int(c["per_host"])


## E on a birch with fungus: knock off one bracket by hand.
static func gather(a: GameAuthority, pid: int, id: int, e: Dictionary) -> Dictionary:
	var n := fungus_left(e)
	if n <= 0:
		return a._fail(pid, "")
	var why := a._room_for(pid, "horse_hoof_fungus")
	if why != "":
		return a._fail(pid, why)
	a.give_stack(pid, Quality.make_stack("horse_hoof_fungus"))
	e["fungus"] = n - 1
	a.entities.changed(id)
	a.feedback.emit(pid, "You knock a hoof fungus off the birch (%d left on it). Cut out its soft inner layer with a flake to make fungus tinder." % (n - 1))
	return {"ok": true, "action": "gather_fungus", "left": n - 1}


# --- catching and carrying an ember ------------------------------------------------

static func hours_left(a: GameAuthority, st: Dictionary) -> float:
	return float(st.get("ember_until", 0.0)) - a.clock.hours


## Right-click amadou onto a fire: if it's burning or glowing, one piece
## catches a smouldering ember.
static func catch_ember(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not is_amadou(st["item"]):
		return a._fail(pid, "")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if not str(e["stage"]) in ["tinder", "kindling", "fuel", "embers"]:
		return a._fail(pid, "Fungus tinder catches an ember from a burning or glowing fire. This one isn't lit.")
	var why := a._room_for(pid, "smouldering_amadou")
	if why != "" and int(st["count"]) > 1:
		return a._fail(pid, why)
	var hours := float(ember_cfg()["hours"])
	var ember := Quality.make_stack("smouldering_amadou")
	ember["ember_until"] = a.clock.hours + hours
	Inventory.remove(inv, addr, 1)
	a.give_stack(pid, ember)
	a.inventory_changed.emit(pid)
	a.feedback.emit(pid, "The fungus tinder takes an ember and smoulders. It keeps for about %s: right-click it onto laid tinder to light a fire without drilling." % Fires.game_time(hours))
	return {"ok": true, "action": "catch_ember", "id": id, "position": e["pos"]}


## Right-click smouldering amadou onto a fire with tinder laid: it lights.
static func light(a: GameAuthority, pid: int, id: int, e: Dictionary, addr: String) -> Dictionary:
	var inv := a.inventory(pid)
	var st = Inventory.get_slot(inv, addr)
	if st == null or not is_ember(st["item"]):
		return a._fail(pid, "")
	if not a._in_reach(pid, e["pos"]):
		return a._fail(pid, "Too far away.")
	if hours_left(a, st) <= 0.0:
		Inventory.remove(inv, addr, 1)
		a.inventory_changed.emit(pid)
		return a._fail(pid, "The fungus tinder has burned out.")
	var why := refuse_kindle(e, "Fungus tinder keeps its ember for laid tinder.")
	if why != "":
		return a._fail(pid, why)
	Inventory.remove(inv, addr, 1)
	a.inventory_changed.emit(pid)
	var ev := kindle(a, id, e)
	a.feedback.emit(pid, "You press the smouldering fungus tinder into the tinder and blow it into flame.%s" % (
		"  The kindling catches." if ev.has("kindling") else "  Put dry kindling (sticks) on it quickly, before the tinder burns out."))
	return {"ok": true, "action": "ember_light", "id": id, "position": e["pos"], "lit": true}


## Why laid tinder can't be lit by an ember or a flame (amadou, a lit torch
## or lamp: Lights), or "".
static func refuse_kindle(e: Dictionary, burning_text: String) -> String:
	match str(e["stage"]):
		"tinder", "kindling", "fuel":
			return "It's already burning. " + burning_text
		"embers":
			return "It's still glowing: put dry kindling or fuel on it to bring it back."
	if (e.get("tinder", {}) as Dictionary).is_empty():
		return "Put a tinder bundle on it first (right-click with tinder), then the flame."
	if Fires.choked(e):
		return "The pit is choked with ash: clear it with a wooden spade first."
	return ""


## Light the laid tinder (checked by refuse_kindle). Returns Fires._catch's events.
static func kindle(a: GameAuthority, id: int, e: Dictionary) -> Dictionary:
	e["drill"] = 0
	e["tinder"] = {}
	Fires._set_stage(e, "tinder")
	var ev := Fires._catch(e)
	a.entities.changed(id)
	return ev


## Smouldering amadou anywhere but a fire.
static func not_here(a: GameAuthority, pid: int, addr: String) -> Dictionary:
	var st = Inventory.get_slot(a.inventory(pid), addr)
	if st != null and hours_left(a, st) > 0.0:
		return a._fail(pid, "The fungus tinder smoulders (about %s left). Right-click it onto laid tinder to light it." % Fires.game_time(hours_left(a, st)))
	return a._fail(pid, "The fungus tinder has burned out.")


## An ember item lying on the ground that has run out (Gathering.cure_all
## removes it in its one pass over the entities).
static func burned_out(a: GameAuthority, e: Dictionary) -> bool:
	return is_ember(e.get("item", "")) and hours_left(a, e) <= 0.0


## Curing pass: carried embers that have run out go out.
static func burn_out_carried(a: GameAuthority) -> void:
	for pid in a.players:
		var inv := a.inventory(pid)
		var gone := false
		for pair in Inventory.stacks(inv):
			var st: Dictionary = pair[1]
			if is_ember(st["item"]) and hours_left(a, st) <= 0.0:
				Inventory.remove(inv, pair[0], int(st["count"]))
				gone = true
		if gone:
			a.inventory_changed.emit(pid)
			a.feedback.emit(pid, "Your smouldering fungus tinder has burned out.")


# --- right click (RmbTable) ----------------------------------------------


static func rmb_catch() -> RmbRow:
	return RmbRow.make("ember.catch",
		func(c: RmbClick) -> bool: return Embers.is_amadou(c.item),
		func(c: RmbClick) -> Dictionary: return Embers.catch_ember(c.a, c.pid, c.id, c.e, c.addr)).at("fire")


static func rmb_light() -> RmbRow:
	return RmbRow.make("ember.light",
		func(c: RmbClick) -> bool: return Embers.is_ember(c.item),
		func(c: RmbClick) -> Dictionary: return Embers.light(c.a, c.pid, c.id, c.e, c.addr)).at("fire")


static func rmb_not_here() -> RmbRow:
	return RmbRow.make("ember.not_here",
		func(c: RmbClick) -> bool: return Embers.is_ember(c.item),
		func(c: RmbClick) -> Dictionary: return Embers.not_here(c.a, c.pid, c.addr)).sent()
