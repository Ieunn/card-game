extends RefCounted

const Show = preload("res://core/show.gd")


static func choose(bot, state: Dictionary) -> Array:
	var t: Dictionary = state.duplicate(true)
	t.lists = [[], []]
	t.lucky = []
	t.peak = [0, 0]
	t.reshuffles = [0, 0]
	t.rng = 1
	t.arrivals = 1000
	t.serial = 10000
	if not t.offers.is_empty():
		t.offer_less = t.offers.front().less
	return bot.choose(t)
