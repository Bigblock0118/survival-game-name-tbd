class_name BeeHints
extends RefCounted
## Target box lines for kept beehives.


static func fill(c: HintCtx, e: Dictionary, b: HintBox) -> void:
	var bl := Bees.describe(c.authority, e)
	var bh = Inventory.held(c.authority.inventory(c.pid))
	var bhi: String = str(bh["item"]) if bh != null else ""
	b.title = bl.get_slice(":", 0)
	b.info = bl.get_slice(": ", 1)
	if bool(e["bees"]):
		var hc := Bees.combs(c.authority, e)
		b.acts.append(["E", "Take a honeycomb (%d)" % hc if hc > 0 else "No comb to spare yet", hc > 0])
		if not Bees.smoked(c.authority, e):
			b.acts.append(["RMB", "Smoke the bees with a smouldering ember first", Embers.is_ember(bhi)])
	else:
		b.acts.append(["E", "Pick up the hive", true])
		b.acts.append(["RMB", "Rub beeswax inside to draw a swarm", bhi == "beeswax" and not bool(e["baited"])])
