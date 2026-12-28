extends "res://test/input.gd"


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "en" in args:
		app.db.locale = "en"
		app.profile.language = "en"
		out = out.path_join("en")
		DirAccess.make_dir_recursive_absolute(out)
	app.profile.soundcheck = true
	app.profile.selected = 5
	app.profile.reduced = "still" in args
	app.home()
	await frames(29)
	await snap("bill")
	app.action("settings")
	await frames(8)
	await snap("settings")
	app.action("close")
	app.action("training")
	await frames(8)
	await snap("lineup")
	app.action("collection")
	await frames(8)
	await snap("bands")
	app.screen.command("edit", "")
	await frames(10)
	await snap("rack")
	app.screen.command("genre", "")
	await frames(7)
	await snap("genre")
	app.action("pick_lead")
	await frames(9)
	await snap("leads")
	app.home()
	app.action("store")
	await frames(24)
	await snap("shop")
	app.screen.change(1)
	app.screen._activate("pack:festival")
	app.screen._activate("look:1")
	await frames(21)
	await snap("equipped")
	app.screen.change(2)
	await frames(13)
	await snap("sleeve")
	app.home()
	app.enter("play")
	await frames(21)
	await snap("deal")
	app.gig.keep([])
	await frames(45)
	await snap("board")
	app.action("deck")
	await frames(8)
	await snap("pile")
	app.dismiss()
	var t: Dictionary = app.gig.show.table
	t.opening = false
	t.base = [61, 71]
	for id in ["won", "lost", "loud", "final"]:
		t.winner = 1 if id == "lost" else 0
		t.base[1] = 72 if id == "final" else 52
		t.hearts = [99, 61] if id == "loud" else [75, 81] if id == "lost" else [80, t.base[1]]
		app.profile.record(app.gig.show, id == "final")
		app.modal("result")
		await frames(28)
		var expected: String = {"won": "victory", "lost": "loss", "loud": "win.loud", "final": "win.final"}[id]
		if (
			app.overlay.heading != app.db.say(expected)
			or app.overlay.cover != ("crash" if id == "lost" else "tofu_sun_live")
		):
			printerr("FAILED finale ", id, " ", app.overlay.heading, " ", app.overlay.cover)
			app.request_exit(1)
			return
		await snap(id)
		app.dismiss()
	app.home()
	app.action("profile")
	await frames(10)
	await snap("profile")
	app.dismiss()
	print("PASS screens")
	app.request_exit()
