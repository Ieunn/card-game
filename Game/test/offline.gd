extends "res://test/roundtrip.gd"

func configure() -> void:
	no_snapshots = true
	var prefix := "user://offline_%s" % Time.get_ticks_usec()
	app.save_path = prefix + ".json"
	app.link_path = prefix + "_link.json"
	var source: String = Boot.Concert.ContentPath().path_join("online.json")
	var json := FileAccess.get_file_as_string(source)
	var settings: Dictionary = JSON.parse_string(json)
	json = json.replace(settings.endpoint, "wss://127.0.0.1:1/concert")
	json = json.replace(settings.trust, "no-such-test-certificate.crt")
	var output := FileAccess.open(app.link_path, FileAccess.WRITE)
	output.store_string(json)
	output.close()


func run() -> void:
	await frames(32)
	check(app.link.State == "config", "reject missing certificate")
	await tap("online")
	if not check(app.gig.mode == "lesson", "first match opens rehearsal"):
		return
	await tap("skip")
	check(
		app.screen is Boot.Lineup and app.screen.online and app.screen.actions.start.locked,
		"skip to disconnected lobby"
	)
	await tap("back")
	await restart()
	await frames(32)
	check(app.ui.player.Graduated, "rehearsal flag preserved on disk")
	await tap("training")
	if not check(app.screen is Boot.Lineup and not app.screen.online, "skip saved after restart"):
		return
	await tap("start")
	await ready_to_act()
	if not check(app.gig.mode == "play" and app.gig.table.opening, "offline deal"):
		return
	await tap("keep")
	await ready_to_act()
	var hand: Array = app.gig.table.hand
	await restart()
	await frames(32)
	check(app.ui.player.Graduated and app.ui.player.Ongoing, "ongoing practice saved")
	await tap("training")
	await tap("resume")
	await ready_to_act()
	check(app.gig.table.hand == hand, "resume from the saved table")
	app.gig.pass_turn()
	check(app.gig.can_undo(), "practice undo")
	app.gig.undo()
	check(app.gig.table.hand == hand and app.gig.table.side == 0, "resume and undo")
	var save_path: String = app.save_path
	var link_path: String = app.link_path
	root.remove_child(app)
	app.free()
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(link_path)
	if not failed:
		print("PASS offline ", checks, " checks")
	quit(1 if failed else 0)
