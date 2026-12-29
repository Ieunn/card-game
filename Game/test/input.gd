extends SceneTree

const Boot = preload("res://shell/boot.gd")
const Fixtures = preload("res://test/Fixtures.cs")
const Observer = preload("res://test/observer.gd")
var app
var out := ""
var cursor := Vector2.ZERO
var down := false
var match_code := 7
var no_snapshots := false


func _init() -> void:
	call_deferred("_launch")


func _launch() -> void:
	out = OS.get_environment("ENCORE_SHOTS")
	if out.is_empty():
		out = ProjectSettings.globalize_path("res://../.runs/shots").simplify_path()
	if root.size.x != 1600 and DisplayServer.get_name() != "headless":
		out = out.path_join(str(root.size.x))
	DirAccess.make_dir_recursive_absolute(out)
	app = Boot.new()
	app.testing = true
	configure()
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(app)
	app.debug_seed = match_code
	await frames(8)
	await run()


func restart() -> void:
	var previous = app
	root.remove_child(previous)
	app = Boot.new()
	app.testing = true
	app.link_path = previous.link_path
	app.local_cache = previous.local_cache
	app.save_path = previous.save_path
	app.data_root = previous.data_root
	previous.free()
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(app)
	app.debug_seed = match_code
	await frames(8)


func button(panel, key: String):
	if panel.actions.has(key):
		return panel.actions[key]
	if panel is Boot.Library:
		if panel.sheet.actions.has(key):
			return panel.sheet.actions[key]
		if panel.grid:
			return panel.grid.actions.get(key)
	return null


func selected() -> Dictionary:
	return app.ui.player.Bands[app.ui.player.Selected]


func configure() -> void:
	pass


func frames(n: int) -> void:
	for i in n:
		await process_frame


func snap(id: String) -> void:
	if no_snapshots or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := out.path_join(id + ".png")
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
	root.push_input(e, true)


func move_to(pos: Vector2, steps := 6) -> void:
	var start := cursor
	for i in steps:
		var u := (i + 1.0) / steps
		position_mouse(start.lerp(pos, smoothstep(0, 1, u)))
		await process_frame


func press(value: bool, button := MOUSE_BUTTON_LEFT) -> void:
	if button == MOUSE_BUTTON_LEFT:
		down = value
	var e := InputEventMouseButton.new()
	e.position = cursor
	e.global_position = cursor
	e.pressed = value
	e.button_index = button
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e, true)


func click(pos: Vector2, steps := 4) -> void:
	await move_to(pos, steps)
	press(true)
	await frames(3)
	press(false)
	await frames(5)


func perform_play(move: Array, still := "", pace := 6) -> void:
	var stage = app.screen
	var from: Vector2 = stage.where(move[1])
	if move.size() == 4:
		await move_to(from, pace)
		press(true)
		await frames(3)
		var n: int = mini(stage.state.stage.size() + 1, app.db.rules.stage_size)
		await move_to(stage.Formation.stage(move[3], n), pace + 3)
		await frames(pace)
		if still != "":
			await snap(still)
		press(false)
		await frames(6)
	else:
		await click(from, pace)
		if move[2] != 0:
			await click(stage.where(move[2]), pace + 2)


func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e, true)
	await process_frame
	var up := e.duplicate()
	up.pressed = false
	root.push_input(up, true)
	await frames(3)


func run() -> void:
	app.request_exit()
