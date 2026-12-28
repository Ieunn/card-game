extends "res://test/input.gd"

var ticket: Dictionary
var prefix := ""
var trouble := false


func aim(k: String) -> void:
	var page = app.overlay if app.overlay else app.screen
	if not page.actions.has(k):
		printerr("Missing control ", k)
		trouble = true
		return
	var b = page.actions[k]
	await move_to(b.get_global_transform() * b.pivot_offset, 10)
	await frames(8)
	press(true)
	await frames(3)
	press(false)
	await move_to(Vector2(242, 540), 10)
	await frames(15)


func wait_play() -> void:
	for i in 950:
		if app.overlay or app.gig.state == "idle":
			return
		await process_frame
	trouble = true


func play_line() -> void:
	var v = app.screen
	var g = app.gig
	for i in 32:
		await wait_play()
		if app.overlay or trouble:
			return
		await frames(18)
		var n: int = g.show.moves.size()
		if n >= ticket.moves.size() or g.show.moves != ticket.moves.slice(0, n):
			printerr("Diverged at ", n)
			trouble = true
			return
		if n == ticket.start:
			await frames(24)
			await snap(prefix + "start")
		var m: Array = ticket.moves[n]
		match m[0]:
			"pass":
				await aim("pass")
			"play":
				await move_to(v.where(m[1]), 12)
				await frames(21)
				await snap(prefix + "play" + str(i))
				await perform_play(m, prefix + "slot" + str(i), 15)
			"pick":
				var at: int = g.show.table.offers[0].ids.find(m[1])
				await click(v.offers[at].center(), 12)
		await move_to(Vector2(236, 547), 10)
		await frames(10)


func run() -> void:
	var args = OS.get_cmdline_user_args()
	var features := Boot.Store.read("res://data/feature.json")
	if features.is_empty():
		app.request_exit(1)
		return
	var index := clampi(int(args[0]) if args.size() else 0, 0, features.size() - 1)
	prefix = "take" + str(index) + "_"
	ticket = features.values()[index]
	await frames(38)
	await snap("title")
	if "tour" in args:
		await aim("collection")
		await aim("album:3")
		await frames(24)
		await aim("edit")
		await aim("genre")
		await frames(26)
		await aim("back")
		await aim("back")
		await frames(15)
		await aim("store")
		await frames(20)
		await aim("select:festival")
		await aim("look:3")
		await frames(21)
		await aim("pack:festival")
		await aim("back")
		await frames(28)
	var cut: Dictionary = ticket.duplicate(true)
	if "tour" in args:
		cut.bands[0] = app.db.dress(cut.bands[0], app.profile.wardrobe.clothing())
	cut.moves.resize(cut.start)
	app.enter("play", cut, true)
	await frames(13)
	await snap(prefix + "bill")
	await frames(9)
	await play_line()
	await frames(43)
	if trouble or not app.overlay or app.gig.show.moves != ticket.moves:
		printerr("CAPTURE FAILED ", app.gig.show.moves.size())
		app.request_exit(1)
		return
	await snap(prefix + "finish")
	print("PERFORMANCE ", ticket.seed, " ", app.gig.show.table.hearts, " ", app.gig.show.moves.size(), " actions")
	await frames(24)
	app.request_exit()
