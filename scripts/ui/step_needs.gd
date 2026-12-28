class_name StepNeeds
extends RefCounted
## What each start step (StartTips) shows and looks for: its pictures, its
## keys, what is still missing in the world (StepGuide outlines it) and when
## the player has moved on (Block, 2026-12-28: "nearby ones get a soft outline
## until the step is done", "each step shows the item's picture and the key to
## press, so there's less to read"; docs/design/progression-hints.md).
## Only reads the facts and the inventory (ProgressHints.facts).

## Wood that is dry enough to light (data/fire.json: green won't, punky poorly).
const DRY := ["deadwood", "seasoned"]
const STICKS_FOR_KIT := 5     # 2 for the drill, 3 to lay on the tinder
const STICKS_FOR_FIRE := 3
const STICKS_FOR_WALLS := 12  # 4 a brush wall, three walls
## Carried things whose count going up means the player is getting somewhere.
const COUNTED := ["stick", "birch_bark", "tinder_bundle", "fire_drill", "bow_drill", "hammerstone",
	"chert_flake", "stone_hand_axe", "stone_knife", "pole", "stake", "boughs", "withies",
	"pole_upright", "brush_wall", "hurdle_door", "raw_timber", "billet",
	"wooden_spade", "sod_block", "dirt_block"]


## What is carried, as the steps count it: {"hard": cobbles a hammerstone can
## be struck from, "knap": other stones that knap, "dry": dry sticks, and each
## of COUNTED by id}.
static func counts(f: Dictionary, inv: Dictionary) -> Dictionary:
	var have: Dictionary = f.get("have", {})
	var out := {"hard": 0, "knap": 0, "dry": 0}
	for id: String in COUNTED:
		out[id] = int(have.get(id, 0))
	if not inv.has("hotbar"):
		return out
	for st: Dictionary in ProgressHints.carried_stacks(inv):
		var n := int(st.get("count", 1))
		match str(st["item"]):
			"chert_nodule":
				var key := stone_kind(st)
				if key != "":
					out[key] = int(out[key]) + n
			"stick":
				if is_dry(st):
					out["dry"] = int(out["dry"]) + n
	return out


## "hard" for a cobble that shapes a hammerstone, "knap" for another stone
## that knaps, "" for one that does neither (as StartTips.has_stones counts).
static func stone_kind(st: Dictionary) -> String:
	var m := ItemDefs.stone_of(st)
	if (GameData.recipe("strike_hammerstone").get("stones", []) as Array).has(m):
		return "hard"
	return "knap" if m == "" or (GameData.recipe("hand_axe").get("stones", []) as Array).has(m) else ""


static func is_dry(st: Dictionary) -> bool:
	var parts: Array = (st.get("state", {}) as Dictionary).get("parts", [])
	return not parts.is_empty() and DRY.has(str((parts[0] as Dictionary).get("condition", "")))


static func _pic(item: String, label: String, have := -1, need := 0, stone := "") -> Dictionary:
	return {"item": item, "stone": stone, "label": label, "have": have, "need": need}


