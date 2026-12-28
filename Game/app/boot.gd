extends Control

const Show = preload("res://core/show.gd")
const Catalog = preload("res://content/catalog.gd")
const Profile = preload("res://app/profile.gd")
const Sound = preload("res://app/sound.gd")
const Home = preload("res://ui/home.gd")
const Desk = preload("res://ui/desk.gd")
const Modal = preload("res://ui/modal.gd")
const Library = preload("res://ui/library.gd")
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
var rival_page := 0
var previous := ""
var debug_seed := -1
var features := []
var feature_index:=0
var feature:Dictionary:
	get: return {} if features.is_empty() else features[feature_index]
var exiting := false


func _ready() -> void:
	get_tree().auto_accept_quit=false
	db=Catalog.new()
	profile=Profile.new(db,not testing)
	db.locale=profile.language
	_load_features()
	_fit()
	get_window().title=db.say("title")
	if profile.fullscreen and not testing: get_window().mode=Window.MODE_FULLSCREEN
	sound=Sound.new()
	add_child(sound)
	sound.setup(profile,db.mix,db.folder)
	Ink.warm(db)
	home()


func _load_features() -> void:
	var data=Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/feature.json")))
	if not data is Dictionary: return
	for key in data:
		var t=data[key]
		if not Show.valid_header(db,t) or not t.get("start") is int: continue
		var s=Show.new(db,t)
		if not s.restore(t) or s.table.winner<0 or t.start<1 or t.start>=s.moves.size(): continue
		var at:Dictionary=s.history[t.start]
		if at.side==0:
			t.round=at.hearts.duplicate()
			features.append(t)


func _fit() -> void:
	var win:=get_window()
	win.min_size=Vector2i(960,540)
	if testing or DisplayServer.get_name()=="headless" or win.mode!=Window.MODE_WINDOWED or "--resolution" in OS.get_cmdline_args(): return
	var room:=DisplayServer.screen_get_usable_rect(win.current_screen)
	var px:=mini(100,mini((room.size.x-28)/16,(room.size.y-62)/9))
	if px<100:
		win.size=Vector2i(16,9)*maxi(60,px)
		win.position=room.get_center()-win.size/2+Vector2i(0,10)


func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready(): request_exit()


func request_exit(code:=0) -> void:
	if exiting: return
	exiting=true
	profile.save()
	set_process(false)
	set_process_input(false)
	set_process_unhandled_key_input(false)
	get_viewport().gui_disable_input=true
	await sound.shutdown()
	get_tree().quit(code)


func clear(node) -> void:
	if is_instance_valid(node) and node.get_parent()==self:
		remove_child(node)
		node.queue_free()


func replace(node) -> void:
	dismiss()
	clear(screen)
	screen=node
	add_child(node)
	screen.setup(self)
	screen.build()


func home() -> void:
	gig=null
	replace(Home.new())
	sound.play(db.mix.menu)


func enter(how:String,ticket:Dictionary={},restore:=false,keep_other:=false) -> void:
	if ticket.is_empty():
		var code:=debug_seed if debug_seed>=0 else randi_range(1,9900000)
		var rival=profile.rivals().get(profile.opponent,"")
		ticket=Show.pairing(db,code,profile.band,profile.level,rival,profile.next_first if how=="play" else code%2,profile.rival_lead)
		if how=="play" and not keep_other: profile.next_first=1-profile.next_first
	gig=Conductor.new(self,how,ticket,restore,not keep_other)
	replace(Desk.new())
	gig.bind(screen)
	sound.play(db.mix.shows[ticket.seed%db.mix.shows.size()])


func finish_show() -> void:
	modal("result")
	var win:bool = gig.show.table.winner==0 or not gig.personal
	sound.fx("crowd",1 if win else -4)
	sound.fx("fanfare" if win else "miss")


func modal(kind:String,back_to:="") -> void:
	var same:bool=overlay!=null and overlay.kind==kind
	if screen: screen.allow_focus(false)
	clear(overlay)
	previous=back_to
	overlay=Modal.new()
	overlay.z_index=300
	add_child(overlay)
	overlay.setup(self)
	overlay.immediate=same
	overlay.build(kind)


func dismiss() -> void:
	clear(overlay)
	overlay=null
	if screen: screen.allow_focus(true)
	previous=""


func go_back() -> void:
	if previous!="": modal(previous)
	elif overlay!=null and overlay.kind=="result": home()
	else: dismiss()


func _toggle_fullscreen() -> void:
	profile.fullscreen=not profile.fullscreen
	if not testing: get_window().mode=Window.MODE_FULLSCREEN if profile.fullscreen else Window.MODE_WINDOWED
	profile.save()


func _process(dt:float) -> void:
	if gig and not overlay and not exiting:
		var elapsed:float=minf(dt,.15)*gig.get_speed()
		if not gig.paused: screen.step(elapsed)
		else: screen.inspect()
		gig.tick(elapsed)


