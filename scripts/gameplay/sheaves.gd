class_name Sheaves
extends RefCounted
## Sheaves of reaped grain that dry before threshing (asked for by Block,
## 2026-12-29: "Bind reaped grain into sheaves and stand them to dry before
## threshing"; docs/design/farm-work-by-hand.md). Eight ears are bound into a
## sheaf by hand; stood on the ground it dries in about two dry days, faster in
## wind and warm air, not at all in rain, which sets it back. A dry sheaf is
## lighter and takes a third fewer beats on the threshing floor. Loose ears can
## still be threshed fresh.
##
## An item's "stand_dry" block ({"item", "hours"}) says what it dries to; the
## hours done are kept on the stack in "cure".

const KEY := "cure"      # as for fibre and wood (Curing), so stacks average it when they merge
const RAIN_BACK := 0.5   # share of an hour's drying that an hour of rain undoes
const SPANS := 96         # the most steps a long time away is taken in


static func rule(item: String) -> Dictionary:
	var v = GameData.item(item).get("stand_dry", {})
	return v if v is Dictionary else {}


## `hours` more for the sheaf on the ground `e`. True when it is dry. Taken in
## the order they came, an hour or so at a time: rain on a sheaf that is still
## green undoes nothing, and must not eat into the dry days after it when the
## player was away for all of them.
static func step(a: GameAuthority, e: Dictionary, hours: float) -> bool:
	var r := rule(str(e.get("item", "")))
	if r.is_empty() or hours <= 0.0:
		return false
	var n := clampi(ceili(hours), 1, SPANS)
	var span := hours / n
	var h := float(e.get(KEY, 0.0))
	for i in n:
		var from := a.clock.hours - hours + span * i
		h = maxf(0.0, h + span * Weather.dry_share(a.world, e["pos"], from, from + span)
			- span * RAIN_BACK * minf(1.0, Weather.wet_share(a.world, e["pos"], from, from + span)))
		if h >= float(r["hours"]):
			e["item"] = str(r["item"])
			e.erase(KEY)
			return true
	e[KEY] = h
	return false


## Its line in the item's description, or "".
static func words(st: Dictionary) -> String:
	var r := rule(str(st.get("item", "")))
	if r.is_empty():
		return ""
	var done := float(st.get(KEY, 0.0))
	return "%d%% dry (about %d dry hours left, stood on the ground out of the rain)" % [roundi(100.0 * done / float(r["hours"])), ceili(float(r["hours"]) - done)]


## The seed line a sheaf bound from `went_in` keeps: the mean of the ears that
## went in, rounded down.
static func keep_line(out: Dictionary, went_in: Array) -> void:
	if rule(str(out["item"])).is_empty() or went_in.is_empty():
		return
	var n := 0
	var sum := 0
	for st: Dictionary in went_in:
		n += int(st.get("count", 1))
		sum += Domestication.line_of(st) * int(st.get("count", 1))
	Domestication.set_line(out, floori(float(sum) / maxi(1, n)))
