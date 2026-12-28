extends RefCounted

const Wire = preload("res://net/wire.gd")
var peer: WebSocketPeer


func start(config: Dictionary, folder: String) -> Error:
	var url: String = config.get("endpoint", "")
	var options: TLSOptions
	if url.begins_with("wss://"):
		var trust: String = config.get("trust", "")
		var ca: X509Certificate
		if trust != "":
			if not trust.is_valid_filename() or trust.begins_with("."):
				return ERR_INVALID_PARAMETER
			var file := folder.path_join(trust)
			if folder == "" or not FileAccess.file_exists(file):
				file = "res://data/" + trust
			if not FileAccess.file_exists(file):
				return ERR_FILE_NOT_FOUND
			ca = X509Certificate.new()
			if ca.load_from_string(FileAccess.get_file_as_string(file)) != OK:
				return ERR_FILE_CORRUPT
		options = TLSOptions.client(ca, config.get("server_name", ""))
	elif not (url.begins_with("ws://127.0.0.1:") and url.substr(15).get_slice("/", 0).is_valid_int()):
		return ERR_INVALID_PARAMETER
	peer = WebSocketPeer.new()
	Wire.configure(peer, false)
	return peer.connect_to_url(url, options)


func poll() -> int:
	if peer == null:
		return -1
	peer.poll()
	match peer.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			return 1
		WebSocketPeer.STATE_CONNECTING:
			return 0
	return -1


func send(msg: Dictionary) -> bool:
	return (
		peer != null
		and peer.get_ready_state() == WebSocketPeer.STATE_OPEN
		and peer.send_text(JSON.stringify(msg)) == OK
	)


func receive() -> Array:
	var inbox := []
	if peer != null:
		for i in mini(peer.get_available_packet_count(), 12):
			var buf := peer.get_packet()
			if peer.was_string_packet():
				var msg := Wire.read(buf, Wire.OUTPUT_LIMIT)
				if not msg.is_empty():
					inbox.append(msg)
	return inbox


func close() -> void:
	if peer:
		peer.close(1000)
		peer.poll()
		peer = null
