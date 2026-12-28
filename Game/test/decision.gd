extends SceneTree

# Exports one full turn for the offline review. It runs the game's own resolver and opponent.
const Catalog=preload("res://content/catalog.gd")
const Show=preload("res://core/show.gd")
const Dealer=Show.Dealer
const Resolve=Show.Resolve
var db
var solver
var bot
var states:=[]
var seen:={}
var leaves:=0
var depth:=0
var dry:=false
var path:=""
var errors:=0
var answers:={}


func _init() -> void:
	db=Catalog.new()
	solver=Resolve.new(db)
	var args:=OS.get_cmdline_user_args()
	path=args[0] if args.size() else ""
	dry=path==""
	var data=Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/feature.json")))
	var night:Dictionary=data.echo
	if not Show.valid_header(db,night):
		printerr("Unrecognized recording")
		quit(1)
		return
	var show:=Show.new(db,night)
	if not show.restore(night,night.start) or show.table.hearts!=[41,58]:
		printerr("Mismatched opening")
		quit(1)
		return
	bot=Show.Strategy.new(db,night.level)
	var start:=Time.get_ticks_msec()
	var root_id:=node(show.table,0)
	print("TURN ",states.size()," positions, ",leaves," passes, depth ",depth," in ",Time.get_ticks_msec()-start,"ms")
	if not dry:
		var idx:=root_id
		for j in range(night.start,night.moves.size()):
			var m:Array=night.moves[j]
			var action:Array=find_move(states[idx].actions,m)
			if action.is_empty(): errors+=1; break
			idx=action[1]
			if m[0]=="pass": break
		if states[idx].score!=[60,68]: errors+=1
		if errors==0:
			var out:=FileAccess.open(path,FileAccess.WRITE)
			out.store_string(JSON.stringify({"signature":db.signature,"states":states,"root":root_id})+"\n")
			out.close()
			print("FORK OK, ",answers.size()," distinct handoffs")
	if errors>0: printerr("Wrong branches: ",errors)
	quit(int(errors!=0))


func find_move(moves:Array,m:Array) -> Array:
	for pair in moves:
		if pair[0]==m: return pair
	return []


func strip(t:Dictionary,c:Dictionary) -> Array:
	return [c.uid,c.id,Dealer.cost(db,t,c),Dealer.value(db,c)]


func board(t:Dictionary) -> Dictionary:
	var s:={"score":t.hearts.duplicate(),"beats":t.beats,"last":t.last,"used":t.used,"stage":[],"hand":[],"offers":[],"actions":[]}
	for c in t.stage: s.stage.append(strip(t,c))
	for c in t.hands[0]: s.hand.append(strip(t,c))
	if not t.offers.is_empty():
		for id in t.offers[0].ids:
			s.offers.append([id,maxi(0,db.cards[id].cost-t.offer_less)])
	return s


func node(t:Dictionary,n:int) -> int:
	var k:=JSON.stringify(t)
	if seen.has(k): return seen[k]
	var idx:=states.size()
	seen[k]=idx
	depth=maxi(n,depth)
	if n>24 or idx>50000:
		errors+=1
		return 0
	var b:=board(t)
	states.append(b)
	if t.winner!=-1:
		b.end=true
		b.answer=[]
		return idx
	for m in Dealer.choices(db,t):
		var dst:=t.duplicate(true)
		solver.apply(dst,m)
		var child:int
		if m[0]=="pass":
			leaves+=1
			if dry: continue
			child=reply(dst)
		else:
			child=node(dst,n+1)
		b.actions.append([m,child])
	return idx


func reply(t:Dictionary) -> int:
	var keys:=JSON.stringify(t)
	if answers.has(keys): return answers[keys]
	var sequence:=[]
	var turns:=0
	while t.side==1 and t.winner<0 and turns<80:
		var m:Array=bot.choose(t)
		if not Dealer.legal(db,t,m):
			errors+=1
			break
		if m[0]=="play":
			var id:String=t.leads[t.side] if m[1]==0 else Dealer.card(t,m[1]).id
			sequence.append(id)
		solver.apply(t,m)
		turns+=1
	if turns==80: errors+=1
	var out:=board(t)
	out.end=true
	out.answer=sequence
	answers[keys]=states.size()
	states.append(out)
	return states.size()-1
