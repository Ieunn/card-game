extends SceneTree

const Fixtures = preload("res://test/Fixtures.cs")
const Media = preload("res://presentation/media.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = "" if args.is_empty() else args[0]
	var db = Fixtures.Inspect(folder)
	if db == null:
		quit(1)
		return
	var issues := []
	var art := {}
	for id in db.lettering.values():
		art[id] = true
	for card in db.cards.values() + db.rules.talents.values():
		art[card.art] = true
	for lead in db.rules.leads.values():
		art[lead.portrait] = true
	for pack in db.shop.packs.values():
		for id in pack.art.values():
			art[id] = true
	for id in art:
		var file := Media.locate(db.folder, "art", id, ["webp", "png"])
		if not file.is_empty():
			if Image.load_from_file(file) == null:
				issues.append(file)
		elif not ResourceLoader.exists("res://assets/art/" + id + ".webp"):
			issues.append("art." + id)
	for id in db.mix.clips:
		var file := Media.locate(db.folder, "sound", id, ["ogg"])
		if not file.is_empty():
			if AudioStreamOggVorbis.load_from_file(file) == null:
				issues.append(file)
		elif not ResourceLoader.exists("res://assets/sound/" + id + ".ogg"):
			issues.append("sound." + id)
	if not issues.is_empty():
		printerr("Invalid assets ", issues)
		quit(1)
		return
	print("PASS CONTENT rules=", db.signature, " cards=", db.cards.size())
	quit(0)
