extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Card = preload("res://ui/card.gd")


func _init() -> void:
	var db := Catalog.new()
	var failures := 0
	var checked := 0
	var shortcut := RegEx.new()
	shortcut.compile(r"(?:[（(【\[]|[ \t　]+)(?:[A-Z]|Esc|Tab|Space|Enter|Ctrl)(?:[）)】\]]|$)")

	for language in db.LANGUAGES:
		db.locale = language
		var chinese: bool = language == "zh_CN"
		for key in db.words[language]:
			var text: String = db.words[language][key]
			if shortcut.search(text) or key in ["watch", "rewatch", "new_watch", "replay.turn"]:
				printerr("FAILED ", language, " unnecessary control label ", key)
				failures += 1
		var sizes := {}
		for id in db.cards.keys() + db.rules.talents.keys():
			var line := db.line(id)
			var copy := Card.copy_layout(line, language)
			var fs: int = copy["size"]
			sizes[fs] = sizes.get(fs, 0) + 1
			var good: bool = fs >= (22 if chinese else 20) and copy.lines.size() <= (2 if chinese else 3)
			for row in copy.lines:
				var width := Card.bold().get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				good = good and width <= Card.COPY.size.x and row.length() > 1
			if not good:
				printerr("FAILED ", language, " ", id, " ", fs, " ", copy.lines)
				failures += 1
			checked += 1
		print(language, " body sizes ", sizes)
	if failures == 0:
		print("PASS typography ", checked, " card layouts")
	quit(0 if failures == 0 else 1)
