extends RefCounted

# Test driver only. Use the same public hints that the player sees.
static func choose(t: Dictionary) -> Array:
	if not t.offers.is_empty():
		return ["pick", t.offers[0].ids[0]]
	for card in t.hand + t.stage:
		var targets: Array = t.hints[card.uid].targets
		if not targets.is_empty():
			return ["play", card.uid, targets[0]]
	var skill: Array = t.hints[0].targets
	if not skill.is_empty():
		return ["play", 0, skill[0]]
	return ["pass"]
