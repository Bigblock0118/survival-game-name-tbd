class_name FishFrames
extends RefCounted
## Fish drying frames, split fish and stockfish (asked for by Kyle,
## 2026-12-24; docs/design/fish-frames-and-seines.md). A fish frame is a
## big drying rack: the same "rack" entity (DryingRacks) whose rack item is
## one of data/fire.json fish_frames, holding many more fish and only fish.
##
## Gutted fish keep their species (the stack's "fish" key, set by Butchery),
## so a frame shows what hangs on it; raw fish of different species stay
## apart in the pack, and the key is dropped once a fish is dried or smoked
## and taken off. A raw fish held in the off hand is split open with a blade
## right-clicked at nothing (the "split" key): split fish dry faster.
## On a frame, fish that dry mostly in cold air just above freezing (late
## winter and early spring) become stockfish, which keeps about a year.
## Numbers in data/fire.json "fish_frame".

const KEY := "fish"
const SPLIT := "split"


static func cfg() -> Dictionary:
	return GameData.fire_cfg().get("fish_frame", {})


static func frames() -> Dictionary:
	return GameData.fire_cfg().get("fish_frames", {})


static func is_frame_item(item_id: String) -> bool:
	return frames().has(item_id)


## True when rack entity e is a fish frame.
static func is_frame(e: Dictionary) -> bool:
	return is_frame_item(str((e.get("rack", {}) as Dictionary).get("item", "")))


static func frame_def(e: Dictionary) -> Dictionary:
	return frames().get(str((e.get("rack", {}) as Dictionary).get("item", "")), {})


static func bars(e: Dictionary) -> int:
	return int(frame_def(e).get("bars", 2))


static func max_pieces(e: Dictionary) -> int:
	return int(frame_def(e).get("max", 40))


## Only fish hang on a frame (raw, or already dried or smoked).
static func hangs(item_id: String) -> bool:
	return (cfg().get("hangs", []) as Array).has(item_id)


# --- the fish's species ------------------------------------------------------

## Butchery: a gutted fish keeps its species.
static func mark_species(st: Dictionary, species: String) -> void:
	if (cfg().get("keeps_species", []) as Array).has(str(st.get("item", ""))) and species != "":
		st[KEY] = species


static func species_of(st: Variant) -> String:
	return str((st as Dictionary).get(KEY, "")) if st is Dictionary else ""


static func is_split(st: Variant) -> bool:
	return st is Dictionary and bool((st as Dictionary).get(SPLIT, false))


## Two stacks can join: same species and both split or both whole.
static func same(a: Dictionary, b: Dictionary) -> bool:
	return species_of(a) == species_of(b) and is_split(a) == is_split(b)


## " (brown trout, split)" after the item's name.
static func tag(st: Variant) -> String:
	var bits := PackedStringArray()
	var sp := species_of(st)
	if sp != "":
		bits.append(Animals.name_of({"species": sp}).to_lower())
	if is_split(st):
		bits.append("split")
	return "" if bits.is_empty() else " (%s)" % ", ".join(bits)


## A fish taken off a rack: dried or smoked, it stacks with any other.
static func taken_off(st: Dictionary) -> void:
	if not (cfg().get("keeps_species", []) as Array).has(str(st.get("item", ""))):
		st.erase(KEY)
		st.erase(SPLIT)
	st.erase("cold_h")
	st.erase("warm_h")


# --- splitting ---------------------------------------------------------------

static func splittable(st: Variant) -> bool:
	return st is Dictionary and (cfg().get("splits", []) as Array).has(str(st.get("item", ""))) and not is_split(st)


## A blade right-clicked at nothing with a whole raw fish in the off hand.
static func wants(a: GameAuthority, pid: int, st: Variant, target: Dictionary) -> bool:
	if not (st is Dictionary) or not Butchery.can_butcher(str(st.get("item", ""))):
		return false
	if not str(target.get("kind", "")) in ["", "none"]:
		return false
	return splittable(Inventory.get_slot(a.inventory(pid), "offhand:0"))


