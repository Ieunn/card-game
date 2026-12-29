extends RefCounted


static func choose(db, state: Dictionary, level: String) -> Array:
	var t: Dictionary = state.duplicate(true)
	t.lists = [[], []]
	t.lucky = []
	t.peak = [0, 0]
	t.reshuffles = [0, 0]
	t.arrivals = 1000
	t.serial = 10000
	if not t.offers.is_empty():
		t.offer_less = t.offers.front().less
	return db.engine.Plan(t, level)
