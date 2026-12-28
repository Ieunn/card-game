extends SceneTree

const Catalog=preload("res://content/catalog.gd")
const Profile=preload("res://app/profile.gd")
const Show=Profile.Show
const Dealer=Show.Dealer
const Resolve=Show.Resolve
const Validation=Catalog.Validation
var db
var tests:=0
var faults:=[]
var cards_seen:={}
var engine


func _init() -> void:
	db=Catalog.new()
	engine=Resolve.new(db)
	catalogue()
	localization()
	openings()
	shared_stage()
	instruments()
	records()
	pocket()
	chance()
	singers()
	all_actions()
	replay()
	computer()
	storage()
	var args:=OS.get_cmdline_user_args()
	if "release" in args: featured()
	if faults.is_empty():
		print("PASS rules / ",tests," checks / ",cards_seen.size()," distinct cards / ",db.signature)
		quit(0)
	else:
		printerr("FAIL: ",faults)
		quit(1)


func expect(ok:bool,what:String) -> void:
	tests+=1
	if not ok: faults.append(what)


func header(n:=91,first:=0) -> Dictionary:
	return Show.pairing(db,n,db.starter("rush"),"groove","curtain",first,"dj")


func fresh(stage:=[],hand:=[],lead:="summer",seed_value:=125) -> Dictionary:
	var g:=Show.new(db,header(seed_value))
	g.act(["open",[],[]])
	var t:=g.table
	t.stage=[]
	t.hands=[[],[]]
	t.leads[0]=lead
	t.beats=12
	for id in stage: t.stage.append(Dealer.make(t,id))
	for id in hand: t.hands[0].append(Dealer.make(t,id))
	return t


func go(t:Dictionary,m:Array,why:String) -> bool:
	var ok:=Dealer.legal(db,t,m)
	expect(ok,why+" "+str(m))
	if ok: engine.apply(t,m,true)
	return ok


func play(t:Dictionary,src:int,where:int=-1) -> void:
	var c:Dictionary=t.hands[t.side][src] if src>=0 else t.stage[-1-src]
	cards_seen[c.id]=true
	go(t,["play",c.uid,0 if where<0 else t.stage[where].uid],c.id)


func ids(pool:Array) -> Array:
	return pool.map(func(c):return c.id)


func events(kind:String) -> Array:
	return engine.timeline.filter(func(e):return e.kind==kind)


func catalogue() -> void:
	expect(db.issues.is_empty(),"base data")
	expect(db.cards.size()==db.pools.singer.size()+db.pools.record.size(),"all cards in one pool")
	for lang in db.LANGUAGES:
		db.locale=lang
		for id in db.cards.keys()+db.rules.leads.keys():
			expect(db.line(id)!="" and "{" not in db.line(id) and db.name_of(id)!="",lang+"/"+id)
	db.locale="zh_CN"
	for preset in db.sets:
		var b:Dictionary=db.starter(preset)
		for lead in db.rules.leads:
			b.lead=lead
			expect(db.valid_set(b),preset+" with "+lead)
	var broken:Dictionary=db.starter("rush")
	broken.cards.fill("bird")
	expect(not db.valid_set(broken),"copy limit")
	broken=db.starter("radio")
	broken.cards.pop_back()
	expect(not db.valid_set(broken),"deck length")
	var image=db.cards.star.art
	db.cards.star.art="../no"
	expect(not Validation.check(db).is_empty(),"image key")
	db.cards.star.art=image
	expect(not Validation.effect({"op":"oops"}),"unknown op")
	expect(not Validation.effect({"op":"choose","n":18,"pool":"singer"}),"large offer")
	expect(not Validation.effect({"op":"draw","n":-1}),"negative draw")
	expect(not Validation.effect({"op":"gain","on":"direct","n":1}),"unknown trigger")
	expect(Validation.check(db).is_empty(),"restore data")
	expect(Catalog.normalize(JSON.parse_string(JSON.stringify(header())))==header(),"portable header")


