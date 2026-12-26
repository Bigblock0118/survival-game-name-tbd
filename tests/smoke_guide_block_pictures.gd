extends RefCounted


static func run(t) -> void:
	var guide := GuidePanel.new()
	guide.setup()
	var missing: Array[String] = []
	var count := 0
	for chapter in GuideBook._block_chapters():
		for page in chapter.pages:
			guide.open_on(page)
			var picture: Texture2D = guide._block_picture.texture
			if picture == null or picture.get_width() <= 0 or picture.get_height() <= 0:
				missing.append(page)
			count += 1
	t.check(count > 0 and missing.is_empty(), "%d block pages have a picture, missing %s" % [count, missing])
	guide.close()
	t.check(guide._block_picture.texture == null, "closing drops the block picture")
	guide.open()
	t.check(guide._block_picture.texture != null, "reopening restores the last block picture")
	guide.open_page(GuideBook.CONTENTS)
	t.check(guide._block_picture.texture == null, "contents has no leftover picture")
	guide.free()
