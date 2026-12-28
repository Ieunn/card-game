extends RefCounted

const Show = preload("res://core/show.gd")

var app
var db
var show
var view
var mode := "play"
var personal := false
var film: Array = []
var cursor := 0
var waiting := 0.0
var paused := false
var state := "setup"
var current_time := 0.0
var speed := 0
var finished := false
var recorded := false
var announced := false
var autosave := true
var concert := {}


func _init(root, how:String, seed_value:int, opponent:String, opening:bool, ticket:Dictionary, deal:Dictionary) -> void:
	app = root
	db = root.db
	mode = how
	personal = mode=="play" or (mode=="replay" and not ticket.get("watching",true))
	speed = app.profile.speed
	show = Show.new(db,seed_value,opponent,opening,deal)
	if mode == "replay":
		film = ticket.songs.duplicate(true)
	elif ticket.has("songs"):
		show.restore(ticket)


func get_speed() -> float:
	return float(db.rules.speeds[speed])


func spectating() -> bool:
	return mode != "play"


func human() -> bool:
	return not spectating() and show.table.side == 0


func bind(desk) -> void:
	view = desk
	_new_song(true)


func _new_song(immediate := false) -> void:
	cursor = 0
	announced = false
	state = "setup"
	view.deal(immediate)
	if show.table.winner >= 0:
		_end()
		return
	state = "idle" if human() else "think"
	waiting = db.tempo.think_watch if spectating() else db.tempo.think
	if immediate:
		waiting += db.tempo.intro
		if show.table.turn==0 and not human() and not spectating(): waiting += db.tempo.opening
	_save_turn()
	view.controls()


func _save_turn() -> void:
	if not spectating() and autosave:
		app.profile.ongoing = show.ticket()
		app.profile.debut = false
		app.profile.save()


func play_card(index: int, slot: int) -> void:
	if state != "idle" or not human() or not show.begin(index,slot):
		return
	waiting = 0.0
	state = "animate"
	view.reset_input()
	view.controls()


func choose(id: String) -> void:
	if state == "ask" and human() and show.song.choose(id):
		state = "animate"
		view.hide_offer()
		waiting = 0


func tick(dt:float) -> void:
	if paused or app.overlay or finished:
		return
	current_time += dt
	waiting -= dt
	if waiting > 0 or state in ["idle","ask"]:
		return
	match state:
		"think":
			_decide_move()
		"animate":
			_step()
		"consider":
			_decide_pick()
		"land":
			_commit()
		"ending":
			if mode=="spotlight": return_to_result()
			else: _end()


func _decide_move() -> void:
	var turn: int = show.table.turn
	if not (turn < film.size() and show.begin(film[turn].index, film[turn].seat)):
		var move: Array = show.bands[show.table.side].plan(show.table)
		show.begin(move[0],move[1])
	state = "animate"
	if spectating():
		announced = true
		view.plan(show.song.index,show.song.seat)
		waiting = db.tempo.anticipate


func _step() -> void:
	var song = show.song
	if announced:
		announced = false
		view.reset_input()
	if cursor >= song.events.size():
		if not song.done:
			view.offer(song.prompt, human())
			state = "ask" if human() else "consider"
			waiting = db.tempo.decide
		return
	var event: Dictionary = song.events[cursor]
	if event.type=="finish" and view.take_bow():
		waiting = db.tempo.bow
		return
	cursor += 1
	var awards := []
	var invites := []
	if event.type == "points":
		awards.append(event)
	while cursor < song.events.size() and song.events[cursor].type in ["points","invite"]:
		var extra: Dictionary = song.events[cursor]
		if extra.type == "points":
			awards.append(extra)
		else:
			invites.append(extra.id)
		cursor += 1
	waiting = view.perform(event,awards,invites)
	if event.type == "finish":
		state = "land"


func _decide_pick() -> void:
	var song = show.song
	var turn: int = show.table.turn
	var id := ""
	if turn < film.size() and song.choices.size() < film[turn].choices.size():
		id = film[turn].choices[song.choices.size()]
	if not song.choose(id):
		song.choose(show.bands[show.table.side].choose(song))
	state = "animate"


func _commit() -> void:
	if not show.commit():
		return
	if mode == "watch" and film.size() < show.table.turn:
		film.append(show.logbook.back())
	if mode=="spotlight" or show.table.winner >= 0:
		if mode!="spotlight": _wrap_up()
		view.freeze_buttons()
		waiting = db.tempo.finale
		state = "ending"
	else:
		_new_song()


func _wrap_up() -> void:
	if recorded:
		return
	if not spectating() and autosave:
		app.profile.ongoing = {}
	if mode != "replay":
		app.profile.record(show,spectating())
	recorded = true
	app.profile.save()


func _end() -> void:
	state = "end"
	finished = true
	_wrap_up()
	app.finish_show()


# Keep the completed show untouched while a single song is playing.
func reprise(at:int) -> void:
	if not finished or at<0 or at>=show.logbook.size(): return
	var t:Dictionary = show.ticket()
	var clip = Show.new(db,t.seed,t.rival,t.opening,t)
	var inputs:Array = t.songs.duplicate(true)
	t.songs.resize(at)
	if not clip.restore(t):
		app.modal("result")
		return
	concert = {"show":show,"film":film,"mode":mode}
	mode = "spotlight"
	film = inputs
	show = clip
	view.show = clip
	paused = false
	finished = false
	view.header()
	_new_song(true)


func return_to_result() -> void:
	if concert.is_empty(): return
	show = concert.show
	film = concert.film
	mode = concert.mode
	concert = {}
	paused = false
	announced = false
	finished = true
	state = "end"
	view.show = show
	view.header()
	view.deal(true,true)
	view.freeze_buttons()
	app.modal("result")


func speed_up() -> void:
	speed = (speed+1) % db.rules.speeds.size()
	app.profile.speed = speed
	app.profile.save()
	view.controls()


func replay_move(offset:int) -> void:
	if not spectating() or finished or mode=="spotlight":
		return
	paused = true
	var turn: int = show.table.turn
	if offset < 0:
		if not show.song and turn == 0:
			view.controls()
			return
		show.rewind(turn if show.song else maxi(0,turn-1))
	else:
		show.rewind(turn)
		if turn < film.size():
			if not show.perform(film[turn]):
				return
		else:
			show.autoplay()
			film.append(show.song.record())
		show.commit()
	_new_song(true)


func take() -> void:
	if finished or mode=="spotlight":
		return
	paused = false
	mode = "play"
	personal = true
	autosave = app.profile.ongoing.is_empty()
	recorded = false
	film.clear()
	if human() and state=="consider" and show.song and not show.song.prompt.is_empty():
		state = "ask"
		waiting = 0
		_save_turn()
		view.hide_offer()
		view.offer(show.song.prompt,true)
		view.controls()
		return
	show.rewind(show.table.turn)
	_new_song(true)


func can_undo() -> bool:
	if spectating() or finished or show.table.winner >= 0:
		return false
	return (human() and show.song != null) or show.last_player_turn()>=0


func undo() -> void:
	if not can_undo():
		return
	var turn: int = show.table.turn if human() and show.song!=null else show.last_player_turn()
	paused = false
	show.rewind(turn)
	_new_song(true)
