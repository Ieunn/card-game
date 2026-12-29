extends RefCounted

signal completed

var session
var view
var mode: String
var state := ""
var waiting := 0.0
var frames := []
var finished := false
var _index := 0
var table: Dictionary:
	get:
		return session.Position
var cause: String:
	get:
		return session.Cause


func _init(source) -> void:
	session = source
	mode = session.Mode


func bind(board) -> void:
	view = board
	view.reset(table)
	_ready_action(true)


func spectating() -> bool:
	return mode == "demo"


func human() -> bool:
	return session.Human


func get_speed() -> float:
	var speeds: Array = view.db.rules.speeds
	var index: int = view.app.prefs.speed
	if mode == "online":
		index = maxi(index, mini(session.Backlog, speeds.size() - 1))
	return speeds[index]


func _ready_action(initial := false) -> void:
	waiting = 0
	if table.winner >= 0 or cause != "":
		state = "end"
		waiting = view.db.tempo.finale if cause not in ["lost", "version", "identity", "config"] else view.db.tempo.disconnect_hold
		return
	if mode == "online" and session.Backlog > 0:
		_next_turn()
		return
	if human():
		state = "idle"
	elif mode == "online":
		state = "peer"
	else:
		state = "think"
		session.Think()
		waiting = maxf(view.db.tempo.think + view.db.tempo.start * int(initial), session.Pause * get_speed())
	view.ready_action()


func play(uid: int, target: int, slot := -1) -> void:
	_sent(session.Play(uid, target, slot))


func pick(id: String) -> void:
	_sent(session.Pick(id))


func pass_turn() -> void:
	_sent(session.Pass())


func keep(indices: Array) -> void:
	_sent(session.Keep(indices))


func _sent(accepted: bool) -> void:
	if not accepted:
		return
	if mode == "online":
		state = "sending"
		view.controls()
	else:
		_next_turn()


func _next_turn() -> void:
	var next = session.TakeTurn()
	if next == null:
		return
	frames = next.frames
	_index = 0
	waiting = 0
	if next.move == "":
		view.reset(table)
		_ready_action()
		return
	state = "animate"
	view.begin_move(next.move)
	_advance()


func _advance() -> void:
	while _index < frames.size() and waiting <= 0.0:
		waiting = view.cues.perform(frames[_index])
		_index += 1
	if _index == frames.size() and waiting <= 0.0:
		frames = []
		view.settle(table)
		_ready_action()


func tick(dt: float) -> void:
	if finished:
		return
	if mode == "online" and (session.Interrupt or (session.Backlog > 0 and state != "animate")):
		_next_turn()
		return
	waiting = maxf(0, waiting - dt)
	if waiting > 0:
		return
	match state:
		"think":
			_next_turn()
		"animate":
			_advance()
		"end":
			finished = true
			completed.emit()


func can_undo() -> bool:
	return session.CanUndo


func undo() -> void:
	if not can_undo():
		return
	session.Undo()
	frames = []
	view.reset(table)
	_ready_action()


func caption(t: Dictionary) -> String:
	var db = view.db
	if t.get("winner", -1) >= 0:
		return ""
	if t.turn == 0:
		return db.say("intro.start", {"goal": db.rules.goal}) if t.played == 0 else db.say("intro.pass")
	if t.turn == 1:
		return db.say("intro.theirs" if t.played == 0 else "intro.farewell")
	if t.turn == 2 and t.played == 0:
		return db.say("intro.place")
	if t.turn == 2 and t.beats == 0 and t.hearts[0] < db.rules.goal:
		return db.say("intro.continue")
	return ""
