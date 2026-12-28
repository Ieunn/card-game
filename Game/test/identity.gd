extends SceneTree
const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")
const Strategy = preload("res://core/strategy.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var size := int(args[0]) if args.size()>0 else 100
	var start := int(args[1]) if args.size()>1 else 9500
	var db = Catalog.new(args[2] if args.size()>2 else "")
	var bots := {}
	var info := {"seed":start,"deals":size,"same_move":0,"different_moves":0,"same_recruit":0,"players":{},"hidden_tests":0,"errors":0,"choice_examples":[]}
	for id in db.rules.rivals:
		bots[id] = Strategy.new(db,id)
		info.players[id] = {"takes":{},"leads":{},"total_us":0,"high_us":0,"centers":0}
	for i in size:
		var g = Show.new(db,start+i,db.rules.default_rival)
		if i%2:
			for song in mini(2*db.rules.rounds-2,2*(1+i%5)):
				var hand: Array = g.table.hands[g.table.side]
				g.begin((i+song)%hand.size(),(i*7+song*3)%g.table.stage.size())
				g.autoplay()
				g.commit()
		var t: Dictionary = g.table
		var recruits := {}
		var moves := {}
		var example := {}
		for id in bots:
			var agent = bots[id]
			var stat: Dictionary = info.players[id]
			var time := Time.get_ticks_usec()
			var move: Array = agent.plan(t)
			var cost := Time.get_ticks_usec()-time
			stat.total_us += cost
			stat.high_us = maxi(stat.high_us,cost)
			var lead: String = t.hands[t.side][move[0]]
			var target: String = t.stage[move[1]]
			stat.leads[lead] = stat.leads.get(lead,0)+1
			stat.takes[target] = stat.takes.get(target,0)+1
			if agent.style.style in db.families[target]: stat.centers += 1
			recruits[target] = true
			moves[str(move)] = true
			example[id] = [lead,target]
			var different := t.duplicate(true)
			different.rng = str(hash([i,138]))
			different.seed = 12345+i
			different.hands[1-t.side] = ["seal","ham","prism","fuzz"]
			different.bank["seal"]=17
			different.rival = db.rules.autoplay
			info.hidden_tests+=1
			if move!=agent.plan(different):
				info.errors+=1
				printerr("Hidden information affected a decision: ",id," #",i)
		if moves.size()==1: info.same_move += 1
		if recruits.size()==1: info.same_recruit += 1
		if moves.size()==bots.size():
			info.different_moves += 1
			if info.choice_examples.size()<4 and t.turn==0 and recruits.size()==bots.size():
				example.seed = start+i
				example.stage = t.stage
				example.hand = t.hands[t.side]
				info.choice_examples.append(example)
	print(JSON.stringify(info))
	quit(int(info.errors>0))
