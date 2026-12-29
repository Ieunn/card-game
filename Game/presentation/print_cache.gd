extends RefCounted

const Media = preload("res://presentation/media.gd")

var images := {}
var boxes := {}
var paragraphs := {}
var _folder: String


func art(id: String) -> Texture2D:
	if not images.has(id):
		var custom := Media.texture(_folder, id)
		images[id] = custom if custom else load("res://assets/art/" + id + ".webp")
	return images[id]


func _init(db) -> void:
	_folder = db.folder
	for key in db.cards:
		art(db.cards[key].art)
	for id in ["rooftops", "headliner", "player", "paint", "tear", "streak", "swipe"]:
		art(id)
	var faces := []
	for key in db.rules.leads:
		faces.append(db.rules.leads[key].portrait)
	for pack in db.shop.packs.values():
		if pack.type == "outfit":
			faces.append_array(pack.art.values())
	for face in faces:
		art(face)
		for suffix in ["_whoa", "_cheer", "_live"]:
			var key: String = face + suffix
			if (
				ResourceLoader.exists("res://assets/art/" + key + ".webp")
				or Media.locate(_folder, "art", key, ["webp", "png"]) != ""
			):
				art(key)
