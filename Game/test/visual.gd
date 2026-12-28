extends SceneTree

const Boot = preload("res://app/boot.gd")
var app
var out: String

func _init() -> void:
	call_deferred("run")


func snap(id: String) -> void:
	for k in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	if DisplayServer.get_name() != "headless":
		var im := root.get_texture().get_image()
		var path := out.path_join(id+".png")
		print("capture ",id," ", im.get_size()," ", im.save_png(path))


func run() -> void:
	out = ProjectSettings.globalize_path("res://../lab/shots").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	app = Boot.new()
	app.testing = true
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(app)
	app.debug_seed = 7
	await snap("home")
	for p in ["level","settings","collection","guide"]:
		app.action(p)
		await snap(p)
		app.dismiss()
	app.action("play")
	await snap("start")
	app.request_exit()
