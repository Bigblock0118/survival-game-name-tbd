class_name ShotPrivacy
extends RefCounted
## What a bug report's screenshot leaves out (Block, 2026-12-25): players'
## name tags and what they do under them, the chat box and the HUD's
## messages (which can hold names, the host's address or a chat line). Each
## such node is marked once with `mark`; `hide_all` hides the visible ones
## just before the picture is taken and `restore` shows them again after.

const GROUP := "hidden_in_bug_shots"


static func mark(n: Node) -> void:
	n.add_to_group(GROUP)


## Hide every marked node that is showing; returns them for `restore`.
static func hide_all(tree: SceneTree) -> Array:
	var hidden := []
	if tree == null:
		return hidden
	for n in tree.get_nodes_in_group(GROUP):
		if (n is CanvasItem or n is Node3D) and n.visible:
			n.visible = false
			hidden.append(n)
	return hidden


static func restore(hidden: Array) -> void:
	for n in hidden:
		if is_instance_valid(n):
			n.visible = true
