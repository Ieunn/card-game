extends SceneTree

const Show = preload("res://core/show.gd")
const Song = preload("res://core/song.gd")
const Dealer = preload("res://core/dealer.gd")
const Targets = preload("res://core/targets.gd")
const Catalog = preload("res://content/catalog.gd")
const Check = preload("res://content/validation.gd")
const Profile = preload("res://app/profile.gd")
const Light = preload("res://ui/preview.gd")
const Caption = preload("res://ui/live_caption.gd")

var checks := 0
var failures := 0
var stats := {"games":0,"turns":0,"choices":0,"voices":0,"coins":0,"returns":0,"copies":0,"borrow":0,"backing":0,"saves":0,"swaps":0}
var seen := {}
var dice := RandomNumberGenerator.new()
var test_dir := ""


func expect(result: bool, label: String) -> void:
	checks += 1
	if not result:
		failures += 1
		if failures <= 12:
			printerr("FAIL ",label)


func _init() -> void:
	dice.seed = 19021
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() else 300
	test_dir = "user://check-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(test_dir)
	var db = Catalog.new()
	expect(db.issues.is_empty(),"base catalog")
	moves(db)
	combinations(db)
	mods(db)
	saves(db)
	for seats in [3,4,5]:
		for hand in [3,4,5]:
			var variant = Catalog.new()
			var normal: bool = seats==4 and hand==4
			variant.rules.hand = hand
			variant.rules.seats = seats
			variant.rules.starting_player = (seats+hand)%2
			variant.rules.rounds = db.rules.rounds if normal else 1+(seats*4+hand)%10
			variant.signature = variant.rules_id()
			expect(Check.check(variant.rules,variant.cards,variant.words).is_empty(),"valid layout")
			for j in (count if normal else 32):
				test_game(variant, 100000*seats+10000*hand+j, j%17==0)
	for id in db.cards:
		expect(seen.has(id),"unplayed card: "+id)
	for event in stats:
		expect(stats[event]>0,"unseen event: "+event)
	DirAccess.remove_absolute(test_dir)
	print("RULE CHECKS ",checks," FAILED ",failures," UNIQUE ",seen.size()," ",JSON.stringify(stats))
	quit(1 if failures else 0)


func moves(db) -> void:
	var g = Show.new(db,717,"jam",true)
	var initial := JSON.stringify(g.table)
	expect(not g.begin(-1,3) and not g.begin(4,1) and not g.begin(0,99) and not g.commit(),"out of range")
	expect(not g.perform({}) and not g.perform({"index":1,"seat":0,"choices":[false]}) and g.song==null,"reject malformed choices")
	expect(not g.perform({"index":1,"seat":1,"choices":[]}) and g.song==null,"missing guest")
	expect(not g.rewind(2) and not g.rewind(-1),"rewind bounds")
	expect(JSON.stringify(g.table)==initial,"invalid moves do not change play")
	var policy = g.bands[0]
	var pair: Array = policy.plan(g.table)
	var opaque: Dictionary = g.table.duplicate(true)
	opaque.hands[1]=["queen","rex","puff","fuzz"]
	opaque.rng="48"
	expect(policy.plan(opaque)==pair,"hidden hand and live rolls do not guide AI")
	expect(not g.perform({"index":0,"seat":0,"choices":["not-a-musician"]}),"invalid guest")
	expect(Light.links(db,["peach","star","eight","bird"],"shark",0,0)==[[0,1]],"neighbor cycles stop")
	expect(Light.links(db,["eight","mix","bandit","dots"],"howl",0,0).is_empty(),"blind preview")
	expect(Targets.open("both",2,4,[1,2])==[3] and Targets.open("far",3,4,[])==[0],"edge selection")
	expect(Targets.slots("right",3,4).is_empty() and Targets.slots("left",0,4).is_empty(),"no wrap")
	expect(not Targets.applies("behind",0,4,0) and Targets.applies("edge",3,4,0),"conditions")
	var line := Caption.for_stage(db,"shark",g.table.stage,2,"cherry")
	expect(line.contains(db.name_of("frog")),"the right neighbor of the duet")
	expect(not Caption.for_stage(db,"eight",g.table.stage,2,"cherry").contains(db.name_of("frog")),"no spoilers")
	for language in db.words:
		db.locale = language
		for id in db.cards:
			expect(not db.line(id).contains("{") and not db.line(id).is_empty(),"resolved label "+id)
			expect(not Caption.for_stage(db,id,g.table.stage,1,"cherry").contains("{"),"live label "+id)
		for v in [2,10]:
			expect(not db.saved_line("nap",v).contains("{") and not db.saved_line("nap",v,true).contains("{"),"saved hearts")
	db.locale = "zh_CN"
	expect(Light.links(db,["eight","mix","cherry","dots"],"bird",0,0,["bird","koi"]).size()==3,"saved opening flip")
	expect(Light.links(db,["eight","mix","cherry","dots"],"koi",0,0,["koi"]).is_empty(),"a lead is not in hand")
	expect(Light.links(db,["eight","mix","cherry","dots"],"dots",0,0,["dots","koi"]).is_empty(),"no promise after another coin")


