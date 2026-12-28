extends SceneTree

const Catalog=preload("res://content/catalog.gd")
const Show=preload("res://core/show.gd")
var errors:=0
var verified:=0


func check(ok:bool,context:String) -> void:
	verified+=1
	if not ok:
		errors+=1
		printerr("Mismatch: ",context)


func verify_actions(s,actions:Array) -> void:
	for m in actions:
		if s.table.side==1 and not s.table.opening:
			check(s.plan()==m,"rival at step "+str(s.moves.size()))
		if not s.act(m):
			check(false,"illegal action "+str(m))
			return


func follow(states:Array,actions:Array,context:String) -> int:
	var idx:=0
	for move in actions:
		var found:=false
		for pair in states[idx].actions:
			if pair[0]==move:
				idx=pair[1]
				found=true
				break
		check(found,context+" "+str(move))
		if move[0]=="pass": break
	return idx


func _init() -> void:
	var db:=Catalog.new()
	var base:=ProjectSettings.globalize_path("res://../Report").simplify_path()
	var nights=Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/feature.json")))
	var variants=Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string(base.path_join("branches.json"))))
	var graph=Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string(base.path_join("turn.json"))))
	if graph==null or variants==null:
		quit(1)
		return
	check(graph.signature==db.signature,"report data")
	for id in nights:
		var t:Dictionary=nights[id]
		var s:=Show.new(db,t)
		verify_actions(s,t.moves)
		check(s.table.winner>=0,"show "+id)
		print(id," ",s.history[t.start].hearts," -> ",s.table.hearts)
		if id=="echo":
			var cut:=follow(graph.states,t.moves.slice(t.start),"comeback")
			check(graph.states[cut].score==[60,68] and s.table.hearts==[73,68],"survive and win")
	for v in variants:
		var t:Dictionary=nights[v.feature]
		var s:=Show.new(db,t)
		check(s.restore(t,t.start),"restore")
		verify_actions(s,v.moves)
		if v.get("respond",false):
			while s.table.side==1 and s.table.winner<0 and s.moves.size()<150:
				if not s.act(s.plan()): break
		check(s.table.hearts==v.score and s.table.winner==1,"alternative "+str(v.score))
		if v.feature=="echo":
			var idx:=follow(graph.states,v.moves,"comparison")
			check(graph.states[idx].score==v.score,"same outcome "+str(v.score))
	if errors==0: print("PASS recordings / ",verified," checks")
	quit(int(errors>0))
