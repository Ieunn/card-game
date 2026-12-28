extends "res://test/input.gd"

func run() -> void:
	await click(Vector2(326,482))
	await frames(24)
	print("play ",app.gig!=null)
	await snap("play")
	await move_to(Vector2(439,681))
	press(true)
	await move_to(Vector2(934,318),26)
	await frames(16)
	await snap("drag")
	press(false)
	await move_to(Vector2(1524,579))
	await frames(22)
	await snap("lead")
	await frames(33)
	await snap("beat")
	print("after ", app.gig.state)
	for i in 12:
		await frames(27)
		await snap("beat"+str(i))
		if app.gig.state=="ask":
			print("request ",app.gig.show.song.prompt)
			if app.screen.offers:
				await click(app.screen.offers.cards[0].center())
			elif app.gig.show.song.prompt.kind == "hand":
				await click(app.screen.hand[1].center())
			else:
				await key(KEY_4)
	print("show ",app.gig.state," ",app.gig.show.table.turn, " ",app.gig.show.table.hearts)
	app.request_exit()
