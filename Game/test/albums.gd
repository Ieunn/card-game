extends SceneTree

const Store = preload("res://content/json_store.gd")
const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")
var db


func _init() -> void:
	db = Catalog.new()
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("Usage: albums.gd -- input.json output.json")
		quit(1)
		return
	var program = Store.read(args[0])
	var setlist := {}
	for name in program:
		var data: Array = program[name]
		var header := Show.pairing(db, data[2], db.starter(data[0]), db.rules.autoplay, data[1], data[3])
		var show := Show.new(db, header)
		while show.table.winner < 0 and show.moves.size() < 200:
			if not show.act(show.plan()):
				quit(1)
				return
		var ticket := show.ticket()
		ticket.start = show.last_play(0, true)
		if ticket.start <= 0 or show.table.winner != 0:
			printerr("Recording diverged for ", name)
			quit(1)
			return
		var at: Dictionary = show.history[ticket.start]
		print(name, " ", at.hearts, " -> ", show.table.hearts, " ", at.beats, " beats, skill ", at.skills[0])
		print("onstage ", cards(at.stage), " hand ", cards(at.hands[0]), " moves ", ticket.moves.slice(ticket.start))
		setlist[name] = ticket
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	if not f:
		quit(1)
		return
	f.store_string(JSON.stringify(setlist, "  ", false) + "\n")
	f.close()
	print("PASS albums ", setlist.size())
	quit()


func cards(row: Array) -> Array:
	return row.map(func(c): return str(c.uid) + "/" + c.id)
