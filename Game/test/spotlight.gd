extends "res://test/fixture.gd"

const Show = preload("res://core/show.gd")
const LiveShows = preload("res://test/review.gd")
const MOVES = LiveShows.SETS[2][4]
const SCORES = [[2,12],[21,21],[33,38],[45,53],[59,55],[82,62],[129,73]]


func run() -> void:
	var stage = Show.new(app.db,501278,"jam")
	for i in 6:
		var pair: Array = MOVES[i]
		if not stage.perform({"index":pair[0]-1,"seat":pair[1]-1,"choices":pair.slice(2)}) or not stage.commit():
			printerr("Invalid performance ",i)
			app.request_exit(1)
			return
		stage.autoplay()
		check(stage.commit() and stage.table.hearts==SCORES[i],"round "+str(i+1))
		if i==0 and "arrows" in OS.get_cmdline_user_args():
			app.enter("play",stage.ticket())
			await frames(28)
			await move_to(app.screen.hand[1].center())
			press(true)
			await move_to(app.screen.stage[0].center(),15)
			await frames(12)
			await snap("qaLinks")
			press(false)
			app.request_exit(1 if fails else 0)
			return
	app.enter("play",stage.ticket())
	await frames(44)
	score([82,62],"last turn")
	await snap("qaOverture")
	await move_to(app.screen.hand[3].center(),14)
	await frames(13)
	press(true)
	await move_to(app.screen.stage[0].center(),23)
	await frames(16)
	await snap("qaDuo")
	press(false)
	await move_to(Vector2(1497,515),8)
	await until(at_prompt)
	await frames(19)
	check(app.screen.offer_data.options.has("bandit"),"bring in one last guest")
	var index: int = app.gig.show.table.hands[0].find("bandit")
	await click(app.screen.hand[index].center(),12)
	await move_to(Vector2(1500,554),10)
	await until(func():return app.screen.meter.record and app.screen.meter.scores[0]==129)
	check(app.screen.meter.count==47,"full score held before return")
	await frames(6)
	await snap("qaFortySeven")
	await result()
	score([129,73],"show result")
	var hero: Dictionary = app.overlay.highlight
	check(hero.lead=="otter" and hero.partner=="bird" and hero.n==47,"two singers with guests")
	await snap("qaBest")
	await frames(65)
	if "movie" not in OS.get_cmdline_user_args():
		await button("highlight")
		await until(func():return app.gig.state=="consider")
		await result()
		check(app.overlay.highlight==hero,"choice in a highlight")
		score([129,73],"after the clip")
		check(app.profile.shows.size()==1 and app.profile.ongoing.is_empty(),"one record")
	print("ENCORE CHECKS ",checks," FAILED ",fails," BEST ",hero.n)
	app.request_exit(1 if fails else 0)
