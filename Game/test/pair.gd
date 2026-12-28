extends "res://test/input.gd"

const Store = preload("res://content/json_store.gd")
const Bot = preload("res://test/observer.gd")

var who := 0
var folder := ""
var limit := 0
var recording := false
var disconnect_once := false
var full_log := []
var forfeit := false


func configure() -> void:
	var args := OS.get_cmdline_user_args()
	who = int(args[1])
	app.link_settings = Store.read(args[0])
	folder = args[0].get_base_dir()
	app.ready.connect(func(): app.link.folder = folder, CONNECT_ONE_SHOT)
	recording = "film" in args
	app.local_cache = args[2]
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
	var t: Dictionary = app.gig.show.table
	var room: String = app.link.room
	var key: String = app.link._token
	app.link.shutdown()
	await frames(35)
	app.link = Boot.Gateway.new(app.db, app.link_settings, app.local_cache)
	app.link.folder = folder
	app.gig.link = app.link
	app.link.stage.connect(app._network_stage)
	app.link.problem.connect(app._network_error)
	while app.link.state != "playing" and Time.get_ticks_msec() < limit:
		await process_frame
	if app.link.room != room or app.link._token != key or app.gig.show.table != t:
		printerr("Resume mismatch")
		quit(1)
		return
	print("RETURNED ", app.gig.revision)
	disconnect_once = true


func run() -> void:
	app.profile.soundcheck = true
	app.profile.speed = 2
	app.profile.wardrobe.select("night" if who == 0 else "festival")
	if who == 0:
		app.profile.wardrobe.select("mint")
	while app.link.state != "ready" and Time.get_ticks_msec() < limit:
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
		while app.link.state != "waiting" and Time.get_ticks_msec() < limit:
			await process_frame
		await frames(28)
		await shot("waiting")
		if app.link.state != "waiting":
			printerr("Could not join queue")
			quit(1)
			return
		await tap("cancel")
		await frames(10)
		if app.screen.queued or not app.link.wanted.is_empty():
			printerr("Cancel stuck")
			quit(1)
			return
	await tap("start")
	if who == 0:
		while app.link.state != "waiting" and Time.get_ticks_msec() < limit:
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
	var bot = Boot.Show.Strategy.new(app.db, "groove")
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
		var t: Dictionary = app.gig.show.table
		if not t.hands[1].all(func(c): return c == null) or app.gig.can_undo() or t.decks[1] != []:
			printerr("Invalid public view")
			quit(1)
			return
		if t.opening:
			await shot("keep")
			await click(app.screen.hand[0].center())
			await tap("keep")
			continue
		if app.gig.revision == prev:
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
		prev = app.gig.revision
		if t.stage.size() >= 3 and t.offers.is_empty():
			await shot("stage")
		var move: Array = Bot.choose(bot, t)
		print("REV ", prev, " S ", t.hearts, " ", move)
		match move[0]:
			"pass":
				await tap("pass")
			"pick":
				if t.offers[0].get("kind") == "talent":
					await shot("talent")
				var index: int = t.offers.front().ids.find(move[1])
				await click(app.screen.offers[index].center())
			"play":
				await perform_play(move, "p" + str(who) + "_position")
	if not app.overlay or app.overlay.kind != "live_end":
		printerr("Live result missing at ", app.link.state)
		quit(1)
		return
	await frames(32)
	await shot("result")
	var end: Dictionary = app.gig.show.table
	if not forfeit and app.gig.cause != "score" or forfeit and app.gig.cause != "resign":
		printerr("Incorrect termination: ", app.gig.cause)
		quit(1)
		return
	if app.profile.shows.size() != 1 or not app.profile.ongoing.is_empty() or app.profile.shows[0].has("moves"):
		printerr("Missing history or stale recording")
		quit(1)
		return
	if app.overlay.actions.has("live.replay") or app.overlay.actions.has("highlight"):
		printerr("Replay control in results")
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
	if app.profile.shows[0].hearts != end.hearts or not app.profile.shows[0].online:
		printerr("Wrong history perspective")
		quit(1)
		return
	await tap("close")
	print("PAIR FINISH ", who, " ", end.hearts[0], " ", end.hearts[1], " ", end.winner, " ", prev)
	app.request_exit()
