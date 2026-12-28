extends RefCounted

const Targets = preload("res://core/targets.gd")


# Illuminate guaranteed links only, never the outcome of a coin or guest pick.
static func links(db,stage:Array,lead:String,seat:int,margin:int) -> Array:
	var pending := [[lead,seat],[stage[seat],seat]]
	var seen := [seat]
	var path := []
	while not pending.is_empty():
		var actor: Array = pending.pop_front()
		var effects: Array = db.cards[actor[0]].effects
		for act in effects:
			if act.get("chance",1) != 1 or not Targets.applies(act.get("when","always"),actor[1],stage.size(),margin):
				continue
			if act.op != "join" or act.who in ["random","pick"]:
				continue
			var next := Targets.open(act.who,actor[1],stage.size(),seen)
			for slot in next:
				seen.append(slot)
				path.append([actor[1],slot])
				pending.append([stage[slot],slot])
	return path