static func use(a: GameAuthority, pid: int, addr: String, _target: Dictionary) -> Dictionary:
	var inv := a.inventory(pid)
	var held = Inventory.get_slot(inv, addr)
	var fish = Inventory.get_slot(inv, "offhand:0")
	if held == null or not Butchery.can_butcher(str(held["item"])) or not splittable(fish):
		return a._fail(pid, "Hold a whole raw fish in your off hand and a blade in your hand to split it.")
	if not a._rate_ok(pid, float(cfg().get("split_seconds", 2.0))):
		return {"ok": false, "reason": "rate"}
	var one := Inventory.remove(inv, "offhand:0", 1)
	one[SPLIT] = true
	var res := {"ok": true, "action": "split_fish", "item": one["item"]}
	if a.give_stack(pid, one) < 1:
		a._spawn_item(one, a.players[pid]["pos"])
	a._wear_held(pid, str(held["item"]), -1, res)
	a.inventory_changed.emit(pid)
	var sp := species_of(one)
	a.feedback.emit(pid, "You split the %s open along the back and take out the backbone: split fish dry faster on a rack or frame." % (Animals.name_of({"species": sp}).to_lower() if sp != "" else "fish"))
	return res


# --- drying on a frame ---------------------------------------------------------

## Hours a portion needs to dry: split fish need less.
static func dry_mult(st: Dictionary) -> float:
	return float(cfg().get("split_dry_mult", 0.6)) if is_split(st) else 1.0


## Stockfish weather: air just above freezing (and dry, which the rack's own
## rain check sees to).
static func stockfish_air(air_c: float) -> bool:
	var s: Dictionary = cfg().get("stockfish", {})
	return air_c >= float(s.get("min_c", -3.0)) and air_c <= float(s.get("max_c", 6.0))


## How fast fish on a frame dry in stockfish weather: slow in cold air, the
## wind helps (strength 0 to 1).
static func cold_dry_mult(wind_strength: float) -> float:
	var s: Dictionary = cfg().get("stockfish", {})
	return float(s.get("cold_dry_mult", 0.55)) * (1.0 + float(s.get("wind_mult", 0.6)) * clampf(wind_strength, 0.0, 1.0))


## Count dt hours of drying on a frame, cold (stockfish weather) or not.
static func note_drying(st: Dictionary, dt: float, cold: bool) -> void:
	var k := "cold_h" if cold else "warm_h"
	st[k] = float(st.get(k, 0.0)) + dt


## What a fish that finished drying on a frame becomes: stockfish when most
## of its drying was in the cold, else its usual dried item ("").
static func stockfish_item(st: Dictionary) -> String:
	var s: Dictionary = cfg().get("stockfish", {})
	if not (s.get("from", []) as Array).has(str(st.get("item", ""))):
		return ""
	var cold := float(st.get("cold_h", 0.0))
	var all := cold + float(st.get("warm_h", 0.0))
	if all <= 0.0 or cold / all < float(s.get("share", 0.6)):
		return ""
	return str(s.get("item", "stockfish"))


## The look of a hung fish on a frame: its cure ("", "dried", "stockfish",
## "smoked") from its item.
static func cure_of(item_id: String) -> String:
	if item_id == str((cfg().get("stockfish", {}) as Dictionary).get("item", "stockfish")):
		return "stockfish"
	if item_id.contains("smoked"):
		return "smoked"
	if item_id.contains("dried"):
		return "dried"
	return ""


# --- right click (RmbTable) ----------------------------------------------


static func rmb_split() -> RmbRow:
	# A raw fish in the off hand split open with a blade (Kyle, 2026-12-24).
	return RmbRow.make("fish.split",
		func(c: RmbClick) -> bool: return FishFrames.wants(c.a, c.pid, c.st, c.target),
		func(c: RmbClick) -> Dictionary: return FishFrames.use(c.a, c.pid, c.addr, c.target)).sent()
