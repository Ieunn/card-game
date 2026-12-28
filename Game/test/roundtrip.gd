extends "res://test/input.gd"

const Show=Boot.Show
var checks:=0
var log_fail:=[]
var stage_start:=0


func expect(ok:bool,note:String) -> bool:
	checks+=1
	if not ok:
		printerr("CHECK FAILED ",note)
		log_fail.append(note)
	return ok


func center(k:String) -> Vector2:
	var panel=app.overlay if app.overlay else app.screen
	if not expect(panel.actions.has(k),"button "+k): return Vector2(0,0)
	var b=panel.actions[k]
	return b.get_global_transform()*b.pivot_offset


func tap(k:String) -> void:
	if not log_fail.is_empty(): return
	await click(center(k),3)
	await frames(7)


func drag(a:Vector2,b:Vector2) -> void:
	await move_to(a)
	press(true)
	await frames(3)
	await move_to(b,11)
	press(false)
	await frames(9)


func wait_ready() -> void:
	for frame in 3500:
		if app.overlay or not app.gig or app.gig.state=="idle" or app.gig.paused: break
		await process_frame
	await frames(12)


func result() -> void:
	for frame in 9500:
		if app.overlay: break
		await process_frame
	await frames(12)
	expect(app.overlay!=null and app.overlay.kind=="result","result dialog")


func options() -> void:
	await tap("guide")
	await tap("ok")
	await tap("mute")
	expect(app.profile.muted,"mute")
	await tap("settings")
	await tap("volume:music:-0.1")
	expect(not app.profile.muted,"volume wakes sound")
	await tap("motion")
	expect(app.profile.reduced,"light motion")
	await tap("motion")
	await tap("lang")
	expect(app.db.locale=="en" and app.overlay.kind=="settings","english menu")
	await tap("lang")
	expect(app.db.locale=="zh_CN","chinese menu")
	await tap("pace")
	await tap("pace")
	await tap("close")
	await tap("level")
	await tap("rival_lead:snow")
	await tap("opponent:session")
	await tap("level_select:groove")
	await tap("ok")
	expect(app.profile.rival_lead=="snow" and app.profile.opponent=="session","separate rival settings")


func arrange() -> void:
	await tap("collection")
	var v=app.screen
	await tap("album:0")
	await tap("edit")
	var original:Array=v.draft.cards.duplicate()
	await tap("add:peach")
	expect(v.incoming=="peach" and v.draft.cards==original,"mark a swap")
	await tap("remove:bird")
	expect(v.incoming=="" and v.draft.cards.has("peach") and v.draft.cards.size()==18,"swap without empty slot")
	await drag(center("add:frog"),center("remove:star"))
	expect(v.draft.cards.has("frog") and v.draft.cards.count("star")==1,"drag to replace")
	await tap("add:peach")
	await key(KEY_ESCAPE)
	expect(not app.overlay and v.incoming=="" and v.editing,"cancel pending swap")
	await tap("reset")
	expect(v.draft.cards==original,"reset album")
	await tap("empty")
	await tap("confirm_clear")
	expect(v.draft.cards.is_empty() and v.actions.save.locked,"clear")
	await tap("back")
	await tap("confirm_discard")
	expect(not v.editing and v.draft.cards==original,"discard")
	await tap("copy")
	await tap("pick_lead")
	await tap("singer:dj")
	await tap("filter:record")
	await tap("cost:1")
	expect(v.catalog.all(func(id):return app.db.cards[id].cost==1 and not app.db.cards[id].has("value")),"filters")
	await tap("remove:bird")
	await tap("add:curtain")
	await tap("save")
	expect(v.chosen==6 and v.draft.lead=="dj" and v.draft.cards.has("curtain"),"copy, song and lead")
	await tap("create")
	expect(v.draft.cards.is_empty() and v.is_new,"empty starting set")
	await tap("filter:record")
	var pool:Array=v.catalog.duplicate()
	for id in pool.slice(0,8):
		await tap("add:"+id)
		await tap("add:"+id)
	await tap("next")
	await tap("add:"+pool[8])
	await tap("add:"+pool[8])
	v.name_box.text="夜班"
	await tap("save")
	expect(app.profile.band.name=="夜班" and app.profile.band.cards.size()==18,"new album")
	await tap("erase.set")
	await tap("confirm_erase")
	expect(app.profile.bands.size()==7,"delete only selected")
	await tap("newer")
	await tap("use")
	expect(app.profile.band.lead=="dj" and app.profile.band.cards.has("curtain"),"selected album")


