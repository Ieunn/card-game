extends RefCounted

const Wire = preload("res://net/wire.gd")
var socket := WebSocketPeer.new()
var tls: StreamPeerTLS
var client: StreamPeerTCP
var secure := false
var ready := false
var closed := false
var closing := 0
var started := 0
var heard := 0
var budget := 20.0
var mark := 0
var seat := -1
var owner_id := ""
var room_id := ""
var band := {}
var queue_at := 0


func _init(stream: StreamPeerTCP, options: TLSOptions, now: int) -> void:
	started = now
	mark = now
	heard = now
	client = stream
	client.set_no_delay(true)
	Wire.configure(socket, true)
	if options != null:
		tls = StreamPeerTLS.new()
		if tls.accept_stream(stream, options) != OK:
			closed = true
	else:
		secure = true
		if socket.accept_stream(stream) != OK:
			closed = true


func send(p: Dictionary) -> bool:
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	var msg := JSON.stringify(p)
	if msg.to_utf8_buffer().size() > Wire.OUTPUT_LIMIT:
		return false
	if socket.send_text(msg) != OK:
		close()
		return false
	return true


func refuse(code: String) -> void:
	send({"kind": "error", "code": code})
	closing = Time.get_ticks_msec() + 500


func close() -> void:
	if closed:
		return
	closed = true
	socket.close(1000, "")
	socket.poll()
	client.disconnect_from_host()


func poll(lobby, now: int) -> bool:
	if closed or (not ready and now - started > 8000) or now - heard > lobby.config.silence_seconds * 1000:
		return false
	if not secure:
		tls.poll()
		match tls.get_status():
			StreamPeerTLS.STATUS_HANDSHAKING:
				return true
			StreamPeerTLS.STATUS_CONNECTED:
				secure = true
				if socket.accept_stream(tls) != OK:
					return false
			_:
				return false
	socket.poll()
	if closing > 0:
		return now < closing
	if socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		return true
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	budget = minf(20, budget + float(now - mark) * .008)
	mark = now
	for i in mini(socket.get_available_packet_count(), 6):
		if budget < 1.0:
			return false
		budget -= 1.0
		var packet := socket.get_packet()
		if not socket.was_string_packet():
			return false
		var msg := Wire.read(packet, Wire.INPUT_LIMIT)
		if msg.is_empty():
			return false
		heard = now
		lobby.accept(self, msg, now)
		if closed or closing > 0:
			break
	return not closed
