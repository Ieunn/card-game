extends Control

const Show = preload("res://core/show.gd")
const Catalog = preload("res://content/catalog.gd")
const Profile = preload("res://app/profile.gd")
const Sound = preload("res://app/sound.gd")
const Home = preload("res://ui/home.gd")
const Desk = preload("res://ui/desk.gd")
const Modal = preload("res://ui/modal.gd")
const Conductor = preload("res://app/performance.gd")
const Ink = preload("res://ui/ink.gd")

var db
var profile
var screen
var overlay
var gig
var sound
var testing := false
var page := 0
var previous := ""
var debug_seed := -1
var features := {}
var feature: Dictionary:
	get:
		return features.get(profile.rival,{})
var exiting := false


func _ready() -> void:
	get_tree().auto_accept_quit = false
	db = Catalog.new()
	profile = Profile.new(db,not testing)
	_load_features()
	db.locale = profile.language
	_fit_window()
	get_window().title = db.say("title")
	if profile.fullscreen and not testing:
		get_window().mode = Window.MODE_FULLSCREEN
	sound = Sound.new()
	add_child(sound)
	sound.setup(profile,db.mix,db.folder)
	Ink.warm(db)
	home()


func _load_features() -> void:
	var reel = Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/feature.json")))
	if not reel is Dictionary: return
	for key in reel:
		var rec = reel[key]
		if not rec is Dictionary or not Show.valid_ticket(db,rec) or rec.rival!=key:
			continue
		if not rec.get("start") is int or rec.start<0 or rec.start>=rec.songs.size():
			continue
		var show = Show.new(db,rec.seed,key,rec.opening,rec)
		if not show.restore(rec) or show.table.winner<0: continue
		var at:Dictionary = show.snapshots[rec.start]
		if at.side!=0: continue
		rec.round = at.hearts.duplicate()
		features[key] = rec


func _fit_window() -> void:
	var win := get_window()
	win.min_size = Vector2i(960,540)
	if testing or DisplayServer.get_name()=="headless" or win.mode!=Window.MODE_WINDOWED or "--resolution" in OS.get_cmdline_args():
		return
	var room := DisplayServer.screen_get_usable_rect(win.current_screen)
	var scale_px := mini(100,mini((room.size.x-28)/16,(room.size.y-62)/9))
	if scale_px < 100:
		win.size = Vector2i(16,9)*maxi(60,scale_px)
		win.position = room.get_center()-win.size/2+Vector2i(0,10)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		request_exit()


func request_exit(code := 0) -> void:
	if exiting: return
	exiting = true
	profile.save()
	set_process(false)
	set_process_input(false)
	set_process_unhandled_key_input(false)
	get_viewport().gui_disable_input = true
	await sound.shutdown()
	get_tree().quit(code)


func clear(node) -> void:
	if is_instance_valid(node) and node.get_parent() == self:
		remove_child(node)
		node.queue_free()


func replace(node) -> void:
	dismiss()
	clear(screen)
	screen = node
	add_child(screen)
	screen.setup(self)


func home() -> void:
	gig = null
	replace(Home.new())
	screen.build()
	sound.play(db.mix.menu)


func enter(mode: String, ticket: Dictionary = {}, same: bool = false, seed_override := -1) -> void:
	var code := seed_override if seed_override >= 0 else (debug_seed if debug_seed >= 0 else int(randi()%9999999)+1)
	var rival: String = profile.rival
	var debut: bool = mode=="play" and profile.debut and db.rules.first_show.enabled
	var protect: bool = not profile.ongoing.is_empty() and (ticket.has("start") or (gig and (gig.spectating() or not gig.autosave)))
	var deal := {}
	if ticket.has("seed"):
		deal = ticket
		code = ticket.seed
		rival = ticket.rival
		debut = ticket.opening
	elif mode=="play" and db.rules.alternate:
		deal.first = profile.next_first
		if not protect: profile.next_first = 1-profile.next_first
	gig = Conductor.new(self,mode,code,rival,debut,{} if same else ticket,deal)
	gig.autosave = not protect
	replace(Desk.new())
	screen.build()
	gig.bind(screen)
	sound.play(db.mix.shows[code%db.mix.shows.size()])


func finish_show() -> void:
	modal("result")
	sound.fx("crowd",2 if gig.show.table.winner == 0 else -4)
	if gig.show.table.winner==2:
		sound.fx("claps")
	elif gig.show.table.winner == 0 or gig.spectating():
		sound.fx("fanfare",1)
	else:
		sound.fx("miss")


func modal(kind: String, back_to := "") -> void:
	var same:bool = overlay != null and overlay.kind == kind
	if screen: screen.allow_focus(false)
	clear(overlay)
	previous = back_to
	overlay = Modal.new()
	overlay.z_index = 300
	add_child(overlay)
	overlay.setup(self)
	overlay.immediate = same
	overlay.build(kind)


func dismiss() -> void:
	clear(overlay)
	overlay = null
	if screen: screen.allow_focus(true)
	previous = ""


func _back() -> void:
	if previous != "":
		modal(previous)
	elif overlay != null and overlay.kind == "result":
		home()
	else:
		dismiss()


