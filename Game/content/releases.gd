extends RefCounted

const Catalog = preload("res://content/catalog.gd")
const Media = preload("res://content/media.gd")
const Index = preload("res://Bridge/ReleaseIndex.cs")
const TABLES := ["cards", "show", "sets", "shop", "mix", "tempo", "zh_CN", "en", "soundcheck"]
var root: String
var index = Index.new()
var _last := ""
var _elapsed := 0.0


func _init(folder: String) -> void:
	root = folder
	if root == "" and not OS.has_feature("editor"):
		root = OS.get_executable_path().get_base_dir().path_join("data")
	if root != "":
		root = ProjectSettings.globalize_path(root)


func initial(resume: Variant):
	if root != "":
		if resume is String and resume != "":
			var pinned = _load(resume)
			if pinned:
				return pinned
		_last = index.Active(root)
		if _last != "base":
			var active = _load(_last)
			if active:
				return active
	return Catalog.new(root)


func poll(current: String, dt: float):
	if root == "":
		return null
	_elapsed += dt
	if _elapsed < 1.0:
		return null
	_elapsed = 0.0
	var revision: String = index.Active(root)
	if revision == _last:
		return null
	_last = revision
	if revision == current:
		return null
	return _load(revision)


func _load(revision: String):
	var path: String = index.Folder(root, revision)
	if path.is_empty():
		return null
	var candidate = checked(path, revision != "base")
	if candidate == null:
		return null
	if not candidate.issues.is_empty():
		push_warning("Content %s rejected: %s" % [revision, str(candidate.issues)])
		return null
	candidate.revision = revision
	return candidate


static func checked(path: String, complete := true):
	if complete:
		for key in TABLES:
			if not FileAccess.file_exists(path.path_join(key + ".json")):
				return null
	var candidate := Catalog.new(path, true)
	if complete and candidate.issues.is_empty():
		_check_assets(candidate)
	return candidate


static func _check_assets(db) -> void:
	var art := {}
	for card in db.cards.values():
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
				db.issues.append(file)
		elif not ResourceLoader.exists("res://assets/art/" + id + ".webp"):
			db.issues.append("art." + id)
	for id in db.mix.clips:
		var file := Media.locate(db.folder, "sound", id, ["ogg"])
		if not file.is_empty():
			if AudioStreamOggVorbis.load_from_file(file) == null:
				db.issues.append(file)
		elif not ResourceLoader.exists("res://assets/sound/" + id + ".ogg"):
			db.issues.append("sound." + id)
