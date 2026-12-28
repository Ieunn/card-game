extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")

# Different inputs at each live take-over, using the release AI for the reply.
const BRANCHES = {
	"groove":[
		[[[2,4]], [72,65]], [[[1,4]], [72,71]], [[[4,4]], [72,77]], [[[1,1]], [71,71]]
	],
	"jam":[[[[1,3,"nap"], [1,3,"rex"], [1,4,"rex","raven","queen"]], [73,67]]],
	"ace":[[[[3,2],[3,2,"dots"],[3,3]], [82,72]]]
}


func _init() -> void:
	var db = Catalog.new()
	var details := {}
	var setlist = Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/feature.json")))
	for id in BRANCHES:
		var t: Dictionary = setlist[id]
		var show = Show.new(db,t.seed,id,t.opening,t)
		if not show.restore(t) or show.table.winner<0:
			quit(1)
			return
		var start: Array = show.snapshots[t.start].hearts
		var original: Dictionary = show.table.duplicate(true)
		var initial: Dictionary = show.snapshots[t.start]
		details[id] = {"seed":t.seed,"start":start,"initial":initial.hands[0],"known":initial.known[1],"stage":initial.stage,"branches":[]}
		var paths := []
		for route in BRANCHES[id]:
			if not show.rewind(t.start) or show.table.side!=0:
				quit(1)
				return
			var path := []
			var beats := []
			for move in route[0]:
				if not show.perform({"index":move[0]-1,"seat":move[1]-1,"choices":move.slice(2)}):
					quit(1)
					return
				for seat in 2:
					if seat==1: show.autoplay()
					var s = show.song
					path.append([s.lead,s.prize,s.hearts])
					var coins := []
					for event in s.events:
						if event.type=="coin": coins.append([event.id,event.hit])
					beats.append({"lead":s.lead,"partner":s.prize,"hearts":s.hearts,"starring":s.triggered,"guests":s.guests,"backup":s.backup,"coins":coins,"voices":s.voices})
					show.commit()
			paths.append(path)
			details[id].branches.append(beats)
			if show.table.hearts!=route[1] or show.table.winner<0:
				printerr("Branch mismatch: ",id," ",path)
				quit(1)
				return
		if not show.restore(t) or show.table!=original:
			quit(1)
			return
		print(id," ",start," ",JSON.stringify(paths))
	if "details" in OS.get_cmdline_user_args(): print(JSON.stringify(details))
	print("BRANCHES OK")
	quit()
