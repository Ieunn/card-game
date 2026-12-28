extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")


func _init() -> void:
	var db = Catalog.new()
	print("data: ", db.cards.size(), " ", db.signature, " ", db.issues)
	var show = Show.new(db, 7, db.rules.default_rival, true)
	while show.table.winner < 0 and show.table.turn < 2*db.rules.rounds:
		var time := Time.get_ticks_msec()
		show.autoplay()
		var s = show.song
		print("[",show.table.turn,"] ", s.side, " ", db.name_of(s.lead), " x ", db.name_of(s.before.stage[s.seat]), " ", s.hearts, " ", s.voices, " ", s.choices, " ", Time.get_ticks_msec()-time, "ms")
		show.commit()
	print("winner ",show.table.winner)
	var replay = Show.new(db, 7, db.rules.default_rival, true)
	var ok: bool = replay.restore(show.ticket()) and replay.table == show.table
	print("replay ",ok)
	quit(0 if ok else 1)
