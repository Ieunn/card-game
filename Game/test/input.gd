extends SceneTree

const Boot = preload("res://app/boot.gd")
var app
var out := ""
var cursor := Vector2.ZERO
var down := false
var match_code := 7
var no_snapshots := false


func _init() -> void:
	call_deferred("_launch")


func _launch() -> void:
	out = ProjectSettings.globalize_path("res://../lab/shots").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	app = Boot.new()
	app.testing = true
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(app)
	app.debug_seed = match_code
	await frames(8)
	await run()


func frames(n:int) -> void:
	for i in n:
		await process_frame


func snap(id: String) -> void:
	if no_snapshots or DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	var path := out.path_join(id+".png")
	var err := root.get_texture().get_image().save_png(path)
	if err:
		printerr("Could not save ", id)


func position_mouse(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = pos - cursor
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	cursor = pos
	root.push_input(e,true)


func move_to(pos: Vector2, steps := 6) -> void:
	var start := cursor
	for i in steps:
		var u := (i+1.0)/steps
		position_mouse(start.lerp(pos,smoothstep(0,1,u)))
		await process_frame


func press(value: bool, button:= MOUSE_BUTTON_LEFT) -> void:
	down = value
	var e := InputEventMouseButton.new()
	e.position = cursor
	e.global_position = cursor
	e.pressed = value
	e.button_index = button
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if value else 0
	root.push_input(e,true)


func click(pos:Vector2,steps:=4) -> void:
	await move_to(pos,steps)
	press(true)
	await frames(3)
	press(false)
	await frames(5)


func key(code:Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e,true)
	await process_frame
	var up := e.duplicate()
	up.pressed = false
	root.push_input(up,true)
	await frames(3)


func run() -> void:
	app.request_exit()
