extends RefCounted

const Show = preload("res://core/show.gd")
var app
var view
var db
var show
var mode := ""
var personal := false
var autosave := true
var finished := false
var speed := 0
var state := ""
var waiting := 0.0
var frames := []
var archived := false


func _init(root, how: String, ticket: Dictionary, can_store: bool) -> void:
	app = root
	db = root.db
	if not ticket.is_empty():
		show = Show.new(db, ticket)
	mode = how
	personal = mode == "play"
	autosave = personal and can_store
	speed = app.profile.speed


func spectating() -> bool:
	return mode == "demo"


func human() -> bool:
	return mode in ["play", "lesson"] and (show.table.opening or show.table.side == 0)


func get_speed() -> float:
	return float(db.rules.speeds[speed])


func keep(mulligan: Array) -> void:
	play(["open", mulligan, db.engine.Mulligan(show.table, 1)])


func _snapshot() -> Dictionary:
	return db.engine.View(show.table)


func _plan() -> Array:
	return show.plan()


func bind(board) -> void:
	view = board
	view.reset(_snapshot())
	_ready_action(true)


func _ready_action(initial := false) -> void:
	waiting = 0
	if show.table.winner >= 0:
		state = "end"
		waiting = db.tempo.finale
		return
	state = "idle" if human() else "think"
	if not human():
		waiting = db.tempo.think + db.tempo.start * int(initial)
	if initial and autosave:
		_save()
	view.ready_action()


func _save() -> void:
	app.profile.ongoing = show.snapshot()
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
	view.begin_move(m)
	if autosave:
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
	if finished or (app.overlay and mode != "online") or state == "idle":
		return
	waiting = maxf(0, waiting - dt)
	if waiting > 0:
		return
	match state:
		"think":
			_perform(_plan())
		"animate":
			_advance()
		"end":
			_archive()
			finished = true
			app.finish_show()


func _archive() -> void:
	if archived or spectating() or show.table.winner < 0:
		return
	if mode == "play" and autosave:
		app.profile.ongoing = {}
	app.profile.record(show, false)
	app.profile.save()
	archived = true


func can_undo() -> bool:
	return mode in ["play", "lesson"] and not finished and show.table.winner < 0 and not show.history.is_empty()


func undo() -> void:
	if not can_undo():
		return
	show.undo()
	if autosave:
		_save()
	frames = []
	view.reset(_snapshot())
	_ready_action()


func speed_up() -> void:
	speed = (speed + 1) % db.rules.speeds.size()
	app.profile.speed = speed
	app.profile.save()
	view.controls()
