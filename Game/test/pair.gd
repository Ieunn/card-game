extends "res://test/input.gd"

const Store = preload("res://content/json_store.gd")
const Bot = preload("res://test/observer.gd")

var who := 0
var cache := ""
var limit := 0
var score := false
var disconnect_once := false
var full_log := []
var forfeit := false


func configure() -> void:
	var args := OS.get_cmdline_user_args()
	who = int(args[1])
	app.link_settings = Store.read(args[0])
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
	await tap("start")
	if not app.gig:
		await shot("waiting")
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
	await frames(17)
	await shot("result")
	var end: Dictionary = app.gig.show.table
	if not forfeit and app.gig.cause != "score" or forfeit and app.gig.cause != "resign":
		printerr("Incorrect termination: ", app.gig.cause)
		quit(1)
		return
	if not forfeit:
		if app.profile.shows.size() != 1 or not app.profile.ongoing.is_empty():
			printerr("Missing recording")
			quit(1)
			return
		await tap("show.decks")
		await frames(9)
		await shot("decks")
		await tap("close")
		await tap("live.replay")
		await frames(25)
		if app.gig.mode != "replay" or app.gig.show.table.leads != end.leads:
			printerr("Wrong replay perspective")
			quit(1)
			return
		await tap("pause_menu")
	await tap("menu")
	await frames(20)
	print("PAIR FINISH ", who, " ", end.hearts[0], " ", end.hearts[1], " ", end.winner, " ", prev)
	app.request_exit()
