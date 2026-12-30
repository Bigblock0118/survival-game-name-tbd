class_name RmbClick
extends RefCounted
## One right click with a held item, as the rows of RmbTable see it
## (docs/design/right-click-table.md).

var a: GameAuthority
var pid: int
var addr: String
var st: Variant             # the stack at `addr`, or null (the player's filter may ask about an item not held)
var item: String
var target: Dictionary
var kind: String            # what is aimed at: "voxel", "entity", "water", ...
var id := -1                # the aimed entity, or -1
var e: Dictionary = {}      # the aimed entity, {} when none
var type := ""              # its type, "" when none


static func make(a_: GameAuthority, pid_: int, addr_: String, st_: Variant, item_: String, target_: Dictionary) -> RmbClick:
	var c := RmbClick.new()
	c.a = a_
	c.pid = pid_
	c.addr = addr_
	c.st = st_
	c.item = item_
	c.target = target_
	c.kind = str(target_.get("kind", ""))
	if c.kind == "entity":
		c.id = int(target_["id"])
		c.e = a_.entities.get_entity(c.id)
		c.type = str(c.e.get("type", ""))
	return c


## True when Shift asked to lay it down or add the whole stack.
func lay() -> bool:
	return bool(target.get("lay", false))
