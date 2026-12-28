extends RefCounted

const Store = preload("res://content/json_store.gd")
const PROTOCOL := 1
const INPUT_LIMIT := 4096
const OUTPUT_LIMIT := 768 * 1024


static func read(packet: PackedByteArray, limit: int) -> Dictionary:
	if packet.size() > limit or packet.is_empty():
		return {}
	var parser := JSON.new()
	if parser.parse(packet.get_string_from_utf8()) != OK:
		return {}
	if not parser.data is Dictionary or not parser.data.get("kind") is String:
		return {}
	return Store.normalize(parser.data)


static func configure(peer: WebSocketPeer) -> void:
	peer.inbound_buffer_size = OUTPUT_LIMIT * 2
	peer.outbound_buffer_size = INPUT_LIMIT * 4
	peer.max_queued_packets = 40
	peer.heartbeat_interval = 7.0