func localization() -> void:
	var folder:="user://table_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(folder)
	var overrides:Dictionary=db.cards.duplicate(true)
	overrides.bird.effects[0].n=2
	overrides.ticket.effects[0].less=2
	var rules:Dictionary=db.rules.duplicate(true)
	rules.leads.sun.effects[1].n=2
	var files:={"zh_CN":{"card.bird":"喳喳"},"show":rules,"cards":overrides}
	for key in files:
		var cfg:=FileAccess.open(folder.path_join(key+".json"),FileAccess.WRITE)
		cfg.store_string(JSON.stringify(files[key],"",false))
		cfg.close()
	var changed:=Catalog.new(folder)
	expect(changed.folder==folder and changed.signature!=db.signature,"balance override")
	expect(changed.name_of("bird")=="喳喳" and changed.name_of("star")==db.name_of("star"),"patch one translation")
	expect(changed.line("bird")=="抽两张牌。" and "少花两拍" in changed.line("ticket"),"values in text")
	expect(changed.line("sun")=="收四颗心，抽两张牌。","second effect number")
	changed.locale="en"
	expect(changed.line("bird")=="Draw 2 cards." and "draw 2 cards" in changed.line("sun"),"plural forms")
	changed.words.en["act.bird"]="Draw {missing}."
	changed._check_lines()
	expect(not changed.issues.is_empty(),"fail an unresolved placeholder")
	for key in files:
		DirAccess.remove_absolute(folder.path_join(key+".json"))
	DirAccess.remove_absolute(folder)


func openings() -> void:
	for i in 2:
		var g:=Show.new(db,header(813,i))
		var t:=g.table
		expect(t.side==i and t.stage.size()==db.rules.start_stage,"first player")
		expect(t.hands[0].size()==db.rules.opening and t.hands[1].size()==db.rules.opening,"opening size")
		for m in [["play",0,0],["pass"],["open",[1,1],[]],["open",[-1],[]],["open",[],[99]],["open","1",[]],null,[]]:
			expect(not g.act(m),"bad opening "+str(m))
		var card:Dictionary=t.hands[0][1]
		var top:String=t.decks[0].back()
		expect(g.act(["open",[1],[]]),"exchange")
		expect(t.hands[0][1].id==top and t.hands[0][1].uid!=card.uid,"draw first, return later")
		var pool:Array=ids(t.hands[0])+t.decks[0]
		for id in t.lists[0]: expect(pool.count(id)>=t.lists[0].count(id),"deck conservation")
		expect(not g.act(["open",[],[]]),"already started")
		for j in 14:
			var a:int=t.side
			expect(t.beats==mini(db.rules.maximum,db.rules.start_beats[j%2]+floori(j*.5)),"beat progression")
			if j<2:
				expect(t.hands[a].size()==db.rules.opening+db.rules.bonus_draw[j]+db.rules.gifts[j].size(),"opening bonus")
			if j>8: t.hands[a].clear()
			expect(g.act(["pass"]) and t.side==1-a,"handoff")
	var stuck:=fresh()
	for a in 2:
		for id in ["curtain","disco","photo","duo","break","riff","blast","headset"]:
			stuck.hands[a].append(Dealer.make(stuck,id))
	var hands:Array=stuck.hands.duplicate(true)
	go(stuck,["pass"],"two locked hands")
	expect(stuck.stage.size()==2 and stuck.hands==hands,"restart the stage without deleting cards")
	stuck.stage.clear()
	stuck.hands[0][0]=Dealer.make(stuck,"soda")
	stuck.hands[1][0]=Dealer.make(stuck,"drum")
	expect(Dealer.locked(db,stuck),"spare beats or steals cannot produce a musician")
	stuck.hands[0][0]=Dealer.make(stuck,"bird")
	expect(not Dealer.locked(db,stuck),"a musician in either hand prevents a refill")
	stuck.hands[0].pop_front()
	expect(not Dealer.locked(db,stuck),"room to draw prevents a refill")
	var table:=fresh([],["bird"])
	table.decks[0]=[]
	play(table,0)
	expect(table.hands[0].is_empty(),"no free refill from a draw effect")
	go(table,["pass"],"rotate")
	go(table,["pass"],"return")
	expect(table.hands[0].size()==db.rules.draw and table.reshuffles[0]==1,"refill only between turns")


