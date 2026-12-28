extends SceneTree

const Catalog = preload("res://content/catalog.gd")
const Show = preload("res://core/show.gd")

# Recreate the recorded session with the actual decisions made at the table.
const REEL := [
	["mix","star",["rex","bird","puff"]],
	["star","eight",[]],
	["mix","bird",["puff","fuzz","punk"]],
	["bubble","frog",["bird"]],
	["duck","howl",[]]
]


func _init() -> void:
	var db = Catalog.new()
	var show = Show.new(db,859396,"ace",true)
	var checkpoints := [[11,0],[11,10],[18,10],[18,19],[29,19],[29,32],[40,32],[40,41],[44,41]]
	for pair in REEL:
		var hand: Array = show.table.hands[0]
		if not show.perform({"index":hand.find(pair[0]),"seat":show.table.stage.find(pair[1]),"choices":pair[2]}):
			print("Recording mismatch: ",pair," ",show.table)
			quit(1)
			return
		for side in 2:
			if side==1:
				if show.table.winner>=0:
					break
				show.autoplay()
			var joined := []
			for e in show.song.events:
				if e.type=="voice": joined.append(e.actor.id)
			show.commit()
			print(show.table.hearts, " ",joined)
			if checkpoints[show.table.turn-1] != show.table.hearts:
				quit(1)
				return
	if "write" in OS.get_cmdline_user_args():
		var t:Dictionary = show.ticket()
		t.start = 2
		t.round = checkpoints[1]
		var f := FileAccess.open("res://data/feature.json",FileAccess.WRITE)
		f.store_string(JSON.stringify(t,"  ",false)+"\n")
		f.close()
	show.rewind(2)
	if show.perform({"index":3,"seat":1,"choices":[]}):
		show.commit()
		show.autoplay()
		show.commit()
		print("alternate ",show.table.hearts)
		quit(0 if show.table.hearts == [18,24] else 2)
	else:
		quit(2)
