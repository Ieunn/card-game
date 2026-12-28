extends RefCounted


# Godot decodes JSON numbers as doubles. IDs, counts and move arguments are
# compared as integers by the same rules on both sides of the connection.
static func normalize(value: Variant) -> Variant:
	if value is Dictionary:
		for key in value:
			value[key] = normalize(value[key])
	elif value is Array:
		for i in value.size():
			value[i] = normalize(value[i])
	elif value is float and value == floor(value) and absf(value) < 9007199254740992.0:
		return int(value)
	return value


static func read(path: String, issues: Variant = null) -> Dictionary:
	if not FileAccess.file_exists(path):
		if issues != null:
			issues.append("Missing file " + path)
		return {}
	var doc := JSON.new()
	var err := doc.parse(FileAccess.get_file_as_string(path).trim_prefix("\ufeff"))
	if err == OK and doc.data is Dictionary:
		return normalize(doc.data)
	if issues != null:
		var message := doc.get_error_message() if err != OK else "Expected a JSON object"
		issues.append("%s (%d) %s" % [path, doc.get_error_line(), message])
	return {}


static func write(path: String, data: Dictionary, backup := false) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	var rotate := backup and FileAccess.file_exists(path)
	if rotate:
		error = DirAccess.rename_absolute(path, path + ".bak")
		if error != OK:
			return error
	error = DirAccess.rename_absolute(temp, path)
	if error != OK and rotate:
		DirAccess.rename_absolute(path + ".bak", path)
	return error
