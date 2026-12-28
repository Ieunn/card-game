extends RefCounted

const Store = preload("res://content/json_store.gd")
const Wire = preload("res://net/wire.gd")
const WebTransport = preload("res://net/web_socket.gd")

signal status_changed(state: String)
signal stage(packet: Dictionary)
signal problem(code: String)

var config: Dictionary
var folder: String
var build: String
var release_id: String
var state := "offline"
var room := ""
var revision := -1
var pending := false
var away_until := 0
var turn_end := 0
var wanted := {}
var transport
var factory: Callable
var identity: Callable
var _hello := false
var _tries := 0
var _retry := 0
var _search_at := 0
var _last_rx := 0
var _last_tx := 0
var _token := ""
var _cache := ""
var _stopped := false
var _leaving := false
var _ending := false


# The platform host can inject an authenticated identity and a transport with
# the same start / poll / receive / send / close surface. No scripts in JSON.
func _init(
	catalog,
	settings: Dictionary = {},
	cache := "user://session.json",
	adapter := Callable(),
	credentials := Callable(),
	network_root := ""
) -> void:
	build = catalog.signature
	release_id = catalog.revision
	folder = network_root if network_root != "" else catalog.folder
	if not OS.has_feature("editor") and folder == "":
		folder = OS.get_executable_path().get_base_dir().path_join("data")
	config = settings
	factory = adapter
	identity = credentials
	if config.is_empty():
		config = settings_at(folder)
	_cache = cache
	_token = saved_session(cache, config).get("key", "")
	if not _valid():
		_stopped = true
		state = "config"


static func settings_at(root: String) -> Dictionary:
	var file := root.path_join("online.json")
	return Store.read(file if root != "" and FileAccess.file_exists(file) else "res://data/online.json")


static func saved_session(cache: String, settings: Dictionary) -> Dictionary:
	if cache == "":
		return {}
	var data := Store.read(cache)
	if data.get("endpoint") != settings.get("endpoint") or not data.get("key") is String:
		return {}
	if not data.get("until") is int or data.until <= Time.get_unix_time_from_system():
		return {}
	return data


func idle() -> bool:
	return (
		room == ""
		and _token == ""
		and wanted.is_empty()
		and not pending
		and state not in ["joining", "leaving", "waiting"]
	)


func _valid() -> bool:
	if not factory.is_valid() and config.get("transport") != "websocket":
		return false
	if not identity.is_valid() and config.get("provider") != "guest":
		return false
	for k in ["provider", "endpoint", "transport", "server_name", "trust"]:
		if not config.get(k, "") is String:
			return false
	for k in ["timeout_seconds", "pulse_seconds"]:
		if not config.get(k) is int or config[k] < 1 or config[k] > 3600:
			return false
	if not config.get("retry_seconds") is Array or config.retry_seconds.is_empty():
		return false
	for n in config.retry_seconds:
		if not n is int or n < 1:
			return false
	return true


func _save(token: String) -> void:
	if token == _token:
		return
	_token = token
	if _cache == "":
		return
	if _token == "":
		if FileAccess.file_exists(_cache):
			DirAccess.remove_absolute(_cache)
		return
	Store.write(
		_cache,
		{
			"endpoint": config.endpoint,
			"key": _token,
			"release": release_id,
			"until": int(Time.get_unix_time_from_system()) + 3600
		}
	)


func _set_state(status: String) -> void:
	if status == state:
		return
	state = status
	if OS.is_stdout_verbose():
		print("Encore gateway ", state)
	status_changed.emit(status)


func _disconnect(now: int) -> void:
	if transport:
		transport.close()
	transport = null
	_hello = false
	var delay: int = config.retry_seconds[mini(_tries, config.retry_seconds.size() - 1)]
	_retry = now + delay * 1000
	_tries += 1
	_set_state("offline" if room == "" else "returning")


func _send(msg: Dictionary) -> bool:
	if transport and transport.send(msg):
		_last_tx = Time.get_ticks_msec()
		return true
	_disconnect(Time.get_ticks_msec())
	return false


