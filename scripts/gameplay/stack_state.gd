class_name StackState
extends RefCounted
## What may be joined into one stack or pile when the things carry more than
## their item, quality and materials (Block, 2026-12-28, from the code review;
## docs/design/stack-state.md). Inventory.same_kind and merging go through it.
##
## Every key on a stack falls in one of four groups:
##   HOLDS     what only that one thing holds or has used up: contents,
##             liquid, metal, burnt hours, map marks, the half-made piece it
##             is. Never joined.
##   PROGRESS  how far something slow has got (drying, tanning, spoiling).
##             Joined by averaging, each side weighted by its count; a stack
##             without the key counts as 0. A thing with a stack limit of 1
##             is not joined while it has any but the CLOCKS.
##   RULED     compared by a rule of its own in Inventory.same_kind.
##   the rest  flags and numbers that must be the same on both ("plies",
##             "limed", "fire_soft"). A key that isn't there is the same as
##             false, 0, "" or empty.
## A new key needs no line here to be safe: it is in "the rest", and two
## stacks that differ in it stay apart.

const HOLDS := ["contents", "hangs", "dur", "prepared", "water_l", "cu_kg", "sn_kg", "as_kg", "dross_kg", "pool",
	"pan", "map", "burn_h", "lit", "bowl", "piece", "smith"]
const PROGRESS := ["cure", "spoil", "dry", "stress", "soak", "wet", "smoke", "brine_h", "pickle_h", "tan_h",
	"lime_h", "lime_paste_h", "harden_h"]
## Progress every raw or perishable thing always has: raw timber seasoning
## or food ageing on the ground still makes one pile.
const CLOCKS := ["cure", "spoil"]
const RULED := ["item", "count", "q", "state", "mix", "tint", "dye", "dye_how", "pickled", "meal", "parts", "salted", "fish", "split",
	"hammered", "tin", "arsenic", "oak_tanned", "line", "bloom", "smoke_q"]
## Keys that place a thing in the world rather than describe it.
const PLACE := ["type", "pos", "id", "spot", "yaw"]


## Is `v` as good as no value at all?
static func blank(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL:
			return true
		TYPE_BOOL:
			return not v
		TYPE_INT, TYPE_FLOAT:
			return absf(float(v)) < 0.000001
		TYPE_STRING, TYPE_STRING_NAME:
			return str(v) == ""
		TYPE_ARRAY:
			for x in v:
				if x != null:
					return false   # a basket's empty slots are nulls
			return true
		TYPE_DICTIONARY:
			return (v as Dictionary).is_empty()
	return false


## Does this one thing hold or remember something of its own (HOLDS)?
static func holds_own(st: Dictionary) -> bool:
	for k in HOLDS:
		if not blank(st.get(k)):
			return true
	return false


## Goods, liquid or metal inside it: what giving it away would give too.
static func filled(st: Dictionary) -> bool:
	for k in ["contents", "hangs", "water_l", "cu_kg", "sn_kg", "as_kg", "pool", "pan"]:
		if not blank(st.get(k)):
			return true
	return false


## Can these two join, as far as their state goes? Inventory.same_kind has
## already compared the item, and compares the RULED keys itself.
static func same(a: Dictionary, b: Dictionary) -> bool:
	if holds_own(a) or holds_own(b):
		return false
	var single := Inventory.stack_limit(str(a["item"])) <= 1
	return _covers(a, b, single) and _covers(b, a, single)


## Every key of `a` allows joining with `b`.
static func _covers(a: Dictionary, b: Dictionary, single: bool) -> bool:
	for k in a:
		if k in RULED or k in PLACE:
			continue
		if k in PROGRESS:
			if single and not k in CLOCKS and not blank(a[k]):
				return false
			continue
		if not _equal(a[k], b.get(k)):
			return false
	return true


static func _equal(x: Variant, y: Variant) -> bool:
	if blank(x) or blank(y):
		return blank(x) and blank(y)
	if typeof(x) in [TYPE_INT, TYPE_FLOAT] and typeof(y) in [TYPE_INT, TYPE_FLOAT]:
		return absf(float(x) - float(y)) < 0.000001
	return typeof(x) == typeof(y) and x == y


## Average the PROGRESS keys of `n` units of `src` into `dst`, which has
## `have` units before they join.
static func average(dst: Dictionary, src: Dictionary, have: int, n: int) -> void:
	var total := float(have + n)
	if total <= 0.0:
		return
	# Smoke quality is a mean over the hours smoked, so it is weighted by them.
	var hours_d := float(dst.get("smoke", 0.0)) * have
	var hours_s := float(src.get("smoke", 0.0)) * n
	if hours_d + hours_s > 0.0:
		dst["smoke_q"] = (float(dst.get("smoke_q", 0.0)) * hours_d + float(src.get("smoke_q", 0.0)) * hours_s) / (hours_d + hours_s)
	for k in PROGRESS:
		if dst.has(k) or src.has(k):
			dst[k] = (float(dst.get(k, 0.0)) * have + float(src.get(k, 0.0)) * n) / total
