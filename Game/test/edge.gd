extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")
const ALBUMS = [
	"riff duo blast photo disco curtain break headset soda",
	"riff loop duo blast photo disco curtain break headset",
	"riff loop duo blast photo disco curtain break drum",
	"riff loop duo photo disco vinyl headset soda drum",
	"star mochi shark bird cherry dots peach fox frog",
	"riff duo blast disco vinyl curtain break headset call"
]
var db
var failed := 0
var count := 0
var longest := 0
var rescues := 0


func record(ids: String, lead: String) -> Dictionary:
	var list := []
	for k in ids.split(" "):
		list.append_array([k, k])
	return {"cards": list, "lead": lead, "name": "B"}


func _init() -> void:
	db = Catalog.new()
	var args = OS.get_cmdline_user_args()
	var cycles: int = int(args[0]) if not args.is_empty() else 1
	for i in ALBUMS.size():
		var names: String = ALBUMS[i]
		for combo in [["dj", "dj"], ["snow", "snow"], ["dj", "snow"], ["dj", "summer"]]:
			var band := record(names, combo[0])
			if not db.valid_set(band):
				printerr("Bad collection")
				quit(1)
				return
			for j in cycles:
				var seed_value: int = 86123 + i * 631 + j * 11
				run(Show.pairing(db, seed_value, band, "groove", band, j % 2, combo[1]), i)
	print("EDGES ", count, " shows, ", failed, " stuck, ", longest, " moves max, ", rescues, " refills")
	quit(int(failed > 0))


func run(header: Dictionary, index: int) -> void:
	var gig := Show.new(db, header, false)
	var t: Dictionary = gig.table
	var empty := 0
	count += 1
	while t.winner < 0 and gig.moves.size() < 300:
		var m := gig.plan()
		var idle: bool = m[0] == "pass" and t.stage.is_empty()
		if not gig.act(m):
			break
		if idle and not t.stage.is_empty():
			rescues += 1
		if idle and t.stage.is_empty():
			empty += 1
			if empty > 12:
				break
		elif not t.stage.is_empty():
			empty = 0
	longest = maxi(longest, gig.moves.size())
	if t.winner < 0:
		if failed < 6:
			print(
				"STUCK ",
				header.seed,
				" skills ",
				t.skills,
				" stage ",
				t.stage.map(func(c): return c.id),
				" recent ",
				gig.moves.slice(-6),
				" example ",
				index,
				" ",
				t.leads,
				" ",
				t.hearts,
				" ",
				t.turn,
				" ",
				t.hands.map(func(cards): return cards.map(func(k): return k.id))
			)
		failed += 1
