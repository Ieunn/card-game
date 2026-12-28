extends RefCounted

const Targets = preload("res://core/targets.gd")


# Only trace guaranteed invitations. A saved flip can guarantee a link,
# but unseen guests or random helpers might spend that chance first.
static func links(db, stage:Array, lead:String, seat:int, margin:int, hand:Array = []) -> Array:
	var pending := [[lead,seat],[stage[seat],seat]]
	var seen := [seat]
	var path := []
	var saves := 0
	for id in hand:
		if id!=lead and db.supports.get(id,{}).get("kind")=="coin":
			saves = maxi(saves,db.supports[id].n)
	while not pending.is_empty():
		var actor: Array = pending.pop_front()
		if actor.is_empty():
			saves = 0
			continue
		var effects: Array = db.cards[actor[0]].effects.duplicate()
		while not effects.is_empty():
			var act: Dictionary = effects.pop_front()
			if not Targets.applies(act.get("when","always"),actor[1],stage.size(),margin):
				continue
			if act.get("chance",1)<1:
				if saves<=0: continue
				saves -= 1
			if act.op=="echo":
				var copy: Array = db.cards[stage[seat] if actor[0]==lead else lead].effects
				for i in range(copy.size()-1,-1,-1):
					if copy[i].op not in ["echo","support"]:
						effects.push_front(copy[i])
				continue
			if act.op in ["hand","guest"] or (act.op=="join" and act.who in ["random","pick"]):
				pending.append([])
				continue
			if act.op != "join":
				continue
			for slot in Targets.open(act.who,actor[1],stage.size(),seen):
				seen.append(slot)
				path.append([actor[1],slot])
				pending.append([stage[slot],slot])
	return path
