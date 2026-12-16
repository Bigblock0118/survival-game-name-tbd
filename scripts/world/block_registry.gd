class_name BlockRegistry
extends RefCounted
## Block types from data/blocks.json, expanded into numbered block states
## (16-bit, up to 65,536). A type with properties (for example facing or
## species) gets one state per combination, in file order, first property
## slowest. State 255 is reserved: in chunk arrays it marks a subdivided block.
##
## Property tables are packed arrays (index = state id), sized at least 256
## so SUBDIV and every byte value can be looked up safely. They live in Engine
## metadata (see GameData for why); worker threads get copies through
## snapshots and never call into this script.
## Main thread only.

const PATH := "res://data/blocks.json"
const META := "survival_block_registry"
const MAX_STATES := 65536
const SUBDIV := 255
## States 0..IDENTITY_MAX-1 form every chunk's identity palette, so the world
## generator can write state ids as raw bytes.
const IDENTITY_MAX := 64
const HARVEST := {"none": 0, "soil": 1, "stone": 2, "unbreakable": 3, "loose": 4}
const TYPE_KEYS := ["name", "label", "solid", "harvest", "breaks_to", "toughness", "yields", "falls", "repose", "side_as",
	"color", "subdivides", "properties"]
const UNKNOWN := "unknown"


static func tables() -> Dictionary:
	if not Engine.has_meta(META):
		reload_blocks()
	return Engine.get_meta(META)


## (Re)load data/blocks.json. Returns true when there were no errors.
static func reload_blocks() -> bool:
	var errors: Array[String] = []
	var data := {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		errors.append("cannot open %s" % PATH)
	else:
		var json := JSON.new()
		if json.parse(f.get_as_text()) != OK:
			errors.append("blocks.json line %d: %s" % [json.get_error_line(), json.get_error_message()])
		elif typeof(json.data) != TYPE_DICTIONARY:
			errors.append("blocks.json: top level must be an object")
		else:
			data = json.data
		f.close()
	var t := build(data, errors)
	install(t)
	return errors.is_empty()


static func install(t: Dictionary) -> void:
	Engine.set_meta(META, t)


static func errors() -> Array[String]:
	return tables()["errors"]


## Expand block types into state tables. Pure: tests call it with their own
## data to check expansion and palettes beyond the identity range.
static func build(data: Dictionary, errors: Array[String]) -> Dictionary:
	var props: Dictionary = data.get("properties", {})
	var types: Array = data.get("blocks", [])
	for p in props:
		if typeof(props[p]) != TYPE_ARRAY or (props[p] as Array).is_empty():
			errors.append("blocks.json: property %s needs a list of values" % p)
	# Pass 1: state names, in order.
	var names := PackedStringArray()
	var type_of := PackedInt32Array()
	var type_names := PackedStringArray()
	var type_first := PackedInt32Array()
	var type_props: Array = []
	var ids := {}
	for ti in types.size():
		var b = types[ti]
		if typeof(b) != TYPE_DICTIONARY or String((b as Dictionary).get("name", "")) == "":
			errors.append("blocks.json: block %d needs a name" % ti)
			b = {"name": "invalid_%d" % ti}
		var bd: Dictionary = b
		var tn: String = bd["name"]
		for k in bd:
			if not TYPE_KEYS.has(k):
				errors.append("blocks.json: %s has unknown key %s" % [tn, k])
		if type_names.has(tn):
			errors.append("blocks.json: duplicate block %s" % tn)
		type_names.append(tn)
		var plist: Array = []
		for pn in bd.get("properties", []):
			if not props.has(pn):
				errors.append("blocks.json: %s uses unknown property %s" % [tn, pn])
			else:
				plist.append(String(pn))
		type_props.append(plist)
		type_first.append(-1)
		var combos: Array = [""]
		for pn in plist:
			var next: Array = []
			for c in combos:
				for v in props[pn]:
					next.append((c + "," if c != "" else "") + "%s=%s" % [pn, v])
			combos = next
		for c in combos:
			if names.size() == SUBDIV:
				names.append("(subdivided)")
				type_of.append(-1)
			if names.size() >= MAX_STATES:
				errors.append("blocks.json: more than %d block states" % MAX_STATES)
				break
			var sn: String = tn if c == "" else "%s[%s]" % [tn, c]
			if type_first[ti] < 0:
				type_first[ti] = names.size()
			ids[sn] = names.size()
			names.append(sn)
			type_of.append(ti)
	var count := names.size()
	if not ids.has(UNKNOWN):
		errors.append("blocks.json: needs an '%s' block (stands in for blocks a save has that the file lacks)" % UNKNOWN)
	var size := maxi(count, 256)
	var labels := PackedStringArray()
	labels.resize(size)
	var solid := PackedByteArray()
	solid.resize(size)
	var harvest := PackedByteArray()
	harvest.resize(size)
	var breaks_to := PackedInt32Array()
	breaks_to.resize(size)
	var tough := PackedFloat32Array()
	tough.resize(size)
	tough.fill(1.0)
	var yields := PackedStringArray()
	yields.resize(size)
	var falls := PackedByteArray()
	falls.resize(size)
	var repose := PackedByteArray()
	repose.resize(size)
	repose.fill(1)
	var side_as := PackedInt32Array()
	side_as.resize(size)
	var colors := PackedColorArray()
	colors.resize(size)
	var cells := PackedInt32Array()   # 8 states per state: the cells of a freshly subdivided block
	cells.resize(size * 8)
	for s in size:
		side_as[s] = s if s < count else 0
		labels[s] = "?"
	# Pass 2: per-type values, copied to each of the type's states.
	for s in count:
		var ti: int = type_of[s]
		if ti < 0:
			continue
		var bd: Dictionary = types[ti] if typeof(types[ti]) == TYPE_DICTIONARY else {}
		var tn: String = type_names[ti]
		labels[s] = String(bd.get("label", tn))
		solid[s] = 1 if bool(bd.get("solid", false)) else 0
		var hv: String = String(bd.get("harvest", "none"))
		if not HARVEST.has(hv):
			errors.append("blocks.json: %s has unknown harvest '%s'" % [tn, hv])
		harvest[s] = int(HARVEST.get(hv, 0))
		breaks_to[s] = _type_state(bd.get("breaks_to", ""), type_names, type_first, tn, "breaks_to", errors, 0)
		if (hv == "soil" or hv == "stone") and breaks_to[s] == 0:
			errors.append("blocks.json: %s is %s but has no breaks_to" % [tn, hv])
		tough[s] = float(bd.get("toughness", 1.0))
		if tough[s] <= 0.0:
			errors.append("blocks.json: %s toughness must be above 0" % tn)
		yields[s] = String(bd.get("yields", ""))
		if hv == "loose" and yields[s] == "":
			errors.append("blocks.json: %s is loose but yields nothing" % tn)
		falls[s] = 1 if bool(bd.get("falls", false)) else 0
		repose[s] = clampi(int(bd.get("repose", 1)), 1, 8)
		side_as[s] = _type_state(bd.get("side_as", ""), type_names, type_first, tn, "side_as", errors, s)
		var c: Array = bd.get("color", [1, 0, 1])
		if c.size() < 3:
			errors.append("blocks.json: %s color needs 3 or 4 numbers" % tn)
			c = [1, 0, 1]
		colors[s] = Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]) if c.size() > 3 else 1.0)
		var sub: Dictionary = bd.get("subdivides", {})
		var top := _type_state(sub.get("top", ""), type_names, type_first, tn, "subdivides top", errors, s)
		var bottom := _type_state(sub.get("bottom", ""), type_names, type_first, tn, "subdivides bottom", errors, s)
		for ci in 8:
			cells[s * 8 + ci] = top if ci >= 4 else bottom
	var identity := PackedInt32Array()
	for s in mini(count, IDENTITY_MAX):
		identity.append(s)
	return {"names": names, "ids": ids, "count": count, "size": size, "labels": labels, "solid": solid,
		"harvest": harvest, "breaks_to": breaks_to, "toughness": tough, "yields": yields, "falls": falls,
		"repose": repose, "side_as": side_as, "colors": colors, "cells": cells, "identity": identity,
		"type_of": type_of, "type_names": type_names, "type_first": type_first, "type_props": type_props,
		"unknown": int(ids.get(UNKNOWN, 0)), "errors": errors}


