extends RefCounted


# Only decoded images and audio can come from the data directory.
static func locate(folder: String, group: String, key: String, types: Array) -> String:
	if folder.is_empty() or not key.is_valid_filename() or key.begins_with("."):
		return ""
	for ext in types:
		var file := folder.path_join(group).path_join(key + "." + ext)
		if FileAccess.file_exists(file):
			return file
	return ""


static func texture(folder: String, key: String) -> Texture2D:
	var file := locate(folder, "art", key, ["webp", "png"])
	if file.is_empty():
		return null
	var img := Image.new()
	if img.load(file) != OK or img.is_empty():
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func sound(folder: String, key: String) -> AudioStreamOggVorbis:
	var file := locate(folder, "sound", key, ["ogg"])
	if not file.is_empty():
		var track := AudioStreamOggVorbis.load_from_file(file)
		if track:
			return track
	var path := "res://assets/sound/" + key + ".ogg"
	return load(path) if ResourceLoader.exists(path) else null
