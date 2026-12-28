extends RefCounted

const Targets = preload("res://core/targets.gd")


# Name the visible neighbors once the pair has taken its place. A random
# outcome is never substituted for the text on a card.
static func for_stage(db, key: String, stage: Array, seat: int, partner: String) -> String:
	var live := "act."+key+".live"
	if partner != "" and not db.savers.has(key) and db.words[db.locale].has(live):
		return db.say(live,{"name":db.name_of(partner)})
	var effects: Array = db.cards[key].effects
	if seat >= 0 and seat < stage.size() and effects.size() == 1:
		var act: Dictionary = effects[0]
		if act.op == "join" and act.who in ["left","right","both","far"] and not act.has("chance") and act.get("when","always")=="always":
			var slots := Targets.slots(act.who,seat,stage.size())
			if slots.size() == 1:
				return db.say("invite.one",{"a":db.name_of(stage[slots[0]])})
			if slots.size() == 2:
				return db.say("invite.two",{"a":db.name_of(stage[slots[0]]),"b":db.name_of(stage[slots[1]])})
	return db.line(key)