func shared_stage() -> void:
	var t:=fresh([],["peach"])
	play(t,0)
	var musician:Dictionary=t.stage[0]
	expect(t.hearts==[1,0] and t.hands[0].is_empty(),"arrive once")
	go(t,["pass"],"share")
	play(t,-1)
	expect(t.hearts==[1,4] and t.stage.is_empty(),"other player can call and claim farewell")
	expect(not Dealer.legal(db,t,["play",musician.uid,0]),"gone is gone")
	t=fresh(["peach","mochi","bird","star"],["bird"])
	play(t,0)
	expect(ids(t.stage)==["mochi","bird","star","bird"],"fifth pushes oldest, one copy at a time")
	expect(t.hearts[0]==8,"exit, farewell, arrival and performance")
	t=fresh(["frog","star","mochi"],["shark"])
	play(t,0)
	expect(ids(t.hands[0])==["frog"] and ids(t.stage)==["star","mochi","shark"],"ordered departure")
	t=fresh(["star"],["peach"])
	play(t,-1)
	expect(t.hearts[0]==db.cards.star.value,"no self-trigger")
	t=fresh(["peach"],["rex"])
	play(t,0)
	expect(t.stage.size()==1 and t.stage[0].id=="rex" and t.hearts[0]==8,"clear others")
	t=fresh(["peach","bat","frog"],["fuzz"])
	t.hearts[1]=5
	play(t,0)
	expect(t.stage.size()==4 and t.hearts==[db.cards.fuzz.value+5,3] and ids(t.hands[0])==["frog"],"farewell without moving")
	t=fresh(["bat"],[])
	t.hearts[1]=1
	play(t,-1)
	expect(t.hearts[1]==0 and t.hearts[0]==db.cards.bat.value+1,"no negative totals")


func instruments() -> void:
	var t:=fresh([],["fox","soda","cherry","call"])
	for i in 4: play(t,0)
	expect(t.played==4 and t.hearts[0]==14,"opening / third card / previous plays")
	t=fresh(["duck","bird","peach"],["duo"])
	play(t,0,0)
	expect(t.hands[0].size()==2 and t.hearts[0]==4 and t.stage.size()==3,"a neighbor can sing twice")
	t=fresh(["duck","duck","raven","duck"],["disco"])
	play(t,0)
	expect(engine.steps<db.rules.effects_limit and t.hearts[0]>8,"echoes stop at active ancestor")
	t=fresh(["peach","peach","peach"],["prism"])
	play(t,0)
	expect(t.hearts[0]==11,"count own printed hearts on a full stage")
	t=fresh([],["queen"])
	play(t,0)
	expect(t.hearts[0]==14,"solo")
	t=fresh(["fox"],["twin"])
	play(t,0)
	expect(t.hearts[0]==6,"pair")
	t=fresh([],["bubble"])
	t.hearts[1]=1
	play(t,0)
	expect(t.hearts[0]==db.cards.bubble.value+db.cards.bubble.effects[0].n,"behind at start")
	t=fresh([],["howl"])
	t.decks[0]=["bird","break","fox","riff"]
	play(t,0)
	expect(ids(t.stage)==["howl","fox","bird"] and t.decks[0]==["break"] and ids(t.hands[0])==["riff"],"fetch in deck order, resolve on entry")


