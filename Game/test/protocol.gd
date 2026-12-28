extends SceneTree

const Store = preload("res://content/json_store.gd")
const Catalog = preload("res://content/catalog.gd")
const Lobby = preload("res://server/lobby.gd")
const Gateway = preload("res://net/gateway.gd")
const Wire = Gateway.Wire


class Guest:
	var ready := false
	var owner_id := ""
	var room_id := ""
	var band := {}
	var seat := -1
	var queue_at := 0
	var closed := false
	var last := {}

	func send(message: Dictionary) -> bool:
		last = message
		return true

	func refuse(code: String) -> void:
		last = {"kind": "error", "code": code}
		close()

	func close() -> void:
		closed = true


class Loopback:
	var messages := []
	var received := []

	func start(_cfg: Dictionary, _folder: String) -> Error:
		return OK

	func poll() -> int:
		return 1

	func send(p: Dictionary) -> bool:
		received.append(p)
		return true

	func receive() -> Array:
		var queue := messages
		messages = []
		return queue

	func close() -> void:
		pass


var db
var lobby
var config: Dictionary
var checks := 0
var failures := []
var start := 401
var notice := ""


func _init() -> void:
	db = Catalog.new()
	config = Store.read(ProjectSettings.globalize_path("res://../Server/server.json").simplify_path())
	check(not config.is_empty(), "test server configuration")
	_queue()
	_chairs()
	_expiry()
	_away()
	_identity()
	_client()
	if not failures.is_empty():
		printerr("FAILED protocol ", failures)
		quit(1)
	else:
		print("PASS protocol ", checks, " checks")
		quit(0)


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)


func join(token := "", proof := {}) -> Guest:
	var client = Guest.new()
	lobby.accept(
		client,
		{
			"kind": "hello",
			"provider": "guest" if proof.is_empty() else "account",
			"auth": proof,
			"protocol": Wire.PROTOCOL,
			"build": db.signature,
			"resume": token
		},
		start
	)
	return client


func queue(client: Guest, key: String) -> void:
	lobby.accept(client, {"kind": "queue", "band": db.starter(key)}, start)


func pair():
	lobby = Lobby.new(db, config.duplicate(true))
	queue(join(), "rush")
	queue(join(), "late")
	return lobby.rooms.values().front()


func act(room, seat: int, move: Array, at := -1) -> void:
	lobby.accept(
		room.seats[seat],
		{"kind": "act", "move": move, "rev": room.revision if at < 0 else at, "room": room.id},
		start + 1
	)


func _queue() -> void:
	lobby = Lobby.new(db, config)
	var a := join()
	check(a.last.kind == "ready", "ready")
	queue(a, "session")
	queue(a, "rush")
	check(lobby.queue.size() == 1 and a.last.kind == "waiting", "duplicate queue")
	lobby.step(start + config.queue_seconds * 1000)
	check(a.last.kind == "ready" and a.last.reason == "nobody" and lobby.queue.is_empty(), "queue timeout")
	queue(a, "guitar")
	lobby.accept(a, {"kind": "cancel"}, start)
	check(a.last.reason == "" and lobby.queue.is_empty(), "cancel")
	var b = db.starter("rush")
	b.cards[3] = b.cards[0]
	lobby.accept(a, {"kind": "queue", "band": b}, start)
	check(a.last.code == "deck" and lobby.queue.is_empty(), "copy limit")
	b = db.starter("rush")
	b.style = {"sleeve": "night", "outfit": "night", "extra": "unknown"}
	lobby.accept(a, {"kind": "queue", "band": b}, start)
	check(a.band.style == {"outfit": "night"}, "only compatible cosmetic types")
	lobby.leave(a, start)
	check(lobby.queue.is_empty(), "waiting disconnect")


func _chairs() -> void:
	var room = pair()
	var now := start + 1500
	var original: Dictionary = room.game.table.duplicate(true)
	act(room, 0, ["open", [1, 1]])
	check(room.chosen[0] == null, "reject duplicate replacements")
	act(room, 0, ["open", [0]])
	act(room, 0, ["open", [2]])
	check(room.chosen[0] == [0] and room.revision == 0, "only one mulligan per player")
	var old = room.seats[0]
	var key: String = room.resume_keys[0]
	lobby.leave(old, now)
	check(room.seats[1].last.kind == "presence" and room.seats[1].last.away_ms > 0, "absence")
	var restored := join(key)
	check(
		restored.seat == 0 and restored.last.held and restored.last.state.hands[0] == original.hands[0],
		"mulligan on reconnect"
	)
	check(not restored.last.has("replay") and not restored.last.state.has("lists"), "hidden replay")
	check(room.seats[1].last.away_ms == 0, "back")
	act(room, 1, ["open", []])
	var side: int = room.game.table.side
	var before: Dictionary = room.game.table.duplicate(true)
	act(room, 1 - side, ["pass"])
	act(room, side, ["pass"], 0)
	act(room, side, ["play", before.hands[1 - side].front().uid, 0])
	act(room, side, ["play", before.hands[side].front().uid, 0, 999])
	check(room.revision == 1 and room.game.table == before, "turn, revision, seat and placement checks")
	var peer = room.seats[side]
	lobby.accept(peer, {"kind": "leave"}, now)
	check(peer.room_id == room.id and peer.last.kind == "stage", "cannot skip an active duel with leave")
	lobby.accept(peer, {"kind": "resign", "room": room.id}, now)
	check(room.reason == "resign" and room.revision == 2, "resignation received")
	check(room.seats[side].last.state.winner == 1 and room.seats[1 - side].last.state.winner == 0, "relative winner")
	check(not peer.last.has("replay"), "no concession reveals")
	var token: String = room.resume_keys[side]
	lobby.accept(peer, {"kind": "leave"}, now)
	check(peer.last.kind == "ready" and not lobby.sessions.has(token), "retired seat")
	lobby.step(now + config.result_seconds * 1000)
	check(lobby.rooms.is_empty() and lobby.sessions.is_empty(), "expired result cleanup")