func position(db, leads:Array, stage:Array, code:=0) -> Dictionary:
	var board := Dealer.start(db,code,"ace")
	board.hands[0] = leads
	board.stage = stage
	board.hands[1] = Dealer.pick(db.pools.house,4,dice,leads+stage)
	return board


func combinations(db) -> void:
	var board := position(db,["fox","twin","host","nap"],["cherry","eight","shark","bandit"])
	var duet = Song.new(db,board,0,0)
	var pair: int = db.cards.fox.effects[0].n+db.cards.cherry.effects[0].n+2
	expect(duet.done and duet.voices==2 and duet.hearts[0]==2*pair,"duet multiplies the completed song")
	expect(duet.after.bank.get("nap")==db.savers.nap,"resting in your own hand")
	expect(duet.after.stage[0]=="fox" and duet.after.hands[0][0]=="cherry","trade places")
	var solo = Song.new(db,board,1,0)
	expect("twin" not in solo.triggered and solo.hearts[0]==4,"lead does not support itself")
	board = position(db,["nap","twin","mix","koi"],["bird","eight","dots","otter"])
	board.bank.nap = 8
	var finale = Song.new(db,board,0,0)
	expect(finale.done and finale.voices==2 and finale.hearts[0]==36 and finale.after.bank.is_empty(),"copy a saved payout before the duet doubles")
	for pattern in [[false,false],[true,false],[true,true]]:
		var generator := RandomNumberGenerator.new()
		var value := 0
		for i in 200:
			generator.seed = i
			value = generator.state
			if (generator.randf()<.5)==pattern[0] and (generator.randf()<.5)==pattern[1]: break
		var t := position(db,["dots","koi","twin","cherry"],["bird","shark","nap","host"])
		t.rng = str(value)
		var song = Song.new(db,t,0,0)
		var hits := 1 if pattern==[false,false] else 2
		expect(song.coin_count==2 and song.hearts[0]==2*(2+hits*db.cards.dots.effects[0].n),"first tails is rescued")
		expect(song.rescued==int(pattern.has(false)) and song.events.filter(func(e):return e.get("lucky",false)).size()==song.rescued,"one visible rescue")
	board = position(db,["eight","koi","lion","host"],["cherry","star","punk","twin"])
	var crowd = Song.new(db,board,0,0)
	while not crowd.done:
		crowd.choose(crowd.prompt.options[0])
	expect(crowd.full() and "lion" in crowd.triggered and "host" in crowd.triggered,"full stage calls guests and pays host")
	expect(crowd.guests.size()>=db.supports.lion.n,"automatic encores")
	var guest_check := false
	for i in 100:
		board = position(db,["mix","nap","host","dots"],["cherry","shark","punk","koi"],i)
		var gig = Song.new(db,board,0,0)
		if not gig.prompt.get("options",[]).has("fuzz"): continue
		expect(gig.choose("fuzz") and gig.prompt.kind=="hand" and gig.choose("dots"),"guest asks for a helper")
		expect(gig.done and gig.after.hands[0][3]!="dots" and gig.after.known[0]==["cherry"],"exchanged card leaves and its replacement is private")
		guest_check=true
		break
	expect(guest_check,"found an invitation")
	board = position(db,["twin","koi","host","nap"],["cherry","shark","punk","mix"])
	board.played = [db.rules.rounds-1,db.rules.rounds]
	board.turn = db.rules.rounds*2-1
	board.hearts = [0,4]
	var tie = Song.new(db,board,0,0)
	expect(tie.after.winner==2 and tie.hearts==[4,4],"fair draw")
	board.turn-=1
	board.played[1]-=1
	board.hearts = [88,0]
	expect(Song.new(db,board,0,0).after.winner<0,"the other side still gets an answer")


func write_json(path: String, data: Variant) -> void:
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"",false))
	f.close()


