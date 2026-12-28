extends "res://test/input.gd"

# Render a recorded comeback by operating the live table. Run at 30 fps.
var ticket:Dictionary
var name_prefix:=""
var trouble:=false


func aim(k:String) -> void:
	var page=app.overlay if app.overlay else app.screen
	var b=page.actions[k]
	await move_to(b.get_global_transform()*b.pivot_offset,9)
	await frames(7)
	press(true)
	await frames(3)
	press(false)
	await move_to(Vector2(267,523),8)
	await frames(9)


func wait_play() -> void:
	for i in 3200:
		if app.overlay or app.gig.state=="idle": return
		await process_frame
	trouble=true


func tap_card(pt:Vector2) -> void:
	await move_to(pt,9)
	await frames(9)
	press(true)
	await frames(3)
	press(false)
	await frames(4)


func play_line() -> void:
	var v=app.screen
	var g=app.gig
	var offered:=false
	for i in 32:
		await wait_play()
		if app.overlay: return
		await frames(10)
		var n:int=g.show.moves.size()
		if n>=ticket.moves.size() or g.show.moves!=ticket.moves.slice(0,n):
			printerr("Diverged at ",n)
			trouble=true
			return
		if n==ticket.start:
			await move_to(Vector2(260,520))
			await frames(21)
			await snap(name_prefix+"start")
		if g.show.table.hearts==[60,68]:
			await frames(10)
			await snap(name_prefix+"reply")
		if g.show.table.hearts==[52,53]:
			await frames(10)
			await snap(name_prefix+"solo")
		var m:Array=ticket.moves[n]
		match m[0]:
			"pass":
				await frames(9)
				await snap(name_prefix+"hand"+str(n))
				await aim("pass")
			"play":
				var from:Vector2=v.pieces[m[1]].center() if m[1]!=0 else v.skill_box.get_center()
				await tap_card(from)
				if m[2]!=0:
					var to:Vector2=v.pieces[m[2]].center()
					await move_to(to,11)
					await frames(9)
					if not offered:
						offered=true
						await snap(name_prefix+"target")
					press(true)
					await frames(3)
					press(false)
				await move_to(Vector2(259,522),7)
			"pick":
				var at:int=g.show.table.offers[0].ids.find(m[1])
				await tap_card(v.offers[at].center())
	await wait_play()


func run() -> void:
	var args=OS.get_cmdline_user_args()
	app.feature_index=clampi(int(args[0]) if args.size() else 0,0,app.features.size()-1)
	name_prefix="take"+str(app.feature_index)+"_"
	ticket=app.feature
	await frames(21)
	await snap("title")
	await aim("watch")
	await frames(22)
	await snap(name_prefix+"bill")
	await aim("swap")
	await frames(9)
	await play_line()
	await frames(42)
	if trouble or not app.overlay or app.gig.show.moves!=ticket.moves:
		printerr("CAPTURE FAILED ",app.gig.show.moves.size())
		app.request_exit(1)
		return
	await snap(name_prefix+"finish")
	print("PERFORMANCE ",ticket.seed," ",app.gig.show.table.hearts," ",app.gig.show.moves.size()," actions")
	await frames(20)
	app.request_exit()