func action(key:String) -> void:
	var cmd:=key.get_slice(":",0)
	var val:=key.get_slice(":",1)
	match cmd:
		"play","new": enter("play")
		"resume": enter("play",profile.ongoing,true)
		"again": enter("play" if gig.personal else "watch",{},false,not gig.autosave and not profile.ongoing.is_empty())
		"repeat": enter("play",gig.show.header,false,not gig.autosave or (gig.spectating() and not profile.ongoing.is_empty()))
		"highlight":
			var hit:Dictionary = overlay.highlight
			dismiss()
			gig.reprise(hit)
		"rewatch":
			var replay:Dictionary=gig.show.ticket()
			replay.watching=not gig.personal
			enter("replay",replay)
		"record": enter("replay",profile.shows[int(val)])
		"watch":
			page=0
			modal("watch")
		"more":
			page=int(val)
			modal("watch")
		"prev_show","next_show":
			feature_index=posmod(feature_index+(1 if cmd=="next_show" else -1),features.size())
			modal("watch")
		"featured": enter("replay",feature)
		"swap":
			var cut:=feature.duplicate(true)
			cut.moves.resize(cut.start)
			enter("play",cut,true,not profile.ongoing.is_empty())
		"retry":
			var cut:Dictionary=gig.show.ticket()
			cut.moves.resize(gig.show.last_play(0,true))
			enter("play",cut,true,not gig.autosave)
		"new_watch": enter("watch")
		"menu": home()
		"pause_menu":
			if gig.mode=="spotlight": gig.return_to_result()
			else: modal("pause")
		"pause":
			gig.paused=not gig.paused
			screen.controls()
		"stepback","stepnext": gig.replay_move(1 if cmd=="stepnext" else -1)
		"take": gig.take()
		"undo":
			dismiss()
			gig.undo()
		"speed": gig.speed_up()
		"level":
			rival_page=maxi(0,floori(profile.rivals().keys().find(profile.opponent)/6.0))
			modal("level")
		"rival_page","rival_next":
			rival_page=int(val)
			modal("level")
		"deck","guide","settings","replace","pick_lead","discard","erase.set","empty":
			modal(cmd,overlay.kind if overlay else "")
		"show.decks": modal("show.decks","result")
		"remix":
			var band:Dictionary=gig.show.header.bands[int(val)].duplicate(true)
			gig=null
			replace(Library.new())
			screen.from_recording(band)
		"collection":
			gig=null
			replace(Library.new())
		"confirm_clear","confirm_erase","confirm_discard","singer":
			dismiss()
			screen.command(cmd,val)
		"level_select","opponent","rival_lead":
			if cmd=="level_select": profile.level=val
			elif cmd=="rival_lead": profile.rival_lead=val
			else: profile.opponent=val
			profile.save()
			screen.queue_redraw()
			modal("level")
		"close": go_back()
		"mute":
			profile.muted=not profile.muted
			profile.save()
			sound.sync()
			_update_mute()
		"lang","volume","fullscreen","motion","pace": _settings(key)
		"exit": request_exit()


func _update_mute() -> void:
	if screen.actions.has("mute"):
		var b=screen.actions.mute
		b.icon="silent" if profile.muted else "vol"
		b.tooltip_text=db.say("unmute" if profile.muted else "mute")
		b.accessibility_name=b.tooltip_text
		b.queue_redraw()


func _settings(key:String) -> void:
	var back_to:=previous
	match key.get_slice(":",0):
		"lang":
			profile.language="en" if db.locale=="zh_CN" else "zh_CN"
			db.locale=profile.language
			get_window().title=db.say("title")
			if gig: screen.localize()
			else: home()
		"volume":
			var k:=key.get_slice(":",1)
			profile.set(k,snappedf(clampf(profile.get(k)+float(key.get_slice(":",2)),0,1),.1))
			profile.muted=false
			sound.sync()
			_update_mute()
		"fullscreen": _toggle_fullscreen()
		"motion": profile.reduced=not profile.reduced
		"pace":
			profile.speed=(profile.speed+1)%db.rules.speeds.size()
			if gig:
				gig.speed=profile.speed
				screen.controls()
	profile.save()
	modal("settings",back_to)


func _input(e:InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo or exiting: return
	if e.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if overlay: go_back()
		elif gig:
			if not screen.cancel(): action("pause_menu")
		elif screen is Library: screen.back()
		return
	if overlay or not gig or not gig.spectating() or gig.finished: return
	if e.keycode in [KEY_SPACE,KEY_LEFT,KEY_RIGHT]:
		get_viewport().set_input_as_handled()
		screen.key_input(e.keycode)


func _unhandled_key_input(e:InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	var key=e.keycode
	if key==KEY_F11 or (key==KEY_ENTER and e.alt_pressed):
		_toggle_fullscreen()
		if overlay and overlay.kind=="settings": modal("settings",previous)
	elif not overlay and not screen is Library:
		if key==KEY_M: action("mute")
		elif key==KEY_F1: action("guide")
		elif gig: screen.key_input(key)
		elif key==KEY_ENTER: action("play" if profile.ongoing.is_empty() else "resume")


func _exit_tree() -> void:
	if profile and not exiting: profile.save()
