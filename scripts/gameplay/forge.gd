class_name Forge
extends RefCounted
## The smith's forge hearth (Block, questions 99801 to 99807, 2026-12-27;
## docs/roadmap/iron-forge.md). Work in progress: state helpers only.


static func of(e: Dictionary) -> Dictionary:
	return e.get("forge", {})


static func built(e: Dictionary) -> bool:
	return e.has("forge")


static func courses(e: Dictionary) -> int:
	return int(of(e).get("courses", 0))


static func hot(e: Dictionary) -> bool:
	return float(of(e).get("t", 0.0)) > 900.0
