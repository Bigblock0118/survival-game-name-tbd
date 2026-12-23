class_name Percent
## Factors shown to the player as percentages instead of multipliers
## ("85%" rather than "x0.85"; Block, question 2704, 2026-12-23).


## 0.85 -> "85%", 1.1 -> "110%".
static func of(f: float) -> String:
	return "%d%%" % roundi(f * 100.0)