func tick() -> void:
	if _stopped:
		return
	var now := Time.get_ticks_msec()
	if (
		state in ["offline", "connecting"]
		and not wanted.is_empty()
		and now - _search_at >= config.timeout_seconds * 2000
	):
		wanted = {}
		problem.emit("offline")
	if not transport:
		if now < _retry:
			return
		transport = factory.call() if factory.is_valid() else WebTransport.new()
		_last_rx = now
		var err = transport.start(config, folder)
		if err in [ERR_INVALID_PARAMETER, ERR_FILE_CORRUPT, ERR_FILE_NOT_FOUND]:
			shutdown()
			_set_state("config")
			problem.emit("config")
			return
		if err != OK:
			_disconnect(now)
		elif _tries == 0 and room == "":
			_set_state("connecting")
		return
	var status: int = transport.poll()
	if status == 1 and not _hello:
		_hello = true
		var extra: Dictionary = identity.call() if identity.is_valid() else {}
		if not _send(
			{
				"kind": "hello",
				"provider": config.provider,
				"auth": extra,
				"protocol": Wire.PROTOCOL,
				"build": build,
				"resume": _token
			}
		):
			return
	for p in transport.receive():
		_last_rx = now
		_handle(p, now)
		if not transport or _stopped:
			return
	if status < 0 or now - _last_rx > 1000 * (config.timeout_seconds + (config.pulse_seconds if _hello else 0)):
		_disconnect(now)
	elif status == 1 and now - _last_tx > config.pulse_seconds * 1000:
		_send({"kind": "pulse"})


func _handle(p: Dictionary, now: int) -> void:
	match p.kind:
		"ready":
			var lost := room != "" and not _leaving and not _ending
			_save("")
			room = ""
			revision = -1
			_tries = 0
			pending = false
			_leaving = false
			_ending = false
			_set_state("ready")
			var reason: String = "lost" if lost else p.get("reason", "")
			if reason != "":
				wanted = {}
				problem.emit(reason)
			elif not wanted.is_empty():
				_enlist()
		"waiting":
			if not wanted.is_empty():
				_set_state("waiting")
		"stage":
			if not p.get("state") is Dictionary or not p.get("rev") is int or not p.get("room") is String:
				return
			if room == p.room and (p.rev < revision or _leaving):
				return
			_tries = 0
			wanted = {}
			room = p.room
			_ending = p.cause != ""
			_save("" if _ending else p.key)
			revision = p.rev
			pending = false
			turn_end = now + p.clock
			away_until = now + p.away_ms
			_set_state("finished" if _ending else "playing")
			stage.emit(p)
		"presence":
			if room == p.room:
				away_until = now + p.away_ms
		"error":
			var code: String = p.get("code", "request")
			wanted = {}
			if code in ["version", "identity"]:
				_save("")
				shutdown()
				_set_state(code)
			elif room == "":
				_set_state("ready")
			problem.emit(code)


func queue(band: Dictionary) -> void:
	if state in ["version", "identity", "config", "playing", "waiting", "joining"] or _stopped:
		return
	_search_at = Time.get_ticks_msec()
	wanted = {"lead": band.lead, "cards": band.cards.duplicate(), "style": band.get("style", {})}
	if state == "ready":
		_enlist()
	else:
		_retry = 0


func _enlist() -> void:
	_set_state("joining")
	_send({"kind": "queue", "band": wanted})


func cancel() -> void:
	wanted = {}
	if state in ["joining", "waiting"]:
		_set_state("leaving")
		_send({"kind": "cancel"})


func act(move: Array, at: int) -> bool:
	if state != "playing" or pending or at != revision:
		return false
	pending = _send({"kind": "act", "room": room, "rev": revision, "move": move})
	return pending


func resign() -> void:
	if state == "playing":
		_send({"kind": "resign", "room": room})


func leave() -> void:
	if not _ending:
		return
	_save("")
	_leaving = true
	room = ""
	pending = false
	if transport:
		_set_state("leaving")
		_send({"kind": "leave"})


func abandon() -> void:
	_save("")
	room = ""
	pending = false
	_ending = false
	_leaving = false
	wanted = {}
	_disconnect(Time.get_ticks_msec())


func shutdown() -> void:
	_stopped = true
	if transport:
		transport.close()
	transport = null
