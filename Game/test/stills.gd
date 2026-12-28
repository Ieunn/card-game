extends "res://test/input.gd"


func run() -> void:
	var t:Dictionary=app.features[0].duplicate(true)
	t.moves.resize(38)
	t.moves.append(["play",28,0])
	app.enter("play",t,true,true)
	await frames(35)
	if app.gig.show.table.hearts!=[63,58]:
		printerr("Unexpected score ",app.gig.show.table.hearts)
		app.request_exit(1)
		return
	await snap("alt63")
	print("FORK ",app.gig.show.table.hearts)
	app.request_exit()
