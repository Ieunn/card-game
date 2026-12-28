extends RefCounted

const Wire = preload("res://net/wire.gd")
const Duel = preload("res://server/match.gd")
var db
var config: Dictionary
var queue := []
var rooms := {}
var sessions := {}
var authenticate: Callable


func _init(catalog, options: Dictionary, verify := Callable()) -> void:
	db = catalog
	config = options
	authenticate = verify if verify.is_valid() else _guest


static func _guest(provider: String, _proof: Dictionary) -> Variant:
	return "" if provider == "guest" else null


func _admit(client, p: Dictionary, now: int) -> void:
	if p.kind != "hello" or p.get("protocol") != Wire.PROTOCOL or p.get("build") != db.signature:
		client.refuse("version")
		return
	if not p.get("provider") is String or not p.get("auth", {}) is Dictionary:
		client.refuse("identity")
		return
	var owner = authenticate.call(p.provider, p.get("auth", {}))
	if not owner is String:
		client.refuse("identity")
		return
	client.owner_id = owner
	client.ready = true
	var token = p.get("resume", "")
	if token is String and sessions.has(token) and sessions[token].reconnect(client, token, now):
		return
	_ready(client)


func leave(client, now: int) -> void:
	queue.erase(client)
	if rooms.has(client.room_id):
		rooms[client.room_id].detach(client, now)


func accept(client, p: Dictionary, now: int) -> void:
	if not client.ready:
		_admit(client, p, now)
		return
	if p.kind == "pulse":
		client.send({"kind": "pong"})
		return
	var room = rooms.get(client.room_id)
	if room:
		if room.finished != 0 and p.kind == "leave":
			sessions.erase(room.resume_keys[client.seat])
			room.resume_keys[client.seat] = ""
			room.detach(client, now)
			_ready(client)
		else:
			room.request(client, p, now)
		return
	match p.kind:
		"queue":
			if queue.has(client):
				return
			var b = p.get("band")
			if not b is Dictionary or not b.get("lead") is String or not b.get("cards") is Array or not db.valid_set(b):
				client.send({"kind": "error", "code": "deck"})
				return
			if rooms.size() >= config.max_rooms:
				client.send({"kind": "error", "code": "busy"})
				return
			client.band = {"lead": b.lead, "cards": b.cards.duplicate()}
			client.band.style = {}
			if b.get("style") is Dictionary:
				for field in ["outfit", "sleeve"]:
					var item = b.style.get(field, "")
					if item is String and db.shop.packs.has(item) and db.shop.packs[item].type == field:
						client.band.style[field] = item
			for k in db.sets:
				if db.sets[k].lead == b.lead and db.sets[k].cards == b.cards:
					client.band.preset = k
			if not queue.is_empty():
				var left = queue.pop_front()
				var game = Duel.new(db, config, [left, client], now)
				rooms[game.id] = game
				for key in game.resume_keys:
					sessions[key] = game
			else:
				client.queue_at = now
				queue.append(client)
				client.send({"kind": "waiting"})
		"cancel", "leave", "sync":
			queue.erase(client)
			_ready(client)
		_:
			client.send({"kind": "error", "code": "request"})


func _ready(client, reason := "") -> void:
	client.room_id = ""
	client.queue_at = 0
	client.band = {}
	client.seat = -1
	client.send({"kind": "ready", "reason": reason})


func step(now: int) -> void:
	for c in queue.duplicate():
		if now - c.queue_at >= config.queue_seconds * 1000:
			queue.erase(c)
			_ready(c, "nobody")
	for key in rooms.keys():
		var room = rooms[key]
		if not room.tick(now):
			continue
		for token in room.resume_keys:
			sessions.erase(token)
		for c in room.seats:
			if c and c.room_id == key:
				c.room_id = ""
				c.seat = -1
		rooms.erase(key)
