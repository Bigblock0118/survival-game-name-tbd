class_name SteamFriends
extends VBoxContainer
## The Co-op panel's list of Steam friends online, each with an Invite button:
## where Steam's overlay isn't in the game, inviting works from here
## (SteamLink). Read when opened, not while it shows.

const MOST := 8   # rows before the list scrolls

var _link: SteamLink


func show_for(link: SteamLink) -> void:
	_link = link
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var friends := link.friends_online()
	if friends.is_empty():
		var none := Label.new()
		none.text = "None of your Steam friends is online."
		none.add_theme_font_size_override("font_size", 13)
		add_child(none)
	else:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(0, mini(friends.size(), MOST) * 34)
		add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		for f in friends:
			list.add_child(_row(int(f[0]), str(f[1])))
	visible = true


func _row(id: int, who: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = who
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	row.add_child(name_label)
	var b := Button.new()
	b.text = "Invite"
	b.pressed.connect(func():
		b.text = "Invited" if _link.invite(id) else "Try again")
	row.add_child(b)
	return row
