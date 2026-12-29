class_name BuildFlip
extends RefCounted
## Big things that can go up either way round, picked with C while their
## outline follows the aim (BuildSites): the overshot wheel's house on its
## right or left as you face the dam (Block on question 1311, 2026-12-29: "It
## should be switchable"). A layout with "flip" in its site names the two ways
## (data/hand_moves/water_mill.json); the right-click target then carries
## "flip", and the site keeps the mirrored layout (BuildParts.FLIPPED). Read
## only.


## The two ways round of the thing player `pid` has chosen, when C turns it
## for `item` in hand (its first piece): [plain, flipped], or [].
static func ways(a: GameAuthority, pid: int, item: String) -> Array:
	var rid := BuildSites.plan_of(a, pid)
	if rid == "" or str(GameData.recipe(rid).get("input", "")) != item:
		return []
	return (HandMoves.craft(rid).get("site", {}) as Dictionary).get("flip", [])


## The words for the way set now, for the C line (CKeyHints): "" when C
## doesn't turn it.
static func words(a: GameAuthority, pid: int, item: String, flipped: bool) -> String:
	var w := ways(a, pid, item)
	return "" if w.size() < 2 else str(w[1 if flipped else 0])
