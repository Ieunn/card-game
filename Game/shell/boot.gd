extends Control

const Concert = preload("res://Adapters/Concert.cs")
const Songbook = preload("res://presentation/songbook.gd")
const Sound = preload("res://presentation/sound.gd")
const Surface = preload("res://ui/shared/surface.gd")
const Home = preload("res://ui/shell/home.gd")
const Modal = preload("res://ui/shell/modal.gd")
const Finale = preload("res://ui/shell/finale.gd")
const Library = preload("res://ui/collection/library.gd")
const Lineup = preload("res://ui/collection/lineup.gd")
const Shop = preload("res://ui/collection/shop.gd")
const Playback = preload("res://ui/stage/playback.gd")
const Desk = preload("res://ui/stage/desk.gd")

var services = Concert.new()
var ui := Surface.new()
var screen
var previous := ""
var lesson_next := ""
var testing := false
var debug_seed := -1
var save_path := ""
var local_cache := ""
var data_root := ""
var link_path := ""
var db:
	get: return ui.db
var gig:
	get: return ui.gig
var overlay:
	get: return ui.overlay
var link:
	get: return ui.link
var exiting: bool:
	get: return ui.exiting


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_fit()
	ui.navigate.connect(action)
	if not testing:
		if save_path == "":
			save_path = "user://player.json"
		if local_cache == "":
			local_cache = "user://seat.json"
		link_path = Concert.ContentPath().path_join("online.json")
	services.Start(data_root, save_path, link_path, local_cache)
	_present()
	if ui.prefs.fullscreen and not testing:
		get_window().mode = Window.MODE_FULLSCREEN
	if OS.is_stdout_verbose():
		print("Encore home ready ", Time.get_ticks_msec(), " ms, rules ", db.signature)


func _present() -> void:
	if ui.sound:
		clear(ui.sound)
	ui.player = services.Player
	ui.prefs = ui.player.Options
	ui.db = Songbook.new(services.Presentation, ui.prefs.language)
	ui.link = services.Online
	if link:
		link.Problem.connect(_network_error)
	get_window().title = db.say("title")
	ui.sound = Sound.new()
	add_child(ui.sound)
	ui.sound.setup(ui.prefs, db.mix, db.folder)
	home()


func _fit() -> void:
	var win := get_window()
	win.min_size = Vector2i(960, 540)
	if (
		testing
		or DisplayServer.get_name() == "headless"
		or win.mode != Window.MODE_WINDOWED
		or "--resolution" in OS.get_cmdline_args()
	):
		return
	var room := DisplayServer.screen_get_usable_rect(win.current_screen)
	var px := mini(100, mini((room.size.x - 28) / 16, (room.size.y - 62) / 9))
	if px < 100:
		win.size = Vector2i(16, 9) * maxi(60, px)
		win.position = room.get_center() - win.size / 2 + Vector2i(0, 10)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		request_exit()


func request_exit(code := 0) -> void:
	if exiting:
		return
	ui.exiting = true
	set_process(false)
	get_viewport().gui_disable_input = true
	services.Shutdown()
	_save_notice()
	await ui.sound.shutdown()
	get_tree().quit(code)


func _exit_tree() -> void:
	if not exiting:
		services.Shutdown()


func clear(node) -> void:
	if is_instance_valid(node) and node.get_parent() == self:
		remove_child(node)
		node.queue_free()


func replace(node) -> void:
	dismiss()
	clear(screen)
	screen = node
	add_child(node)
	screen.setup(ui)
	screen.build()


func _leave_match() -> void:
	if gig and gig.mode == "online":
		link.Leave()
	ui.gig = null


func home() -> void:
	_leave_match()
	if link and link.Match:
		_stage(link.Match)
	else:
		replace(Home.new(screen == null))


func _stage(session) -> void:
	ui.gig = Playback.new(session)
	gig.completed.connect(finish_show)
	replace(Desk.new())
	gig.bind(screen)


func _try_live() -> void:
	if not link or not link.Match or overlay or gig:
		return
	if screen is Lineup and screen.online:
		if screen.paired(link.Match):
			return
	elif screen is not Home:
		return
	_stage(link.Match)


func _network_error(reason: String) -> void:
	if screen is Lineup and screen.online:
		screen.fail(reason)
		if link.Match:
			link.Leave()


func _setup(online: bool) -> void:
	_leave_match()
	replace(Library.new() if ui.player.Bands.is_empty() else Lineup.new(online))


func finish_show() -> void:
	match gig.mode:
		"lesson": modal("graduation")
		"online": modal("live_end")
		_: modal("result")


