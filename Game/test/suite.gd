extends SceneTree

const Show = preload("res://core/show.gd")
const Dealer = preload("res://core/dealer.gd")
const Targets = preload("res://core/targets.gd")
const Catalog = preload("res://content/catalog.gd")
const Check = preload("res://content/validation.gd")
const Profile = preload("res://app/profile.gd")
const Light = preload("res://ui/preview.gd")
const Caption = preload("res://ui/live_caption.gd")

var checks := 0
var failures := 0
var stats := {"games":0,"turns":0,"choices":0,"voices":0,"coins":0,"returns":0,"copies":0,"borrow":0}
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
	mods(db)
	saves(db)
	for seats in [3,4,5]:
		for hand in [3,4,5]:
			var variant = Catalog.new()
			var normal: bool = seats==4 and hand==4
			variant.rules.hand = hand
			variant.rules.seats = seats
			variant.rules.starting_player = (seats+hand)%2
			variant.rules.goal = 44 if normal else 15+(seats+hand)*2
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
	db.locale = "zh_CN"
	var record: Dictionary = Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/feature.json")))
	var replay = Show.new(db,record.seed,record.rival,record.opening)
	expect(replay.restore(record) and replay.table.hearts==[44,41],"replay main ending")
	expect(not replay.begin(1,1) and replay.rewind(record.start),"winner is final")
	expect(replay.table.hearts==[11,10],"duet starting point")
	expect(replay.perform({"index":3,"seat":1,"choices":[]}) and replay.commit(),"fork")
	replay.autoplay()
	expect(replay.commit() and replay.table.hearts==[18,24],"alternative ending")
	expect(replay.restore(record) and replay.table.hearts==[44,41],"original recording preserved")


func write_json(path: String, data: Variant) -> void:
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"",false))
	f.close()


func mods(db) -> void:
	var deck: Dictionary = db.cards.duplicate(true)
	var rules: Dictionary = db.rules.duplicate(true)
	rules.goal = 17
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
	for field in ["speeds","applause","ai","rivals","first_show","default_rival","starting_player"]:
		var invalid := rules.duplicate(true)
		invalid[field] = null
		expect(not Check.check(invalid,deck,db.words).is_empty(),"reject "+field)
	rules.first_show.hands[0][0] = rules.first_show.hands[1][0]
	expect(not Check.check(rules,deck,db.words).is_empty(),"duplicate opener")
	for op in [{"op":"x"},{"op":"bonus"},{"op":"hand","who":"left"},{"op":"join","who":"both","chance":1.1},{"op":"guest","pool":"ghosts","offer":2}]:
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
	other.rules.goal = 38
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
				"keep": stats.returns += 1
				"echo": stats.copies += 1
		expect(total==s.hearts and s.voices==sung.size(),"song total")
		expect(s.events[0].type=="duet" and s.events.back().type=="finish","complete event log")
		expect(show.table==before and s.before==before,"immutable pre-song table")
		history.append(s.record())
		expect(show.commit() and not show.commit(),"commit once")
		var t: Dictionary = show.table
		expect(t.stage[b]==s.lead and t.hands[1-side]==before.hands[1-side],"only main singer stays")
		if not s.prize.is_empty():
			expect(t.hands[side].has(s.prize),"duet partner came back")
		expect(t.hands[0].size()==db.rules.hand and t.hands[1].size()==db.rules.hand and t.stage.size()==db.rules.seats,"full hands and stage")
		var distinct := {}
		for id in Dealer.active(t):
			distinct[id]=true
		expect(distinct.size()==n and not distinct.has(""),"distinct musicians")
		expect(t.turn==before.turn+1 and t.hearts[side]>before.hearts[side],"turn progress")
		expect((t.winner==side)==(t.hearts[side]>=db.rules.goal) and (t.winner>=0 or t.side==1-side),"winner and next singer")
		stats.turns += 1
		if t.turn > db.rules.goal*2:
			printerr("too many songs ",seed_value)
			quit(2)
			return
	var result: Dictionary = show.table.duplicate(true)
	var ticket: Dictionary = Catalog.normalize(JSON.parse_string(JSON.stringify(show.ticket())))
	var replica = Show.new(db,seed_value,"groove",debut)
	expect(replica.restore(ticket) and replica.table==result,"replay from JSON")
	var cut := dice.randi_range(0,history.size()-1)
	expect(show.rewind(cut),"rewind to valid stage")
	for i in range(cut,history.size()):
		expect(show.perform(history[i]) and show.commit(),"reapply input")
	expect(show.table==result,"rewind also restores randomness")
	stats.games+=1
