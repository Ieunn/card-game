extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")

# The first three runs use the moves made during live play. In the three
# spectator runs both seats are played again with the release strategies.
const SETS = [
	[3396,"groove",0,[69,66],[[4,1],[1,3],[2,3],[1,3],[3,4],[4,4,"host"],[3,4]]],
	[376813,"ace",1,[76,96],[[4,1,"duck","eight"],[3,1],[1,2,"howl"],[4,3],[4,4],[4,2],[2,4]]],
	[501278,"jam",0,[129,73],[[1,1],[2,1],[3,2],[2,2,"rex"],[3,1,"queen"],[2,4,"raven","queen"],[4,1,"bandit"]]],
	[96085,"jam",0,[66,68],[]],
	[420517,"groove",0,[92,76],[]],
	[89306,"ace",0,[82,68],[]]
]
const REDOS = [
	[376813,"ace",1,[74,81],[[4,1,"duck","eight"],[3,1],[1,2,"howl"],[4,3],[2,4],[2,1,"puff"],[2,1,"raven","rex"]]],
	[376813,"ace",1,[63,89],[[1,3],[4,4,"bandit","shark"],[1,1],[2,1],[3,3],[3,4],[2,3]]],
	[376813,"ace",1,[63,62],[[3,4],[3,1],[1,4],[4,3,"cherry"],[2,3],[3,1],[4,3,"ham"]]]
]


func _init() -> void:
	var db = Catalog.new()
	var result := []
	for entry in SETS+REDOS:
		var code: int = entry[0]
		var g = Show.new(db,code,entry[1],false,{"first":entry[2]})
		var steps := []
		while g.table.winner<0:
			var t: Dictionary = g.table
			if t.side==0 and not entry[4].is_empty():
				var pair: Array = entry[4][t.played[0]]
				if not g.perform({"index":pair[0]-1,"seat":pair[1]-1,"choices":pair.slice(2)}):
					printerr("Invalid move ",code," ",t.turn," ",pair," ",t.stage)
					quit(1)
					return
			else:
				g.autoplay()
			var s = g.song
			steps.append({"lead":s.lead,"partner":s.prize,"score":s.hearts,"who":t.side,
				"held":t.hands[t.side],"support":s.triggered,"guests":s.guests,"voices":s.voices})
			g.commit()
		if g.table.hearts!=entry[3] or not g.restore(g.ticket()) or g.table.hearts!=entry[3]:
			printerr("Unmatched result ",code," ",g.table.hearts)
			quit(1)
			return
		result.append({"seats":g.snapshots[0].stage,"rival":entry[1],"watch":entry[4].is_empty(),
			"seed":code,"steps":steps,"peak":g.highlight(0),"end":g.table.hearts})
		print("SHOW ",code," ",g.table.hearts)
	if "details" in OS.get_cmdline_user_args():
		print(JSON.stringify(result))
	print("SHOWS ",result.size())
	quit()
