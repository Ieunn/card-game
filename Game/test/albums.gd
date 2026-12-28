extends "res://test/visual.gd"


func run() -> void:
	var args=OS.get_cmdline_user_args()
	if "en" in args:
		app.action("settings")
		app.action("lang")
		app.action("close")
		out=out.path_join("en")
		DirAccess.make_dir_recursive_absolute(out)
	app.enter("replay",app.features[1])
	var g=app.gig
	for m in g.film: g.show.act(m)
	app.screen.reset(g.Resolve.view(g.show.table))
	g.finished=true
	app.finish_show()
	await grab("closing")
	await tap("show.decks")
	await move_to(Vector2(1193,563))
	await frames(18)
	await snap("pair")
	await tap("remix:0")
	await grab("custom")
	await tap("save")
	await grab("copy")
	await tap("use")
	await tap("level")
	await tap("rival_next:1")
	await tap("opponent:"+app.profile.band.rid)
	await grab("challenge")
	app.request_exit()
