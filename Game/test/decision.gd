extends SceneTree

const Store = preload("res://content/json_store.gd")
# Compare every legal placement of the final musician in a recorded turn.
const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")
const Dealer = Show.Dealer
var db


func _init() -> void:
	db = Catalog.new()
	var args := OS.get_cmdline_user_args()
	var list = Store.read("res://data/feature.json")
	var name: String = args[0] if args.size() else "headliner"
	var ticket: Dictionary = list[name]
	var cut: int = ticket.moves.size() - 1
	var final: Array = ticket.moves[cut]
	var original = Show.new(db, ticket)
	if not original.restore(ticket, cut) or final.size() != 4 or original.table.side != 0:
		printerr("Need a recording ending in a placement")
		quit(1)
		return
	var t: Dictionary = original.table
	var pushed: int = db.engine.Preview(t, 0).pushed
	var row: Array = t.stage.filter(func(c): return c.uid != pushed)
	var playing := Dealer.card(t, final[1])
	var board := {
		"signature": db.signature,
		"feature": name,
		"at": cut,
		"hearts": t.hearts,
		"artist": strip(playing),
		"row": row.map(strip),
		"cost": Dealer.cost(db, t, playing),
		"beats": t.beats,
		"goal": db.rules.goal
	}
	var options := []
	for slot in row.size() + 1:
		var game = Show.new(db, ticket)
		var move: Array = final.duplicate()
		move[3] = slot
		if not game.restore(ticket, cut) or not game.act(move, true):
			quit(1)
			return
		var after: Array = game.table.hearts.duplicate()
		var singers := []
		for e in game.clips:
			if e.kind == "score":
				singers.append([e.card.id, e.n])
		while (
			game.table.winner < 0
			and (game.table.side == 1 or game.table.turn == t.turn)
			and game.moves.size() < cut + 60
		):
			var next := game.plan()
			if not game.act(next):
				quit(1)
				return
		var line := {
			"slot": slot,
			"immediate": after,
			"final": game.table.hearts,
			"singers": singers,
			"moves": game.moves.slice(cut),
			"winner": game.table.winner
		}
		print("Slot ", slot, " ", after, " -> ", game.table.hearts, " ", game.table.winner)
		options.append(line)
	if args.size() > 1:
		var file := FileAccess.open(args[1].path_join("turn.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(board, "  ", false) + "\n")
		file.close()
		file = FileAccess.open(args[1].path_join("branches.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(options, "  ", false) + "\n")
		file.close()
	quit()


func strip(c: Dictionary) -> Dictionary:
	return {"id": c.id, "points": Dealer.value(db, c)}
