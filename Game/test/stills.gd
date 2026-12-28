extends "res://test/input.gd"

const Store = preload("res://content/json_store.gd")


# Render the four possible finishes of the interactive playtest from the actual match.
func run() -> void:
	var root_dir := ProjectSettings.globalize_path("res://../Report").simplify_path()
	var scene: Dictionary = Store.read(root_dir.path_join("turn.json"))
	var options = Store.normalize(JSON.parse_string(FileAccess.get_file_as_string(root_dir.path_join("branches.json"))))
	var moments = Store.read("res://data/feature.json")
	for line in options:
		var t: Dictionary = moments[scene.feature].duplicate(true)
		t.moves.resize(scene.at)
		app.enter("play", t, true, true)
		await frames(19)
		var m: Array = line.moves[0]
		await perform_play(m, "slot" + str(line.slot), 14)
		for frame in 580:
			if app.overlay or app.gig.state == "idle":
				break
			await process_frame
		await frames(22)
		if app.gig.show.table.hearts != line.immediate:
			printerr("Unexpected score ", line.slot, " ", app.gig.show.table.hearts)
			app.request_exit(1)
			return
		await snap("after" + str(line.slot))
		app.home()
		await frames(3)
	print("PASS placements ", options.size())
	app.request_exit()
