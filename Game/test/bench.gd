extends "res://test/input.gd"


func report(name: String, samples: Array) -> void:
	samples.sort()
	print("BENCH ", name, " n=", samples.size(), " p50=", samples[samples.size() >> 1],
		"us p95=", samples[floori(samples.size() * .95)], "us")


func run() -> void:
	await frames(40)
	app.action("collection")
	var editor = app.screen
	editor.command("edit", "")
	var card: String = editor.draft.cards.front()
	var samples := []
	var retained := 0
	for i in 220:
		var id: int = editor.sheet.name_box.get_instance_id()
		var start := Time.get_ticks_usec()
		editor.command("remove" if i % 2 == 0 else "add", card)
		var elapsed := Time.get_ticks_usec() - start
		if i >= 20:
			samples.append(elapsed)
			retained += int(editor.sheet.name_box.get_instance_id() == id)
		await process_frame
	report("edit", samples)
	print("BENCH retained input ", retained, "/", samples.size())
	app.home()
	app.action("play")
	app.gig.keep([])
	await frames(130)
	samples.clear()
	for i in 1200:
		var start := Time.get_ticks_usec()
		app.screen.step(1.0 / 60)
		if i >= 100:
			samples.append(Time.get_ticks_usec() - start)
	report("board step without draw", samples)
	app.home()
	await benchmark_demo()
	print("PASS bench")
	app.request_exit()


func benchmark_demo() -> void:
	var dispatch := []
	var settled := []
	var pending := []
	for game in 7:
		var session = app.services.Play(true, 151 + game)
		for move in 120:
			if session.Position.winner >= 0:
				break
			var start := Time.get_ticks_usec()
			session.Think()
			if game > 0:
				dispatch.append(Time.get_ticks_usec() - start)
			while true:
				start = Time.get_ticks_usec()
				var result = session.TakeTurn()
				var elapsed := Time.get_ticks_usec() - start
				if game > 0:
					if result != null:
						settled.append(elapsed)
					else:
						pending.append(elapsed)
				if result != null:
					break
				await process_frame
	report("schedule coach", dispatch)
	report("resolve and present", settled)
	if not pending.is_empty():
		report("poll coach", pending)
