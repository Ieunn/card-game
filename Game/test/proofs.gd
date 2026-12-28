extends SceneTree

const Store = preload("res://content/json_store.gd")
const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")
var errors := 0
var checked := 0


func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		printerr("FAILED ", label)
		errors += 1


func read(path: String):
	return Store.normalize(JSON.parse_string(FileAccess.get_file_as_string(path)))


func _init() -> void:
	var db := Catalog.new()
	var base := ProjectSettings.globalize_path("res://../Report").simplify_path()
	var list: Dictionary = read("res://data/feature.json")
	var board: Dictionary = read(base.path_join("turn.json"))
	var branches: Array = read(base.path_join("branches.json"))
	check(board.signature == db.signature, "report version")
	for name in list:
		var recording: Dictionary = list[name]
		check(Show.valid_header(db, recording), "valid header " + name)
		var g := Show.new(db, recording)
		for move in recording.moves:
			check(g.plan() == move, "recorded line " + name)
			check(g.act(move), "legal recording " + name)
		check(g.table.winner == 0 and g.history[recording.start].side == 0, "comeback " + name)
	var sample: Dictionary = list[board.feature]
	for branch in branches:
		var s := Show.new(db, sample)
		check(s.restore(sample, board.at), "restore")
		check(s.table.hearts == board.hearts, "starting hearts")
		var first := true
		for action in branch.moves:
			if not first:
				check(s.plan() == action, "same continuation")
			check(s.act(action), "legal action")
			if first:
				check(s.table.hearts == branch.immediate, "immediate score")
			first = false
		check(s.table.hearts == branch.final and s.table.winner == branch.winner, "result")
	if errors == 0:
		print("PASS recordings ", checked, " checks")
	quit(int(errors > 0))