## {"title", "pics", "keys": [[key, what it does]]} for the step `id`, or {}.
## A picture with "need" shows how many of it are carried; {"then": true}
## stands between what goes in and what comes out, {"or": true} between two
## ways of doing it.
static func card(id: String, f: Dictionary, inv: Dictionary) -> Dictionary:
	var c := counts(f, inv)
	var then := {"then": true}
	match id:
		"stones":
			return {"title": "Find 3 hard stones",
				"pics": [_pic("chert_nodule", "Hard cobble", c["hard"], 1, "granite"), _pic("chert_nodule", "Chert stone", c["knap"], 2, "chert")],
				"keys": [["RMB", "pick it up"]]}
		"hammerstone":
			return {"title": "Make a hammerstone",
				"pics": [_pic("chert_nodule", "Cobble", -1, 0, "granite"), then, _pic("hammerstone", "Hammerstone")],
				"keys": [["Hold LMB", "strike rock with the cobble"]]}
		"knap":
			return {"title": "Knap an axe and a knife",
				"pics": [_pic("chert_nodule", "Chert stone", -1, 0, "chert"), then, _pic("stone_hand_axe", "Hand axe"), _pic("chert_flake", "Flakes")],
				"keys": [["RMB", "lay a chert stone on rock"], ["E", "choose what to make"], ["Hold LMB", "knap it"]]}
		"fire_kit":
			return {"title": "Make a fire kit",
				"pics": [_pic("stick", "Dry sticks", c["dry"], STICKS_FOR_KIT), _pic("birch_bark", "Birch bark"), then,
					_pic("tinder_bundle", "Tinder", c["tinder_bundle"], 1), _pic("fire_drill", "Drill", c["fire_drill"] + c["bow_drill"], 1)],
				"keys": [["RMB", "pick up sticks"], ["LMB", "peel a birch with a flake"], ["E", "shred the bark, or carve a drill"]]}
		"fire":
			return {"title": "Light it and sleep",
				"pics": [_pic("tinder_bundle", "Tinder", c["tinder_bundle"], 1), _pic("stick", "Dry sticks", c["dry"], STICKS_FOR_FIRE), _pic("fire_drill", "Drill")],
				"keys": [["RMB", "set the tinder down and add sticks"], ["Hold LMB", "light it with the drill"], ["Z", "sleep beside it"]]}
		"shelter":   # earth walls first, or three brush walls (Block, question 105101)
			return {"title": "Build a shelter before night 3",
				"pics": [_pic("wooden_spade", "Spade"), _pic("sod_block", "Sod or dirt"), {"or": true},
					_pic("brush_wall", "3 walls"), _pic("boughs", "Bough roof")],
				"keys": [["Hold LMB", "cut sod or dirt with the spade"], ["RMB", "place walls, then a roof"], ["G", "how to build it"]]}
	return {}


## What the step still needs from the world, for the outlines and the stuck
## line, the most wanted first: "hard_cobble", "knap_stone", "rock" (solid
## rock to work on), "dry_stick", "birch", "dead_log", "shelter_stuff".
static func wants(id: String, f: Dictionary, inv: Dictionary) -> Array:
	var c := counts(f, inv)
	var out: Array = []
	match id:
		"stones":
			if c["hard"] < 1:
				out.append("hard_cobble")
			if c["knap"] < 2:
				out.append("knap_stone")
		"hammerstone":
			out.append("rock" if c["hard"] >= 1 else "hard_cobble")
		"knap":
			out.append("rock" if c["knap"] >= 1 else "knap_stone")
		"fire_kit":
			var drill: int = c["fire_drill"] + c["bow_drill"]
			if c["dry"] < (STICKS_FOR_FIRE if drill > 0 else STICKS_FOR_KIT):
				out.append("dry_stick")
			if c["tinder_bundle"] == 0 and c["birch_bark"] == 0:
				out.append("birch")
		"fire":
			if bool(f.get("fire", false)):
				out.append("dead_log")
			else:
				if c["dry"] < STICKS_FOR_FIRE:
					out.append("dry_stick")
				if c["tinder_bundle"] == 0 and c["birch_bark"] == 0:
					out.append("birch")
		"shelter":
			out.append("shelter_stuff")
			if c["stick"] < STICKS_FOR_WALLS and c["brush_wall"] < 3 and c["sod_block"] + c["dirt_block"] == 0:
				out.append("stick")
	return out


## True when entity `e` is one of what `want` asks for ("rock" is ground, not
## an entity).
static func matches(want: String, e: Dictionary) -> bool:
	var type := str(e.get("type", ""))
	match want:
		"hard_cobble":
			return type == "item" and str(e.get("item", "")) == "chert_nodule" and stone_kind(e) == "hard"
		"knap_stone":
			return type == "item" and str(e.get("item", "")) == "chert_nodule" and stone_kind(e) == "knap"
		"dry_stick":
			return type == "item" and str(e.get("item", "")) == "stick" and is_dry(e)
		"stick":
			return type == "item" and str(e.get("item", "")) == "stick"
		"shelter_stuff":
			return type == "item" and str(e.get("item", "")) in ["pole", "stake", "boughs", "brush_wall", "sod_block", "dirt_block"]
		"birch":
			return type == "tree" and str(e.get("species", "")) == "birch"
		"dead_log":
			return type == "log" and str(e.get("condition", "")) == "deadwood"
	return false


## The entity type `want` is found among ("" for rock).
static func type_of(want: String) -> String:
	match want:
		"rock":
			return ""
		"birch":
			return "tree"
		"dead_log":
			return "log"
	return "item"
