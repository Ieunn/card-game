extends "res://ui/shared/ink.gd"

const Action = preload("res://ui/shared/action.gd")
var app
var actions := {}


func setup(root) -> void:
	app = root
	db = root.db
	size = FULL.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func apply_setting(key: String) -> void:
	if key in ["music", "effects", "mute"] and actions.has("mute"):
		var button = actions.mute
		button.icon = "silent" if app.prefs.muted else "vol"
		button.accessibility_name = db.say("unmute" if app.prefs.muted else "mute")
		button.queue_redraw()


func clear_controls() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	actions.clear()


func btn(
	key: String,
	r: Rect2,
	text: String,
	mode: String = "ticket",
	color: Color = PAPER,
	mark := "",
	fs := 32,
	tilt := 0.0
):
	var button := Action.new()
	add_child(button)
	button.name = key.replace(".", "_").replace(":", "_")
	button.db = db
	button.latin = db.locale == "en"
	button.setup(r, text, mode, color, mark, fs, tilt)
	button._motion = 0.0 if app.prefs.reduced else 1.0
	button.activated.connect(_activate.bind(key))
	button.entered.connect(_hover)
	actions[key] = button
	return button


func circle(key: String, pos: Vector2, mark: String, hint: String, diameter := 60):
	var button = btn(
		key, Rect2(pos.x - diameter * .5, pos.y - diameter * .5, diameter, diameter), "", "circle", DARK, mark
	)
	button.accessibility_name = db.say(hint)
	return button


func allow_focus(value: bool) -> void:
	for b in actions.values():
		b.focus_mode = Control.FOCUS_ALL if value else Control.FOCUS_NONE


func _activate(key: String) -> void:
	app.sound.fx("slap", -1)
	app.navigate.emit(key)


func _hover() -> void:
	app.sound.fx("tick", -7)
