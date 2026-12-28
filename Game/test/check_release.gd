extends SceneTree

const Releases = preload("res://content/releases.gd")


func _init() -> void:
	var candidate = Releases.checked(OS.get_cmdline_user_args()[0])
	if not candidate or not candidate.issues.is_empty():
		printerr("Invalid release ", candidate.issues if candidate else "missing tables")
		quit(1)
		return
	print("CONTENT rules=", candidate.signature, " cards=", candidate.cards.size())
	quit(0)
