extends "res://app/boot.gd"

var demo := false


func _ready() -> void:
	demo = "--demo" in OS.get_cmdline_user_args()
	testing = demo
	super()
	if demo:
		await get_tree().create_timer(1.5).timeout
		if not exiting and not gig and not overlay:
			action("new_watch" if feature.is_empty() else "featured")


func finish_show() -> void:
	super()
	if demo:
		var closing_screen = overlay
		await get_tree().create_timer(2.65).timeout
		if is_instance_valid(closing_screen) and overlay == closing_screen:
			request_exit()
