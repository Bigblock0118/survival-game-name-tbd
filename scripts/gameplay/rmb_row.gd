class_name RmbRow
extends RefCounted
## One use of a right click: when it applies, what it does, and whether the
## player sends the click for it (docs/design/right-click-table.md). Each system
## makes its own rows; RmbTable puts them in the order they are tried.

const ANY_ENTITY := "*"

var id: String
var on := ""                # only when this entity type is aimed at (ANY_ENTITY: any one), "" = anywhere
var wants: Callable         # (c: RmbClick) -> bool; must change nothing
var use: Callable           # (c: RmbClick) -> Dictionary
var sends: Callable         # (c: RmbClick) -> bool: does the player send a click for it? Unset: not on its own.


static func make(id_: String, wants_: Callable, use_: Callable) -> RmbRow:
	var r := RmbRow.new()
	r.id = id_
	r.wants = wants_
	r.use = use_
	return r


## Only when an entity of this type is aimed at.
func at(type: String) -> RmbRow:
	on = type
	return self


## The player sends the click whenever this row would take it.
func sent() -> RmbRow:
	sends = matches
	return self


## The player sends the click when `ask` says so (where that is wider or
## narrower than what the row takes).
func sent_when(ask: Callable) -> RmbRow:
	sends = ask
	return self


func matches(c: RmbClick) -> bool:
	if on != "" and (c.kind != "entity" or (on != ANY_ENTITY and c.type != on)):
		return false
	return wants.call(c)