func records() -> void:
	var t:=fresh(["peach","frog"],["riff","loop","curtain"])
	expect(not Dealer.legal(db,t,["play",t.hands[0][1].uid,0]),"no previous record")
	play(t,0,0)
	expect(t.hearts[0]==1 and t.stage.size()==2,"echo does not dismiss")
	expect(not Dealer.legal(db,t,["play",t.hands[0][0].uid,0]),"replay needs a target")
	play(t,0,1)
	expect(events("encore")[0].card.id=="frog" and t.last=="riff","loop chooses target")
	play(t,0,0)
	expect(t.hearts[0]==6 and ids(t.stage)==["frog"],"cash plus farewell")
	t=fresh(["peach","bird","duck"],["duo"])
	expect(not Dealer.legal(db,t,["play",t.hands[0][0].uid,t.stage.back().uid]),"pair needs right neighbor")
	t=fresh(["bandit"],["soda","blast"])
	play(t,0)
	play(t,0)
	expect(t.hearts[0]==6,"effect on each record")
	t=fresh(["peach","mochi","frog"],["break"])
	play(t,0)
	expect(t.hearts[0]==11 and ids(t.hands[0])==["frog"] and t.stage.is_empty(),"ordered finale")
	t=fresh(["nap"],["photo","headset"])
	t.stage[0].bonus=5
	play(t,0,0)
	play(t,0,0)
	expect(t.hands[0][0].uid!=t.hands[0][1].uid and t.hands[0][1].bonus==5 and t.hands[0][0].bonus==5,"copies have identity and keep value")
	expect(t.stage.is_empty() and t.past.is_empty() and t.hands[0][1].less==2,"bounce is not departure")
	t=fresh(["mix","bird"],["disco"])
	while t.hands[0].size()<db.rules.hand_limit: t.hands[0].append(Dealer.make(t,"fox"))
	play(t,0)
	expect(t.offers.size()==1 and t.hands[0].size()==db.rules.hand_limit-1,"discovery reserves last slot before draw")
	var pick:String=t.offers[0].ids[0]
	expect(not Dealer.legal(db,t,["pass"]) and not Dealer.legal(db,t,["pick","queen"]),"choice is mandatory and private")
	go(t,["pick",pick],"choose")
	expect(t.hands[0].back().id==pick and t.offers.is_empty(),"chosen card kept")


func pocket() -> void:
	var t:=fresh(["peach"],["punk","host","nap","soda"])
	t.hands[1].append(Dealer.make(t,"punk"))
	play(t,1)
	expect(t.hands[0][0].bonus==1 and t.hands[0][1].bonus==1 and t.hands[0][2].bonus==0,"only musicians in hand grow")
	play(t,-1)
	expect(t.hands[0][0].less==1 and t.hands[1][0].less==0,"discount belongs to actor")
	go(t,["pass"],"nap")
	expect(t.hands[0][1].bonus==3,"waiting stacks on buff")
	t=fresh([],["jazz","seal","riff"])
	play(t,0)
	expect(Dealer.cost(db,t,t.hands[0][0])==0,"immediate reduction")
	go(t,["pass"],"carry")
	expect(t.rebate.singer==0 and t.reserved.singer==2,"private discount")
	go(t,["pass"],"recover")
	play(t,0)
	expect(t.rebate.singer==0 and t.rebate.record==1,"one use, different category")
	go(t,["pass"],"other turn")
	go(t,["pass"],"recover record discount")
	expect(Dealer.cost(db,t,t.hands[0][0])==1,"record discount lasts")
	var cost:int=t.beats
	play(t,0,1)
	expect(t.beats==cost-1 and t.rebate.record==1,"echo reapplies discount")


func chance() -> void:
	var hits:=0
	var misses:=0
	var turned:=0
	for n in 48:
		var t:=fresh(["koi","ham"],["coin"],"sun",1133+n)
		var twin:=t.duplicate(true)
		play(t,0)
		var coins:=events("coin")
		var count:=0
		var saved:=0
		for e in coins:
			if e.get("lucky",false): saved+=1
			if e.hit:
				count+=1
				hits+=1
			else: misses+=1
		turned+=saved
		expect(saved<=1 and saved+3==coins.size(),"one conversion, not a fourth flip")
		expect(t.hearts[0]==6+2*count,"coin triggers counted once")
		engine.apply(twin,["play",twin.hands[0][0].uid,0])
		expect(twin==t,"animation does not consume dice")
	expect(hits>0 and misses>0 and turned>0,"varied flips")
	for n in 24:
		var t:=fresh(["bandit","otter"],["lion"],"snow",271+n)
		play(t,0)
		expect(events("spin").size()>=3 and engine.steps<db.rules.effects_limit,"random record chain")


