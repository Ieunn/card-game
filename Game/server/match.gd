extends RefCounted

const Show = preload("res://core/show.gd")
const Wire = preload("res://net/wire.gd")
const Audience = preload("res://server/audience.gd")

var id := Wire.session_id().left(20)
var seats: Array
var owners: Array
var db
var settings: Dictionary
var game
var chosen := [null, null]
var gone := [0, 0]
var skips := [0, 0]
var revision := 0
var deadline := 0
var started := 0
var finished := 0
var reason := ""
var resume_keys := [Wire.session_id(), Wire.session_id()]


func _init(catalog, config: Dictionary, players: Array, now: int) -> void:
	db = catalog
	settings = config
	seats = players
	owners = [players[0].owner_id, players[1].owner_id]
	var random := Crypto.new().generate_random_bytes(12)
	var seed_value := random.decode_u64(0) & 0x000fffffffffffff
	var header := {
		"bands": [seats[0].band, seats[1].band],
		"seed": seed_value,
		"first": random[8] % 2,
		"signature": db.signature,
		"level": db.rules.default_rival
	}
	game = Show.new(db, header, false)
	started = now
	deadline = now + settings.opening_seconds * 1000
	for s in 2:
		_bind(s, seats[s])
		sync(s, now)


func _bind(s: int, client) -> void:
	seats[s] = client
	client.queue_at = 0
	client.room_id = id
	client.seat = s
	gone[s] = 0


func reconnect(client, key: String, now: int) -> bool:
	var s := resume_keys.find(key)
	if s < 0 or key == "" or owners[s] != client.owner_id:
		return false
	if seats[s] != null and seats[s] != client:
		seats[s].room_id = ""
		seats[s].close()
	_bind(s, client)
	sync(s, now)
	if finished == 0:
		_presence(now, s)
	return true


func detach(client, now: int) -> void:
	var s := seats.find(client)
	if s < 0:
		return
	seats[s] = null
	gone[s] = now + settings.reconnect_seconds * 1000
	if finished == 0:
		_presence(now)


func _presence(now: int, skip := -1) -> void:
	for s in 2:
		if seats[s] != null and s != skip:
			seats[s].send({"kind": "presence", "room": id, "away_ms": maxi(0, gone[1 - s] - now)})


func sync(s: int, now: int, move := "", events: Array = []) -> void:
	if seats[s] == null:
		return
	var packet := {
		"kind": "stage",
		"room": id,
		"rev": revision,
		"state": Audience.table(game.table, s),
		"clock": maxi(0, deadline - now),
		"held": chosen[s] != null,
		"cause": reason,
		"away_ms": maxi(0, gone[1 - s] - now),
		"move": move,
		"frames": Audience.frames(events, s),
		"key": resume_keys[s]
	}
	if finished != 0:
		if reason == "score":
			packet.replay = game.ticket()
			packet.seat = s
	if not seats[s].send(packet):
		packet.frames = []
		packet.move = ""
		if not seats[s].send(packet):
			seats[s].close()


func request(client, p: Dictionary, now: int) -> void:
	var s: int = client.seat
	if s not in [0, 1] or seats[s] != client or p.get("room") != id:
		return
	if finished != 0:
		sync(s, now)
		return
	if p.kind == "resign":
		_end(1 - s, "resign", now)
		return
	if p.kind != "act" or not p.get("rev") is int or p.rev != revision or not p.get("move") is Array:
		sync(s, now)
		return
	var m: Array = p.move
	var t: Dictionary = game.table
	if t.opening:
		if m.size() != 2 or m[0] != "open" or chosen[s] != null or not Show.Dealer.valid_open(t, m[1], s):
			sync(s, now)
			return
		chosen[s] = m[1]
		if chosen[1 - s] == null:
			sync(s, now)
		else:
			_apply(["open", chosen[0], chosen[1]], now)
		return
	if t.side != s or not Show.Dealer.legal(db, t, m):
		sync(s, now)
		return
	skips[s] = 0
	_apply(m, now)


func _apply(move: Array, now: int) -> void:
	if not game.act(move, true):
		return
	revision += 1
	if game.table.winner >= 0:
		reason = "score"
		finished = now
	elif move[0] in ["open", "pass"]:
		deadline = now + 1000 * settings.turn_seconds
	if revision >= settings.move_limit and finished == 0:
		_end(-1, "expired", now)
		return
	for seat in 2:
		sync(seat, now, move[0], game.clips)


func _end(winner: int, why: String, now: int) -> void:
	game.table.winner = winner
	game.table.offers.clear()
	reason = why
	finished = now
	revision += 1
	for s in 2:
		sync(s, now)


func tick(now: int) -> bool:
	if finished != 0:
		return now - finished >= settings.result_seconds * 1000
	for s in 2:
		if gone[s] > 0 and now >= gone[s]:
			_end(1 - s, "left", now)
			return false
	if now - started >= settings.match_seconds * 1000:
		_end(-1, "expired", now)
		return false
	if now < deadline:
		return false
	var t: Dictionary = game.table
	if t.opening:
		for s in 2:
			if chosen[s] == null:
				chosen[s] = []
		_apply(["open", chosen[0], chosen[1]], now)
	else:
		var a: int = t.side
		skips[a] += 1
		if skips[a] >= settings.strikes:
			_end(1 - a, "timeout", now)
		else:
			while not t.offers.is_empty() and not finished:
				_apply(["pick", t.offers.front().ids.front()], now)
			if not finished:
				_apply(["pass"], now)
	return false
