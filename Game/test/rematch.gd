extends "res://test/fixture.gd"

const Show = preload("res://core/show.gd")
const Review = preload("res://test/review.gd")


func run() -> void:
	var entry:Array = Review.SETS[1]
	var previous = Show.new(app.db,entry[0],entry[1],false,{"first":entry[2]})
	while previous.table.winner<0:
		if previous.table.side==1:
			previous.autoplay()
		else:
			var first: Array = entry[4][previous.table.played[0]]
			if not previous.perform({"index":first[0]-1,"seat":first[1]-1,"choices":first.slice(2)}):
				app.request_exit(1)
				return
		if not previous.commit():
			app.request_exit(1)
			return
	app.profile.speed = 2
	app.profile.rival = "ace"
	app.enter("play",previous.ticket())
	await result()
	score([76,96],"first result")
	check(app.overlay.actions.has_all(["repeat","retry"]),"restart the deal or just the finish")
	await snap("qaLossNew")
	app.db.locale="en"
	app.modal("result")
	await frames(5)
	await snap("qaLossEnglish")
	app.db.locale="zh_CN"
	app.modal("result")
	var next: int = app.profile.next_first
	await button("repeat")
	await until(our_turn)
	check(app.gig.show.table==previous.snapshots[1],"same first reply")
	check(next==app.profile.next_first,"order preserved")
	var replay: Array = Review.REDOS.back()
	for i in replay[4].size():
		var pair: Array = replay[4][i]
		await drag(pair[0]-1,pair[1]-1)
		for choice in pair.slice(2):
			await until(at_prompt)
			var desk = app.screen
			if desk.offers:
				if i==6: await snap("qaGuestWin")
				await click(desk.offers.cards[desk.offer_data.options.find(choice)].center())
			else:
				await click(desk.stage[app.gig.show.table.stage.find(choice)].center())
		if i<6: await until(our_turn)
	await result()
	score([63,62],"rematch with a different band")
	check(app.profile.shows.size()==2,"both results saved")
	check(app.profile.shows[0].seed==app.profile.shows[1].seed,"deal preserved")
	check(app.overlay.highlight.n==14,"winning song")
	await snap("qaRematch")
	await button("rewatch")
	check(app.gig.personal and app.gig.spectating(),"watch own play")
	await button("pause")
	for song in 14:
		await button("stepnext")
	await result()
	check(app.overlay.highlight.who=="你" and app.overlay.highlight.n==14,"own highlight after replay")
	await button("highlight")
	check(app.gig.personal and app.gig.mode=="spotlight","keep identity in clip")
	await button("pause_menu")
	await result()
	await button("menu")
	await button("watch")
	await button("record:1")
	check(app.gig.personal and app.gig.show.table.seed==376813,"open personal recording")
	await button("pause_menu")
	await button("menu")
	await button("watch")
	await button("featured")
	check(not app.gig.personal,"featured spectator")
	print("REMATCH CHECKS ",checks," FAILED ",fails)
	app.request_exit(1 if fails else 0)