func opening_seed() -> int:
	for n in range(19,200):
		var g:=Show.new(app.db,Show.pairing(app.db,n,app.profile.band,app.profile.level,app.profile.opponent,0,app.profile.rival_lead))
		for c in g.table.hands[0]:
			if c.id=="curtain": return n
	return -1


func board() -> void:
	app.debug_seed=opening_seed()
	await tap("play")
	var v=app.screen
	expect(v.opening() and v.hand.size()==4,"mulligan")
	await click(v.hand[1].center())
	expect(v.tossed==[1],"select card")
	await click(v.hand[1].center())
	expect(v.tossed.is_empty(),"unselect")
	await tap("keep")
	await wait_ready()
	expect(app.gig.show.table.leads==["dj","snow"],"manual match-up")
	var before:Dictionary=app.gig.show.table.duplicate(true)
	await click(v.pile_box.get_center())
	await frames(8)
	expect(app.overlay and app.overlay.kind=="deck","view draw pile")
	await tap("close")
	expect(app.gig.show.table==before,"draw pile has no side effects")
	await click(v.skill_box.get_center())
	expect(v.pointer.selected==0,"target skill")
	await click(center("pass"))
	expect(v.pointer.selected==-1 and app.gig.show.table==before,"cancel without passing")
	var slot:int=v.hand.map(func(c):return c.key).find("curtain")
	expect(slot>=0,"known opening")
	if not log_fail.is_empty(): return
	await drag(v.hand[slot].center(),v.stage[0].center())
	await wait_ready()
	expect(v.stage.size()==before.stage.size()-1 and app.gig.show.table.hearts[0]>0,"dragged target")
	await tap("undo")
	await wait_ready()
	expect(app.gig.show.table==before,"undo restores draw order")
	await click(v.skill_box.get_center())
	await click(v.stage[0].center())
	await wait_ready()
	expect(app.gig.show.table.used and v.stage.size()==before.stage.size()-1,"skill resolves")
	await tap("undo")
	await wait_ready()
	await tap("pause_menu")
	await tap("settings")
	await tap("lang")
	await tap("close")
	await tap("continue")
	expect(v.hand[slot].title==app.db.name_of("curtain") and app.db.locale=="en","localize while playing")
	await tap("pause_menu")
	await tap("settings")
	await tap("lang")
	await tap("close")
	await tap("menu")
	expect(app.gig==null and app.profile.ongoing.moves.size()==1,"suspend")
	await tap("resume")
	await wait_ready()
	expect(app.gig.show.table==before,"continue same hand")


func perform(m:Array) -> void:
	var v=app.screen
	match m[0]:
		"pick":
			var i:int=app.gig.show.table.offers[0].ids.find(m[1])
			await click(v.offers[i].center())
		"open": await tap("keep")
		"pass": await tap("pass")
		"play":
			var start:Vector2=v.pieces[m[1]].center() if m[1]!=0 else v.skill_box.get_center()
			if m[2]==0:
				await click(start)
			else:
				await click(start)
				await click(v.pieces[m[2]].center())


func finish() -> void:
	for i in 144:
		await wait_ready()
		if app.overlay or not log_fail.is_empty(): break
		var prior:int=app.gig.show.moves.size()
		var m:Array=app.gig.show.plan()
		await perform(m)
		if not expect(app.gig.show.moves.size()>prior and app.gig.show.moves[prior]==m,"manual input "+str(m)+" at "+str(prior)): break
	expect(app.overlay and app.overlay.kind=="result","complete match")
	if not log_fail.is_empty(): return
	expect(app.profile.ongoing.is_empty() and not app.profile.shows.is_empty(),"save result")
	var end:Dictionary=app.gig.show.table.duplicate(true)
	await tap("highlight")
	await result()
	expect(app.gig.show.table==end and app.gig.mode=="play","reprise returns")
	await tap("show.decks")
	await move_to(Vector2(1143,491))
	await frames(6)
	await tap("close")
	expect(app.overlay.kind=="result" and app.gig.show.table==end,"lineups close to the same result")
	await tap("rewatch")
	await result()
	expect(app.gig.show.table==end,"watch same match")
	await tap("repeat")
	expect(app.screen.opening(),"same starting cards")
	await tap("pause_menu")
	await tap("menu")


