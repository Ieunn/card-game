extends "res://test/input.gd"


var who := 0
var limit := 0
var recording := false
var disconnect_once := false
var full_log := []
var forfeit := false


func configure() -> void:
	var args := OS.get_cmdline_user_args()
	who = int(args[1])
	app.link_path = args[0]
	recording = "film" in args
	app.local_cache = args[2]
	app.save_path = "user://pair.json"
	out = args[3]
	forfeit = "resign" in args
	limit = Time.get_ticks_msec() + 160000


func tap(key: String) -> void:
	var panel = app.overlay if app.overlay else app.screen
	if not panel.actions.has(key):
		printerr("MISSING action ", key)
		quit(1)
		return
	var b = panel.actions[key]
	await click(b.get_global_transform() * b.pivot_offset, 3)
	await frames(7)


func shot(key: String) -> void:
	if not full_log.has(key):
		full_log.append(key)
		await snap("p" + str(who) + "_" + key)


func reconnect() -> void:
	var t: Dictionary = app.gig.table
	var seat: String = JSON.parse_string(FileAccess.get_file_as_string(app.local_cache)).key
	await restart()
	while not app.gig and Time.get_ticks_msec() < limit:
		await process_frame
	if not app.gig or app.gig.table != t or JSON.parse_string(FileAccess.get_file_as_string(app.local_cache)).key != seat:
		printerr("Resume mismatch")
		quit(1)
		return
	print("RETURNED ", Fixtures.Revision(app.link))
	disconnect_once = true


func run() -> void:
	app.ui.player.Graduate()
	app._setting("pace")
	app._setting("pace")
	app.ui.player.Equip("night" if who == 0 else "festival")
	if who == 0:
		app.ui.player.Equip("mint")
	while app.link.State != "ready" and Time.get_ticks_msec() < limit:
		await process_frame
	await frames(22)
	await tap("online")
	await frames(20)
	await tap("album:3" if who == 0 else "album:5")
	await frames(14)
	await shot("select")
	if who == 1:
		var signal_file := out.path_join("enlisted")
		while not FileAccess.file_exists(signal_file) and Time.get_ticks_msec() < limit:
			await process_frame
		if not FileAccess.file_exists(signal_file):
			printerr("First client did not enter the queue")
			quit(1)
			return
	elif not recording:
		await tap("start")
		while app.link.State != "waiting" and Time.get_ticks_msec() < limit:
			await process_frame
		await frames(28)
		await shot("waiting")
		if app.link.State != "waiting":
			printerr("Could not join queue")
			quit(1)
			return
		await tap("cancel")
		await frames(10)
		if app.screen.queued or app.link.State != "ready":
			printerr("Cancel stuck")
			quit(1)
			return
	await tap("start")
	if who == 0:
		while app.link.State != "waiting" and Time.get_ticks_msec() < limit:
			await process_frame
		await frames(89 if recording else 22)
		await shot("waiting")
		var signal_file := FileAccess.open(out.path_join("enlisted"), FileAccess.WRITE)
		signal_file.close()
	while not app.gig and Time.get_ticks_msec() < limit:
		if app.screen.tuner and app.screen.tuner.locked:
			await shot("tuned")
		await process_frame
	if recording:
		print("ON STAGE ", Engine.get_process_frames())
	if not full_log.has("tuned"):
		printerr("Missed lock-on")
		quit(1)
		return
	var prev := -1
	while Time.get_ticks_msec() < limit:
		await process_frame
		if app.overlay and app.overlay.kind == "live_end":
			break
		if not app.gig or not app.screen.playable():
			continue
		await frames(12)
		if not app.screen.playable():
			continue
		var t: Dictionary = app.gig.table
		if t.has("hands") or app.gig.can_undo() or t.has("decks") or t.deck.size() != t.remaining[0]:
			printerr("Invalid public view")
			quit(1)
			return
		if t.opening:
			await shot("keep")
			await click(app.screen.cards.hand[0].center())
			await tap("keep")
			continue
		if Fixtures.Revision(app.link) == prev:
			printerr("No response after ", prev)
			quit(1)
			return
		if forfeit and who == 0:
			await tap("pause_menu")
			await tap("resign")
			await tap("quit.online")
			continue
		if t.turn >= 2 and who == 0 and not disconnect_once:
			await reconnect()
			await frames(8)
		prev = Fixtures.Revision(app.link)
		if t.stage.size() >= 3 and t.offers.is_empty():
			await shot("stage")
		var move: Array = Observer.choose(t)
		print("REV ", prev, " S ", t.hearts, " ", move)
		match move[0]:
			"pass":
				await tap("pass")
			"pick":
				if t.offers[0].talent:
					await shot("talent")
				var index: int = t.offers.front().ids.find(move[1])
				await click(app.screen.cards.offers[index].center())
			"play":
				await perform_play(move, "p" + str(who) + "_position")
	if not app.overlay or app.overlay.kind != "live_end":
		printerr("Live result missing at ", app.link.State)
		quit(1)
		return
	await frames(32)
	await shot("result")
	var end: Dictionary = app.gig.table
	if not forfeit and app.gig.cause != "score" or forfeit and app.gig.cause != "resign":
		printerr("Incorrect termination: ", app.gig.cause)
		quit(1)
		return
	if app.ui.player.History().size() != 1 or app.ui.player.Ongoing:
		printerr("Missing result")
		quit(1)
		return
	if not forfeit:
		await tap("show.decks")
		await frames(9)
		await shot("decks")
		await tap("close")
	await tap("menu")
	await frames(24)
	await tap("profile")
	await shot("history")
	if app.ui.player.History()[0].hearts != end.hearts or not app.ui.player.History()[0].online:
		printerr("Wrong history perspective")
		quit(1)
		return
	await tap("close")
	print("PAIR FINISH ", who, " ", end.hearts[0], " ", end.hearts[1], " ", end.winner, " ", prev)
	app.request_exit()
