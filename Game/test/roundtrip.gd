extends "res://test/input.gd"

var fails := 0
var checks := 0


func check(value:bool,label:String) -> void:
	checks+=1
	if not value:
		printerr("FAILED ",label)
		fails+=1


func button(id:String) -> void:
	var ui = app.overlay if app.overlay else app.screen
	if not ui.actions.has(id):
		printerr("MISSING ",id," (",ui.actions.keys(),")")
		app.request_exit(1)
		await frames(50)
		return
	var b = ui.actions[id]
	await click(b.get_global_transform()*(b.size*.5))
	await frames(9)


func until(test:Callable,limit:=1600) -> void:
	for i in limit:
		if test.call(): return
		await process_frame
	printerr("Timeout ",app.gig.state if app.gig else "no gig")
	app.request_exit(1)
	await frames(60)


func drag(a:int,b:int) -> void:
	var v = app.screen
	await move_to(v.hand[a].center())
	press(true)
	await move_to(v.stage[b].center(),12)
	await frames(7)
	press(false)
	await move_to(Vector2(1566,526),4)


func run() -> void:
	await button("watch")
	check(not app.feature.is_empty(),"featured recording")
	await snap("qaWatch")
	await button("swap")
	await frames(13)
	check(app.gig.show.table.hearts==[11,10],"score from take")
	check(app.gig.human(),"take")
	await snap("qaFork")
	await drag(3,1)
	await until(func():return app.gig.state=="idle")
	check(app.gig.show.table.hearts==[18,24],"alternative")
	await button("undo")
	check(app.gig.show.table.hearts==[11,10],"undo")
	await button("pause_menu")
	await snap("qaPause")
	await button("settings")
	await button("lang")
	check(app.db.locale=="en","language")
	await button("volume:music:-0.1")
	await button("volume:effects:0.1")
	await button("motion")
	await button("pace")
	await button("pace")
	await button("confirm:close")
	await button("menu")
	await snap("qaEnglish")
	await button("resume")
	check(app.gig.show.table.hearts==[11,10],"resume")
	await snap("qaEnglishDesk")
	await key(KEY_2)
	await key(KEY_4)
	await until(func():return app.gig.state=="idle")
	check(app.gig.show.table.hearts==[18,19],"same input same outcome")
	await button("pause_menu")
	await button("settings")
	await button("lang")
	await button("motion")
	await button("confirm:close")
	await button("menu")
	await button("watch")
	await button("featured")
	await frames(9)
	await button("pause")
	check(app.gig.paused,"paused")
	await button("stepnext")
	check(app.gig.paused and app.gig.show.table.turn==1,"step")
	check(app.screen.hand[0].center().y < 755,"hand in position")
	await snap("qaHold")
	await button("stepnext")
	await button("stepback")
	check(app.gig.show.table.turn==1,"step back")
	await button("stepback")
	await button("pause")
	await until(func():return app.gig.announced)
	await frames(6)
	await snap("qaReads")
	await until(func():return app.screen.offers!=null)
	await button("pause")
	check(app.gig.paused,"pause at invitation")
	await snap("qaOffer")
	await button("pause")
	await until(func():return app.screen.hit_chorus)
	await frames(5)
	await snap("qaEncore")
	await until(func():return app.overlay!=null,4800)
	await frames(18)
	check(app.overlay.kind=="result","finished")
	check(app.gig.show.table.hearts==[44,41],"replay unchanged")
	await snap("qaWin")
	await button("rewatch")
	await button("stepnext")
	await button("stepnext")
	await button("take")
	check(app.gig.human() and app.gig.show.table.turn==2,"take over replay")
	await button("pause_menu")
	await button("menu")
	await button("resume")
	check(app.gig.show.table.hearts==[18,19],"prior game safe during takeover")
	await button("pause_menu")
	await button("menu")
	await button("collection")
	for i in 3:
		await frames(5)
		await snap("qaBook"+str(i))
		await button("page:"+str((i+1)%3))
	await key(KEY_ESCAPE)
	await button("watch")
	app.debug_seed = 7168
	await button("new_watch")
	await until(func():return app.overlay!=null,4800)
	check(app.gig.mode=="watch" and app.profile.shows.size()==1,"save show")
	var result = app.gig.show.table.duplicate(true)
	await button("menu")
	await button("watch")
	await snap("qaArchive")
	await button("record:0")
	await until(func():return app.overlay!=null,4800)
	check(app.gig.show.table==result,"archive")
	print("UI CHECKS ",checks," FAILED ",fails," RESULT ",result.hearts)
	app.request_exit(1 if fails else 0)
