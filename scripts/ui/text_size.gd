class_name TextSize
## Text size (asked for by Block, 2026-12-19): a player setting beside HUD
## size (UiScale). HUD size scales the whole interface (panels, slots, icons
## and text together); text size scales only the text, so words can be made
## bigger without the panels taking more of the screen.
##
## The value is GameSettings "accessibility/text_size" (a percentage, saved
## in user://settings.cfg like the other options). It reaches the screen in
## two ways:
## - UiStyle's Themes take their default size from `theme_size`, so every
##   Label, Button and page of text without its own size follows it.
## - A Control that sets its own size (`add_theme_font_size_override`, as the
##   panels' titles and hints do) keeps that number as its base and is shown
##   at base × text size. `watch` scales Controls as they enter the tree, and
##   `apply` scales every one already there (the options slider calls it).
## Text drawn straight onto a fixed-size box (slot counts, the emote wheel,
## map notes) stays put, so it can't spill out of its box; HUD size scales it.
## Nothing is kept in Engine metadata but the setting (see CLAUDE.md: never
## cache a Theme there).

## The font-size theme items a Control's own override can hold.
const KEYS := ["font_size", "normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]
## On a Control: {key: [base size, size last shown]}. On a Theme: its base default size.
const META := "text_size_base"


## Small text is set a little larger than the code asks (Block, 2026-12-29:
## menu text needed to be easier to read): a size of SMALL or less grows by LIFT.
const SMALL := 15
const LIFT := 2


## The size a Label or Theme of base size `base` shows at. Drawn text and
## panel layout use `px`, which has no lift.
static func shown(base: int) -> int:
	return px(base + LIFT if base <= SMALL else base)


## The text size as a multiplier (1.0 = 100%).
static func factor() -> float:
	return float(GameSettings.get_value("accessibility", "text_size")) / 100.0


## A base font size at the current text size.
static func px(base: int) -> int:
	return maxi(6, roundi(float(base) * factor()))


## Give a Theme its default font size at the current text size, remembering
## the base so `apply` can resize it later.
static func theme_size(t: Theme, base: int) -> void:
	t.set_meta(META, base)
	t.default_font_size = shown(base)


## Scale one Control's own font-size overrides. A size the code set since the
## last scaling is taken as the new base, so code that sets sizes again later
## still works.
static func fit(c: Control) -> void:
	var seen: Dictionary = c.get_meta(META) if c.has_meta(META) else {}
	var any := false
	for k in KEYS:
		if not c.has_theme_font_size_override(k):
			continue
		var cur: int = c.get_theme_font_size(k)
		var base := cur
		if seen.has(k) and int(seen[k][1]) == cur:
			base = int(seen[k][0])
		var want := shown(base)
		seen[k] = [base, want]
		any = true
		if want != cur:
			c.add_theme_font_size_override(k, want)
	if any:
		c.set_meta(META, seen)


static func _fit_theme(t: Theme) -> void:
	if t != null and t.has_meta(META):
		t.default_font_size = shown(int(t.get_meta(META)))


## Resize every Theme and Control under `n` (the root window when the setting
## changes). 3D branches are skipped: nothing there is interface text.
static func apply(n: Node) -> void:
	if n == null or n is Node3D:
		return
	if n is Control:
		_fit_theme((n as Control).theme)
		fit(n as Control)
	elif n is Window:
		_fit_theme((n as Window).theme)
	for ch in n.get_children():
		apply(ch)


## Scale Controls as they're added from now on (once per tree), and every
## one already there.
static func watch(tree: SceneTree) -> void:
	if tree == null:
		return
	if not tree.node_added.is_connected(_added):
		tree.node_added.connect(_added)
	apply(tree.root)


## Deferred so a size set just after `add_child` is the one scaled.
static func _added(n: Node) -> void:
	if n is Control:
		_fit_later.call_deferred(weakref(n))


static func _fit_later(r: WeakRef) -> void:
	var c: Variant = r.get_ref()
	if c is Control:
		fit(c as Control)
