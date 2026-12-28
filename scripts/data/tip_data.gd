class_name TipData
extends RefCounted
## Checks the first-time tips (data/tips.json and data/tips/*.json, FirstTips):
## each names a field guide page, something that brings it up, and one line
## that fits the tips box. "no_tip" lists the pages that need none, with why.
## Main thread only.

const MAX_CHARS := 110   # the tips box's line, as the next-step hints


static func validate(db: Dictionary, errors: Array[String]) -> void:
	var pages := {}
	for ch in db["guide"]:
		for e in (ch as Dictionary).get("entries", []):
			pages[str((e as Dictionary).get("id", ""))] = true
	var tips: Dictionary = db["tips"]
	for id in tips:
		var t = tips[id]
		if typeof(t) != TYPE_DICTIONARY:
			errors.append("tips: %s must be an object" % id)
			continue
		if not pages.has(str(t.get("page", ""))):
			errors.append("tips: %s names no field guide page '%s'" % [id, t.get("page", "")])
		var text := str(t.get("text", ""))
		if text == "" or text.length() > MAX_CHARS or text.contains("\n"):
			errors.append("tips: %s needs one line of at most %d characters (%d)" % [id, MAX_CHARS, text.length()])
		var when = t.get("when", {})
		if typeof(when) != TYPE_DICTIONARY or (when as Dictionary).is_empty():
			errors.append("tips: %s needs a \"when\"" % id)
			continue
		for trigger in when:
			if not FirstTips.TRIGGERS.has(str(trigger)) or typeof(when[trigger]) != TYPE_ARRAY or (when[trigger] as Array).is_empty():
				errors.append("tips: %s has a bad trigger '%s'" % [id, trigger])
				continue
			for name in when[trigger]:
				if str(trigger) == "have" and not (db["items"] as Dictionary).has(str(name)):
					errors.append("tips: %s names no item '%s'" % [id, name])
				elif str(trigger) == "aim_block" and BlockRegistry.states_of_type(str(name)).is_empty():
					errors.append("tips: %s names no block '%s'" % [id, name])
	for page in db["no_tip"]:
		if not pages.has(str(page)):
			errors.append("tips: no_tip names no field guide page '%s'" % page)
