extends SceneTree

const Store = preload("res://content/json_store.gd")
const Catalog = preload("res://content/catalog.gd")
const Gateway = preload("res://net/gateway.gd")
const Wire = Gateway.Wire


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
var checks := 0
var failures := []
var notice := ""


func _init() -> void:
	db = Catalog.new()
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
