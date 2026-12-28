extends RefCounted

const Dealer = preload("res://core/dealer.gd")
const Song = preload("res://core/song.gd")
const Strategy = preload("res://core/strategy.gd")

var db
var table: Dictionary
var logbook: Array = []
var snapshots: Array = []
var song
var bands := []


func _init(catalog, seed_value: int, rival: String, opening := false) -> void:
	db = catalog
	table = Dealer.start(db, seed_value, rival, opening)
	bands = [Strategy.new(db, db.rules.autoplay), Strategy.new(db, rival)]
	snapshots.append(table)


func begin(index: int, slot: int) -> bool:
	if song != null or table.winner >= 0 or index < 0 or index >= table.hands[table.side].size() or slot < 0 or slot >= table.stage.size():
		return false
	song = Song.new(db, table, index, slot)
	return true


func commit() -> bool:
	if song == null or not song.done:
		return false
	logbook.append(song.record())
	table = song.after
	snapshots.append(table)
	song = null
	return true


func perform(record: Dictionary) -> bool:
	if not record.has_all(["index", "seat", "choices"]) or not record.index is int or not record.seat is int or not record.choices is Array or not begin(record.index, record.seat):
		return false
	for option in record.choices:
		if not option is String or not song.choose(option):
			song = null
			return false
	if not song.done:
		song = null
		return false
	return true


func autoplay(trials := 0) -> void:
	var band = bands[table.side]
	if song == null:
		var pair: Array = band.plan(table, trials)
		begin(pair[0], pair[1])
	while not song.done:
		song.choose(band.choose(song))


func rewind(at: int) -> bool:
	if at < 0 or at >= snapshots.size():
		return false
	song = null
	snapshots.resize(at + 1)
	logbook.resize(at)
	table = snapshots[at]
	return true


func ticket() -> Dictionary:
	return {
		"signature": db.signature, "seed": table.seed, "rival": table.rival,
		"opening":table.opening, "songs":logbook.duplicate(true)
	}


static func valid_ticket(db_ref, t: Dictionary) -> bool:
	return t.has_all(["signature","seed","rival","opening","songs"]) and t.signature is String and t.signature == db_ref.signature and t.seed is int and t.seed>=0 and t.rival is String and db_ref.rules.rivals.has(t.rival) and t.opening is bool and t.songs is Array and t.songs.size() <= (2 * db_ref.rules.goal + 2)


func restore(t: Dictionary) -> bool:
	if not valid_ticket(db, t) or t.seed != table.seed or t.rival != table.rival or t.opening != table.opening:
		return false
	rewind(0)
	for record in t.songs:
		if not record is Dictionary or not perform(record) or not commit():
			rewind(0)
			return false
	return true
