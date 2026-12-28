extends "res://app/performance.gd"

var link
var inbox := []
var revision := -1
var held := false
var cause := ""


func _init(root, packet: Dictionary) -> void:
	super(root, "online", {}, false, false)
	link = root.link
	personal = true
	show = {"table": packet.state, "header": {}}
	_commit(packet)


func _commit(packet: Dictionary) -> void:
	show.table = packet.state
	held = packet.held
	revision = packet.rev
	cause = packet.cause
	if packet.has("replay"):
		var oriented := Show.from_seat(packet.replay, packet.seat)
		var saved := Show.new(db, oriented, false)
		if (
			saved.restore(oriented)
			and saved.table.winner == show.table.winner
			and saved.table.hearts == show.table.hearts
		):
			show.header = {"bands": oriented.bands}
	if cause != "" and show.table.winner >= 0 and not archived:
		archived = true
		app.profile.record(show, true)
		app.profile.save()


func receive(packet: Dictionary) -> void:
	if finished:
		return
	if packet.move == "" or inbox.size() > 4:
		inbox.clear()
		frames = []
		waiting = 0
		_commit(packet)
		view.reset(show.table)
		_ready_action()
		return
	inbox.append(packet)
	if state != "animate":
		_next_move()


func _next_move() -> void:
	var p: Dictionary = inbox.pop_front()
	view.begin_move([p.move])
	_commit(p)
	frames = p.frames
	state = "animate"
	waiting = 0
	_advance()


func _snapshot() -> Dictionary:
	return show.table


func human() -> bool:
	if link.state != "playing" or link.pending or link.revision != revision or finished:
		return false
	return not held if show.table.opening else show.table.side == 0


func get_speed() -> float:
	var base := super()
	return maxf(base, 2.5 if inbox.size() > 1 else 1.6 if not inbox.is_empty() else 1.0)


func _ready_action(_initial := false) -> void:
	if not inbox.is_empty():
		_next_move()
		return
	if cause != "":
		state = "end"
		waiting = db.tempo.finale
		return
	state = "idle" if human() else "peer"
	view.ready_action()


func play(move: Array) -> bool:
	if state != "idle" or not human() or app.overlay:
		return false
	if not link.act(move, revision):
		return false
	state = "sending"
	view.controls()
	return true


func keep(mulligan: Array) -> void:
	play(["open", mulligan])


func lost(reason := "lost") -> void:
	inbox.clear()
	frames.clear()
	cause = reason
	show.table.winner = -1
	state = "end"
	waiting = .15


func _archive() -> void:
	pass