func mods(db) -> void:
	var deck: Dictionary = db.cards.duplicate(true)
	var rules: Dictionary = db.rules.duplicate(true)
	rules.rounds = 3
	rules.first_show.hands[0][3] = "cherry"
	rules.applause = 2
	deck.cherry.effects = [{"op":"bonus","n":5},{"op":"bonus","n":2}]
	write_json(test_dir+"/show.json",rules)
	write_json(test_dir+"/cards.json",deck)
	write_json(test_dir+"/zh_CN.json",{"act.cherry":"{n}和{n2}","play":"巡演"})
	var cfg = Catalog.new(test_dir)
	expect(cfg.folder==test_dir and cfg.signature!=db.signature,"mod recognized")
	expect(cfg.say("play")=="巡演" and cfg.say("title")==db.say("title"),"translation patch")
	expect(cfg.line("cherry")=="五和两","numbers beside effects")
	var g = Show.new(cfg,81,"groove",true)
	expect(g.begin(3,2) and g.song.done and g.song.hearts==[11,0],"effect array")
	var base: String = db.rules_id()
	var skin = Catalog.new()
	skin.cards.cherry.art = "duck"
	skin.rules.rivals.jam.trials = 5
	expect(skin.rules_id()==base,"cosmetic edits preserve recorded hands")
	skin.cards.cherry.effects[0].n += 1
	expect(skin.rules_id()!=base,"gameplay edits split saves")
	skin = Catalog.new()
	skin.rules.second_supports = 1-skin.rules.second_supports
	expect(skin.rules_id()!=base,"deal edits split saves")
	for field in ["speeds","applause","rounds","ai","rivals","first_show","default_rival","starting_player","opening_supports","second_supports"]:
		var invalid := rules.duplicate(true)
		invalid[field] = null
		expect(not Check.check(invalid,deck,db.words).is_empty(),"reject "+field)
	for field in ["trials","candidates","forecasts","style","read","responses","flair"]:
		var invalid := rules.duplicate(true)
		invalid.rivals.ace[field] = "oops"
		expect(not Check.check(invalid,deck,db.words).is_empty(),"invalid rival."+field)
	rules.first_show.hands[0][0] = rules.first_show.hands[1][0]
	expect(not Check.check(rules,deck,db.words).is_empty(),"duplicate opener")
	for op in [{"op":"x"},{"op":"bonus"},{"op":"hand","who":"left"},{"op":"join","who":"both","chance":1.1},{"op":"guest","pool":"ghosts","offer":2},{"op":"bank","chance":0.5,"n":3},{"op":"support","kind":"coin"},{"op":"support","kind":"duet","n":1}]:
		deck.cherry.effects=[op]
		expect(not Check.check(db.rules,deck,db.words).is_empty(),"bad effect "+str(op))
	expect(not Check.presentation({},db.mix,db.cards).is_empty(),"missing tempo")
	expect(not Check.presentation(db.tempo,{},db.cards).is_empty(),"missing mix")
	for stem in ["cards","show","zh_CN"]:
		DirAccess.remove_absolute(test_dir+"/"+stem+".json")


func saves(db) -> void:
	var path := test_dir+"/track.json"
	var p = Profile.new(db,true,path)
	var g = Show.new(db,77,"ace")
	g.autoplay(1)
	g.commit()
	p.ongoing = g.ticket()
	p.debut = false
	p.language = "en"
	p.music = 0.25
	p.save()
	var other = Catalog.new()
	other.rules.rounds = 4
	other.signature = other.rules_id()
	var z = Profile.new(other,true,path)
	expect(z.ongoing.is_empty() and z.music==0.25,"shared settings and separate matches")
	z.save()
	DirAccess.rename_absolute(path,path+".bak")
	var again = Profile.new(db,true,path)
	expect(again.ongoing==p.ongoing and not again.debut and again.language=="en","recover previous edition")
	while g.table.winner<0:
		g.autoplay(1)
		g.commit()
	again.ongoing = {}
	again.record(g,false)
	again.record(g,false)
	expect(again.shows.size()==1,"no duplicate archive")
	again.shows[0].hearts=[7,8]
	var bad: Dictionary = again.shows[0].duplicate(true)
	bad.songs[0].index="wrong"
	again.shows.append(bad)
	again.ongoing=bad
	again.save()
	var clean = Profile.new(db,true,path)
	expect(clean.ongoing.is_empty() and clean.shows.size()==1 and clean.shows[0].hearts==g.table.hearts,"verify recorded moves and rebuild scores")
	DirAccess.remove_absolute(path)