static func _type_state(v, type_names: PackedStringArray, type_first: PackedInt32Array, owner: String, key: String,
		errors: Array[String], fallback: int) -> int:
	var n := String(v)
	if n == "":
		return fallback
	var ti := type_names.find(n)
	if ti < 0:
		errors.append("blocks.json: %s %s '%s' is not a block" % [owner, key, n])
		return fallback
	return type_first[ti]


# --- lookups (main thread) -----------------------------------------------------

static func count() -> int:
	return tables()["count"]


## State id for a state name ("granite", "post[facing=north]"), or -1.
static func id(state_name: String) -> int:
	return int(tables()["ids"].get(state_name, -1))


static func state_name(s: int) -> String:
	var n: PackedStringArray = tables()["names"]
	return n[s] if s >= 0 and s < n.size() else "?"


## State of a type with the given property values (unset ones take the first value).
static func state_of(type_name: String, values := {}) -> int:
	var t := tables()
	var ti: int = (t["type_names"] as PackedStringArray).find(type_name)
	if ti < 0:
		return -1
	var plist: Array = t["type_props"][ti]
	if plist.is_empty():
		return t["type_first"][ti]
	var parts := PackedStringArray()
	for pn in plist:
		parts.append("%s=%s" % [pn, values.get(pn, _first_value(pn))])
	return id("%s[%s]" % [type_name, ",".join(parts)])


static func _first_value(prop: String) -> String:
	# Property lists are not kept in the tables; read them from the state names.
	var t := tables()
	for s in int(t["count"]):
		var n: String = t["names"][s]
		var i := n.find(prop + "=")
		if i >= 0:
			var v := n.substr(i + prop.length() + 1)
			var e := v.find(",")
			if e < 0:
				e = v.find("]")
			return v.substr(0, e)
	return ""


static func type_name(s: int) -> String:
	var t := tables()
	if s < 0 or s >= int(t["count"]):
		return "?"
	var ti: int = t["type_of"][s]
	return t["type_names"][ti] if ti >= 0 else "?"


## Every state of a block type, in order.
static func states_of_type(type_name: String) -> PackedInt32Array:
	var t := tables()
	var out := PackedInt32Array()
	var ti: int = (t["type_names"] as PackedStringArray).find(type_name)
	if ti < 0:
		return out
	var tof: PackedInt32Array = t["type_of"]
	for s in range(int(t["type_first"][ti]), int(t["count"])):
		if tof[s] == ti:
			out.append(s)
		elif tof[s] >= 0:
			break
	return out


## Value of property `prop` in state s ("" when it has none).
static func property(s: int, prop: String) -> String:
	var n := state_name(s)
	var i := n.find("[")
	if i < 0:
		return ""
	for kv in n.substr(i + 1, n.length() - i - 2).split(","):
		var p := kv.split("=")
		if p.size() == 2 and p[0] == prop:
			return p[1]
	return ""
