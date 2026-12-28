extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")

# Inputs from three played shows. Rebuild the opposition through the actual
# rival and verify each exchange before accepting the resulting recording.
const DEAL := {"first":0,"reserve":1}
const SHOWS := {
	"groove": {
		"seed":817498, "start":12,
		"moves":[[2,3],[1,3],[4,3,"bubble"],[3,3],[1,3],[1,3],[2,4]],
		"results":[[8,3],[27,8],[32,12],[43,32],[46,39],[66,57],[72,65]]
	},
	"jam": {
		"seed":817513, "start":8,
		"moves":[[2,1],[3,3,"puff"],[1,1,"bubble"],[3,3],[1,2,"host"],[2,4],[4,4]],
		"results":[[5,10],[16,25],[30,28],[29,53],[49,68],[60,84],[94,104]]
	},
	"ace": {
		"seed":817475, "start":8,
		"moves":[[4,1],[1,1],[3,2],[2,2,"frog"],[2,4],[1,2,"cherry"],[3,1]],
		"results":[[1,5],[6,15],[22,26],[45,45],[57,63],[62,73],[70,85]]
	}
}


func _init() -> void:
	var db = Catalog.new()
	var setlist := {}
	for id in SHOWS:
		var rec: Dictionary = SHOWS[id]
		var show = Show.new(db,rec.seed,id,false,DEAL)
		for i in rec.moves.size():
			var move: Array = rec.moves[i]
			var input := {"index":move[0]-1,"seat":move[1]-1,"choices":move.slice(2)}
			if not show.perform(input) or not show.commit():
				printerr("Recording mismatch: ",id," ",i," ",input)
				quit(1)
				return
			show.autoplay()
			if not show.commit() or show.table.hearts!=rec.results[i]:
				printerr("Response mismatch: ",id," ",i," ",show.table.hearts," expected ",rec.results[i])
				quit(1)
				return
		var ticket: Dictionary = show.ticket()
		ticket.start = rec.start
		setlist[id] = ticket
		print(id," ",show.snapshots[ticket.start].hearts," -> ",show.table.hearts)
	var path := "res://data/feature.json"
	if "write" in OS.get_cmdline_user_args():
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_string(JSON.stringify(setlist,"  ",false)+"\n")
		f.close()
	var stored = Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string(path)))
	if stored!=setlist:
		printerr("Saved shows out of sync")
		quit(1)
		return
	print("RECORDINGS ",setlist.size())
	quit()
