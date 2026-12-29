class_name SaveCheck
extends RefCounted
## Is a save whole? Asked before a load changes anything, and after a save is
## written (from Gemini's review, 2026-12-28). A save with a part missing
## used to stop the load half way: the land was already changed, the things
## and players weren't, and the next autosave wrote that mixture down.

const DAMAGED := "The save file is damaged."


## "" when `data` (a save's contents, or what a co-op host sent) has every
## part a load reads, in the form it reads it; else why it can't be loaded.
## Looks only at the shape, so it is quick on a big save.
static func refusal(data: Variant) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return DAMAGED
	var d: Dictionary = data
	if int(d.get("version", 0)) != SaveSystem.VERSION:
		return SaveSystem.version_error(int(d.get("version", 0)))
	if not _number(d.get("seed")) or not _number(d.get("hours")):
		return DAMAGED
	if not d.get("chunks") is Dictionary or not _chunks_ok(d["chunks"]):
		return DAMAGED
	if not d.get("entities") is Dictionary or not _entities_ok(d["entities"]):
		return DAMAGED
	if not d.get("authority") is Dictionary or not _authority_ok(d["authority"]):
		return DAMAGED
	return ""


static func _number(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or (typeof(v) == TYPE_FLOAT and is_finite(v))


static func _chunks_ok(chunks: Dictionary) -> bool:
	for cc in chunks:
		if not cc is Vector3i or not chunks[cc] is Dictionary:
			return false
		var c: Dictionary = chunks[cc]
		if not c.get("blocks") is PackedByteArray or not c.get("micro") is Dictionary or not c.get("palette") is PackedStringArray:
			return false
	return true


## What GeneratedEntities.from_save reads: the seed's things that are gone,
## and every other thing whole, each with its id, kind and place.
static func _entities_ok(e: Dictionary) -> bool:
	if not e.get("removed") is PackedInt64Array or not e.get("list") is Array or not _number(e.get("next_id")):
		return false
	for one in e["list"]:
		if not one is Dictionary:
			return false
		var d: Dictionary = one
		if typeof(d.get("id")) != TYPE_INT or typeof(d.get("type")) != TYPE_STRING or not d.get("pos") is Vector3:
			return false
	return true


static func _authority_ok(a: Dictionary) -> bool:
	if not a.get("players") is Dictionary or not a.get("work") is Dictionary:
		return false
	for who in [a["players"], a.get("away", {})]:
		if not who is Dictionary:
			return false
		for pid in who:
			var p: Variant = who[pid]
			if not p is Dictionary or not (p as Dictionary).get("pos") is Vector3 or not (p as Dictionary).get("inv") is Dictionary \
					or not (p as Dictionary).get("vitals") is Dictionary or not _inventory_ok(p["inv"]):
				return false
	return true


## Each part of an inventory a save has is a list of slots, empty or holding
## an item; the off-hand, the map and the back have their one slot (a map or
## off-hand missing altogether is an older save's, filled by ensure_areas).
static func _inventory_ok(inv: Dictionary) -> bool:
	for area in ["hotbar", "back", "offhand", "map", "worn"]:
		if not inv.has(area):
			continue
		if not inv[area] is Array:
			return false
		var slots: Array = inv[area]
		if slots.is_empty() and area in ["back", "offhand", "map"]:
			return false
		for st in slots:
			if st != null and not (st is Dictionary and (st as Dictionary).has("item")):
				return false
	return true


## True when the compressed file at `path` was written to its end. Godot
## writes a compressed file only as it is closed, after the last moment an
## error can be asked for, so a full disk left a cut-off save that was then
## swapped in over the good one. The file says how long each of its blocks
## is and ends with the letters it began with, so this reads only that.
static func written_whole(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var size := f.get_length()
	if size < 20:
		return false
	var magic := f.get_buffer(4)
	f.get_32()   # how it is compressed
	var block := f.get_32()
	var total := f.get_32()
	if block <= 0:
		return false
	var blocks := total / block + 1
	if 16 + blocks * 4 + 4 > size:
		return false
	var sizes := f.get_buffer(blocks * 4)
	var sum := 16 + blocks * 4 + 4
	for i in blocks:
		sum += sizes.decode_u32(i * 4)
	f.seek(size - 4)
	return sum == size and f.get_buffer(4) == magic
