extends "res://test/input.gd"


func tap(id:String) -> void:
	var parent=app.overlay if app.overlay else app.screen
	if not parent.actions.has(id):
		printerr("Missing button ",id)
		return
	var b=parent.actions[id]
	await click(b.get_global_transform()*b.pivot_offset)
	await frames(12)


func grab(id:String) -> void:
	await move_to(Vector2(259,521))
	await frames(16)
	await snap(id)


func run() -> void:
	var args=OS.get_cmdline_user_args()
	app.debug_seed=int(args[0]) if not args.is_empty() else 19
	if args.size()>=2 and args[1]=="en":
		app.action("settings")
		app.action("lang")
		app.action("close")
		out=out.path_join("en")
		DirAccess.make_dir_recursive_absolute(out)
	await grab("home")
	for id in ["guide","settings","level","watch"]:
		await tap(id)
		await grab(id)
		await tap("close")
	await tap("collection")
	await grab("album")
	await tap("pick_lead")
	await grab("role")
	await tap("close")
	await tap("edit")
	await grab("editor")
	await tap("add:peach")
	await move_to(app.screen.actions["remove:bird"].get_global_transform()*app.screen.actions["remove:bird"].pivot_offset)
	await frames(18)
	await snap("swap")
	await tap("filter:record")
	await grab("records")
	await tap("back")
	await tap("use")
	await tap("play")
	await grab("opening")
	await tap("keep")
	await frames(42)
	await grab("stage")
	await click(app.screen.pile_box.get_center())
	await frames(18)
	await move_to(Vector2(642,410))
	await frames(12)
	await snap("pile")
	await tap("close")
	if app.gig:
		var v=app.screen
		await move_to(v.skill_box.get_center())
		await frames(26)
		await snap("skill")
		var hand=app.gig.show.table.hands[0]
		var t=app.gig.show.table
		t.stage=[]
		for id in ["mochi","frog","shark","mix"]:
			t.stage.append(v.Dealer.make(t,id))
		hand.clear()
		t.beats=app.db.rules.maximum
		t.rounds[0]=5
		t.turn=8
		t.hearts=[33,34]
		t.base=t.hearts.duplicate()
		t.last="ticket"
		t.leads=["snow","sun"]
		for id in ["call","mix","nap","curtain","punk","bandit","cherry","loop"]:
			hand.append(v.Dealer.make(t,id,1 if id=="nap" else 0,4 if id=="nap" else 0))
			if hand.size()>=5:
				v.reset(app.gig.Resolve.view(t))
				v.ready_action()
				await grab("hand"+str(hand.size()))
		await move_to(v.hand[7].center())
		await frames(25)
		await snap("hover8")
		await click(v.hand[3].center())
		await move_to(v.stage[1].center())
		await frames(16)
		await snap("aim")
		await key(KEY_ESCAPE)
		await tap("pause_menu")
		await grab("pause")
		await tap("menu")
		await tap("watch")
		await tap("new_watch")
		await frames(115)
		await tap("pause")
		await grab("spectate")
	app.request_exit()
