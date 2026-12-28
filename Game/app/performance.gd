extends RefCounted

const Show = preload("res://core/show.gd")
const Resolve = Show.Resolve
var app
var view
var db
var show
var mode := ""
var personal := false
var autosave := true
var finished := false
var paused := false
var speed := 0
var state := ""
var waiting := 0.0
var film := []
var frames := []
var concert := {}
var stop_at := -1
var archived := false
var taking := false


func _init(root, how: String, ticket: Dictionary, resume: bool, can_store: bool) -> void:
	app = root
	db = root.db
	if not ticket.is_empty():
		show = Show.new(db, ticket)
	mode = how
	autosave = can_store
	personal = mode == "play" or (mode == "replay" and not ticket.get("watching", true))
	speed = app.profile.speed
	if mode == "replay":
		film = ticket.moves.duplicate(true)
	if resume:
		show.restore(ticket)


func spectating() -> bool:
	return mode in ["watch", "replay", "spotlight"]


func human() -> bool:
	return mode in ["play", "lesson"] and (show.table.opening or show.table.side == 0)


func get_speed() -> float:
	return float(db.rules.speeds[speed])


func keep(mulligan: Array) -> void:
	play(["open", mulligan, show.bots[1].mulligan(show.table, 1)])


func _snapshot() -> Dictionary:
	return Resolve.view(show.table)


func _plan() -> Array:
	return show.plan()


func bind(board) -> void:
	view = board
	view.reset(_snapshot())
	_ready_action(true)


func _ready_action(initial := false) -> void:
	waiting = 0
	if mode == "spotlight" and show.moves.size() >= stop_at:
		state = "end"
		waiting = db.tempo.finale
		return
	if show.table.winner >= 0:
		state = "end"
		waiting = db.tempo.finale
		return
	if taking:
		taking = false
		mode = "play"
		personal = true
		autosave = app.profile.ongoing.is_empty()
		film = []
		view.reset(_snapshot())
	state = "idle" if human() else "think"
	if not human():
		waiting = db.tempo.think + db.tempo.start * int(initial)
	if not spectating() and autosave:
		_save()
	view.ready_action()


func _save() -> void:
	app.profile.ongoing = show.ticket() if show.table.winner < 0 else {}
	app.profile.save()


func play(m: Array) -> bool:
	if state != "idle" or not human() or finished or app.overlay:
		return false
	return _perform(m)


func _perform(m: Array) -> bool:
	if not show.act(m, true):
		return false
	frames = show.clips
	state = "animate"
	waiting = 0.0
	if mode == "watch" and film.size() < show.moves.size():
		film.append(m)
	view.begin_move(m)
	if not spectating() and autosave:
		if show.table.winner >= 0:
			_archive()
		else:
			_save()
	_advance()
	return true


func _advance() -> void:
	while not frames.is_empty() and waiting <= 0.0:
		var e: Dictionary = frames.pop_front()
		waiting = view.perform(e)
	if frames.is_empty() and waiting <= 0.0:
		view.settle(_snapshot())
		_ready_action()


func tick(dt: float) -> void:
	if paused or finished or (app.overlay and mode != "online") or state == "idle":
		return
	waiting = maxf(0, waiting - dt)
	if waiting > 0:
		return
	match state:
		"think":
			var n: int = show.moves.size()
			var m: Array = film[n] if n < film.size() else _plan()
			if not _perform(m):
				push_error("Invalid replay move " + str(n))
		"animate":
			_advance()
		"end":
			if mode == "spotlight":
				return_to_result()
			else:
				_archive()
				finished = true
				app.finish_show()


func _archive() -> void:
	if archived or mode in ["replay", "spotlight"] or show.table.winner < 0:
		return
	if mode == "play" and autosave:
		app.profile.ongoing = {}
	app.profile.record(show, spectating())
	app.profile.save()
	archived = true


func can_undo() -> bool:
	return mode in ["play", "lesson"] and not finished and show.table.winner < 0 and show.last_play() >= 1


func undo() -> void:
	if not can_undo():
		return
	var at: int = show.last_play()
	if show.moves[at][0] == "pass" and at > 1 and show.history[at - 1].side == 0:
		at -= 1
	show.rewind(at)
	frames = []
	view.reset(_snapshot())
	_ready_action()


func take() -> void:
	if finished or mode == "spotlight" or show.table.winner >= 0:
		return
	paused = false
	taking = true
	if state == "think":
		_ready_action()
	else:
		view.controls()


func replay_move(offset: int) -> void:
	if not spectating() or mode == "spotlight" or finished:
		return
	paused = true
	frames = []
	var n: int = show.moves.size()
	if offset < 0:
		show.rewind(maxi(0, n - 1))
	elif show.table.winner < 0:
		var m: Array = film[n] if n < film.size() else _plan()
		if not show.act(m):
			return
		if n >= film.size():
			film.append(m)
	view.reset(_snapshot())
	_ready_action()


func speed_up() -> void:
	speed = (speed + 1) % db.rules.speeds.size()
	app.profile.speed = speed
	app.profile.save()
	view.controls()


func reprise(hit: Dictionary) -> void:
	if not finished or hit.start >= hit.end:
		return
	var clip = Show.new(db, show.header)
	if not clip.restore(show.ticket(), hit.start):
		return
	concert = {"show": show, "mode": mode, "film": film}
	film = show.moves.duplicate(true)
	show = clip
	mode = "spotlight"
	stop_at = hit.end
	frames = []
	paused = false
	finished = false
	view.header()
	view.reset(_snapshot())
	_ready_action(true)


func return_to_result() -> void:
	if concert.is_empty():
		return
	show = concert.show
	mode = concert.mode
	film = concert.film
	concert = {}
	frames = []
	finished = true
	paused = false
	view.header()
	view.reset(_snapshot())
	app.modal("result")
