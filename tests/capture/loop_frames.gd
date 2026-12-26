extends SceneTree
## Turns a capture tool recording (a PNG frame sequence) into a seamless
## loop for Godot's Movie Maker to write, as the title screen's campfire video
## was made (Block, 2026-12-24: the video recorded from the game itself).
## The loop is the recording minus its last `--fade` frames, which are
## cross-faded into its first, so its last frame runs on into its first.
## A developer tool, not part of the game; see docs/design/capture-tool.md.
##
##   godot --path . --write-movie D:/clips/loop.ogv --fixed-fps 30 -s res://tests/capture/loop_frames.gd -- --dir=D:/clips/rec --first=87 --count=240 --fade=60
##
## Options after `--`:
##   --dir=DIR       the folder of frames Movie Maker wrote (`<name>NNNNNNNN.png`)
##   --name=N        the frames' name before the number ("f" when left out)
##   --first=N       the first frame of the shot (its `first_frame` in the
##                   recording's .shots.json)
##   --count=N       frames of the shot to use
##   --fade=N        frames cross-faded at the seam
## The movie is `count - fade` frames long. The window size comes from
## override.cfg, as for the capture tool.

var dir := ""
var prefix := "f"
var first := 0
var count := 240
var fade := 60
var under: TextureRect
var over: TextureRect
var k := 0


func _arg(n: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n):
			return a.substr(n.length() + 3)
	return fallback


func _initialize() -> void:
	dir = _arg("dir", "")
	prefix = _arg("name", "f")
	first = int(_arg("first", "0"))
	count = int(_arg("count", "240"))
	fade = clampi(int(_arg("fade", "60")), 1, count - 1)
	under = _rect()
	over = _rect()


func _rect() -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)   # the root's size isn't known yet here
	root.add_child(r)
	return r


func _frame(i: int) -> Texture2D:
	return ImageTexture.create_from_image(Image.load_from_file(dir.path_join("%s%08d.png" % [prefix, first + i])))


## Loop frame `i`: the recording's frame `i`, with its frame `count - fade + i`
## over it fading out during the first `fade` frames.
func _show(i: int) -> void:
	under.texture = _frame(i)
	over.visible = i < fade
	if over.visible:
		over.texture = _frame(count - fade + i)
		over.modulate.a = 1.0 - float(i) / float(fade)


func _process(_delta: float) -> bool:
	_show(k)
	k += 1
	return k >= count - fade   # Movie Maker still writes the frame of the step that quits