func modal(kind: String, back_to := "") -> void:
	var same: bool = overlay != null and (overlay.kind == kind or overlay.kind == "show.decks")
	if screen:
		screen.allow_focus(false)
	clear(overlay)
	previous = back_to
	ui.overlay = Finale.new() if kind in ["live_end", "result", "graduation"] else Modal.new()
	overlay.z_index = 300
	add_child(overlay)
	overlay.setup(ui)
	overlay.immediate = same
	if kind in ["swap_lead", "pick_lead"]:
		overlay.editor = screen.editor
		overlay.requested_lead = screen.requested_lead
	overlay.build(kind)


func dismiss() -> void:
	clear(overlay)
	ui.overlay = null
	if screen:
		screen.allow_focus(true)
	previous = ""


func go_back() -> void:
	if previous != "":
		modal(previous)
	elif overlay != null and overlay.kind in ["result", "live_end"]:
		home()
	elif overlay != null and overlay.kind == "graduation":
		action("graduate")
	else:
		dismiss()
		if gig and gig.mode == "online":
			screen.controls()


func _save_notice() -> void:
	var error: String = services.SaveError()
	if error.is_empty():
		return
	push_warning(error)
	var warning := AcceptDialog.new()
	warning.title = db.say("title")
	warning.dialog_text = db.say("save.error")
	add_child(warning)
	warning.confirmed.connect(warning.queue_free)
	warning.popup_centered()


func _process(dt: float) -> void:
	if services.Tick(dt, screen is Home and not overlay):
		_present()
	_save_notice()
	_try_live()
	if gig and (not overlay or gig.mode == "online"):
		var elapsed: float = minf(dt, .15) * gig.get_speed()
		screen.step(elapsed)
		gig.tick(elapsed)


func action(key: String) -> void:
	var cmd := key.get_slice(":", 0)
	var val := key.get_slice(":", 1)
	match cmd:
		"online", "training":
			if ui.player.Graduated:
				_setup(cmd == "online")
			else:
				lesson_next = cmd
				_stage(services.Lesson())
		"skip", "graduate":
			ui.player.Graduate()
			_setup(lesson_next == "online")
		"store":
			replace(Shop.new())
		"online.again":
			_setup(true)
			if screen is Lineup:
				screen.begin_search()
		"resign":
			modal("resign", "pause")
		"quit.online":
			dismiss()
			if link.State == "returning":
				home()
			else:
				link.Resign()
		"play", "new", "again":
			_stage(services.Play(false, debug_seed))
		"resume":
			_stage(services.Resume())
		"repeat":
			_stage(services.Repeat(gig.session))
		"menu":
			home()
		"pause_menu":
			modal("pause")
		"profile":
			modal("profile")
		"undo":
			dismiss()
			gig.undo()
		"speed":
			_setting("pace")
		"deck", "settings", "replace", "pick_lead", "discard", "erase.set", "empty", "swap_lead":
			modal(cmd, overlay.kind if overlay else "")
		"show.decks":
			modal("show.decks", "live_end" if gig.mode == "online" else "result")
		"remix":
			var draft = ui.player.Import(gig.session, int(val))
			_leave_match()
			replace(Library.new())
			screen.from_match(draft)
		"collection":
			_leave_match()
			replace(Library.new())
		"confirm_clear", "confirm_erase", "confirm_discard", "singer", "switch_lead":
			dismiss()
			screen.command(cmd, val)
		"close":
			go_back()
		"mute":
			_setting("mute")
		"lang", "volume", "fullscreen", "motion", "pace":
			var back_to := previous
			_setting(val if cmd == "volume" else cmd, int(key.get_slice(":", 2)) if cmd == "volume" else 0)
			modal("settings", back_to)
		"exit":
			request_exit()


func _setting(key: String, delta := 0) -> void:
	ui.player.Setting(key, delta)
	ui.prefs = ui.player.Options
	ui.sound.prefs = ui.prefs
	match key:
		"music", "effects", "mute":
			ui.sound.sync()
		"lang":
			db.locale = ui.prefs.language
			get_window().title = db.say("title")
			if not gig:
				home()
		"fullscreen":
			if not testing:
				get_window().mode = Window.MODE_FULLSCREEN if ui.prefs.fullscreen else Window.MODE_WINDOWED
	screen.apply_setting(key)


func _input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo or exiting:
		return
	if e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if overlay:
			go_back()
		elif gig:
			if not screen.cancel():
				action("pause_menu")
		elif screen is Library or screen is Lineup:
			screen.back()
		elif screen is Shop:
			home()
		return


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo():
		return
	var key = e.keycode
	if key == KEY_F11 or (key == KEY_ENTER and e.alt_pressed):
		_setting("fullscreen")
		if overlay and overlay.kind == "settings":
			modal("settings", previous)
	elif not overlay and not screen is Library and not screen is Lineup:
		if key == KEY_M:
			action("mute")
		elif gig:
			screen.key_input(key)
		elif key == KEY_ENTER and screen is Home:
			action("online")
