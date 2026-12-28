extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")


func _init() -> void:
	var db = Catalog.new()
	var rec = Catalog.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://data/feature.json")))
	var show = Show.new(db,rec.seed,rec.rival,rec.opening)
	if not show.restore(rec) or not show.rewind(rec.start):
		quit(1)
		return
	var result := {"hearts":show.table.hearts,"stage":show.table.stage,"hand":show.table.hands[0],"paths":[]}
	for pairing in [[1,3],[3,1]]:
		show.rewind(rec.start)
		show.begin(pairing[0],pairing[1])
		var path := []
		for side in 2:
			if side==1:
				show.autoplay()
			var song = show.song
			var reveals := []
			var cards := []
			for event in song.events:
				if event.type=="voice":
					cards.append(event.actor.id)
				elif event.type=="coin":
					reveals.append([event.id,event.hit])
			var turn := {"lead":song.lead,"partner":show.table.stage[song.seat],"performed":cards,"coins":reveals,"hearts":song.hearts,"stage":song.after.stage}
			path.append(turn)
			show.commit()
		result.paths.append(path)
	print(JSON.stringify(result))
	quit()
