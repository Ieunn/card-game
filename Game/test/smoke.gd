extends SceneTree
const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")


func _init() -> void:
	var db = Catalog.new()
	print("Catalog ", db.cards.size(), " ", db.signature, " ", db.issues)
	var seeds = OS.get_cmdline_user_args()
	var seed_value: int = int(seeds[0]) if seeds.size() > 0 else 27
	var band: String = seeds[1] if seeds.size() > 1 else "rush"
	var level: String = seeds[2] if seeds.size() > 2 else "groove"
	var duel = Show.new(
		db, Show.pairing(db, seed_value, db.starter(band), level, seeds[3] if seeds.size() > 3 else "", 0)
	)
	print(duel.header.bands.map(func(b): return db.title(b)))
	var start := Time.get_ticks_msec()
	while duel.table.winner < 0 and duel.moves.size() < 150:
		var t = duel.table
		var m = duel.plan()
		var note := str(m)
		if m[0] == "play":
			var id: String = t.skills[t.side] if m[1] == 0 else Show.Dealer.card(t, m[1]).id
			note = db.name_of(id) + ("*" if not Show.Dealer.find(t.stage, m[1]).is_empty() else "")
		var desc := "%2d. %s %d %s  " % [t.turn, db.say(t.leads[t.side]), t.beats, note]
		if not duel.act(m, true):
			printerr("Invalid ", m)
			quit(1)
			return
		print(desc, t.hearts, " ", t.stage.map(func(c): return db.name_of(c.id)) if m[0] == "pass" else "")
	print(
		"Result ",
		duel.table.hearts,
		" | ",
		duel.moves.size(),
		" actions in ",
		Time.get_ticks_msec() - start,
		" ms. ",
		duel.best(0)
	)
	var extra = Show.new(db, duel.header)
	var ok = extra.restore(duel.ticket()) and duel.table == extra.table
	print("Replay ", ok)
	quit(0 if ok else 1)