func test_game(db, seed_value:int, debut:bool) -> void:
	var show = Show.new(db,seed_value,"groove",debut)
	var n: int = db.rules.hand*2+db.rules.seats
	var history: Array = []
	while show.table.winner < 0:
		var before: Dictionary = show.table.duplicate(true)
		var side: int = before.side
		var a := dice.randi_range(0,db.rules.hand-1)
		var b := dice.randi_range(0,db.rules.seats-1)
		expect(show.begin(a,b) and not show.begin(0,1),"one active song")
		var s = show.song
		while not s.done:
			expect(not s.prompt.is_empty() and s.prompt.options.size()>1,"real choice")
			expect(not s.choose("no_such_card"),"illegal invitation")
			var i := dice.randi_range(0,s.prompt.options.size()-1)
			expect(s.choose(s.prompt.options[i]),"valid invitation")
			stats.choices += 1
			if s.choices.size()>120:
				printerr("unbounded invitation ",seed_value)
				quit(2)
				return
		var sung := {}
		var total: Array = before.hearts.duplicate()
		for event in s.events:
			match event.type:
				"voice":
					var id: String = event.actor.id
					seen[id]=true
					expect(not sung.has(id),"a musician sings once")
					sung[id]=true
					stats.voices += 1
				"points":
					total[side] += event.n
					if event.steal:
						total[1-side] -= event.n
						stats.borrow += 1
					expect(total==event.hearts and total[1-side]>=0,"hearts agree with events")
				"coin": stats.coins += 1
				"finish": stats.returns += 1
				"backing": stats.backing += 1
				"echo": stats.copies += 1
		expect(total==s.hearts and s.voices==sung.size(),"song total")
		expect(s.events[0].type=="duet" and s.events.back().type=="finish","complete event log")
		expect(show.table==before and s.before==before,"immutable pre-song table")
		history.append(s.record())
		expect(show.commit() and not show.commit(),"commit once")
		var t: Dictionary = show.table
		expect(t.stage[b]==s.lead and t.hands[1-side]==before.hands[1-side],"only main singer stays")
		expect(t.hands[side][a]==before.stage[b] and s.prize==before.stage[b],"partner arrives in vacated slot")
		expect(t.headliner==b and t.played[side]==before.played[side]+1 and t.turn==t.played[0]+t.played[1],"performance counters")
		if before.headliner>=0 and before.headliner!=b:
			expect(before.stage[before.headliner] not in t.stage,"one answering song")
		for i in before.stage.size():
			if i!=before.headliner and i not in s.called:
				expect(before.stage[i]==t.stage[i],"silent card keeps its place")
		for key in t.bank:
			expect(db.savers.has(key) and (key in t.hands[0] or key in t.hands[1]),"only a resting card can store hearts")
		for who in 2:
			for key in t.known[who]:
				expect(key in t.hands[who],"memory only contains current cards")
		expect(t.known[side].has(s.prize),"public trade")
		for key in s.departing:
			expect(key not in t.known[side],"replacement is private")
			stats.swaps+=1
		stats.saves+=s.rescued
		if before.turn==0 and not debut:
			expect(before.stage.filter(func(k):return db.supports.has(k)).size()>=mini(db.rules.opening_supports,db.rules.seats),"opening choices")
			expect(t.stage.filter(func(k):return db.supports.has(k)).size()>=db.rules.second_supports,"second player's choice")
		expect(t.hands[0].size()==db.rules.hand and t.hands[1].size()==db.rules.hand and t.stage.size()==db.rules.seats,"full hands and stage")
		var distinct := {}
		for id in Dealer.active(t):
			distinct[id]=true
		expect(distinct.size()==n and not distinct.has(""),"distinct musicians")
		expect(t.turn==before.turn+1 and t.hearts[side]>before.hearts[side],"turn progress")
		if t.turn<2*db.rules.rounds:
			expect(t.side==1-side and t.winner==-1,"all turns count")
		else:
			var winner := 2 if t.hearts[0]==t.hearts[1] else int(t.hearts[1]>t.hearts[0])
			expect(t.winner==winner and t.played==[db.rules.rounds,db.rules.rounds],"both completed the set")
		stats.turns += 1
		if t.turn > db.rules.rounds*2:
			printerr("too many songs ",seed_value)
			quit(2)
			return
	var result: Dictionary = show.table.duplicate(true)
	var ticket: Dictionary = Catalog.normalize(JSON.parse_string(JSON.stringify(show.ticket())))
	for side in 2:
		var best: Dictionary = show.highlight(side)
		expect(best.lead==result.spot[side] and best.partner!=best.lead and best.n==result.peak[side],"the right pair on the score screen")
	var replica = Show.new(db,seed_value,"groove",debut)
	expect(replica.restore(ticket) and replica.table==result,"replay from JSON")
	var cut := dice.randi_range(0,history.size()-1)
	expect(show.rewind(cut),"rewind to valid stage")
	for i in range(cut,history.size()):
		expect(show.perform(history[i]) and show.commit(),"reapply input")
	expect(show.table==result,"rewind also restores randomness")
	stats.games+=1
