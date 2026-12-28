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


func until(test:Callable,limit:=4000) -> void:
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



func at_prompt() -> bool:
	return app.gig.state=="ask" and app.screen.can_answer


func our_turn() -> bool:
	return app.gig.state=="idle"


func score(points:Array, label:String) -> void:
	check(app.gig.show.table.hearts==points,label+" (rules)")
	check(app.screen.meter.scores==points,label+" (display)")


func result() -> void:
	await until(func():return app.overlay!=null,7000)
	await frames(9)
	check(app.overlay.kind=="result","the final score opens")
