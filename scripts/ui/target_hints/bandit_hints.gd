class_name BanditHints
extends RefCounted
## Target box lines for one of the ash-marked (Bandits): who they are, what
## they are doing, how hurt they look, and left click to strike.


static func fill(_c: HintCtx, e: Dictionary, b: HintBox) -> void:
	b.title = "Ash-marked bandit"
	b.info = Fighters.state_words(e)
	b.acts.append(["LMB", "Strike", true])