func audience() -> void:
	await tap("watch")
	await tap("record:0")
	await tap("pause")
	var g=app.gig
	expect(g.paused,"pause replay")
	if g.show.moves.is_empty(): await tap("stepnext")
	var old:Dictionary=g.show.table.duplicate(true)
	await tap("stepback")
	await tap("stepnext")
	expect(g.paused and g.show.table==old,"single step")
	var ongoing:Dictionary=app.profile.ongoing.duplicate(true)
	await tap("take")
	await wait_ready()
	expect(g.human() and not g.paused and not g.spectating(),"enter the replay")
	await tap("pause_menu")
	await tap("menu")
	expect(app.profile.ongoing==ongoing,"keep active match")
	await tap("watch")
	await tap("new_watch")
	await result()
	expect(not app.gig.personal and app.gig.show.table.winner>=0,"two bots finish")
	await tap("menu")
	if not app.feature.is_empty():
		await tap("watch")
		var at:int=app.feature.seed
		await tap("next_show")
		expect(app.feature.seed!=at,"choose a different night")
		await tap("prev_show")
		expect(app.feature.seed==at,"return to the hand")
		await tap("swap")
		await wait_ready()
		expect(app.gig.human() and app.gig.show.table.hearts==app.feature.round,"take over featured position")
		await tap("pause_menu")
		await tap("menu")
	await tap("replace")
	await tap("new")
	expect(app.screen.opening() and app.profile.next_first==0,"alternating opener")


func encore() -> void:
	await tap("pause_menu")
	await tap("menu")
	var pending:Dictionary=app.profile.ongoing.duplicate(true)
	await tap("watch")
	await tap("next_show")
	var cards:Array=app.feature.bands[0].cards.duplicate()
	await tap("featured")
	await result()
	await tap("show.decks")
	await tap("remix:0")
	expect(app.screen.editing and app.screen.is_new and app.screen.draft.cards==cards,"take the featured mix to the editor")
	var size:int=app.profile.bands.size()
	await tap("save")
	expect(app.profile.bands.size()==size+1 and app.profile.band.cards==cards,"copy without editing original")
	var key:String=app.profile.band.rid
	await tap("use")
	await tap("level")
	await tap("rival_next:1")
	await tap("opponent:"+key)
	await tap("rival_lead:summer")
	await tap("ok")
	await tap("watch")
	await tap("new_watch")
	var header:Dictionary=app.gig.show.header
	expect(header.bands[1].cards==cards and header.bands[1].lead=="summer","watch a custom deck with a separate lead")
	expect(header.bands[0].cards==cards and header.bands[0].lead=="dj","mirror preserves original band")
	await result()
	await tap("show.decks")
	await tap("remix:0")
	expect(app.screen.editing and not app.screen.is_new and app.screen.draft.cards==cards,"return to own mix")
	await tap("back")
	await tap("erase.set")
	await tap("confirm_erase")
	expect(app.profile.opponent=="" and app.profile.bands.size()==size,"deleted challenger becomes random")
	expect(app.profile.ongoing==pending,"watch, copy and playtest keep the old save")


func run() -> void:
	no_snapshots=true
	await options()
	if log_fail.is_empty(): await arrange()
	if log_fail.is_empty(): await board()
	if log_fail.is_empty(): await finish()
	if log_fail.is_empty(): await audience()
	if log_fail.is_empty() and app.features.size()>=2: await encore()
	if log_fail.is_empty(): print("PASS interface / ",checks," checks")
	else: printerr("FAIL ",log_fail)
	app.request_exit(0 if log_fail.is_empty() else 1)