func _expiry() -> void:
	var room = pair()
	lobby.step(room.deadline)
	check(not room.game.table.opening and room.revision == 1, "automatic keep")
	var active: int = room.game.table.side
	lobby.step(room.deadline)
	check(room.skips[active] == 1 and room.game.table.side != active, "pass on first missed turn")
	act(room, 1 - active, ["pass"])
	lobby.step(room.deadline)
	check(room.reason == "timeout" and room.game.table.winner == 1 - active, "second inactive turn")
	room = pair()
	lobby.step(start + 1000 * config.match_seconds)
	check(room.reason == "expired" and room.game.table.winner < 0, "match clock")
	room = pair()
	room.settings.move_limit = 1
	lobby.step(room.deadline)
	check(room.reason == "expired" and room.finished > 0, "max revisions")
	room = pair()
	lobby.step(room.deadline)
	room.game.table.offers = [
		{"kind": "talent", "ids": db.rules.leads[room.game.table.leads[room.game.table.side]].talents}
	]
	var old: int = room.game.table.turn
	lobby.step(room.deadline)
	check(room.game.table.turn == old + 1 and room.game.table.offers.is_empty(), "timeout during a choice")


func _away() -> void:
	var room = pair()
	var seat = room.seats[1]
	var token: String = room.resume_keys[1]
	var replacement = join(token)
	check(seat.closed and replacement.seat == 1, "one active connection per seat")
	lobby.leave(seat, start + 100)
	check(room.seats[1] == replacement, "old connection cannot remove the new one")
	lobby.leave(replacement, start + 101)
	lobby.step(room.gone[1])
	check(room.reason == "left" and room.game.table.winner == 0, "reconnect grace over")
	var late = join(token)
	check(late.last.cause == "left" and late.last.state.winner == 1, "late result")
	lobby.step(room.finished + config.result_seconds * 1000)
	check(join(token).last.kind == "ready", "expired session")


func _identity() -> void:
	lobby = Lobby.new(db, config)
	check(join("", {"id": "guest"}).last.code == "identity", "unrecognized provider")
	lobby = Lobby.new(
		db, config, func(provider: String, proof: Dictionary): return proof.get("id") if provider == "account" else null
	)
	var a := join("", {"id": "a"})
	var b := join("", {"id": "b"})
	queue(a, "rush")
	queue(b, "curtain")
	var token: String = a.last.key
	check(join(token, {"id": "b"}).seat == -1, "wrong account cannot resume the other seat")
	check(join(token, {"id": "a"}).seat == 0, "resume by verified account")


func _client() -> void:
	var port = Loopback.new()
	var cfg := Store.read("res://data/online.json")
	cfg.provider = "test"
	cfg.transport = "local"
	var client = Gateway.new(db, cfg, "", func(): return port, func(): return {"id": "test_anonymous"})
	client.problem.connect(func(code): notice = code)
	client.tick()
	client.tick()
	check(port.received[0].auth.id == "test_anonymous" and port.received[0].provider == "test", "adapter and provider")
	port.messages.append({"kind": "ready"})
	client.tick()
	client.queue(db.starter("rush"))
	port.messages.append({"kind": "waiting"})
	client.tick()
	port.messages.append({"kind": "ready", "reason": "nobody"})
	client.tick()
	check(
		client.state == "ready" and client.wanted.is_empty() and notice == "nobody",
		"no automatic requeue after timeout"
	)
	client.shutdown()
	var invalid = Gateway.new(db, {"provider": "unknown"}, "")
	check(invalid.state == "config", "bad local settings")
	check(
		Gateway.WebTransport.new().start({"endpoint": "ws://test.invalid/"}, "") == ERR_INVALID_PARAMETER,
		"non-local WebSocket must require TLS"
	)
	check(Wire.read("[]".to_utf8_buffer(), 4).is_empty(), "non-message ignored")
	check(Wire.read('{"kind":"pulse"}'.to_utf8_buffer(), 3).is_empty(), "packet cap")
