extends SceneTree

const Store = preload("res://content/json_store.gd")
const Catalog = preload("res://content/catalog.gd")
const Lobby = preload("res://server/lobby.gd")
const Connection = preload("res://server/peer.gd")
const Wire = preload("res://net/wire.gd")
var tcp := TCPServer.new()
var clients := []
var tls: TLSOptions
var db
var lobby
var cfg := {}
var running := false


func _init() -> void:
	Engine.max_fps = 50
	var args := OS.get_cmdline_user_args()
	var at := args.find("--config")
	if at == -1 or at + 1 >= args.size():
		_fail("Expected --config followed by the server settings path.")
		return
	var file := args[at + 1]
	var base := file.get_base_dir()
	cfg = Store.read(file)
	if cfg.is_empty() or not cfg.get("bind") is String:
		_fail("Missing server settings")
		return
	for field in [
		"port",
		"max_clients",
		"max_rooms",
		"queue_seconds",
		"opening_seconds",
		"turn_seconds",
		"match_seconds",
		"strikes",
		"reconnect_seconds",
		"result_seconds",
		"silence_seconds",
		"move_limit"
	]:
		if not cfg.get(field) is int or cfg[field] < 1 or cfg[field] > 65535:
			_fail("Check server setting " + field)
			return
	for field in ["data", "key", "certificate"]:
		if not cfg.get(field, "") is String:
			_fail("Check server setting " + field)
			return
	if not cfg.get("tls", true) is bool or cfg.bind.is_empty() or cfg.max_clients < 2:
		_fail("Check server transport settings")
		return
	var folder: String = cfg.get("data", "")
	if folder != "" and not folder.is_absolute_path():
		folder = base.path_join(folder)
	if folder != "" and not DirAccess.dir_exists_absolute(folder):
		_fail("Content directory missing")
		return
	db = Catalog.new(folder, true)
	if not db.issues.is_empty():
		_fail("Invalid server rules: " + str(db.issues))
		return
	if cfg.get("tls", true):
		var key := CryptoKey.new()
		var cert := X509Certificate.new()
		var secret := OS.get_environment("CREDENTIALS_DIRECTORY")
		if secret == "":
			secret = base
		if (
			key.load(secret.path_join(cfg.get("key", "private.key"))) != OK
			or cert.load(base.path_join(cfg.get("certificate", "server.crt"))) != OK
		):
			_fail("Cannot load server identity")
			return
		tls = TLSOptions.server(key, cert)
	elif cfg.bind not in ["127.0.0.1", "::1"]:
		_fail("Plain WebSocket transport is restricted to the loopback interface")
		return
	if "--check" in args:
		print("CHECK port=", cfg.port, " protocol=", Wire.PROTOCOL, " rules=", db.signature, " tls=", tls != null)
		quit(0)
		return
	if tcp.listen(cfg.port, cfg.bind) != OK:
		_fail("Could not listen on port " + str(cfg.port))
		return
	lobby = Lobby.new(db, cfg)
	running = true
	print(
		"READY port=", tcp.get_local_port(), " protocol=", Wire.PROTOCOL, " rules=", db.signature, " tls=", tls != null
	)


func _fail(message: String) -> void:
	printerr(message)
	quit(2)


func _process(_delta: float) -> bool:
	if not running:
		return false
	var now := Time.get_ticks_msec()
	for i in 16:
		if not tcp.is_connection_available():
			break
		var stream := tcp.take_connection()
		if stream == null:
			break
		if clients.size() >= cfg.max_clients:
			stream.disconnect_from_host()
		else:
			clients.append(Connection.new(stream, tls, now))
	lobby.step(now)
	for i in range(clients.size() - 1, -1, -1):
		var c = clients[i]
		if not c.poll(lobby, now):
			lobby.leave(c, now)
			c.close()
			clients.remove_at(i)
	return false


func _finalize() -> void:
	for peer in clients:
		peer.close()
	tcp.stop()