func singers() -> void:
	for lead in db.rules.leads:
		var t:=fresh(["peach"],[],lead)
		t.hearts[1]=3
		var target:int=t.stage[0].uid if lead=="dj" else 0
		var m:=["play",0,target]
		go(t,m,"skill "+lead)
		expect(not Dealer.legal(db,t,m) and t.used and t.played==0,"one use, not a card")
		match lead:
			"summer": expect(t.offers[0].ids.size()==2,"discover two")
			"sun": expect(t.hearts[0]==4 and t.hands[0].size()==1,"warm up")
			"snow": expect(t.hearts==[2,1],"steal")
			"dj": expect(ids(t.hands[0])==["peach"] and t.hearts[0]==0 and t.hands[0][0].less==1,"recruit")
	for lead in ["summer","dj"]:
		var t:=fresh(["fox"],[],lead)
		for i in db.rules.hand_limit: t.hands[0].append(Dealer.make(t,"bird"))
		expect(not Dealer.legal(db,t,["play",0,t.stage[0].uid if lead=="dj" else 0]),"no disappearing recruit")


func all_actions() -> void:
	for id in db.cards:
		var t:=fresh(["bird","peach","star"],[id])
		t.last="photo"
		t.played=1
		var m:=["play",t.hands[0][0].uid,Dealer.options(t,Dealer.need(db,t,t.hands[0][0].uid))[0]]
		expect(m in Dealer.choices(db,t),"reachable "+id)
		var mirror:=t.duplicate(true)
		go(t,m,id)
		expect(not engine.timeline.is_empty() and engine.steps<db.rules.effects_limit,"timeline "+id)
		var first_view:Dictionary=engine.timeline[0].view
		expect(first_view.stage.size()==3 and first_view.hands[0].size()==0,"independent view "+id)
		engine.apply(mirror,m)
		expect(mirror==t and engine.timeline.is_empty(),"dry parity "+id)
		cards_seen[id]=true
		for action in Dealer.choices(db,t): expect(Dealer.legal(db,t,action),"legal enumeration "+id)
	expect(cards_seen.size()==db.cards.size(),"coverage")
	var t:=fresh(["fox"],["fox","fox","break"])
	t.beats=0
	for m in [[],null,["play",1.5,0],["play","0",0],["play",0,0],["play",t.hands[0][0].uid,0],["pass",0],["pick","peach"]]:
		expect(not Dealer.legal(db,t,m),"invalid play")
	t.beats=12
	expect(Dealer.legal(db,t,["play",t.hands[0][1].uid,0]),"second physical copy selectable")
	t.hearts[0]=db.rules.goal-1
	play(t,0)
	expect(t.winner==0 and Dealer.choices(db,t).is_empty() and not Dealer.legal(db,t,["pass"]),"win on the card")


func performance(seed_value:int) -> Show:
	var show:=Show.new(db,header(seed_value))
	while show.table.winner<0 and show.moves.size()<180:
		var m:=show.plan()
		if not show.act(m):
			expect(false,"bot illegal")
			break
	return show


func replay() -> void:
	var g=performance(12601)
	var ticket:Dictionary=Catalog.normalize(JSON.parse_string(JSON.stringify(g.ticket())))
	var h:=Show.new(db,ticket)
	expect(h.restore(ticket) and g.table==h.table,"portable replay")
	expect(h.best(0)==g.best(0) and h.best(1)==g.best(1),"highlights")
	var back:=h.last_play(0,true)
	h.rewind(back)
	expect(h.table.side==0 and h.table.winner==-1,"reprise is a real turn")
	for i in range(back,ticket.moves.size()): expect(h.act(ticket.moves[i]),"redo "+str(i))
	expect(h.table==g.table,"rewind and replay preserve luck")
	var bad:=ticket.duplicate(true)
	bad.moves[1]=["play",-1,987654321]
	expect(not Show.new(db,bad).restore(bad),"corrupt replay")
	bad=ticket.duplicate(true)
	bad.signature="previous"
	expect(not Show.valid_header(db,bad),"edition gate")
	bad=ticket.duplicate(true)
	bad.bands[1].lead="unknown"
	expect(not Show.valid_header(db,bad),"unknown singer")
	for i in 10:
		var p:=Show.pairing(db,89+i,db.starter("rush"),"groove","radio",0)
		expect(p.bands[1].lead!=p.bands[0].lead,"random rivals independent")
		p=Show.pairing(db,100+i,db.starter("rush"),"ace","radio",1,"summer")
		expect(p.bands[1].lead=="summer","explicit mirror")