func _toggle_fullscreen() -> void:
	profile.fullscreen = not profile.fullscreen
	if not testing:
		get_window().mode = Window.MODE_FULLSCREEN if profile.fullscreen else Window.MODE_WINDOWED
	profile.save()


func _process(dt: float) -> void:
	if gig and not overlay and not exiting:
		var elapsed: float = minf(dt,.15)*gig.get_speed()
		if not gig.paused:
			screen.step(elapsed)
		else:
			screen.backstage.inspect()
		gig.tick(elapsed)


func action(key:String) -> void:
	var command := key.get_slice(":",0)
	var value := key.get_slice(":",1)
	match command:
		"play", "new":
			enter("play")
		"resume":
			enter("play",profile.ongoing)
		"again":
			enter("play" if gig.personal else "watch")
		"repeat":
			enter("play",gig.show.ticket(),true)
		"highlight":
			var at: int = overlay.highlight.turn
			dismiss()
			gig.reprise(at)
		"rewatch":
			var replay: Dictionary = gig.show.ticket()
			replay.watching = not gig.personal
			enter("replay",replay)
		"record":
			enter("replay",profile.shows[int(value)])
		"watch":
			page = 0
			if feature.is_empty() and profile.shows.is_empty():
				enter("watch")
			else:
				modal("watch")
		"more":
			page = int(value)
			modal("watch")
		"featured":
			enter("replay",feature)
		"swap":
			var cut:Dictionary = feature.duplicate(true)
			cut.songs.resize(cut.start)
			enter("play",cut)
		"retry":
			var cut:Dictionary = gig.show.ticket()
			var at:int = gig.show.last_player_turn(db.rules.retry_songs)
			cut.songs.resize(maxi(0,at))
			enter("play",cut)
		"new_watch":
			enter("watch")
		"menu":
			home()
		"pause_menu":
			if gig.mode=="spotlight": gig.return_to_result()
			else: modal("pause")
		"pause":
			gig.paused = not gig.paused
			screen.controls()
		"stepback","stepnext":
			gig.replay_move(1 if command == "stepnext" else -1)
		"take":
			gig.take()
		"undo":
			gig.undo()
		"speed":
			gig.speed_up()
		"guide","settings","level","replace","collection":
			page = 0
			modal(command,overlay.kind if overlay else "")
		"opponent":
			profile.rival = value
			profile.save()
			_back()
			if not gig:
				screen.queue_redraw()
		"page":
			page = int(value)
			modal("collection",previous)
		"close":
			_back()
		"mute":
			profile.muted = not profile.muted
			profile.save()
			sound.sync()
			if screen.actions.has("mute"):
				var b = screen.actions.mute
				b.icon = "silent" if profile.muted else "vol"
				b.tooltip_text = db.say("unmute" if profile.muted else "mute")
				b.accessibility_name = b.tooltip_text
				b.queue_redraw()
		"lang","volume","fullscreen","motion","pace":
			match command:
				"lang":
					var lang := "en" if db.locale=="zh_CN" else "zh_CN"
					profile.language = lang
					db.locale = lang
					get_window().title = db.say("title")
					if gig:
						screen.localize()
					else:
						clear(screen)
						screen = Home.new()
						add_child(screen)
						move_child(screen,overlay.get_index())
						screen.setup(self)
						screen.build()
				"volume":
					profile.set(value,snappedf(clampf(float(profile.get(value))+float(key.get_slice(":",2)),0,1),.1))
					profile.muted = false
					sound.sync()
					if screen.actions.has("mute"):
						screen.actions.mute.icon = "vol"
						screen.actions.mute.tooltip_text = db.say("mute")
						screen.actions.mute.queue_redraw()
				"fullscreen":
					_toggle_fullscreen()
				"motion":
					profile.reduced = not profile.reduced
				"pace":
					profile.speed = (profile.speed+1)%db.rules.speeds.size()
					if gig:
						gig.speed = profile.speed
						screen.controls()
			profile.save()
			modal("settings",previous)
		"exit":
			request_exit()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	# A visible tooltip otherwise consumes the first Escape in the GUI pass.
	if event.keycode==KEY_ESCAPE and (overlay or gig):
		get_viewport().set_input_as_handled()
		if overlay:
			_back()
		elif not screen.cancel():
			action("pause_menu")
		return
	if overlay or not gig or not gig.spectating() or gig.finished:
		return
	if event.keycode in [KEY_SPACE,KEY_LEFT,KEY_RIGHT]:
		get_viewport().set_input_as_handled()
		screen.key_input(event.keycode)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var code = event.keycode
	if code == KEY_F11 or (code==KEY_ENTER and event.alt_pressed):
		action("fullscreen") if overlay and overlay.kind == "settings" else _toggle_fullscreen()
	elif not overlay:
		if code == KEY_M:
			action("mute")
		elif code == KEY_F1:
			action("guide")
		elif gig:
			screen.key_input(code)
		elif code == KEY_ENTER:
			action("play" if profile.ongoing.is_empty() else "resume")


func _exit_tree() -> void:
	if profile and not exiting:
		profile.save()