func computer() -> void:
	var t:=fresh(["star","duck"],["soda","punk","host","cherry","coin"])
	t.beats=4
	for level in db.rules.rivals:
		var actor:=Show.Strategy.new(db,level)
		var move:=actor.choose(t)
		var altered:=t.duplicate(true)
		altered.hands[1]=[{"id":"queen","uid":333,"bonus":91,"less":5}]
		altered.decks[1]=["prism"]
		altered.decks[0].reverse()
		altered.rng=8913
		expect(actor.choose(altered)==move,"hidden information "+level)
		var dead:=fresh([],["soda"],"dj")
		dead.beats=0
		expect(actor.choose(dead)==["pass"],"do not spend an empty beat "+level)
		var win:=fresh([],["fox"],"snow")
		win.beats=1
		win.hearts[0]=db.rules.goal-2
		expect(actor.choose(win)[0]=="play","close game "+level)


func storage() -> void:
	var path:="user://test_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())+".json"
	var model:=Profile.new(db,true,path)
	var show:=performance(983)
	var group:Dictionary=db.starter("radio")
	group.erase("preset")
	group.name="夜班"
	group.lead="snow"
	model.bands.append(group)
	model.selected=model.bands.size()-1
	model.language="en"
	model.rival_lead="sun"
	model.rivals()
	model.opponent=group.rid
	model.record(show,false)
	model.save()
	var a:Dictionary=show.ticket()
	a.moves.resize(3)
	model.ongoing=a
	model.save()
	var after:=Profile.new(db,true,path)
	expect(after.language=="en" and after.band==group and after.rival_lead=="sun","private band persisted")
	expect(after.shows.size()==1 and after.ongoing==a,"archive and current")
	expect(after.opponent==group.rid and after.rivals()[after.opponent]==group,"rival survives restart")
	var rival:Dictionary=after.rivals()[after.opponent]
	var h:=Show.pairing(db,87,after.band,"groove",rival,0,"dj")
	expect(h.bands[1].cards==group.cards and h.bands[1].lead=="dj" and group.lead=="snow","custom rival, separate lead")
	var clone:Dictionary=group.duplicate(true)
	clone.name="晚场"
	after.bands.append(clone)
	after.rivals()
	expect(clone.rid!=rival.rid,"copy has a new reference")
	after.opponent=clone.rid
	after.live=false
	after.remove_band(after.bands.size()-2)
	expect(after.rivals()[after.opponent]==clone,"custom rival survives earlier removal")
	after.remove_band(after.bands.size()-1)
	expect(after.opponent=="","remove selected rival")
	DirAccess.rename_absolute(path,path+".bak")
	var backup:=Profile.new(db,true,path)
	expect(backup.band==group and backup.ongoing==a,"backup")
	DirAccess.remove_absolute(path+".bak")


func featured() -> void:
	var data=Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/feature.json")))
	expect(data is Dictionary and data.size()>=3,"recorded games")
	for level in data:
		var t:Dictionary=data[level]
		if not Show.valid_header(db,t):
			expect(false,"invalid feature "+level)
			continue
		var show:=Show.new(db,t)
		expect(show.restore(t) and show.table.winner!=-1,"feature "+level)
		expect(t.start>0 and t.start<show.moves.size() and show.history[t.start].side==0,"takeover "+level)
