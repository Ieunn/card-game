extends RefCounted

# Cards on stage and in either hand are unique. Departing cards take a short
# break when there are enough other musicians waiting in the wings.
static func pick(pool: Array, count: int, rng: RandomNumberGenerator, exclude: Array = [], resting: Array = []) -> Array:
	var open: Array = []
	var fallback: Array = []
	for id in pool:
		if exclude.has(id):
			continue
		if resting.has(id):
			fallback.append(id)
		else:
			open.append(id)
	var chosen := []
	while chosen.size() < count:
		if open.is_empty():
			if fallback.is_empty():
				break
			open = fallback
			fallback = []
		chosen.append(open.pop_at(rng.randi_range(0, open.size() - 1)))
	return chosen


static func start(db, seed_value: int, rival: String, opening := false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var show: Dictionary = db.rules
	var table := {
		"seed": seed_value, "rival": rival, "opening": opening, "turn": 0,
		"hands": [[], []], "stage": [], "hearts": [0, 0], "side": show.starting_player,
		"winner": -1, "peak": [0, 0], "sweeps": [0, 0], "spot": ["", ""]
	}
	if opening:
		var seats: Array = show.first_show.stage.slice(0, show.seats)
		table.stage.assign(seats)
		for side in 2:
			table.hands[side] = show.first_show.hands[side].slice(0, show.hand)
	for side in 2:
		table.hands[side].append_array(pick(db.pools.house, show.hand - table.hands[side].size(), rng, active(table)))
	table.stage.append_array(pick(db.pools.house, show.seats - table.stage.size(), rng, active(table)))
	table.rng = str(rng.state)
	return table


static func active(table: Dictionary) -> Array:
	return table.stage + table.hands[0] + table.hands[1]


static func after(song) -> Dictionary:
	var table: Dictionary = song.before.duplicate(true)
	var side: int = table.side
	var gain: int = song.hearts[side] - table.hearts[side]
	var stage: Array = table.stage
	var old := active(table)
	var hand: Array = song.hand.duplicate()
	table.hearts = song.hearts.duplicate()
	table.hands[side] = hand
	if not song.prize.is_empty():
		hand.insert(mini(song.index, hand.size()), song.prize)
	for slot in song.called:
		stage[slot] = ""
	stage[song.seat] = song.lead
	for slot in stage.size():
		if stage[slot] == "":
			stage[slot] = pick(song.db.pools.house, 1, song.rng, active(table), old)[0]
	while hand.size() < song.db.rules.hand:
		var id: String = pick(song.db.pools.house, 1, song.rng, active(table), old)[0]
		hand.insert(mini(song.index, hand.size()) if song.prize.is_empty() else hand.size(), id)
	if gain > table.peak[side]:
		table.peak[side] = gain
		table.spot[side] = song.lead
	if song.full():
		table.sweeps[side] += 1
	if table.hearts[side] >= song.db.rules.goal:
		table.winner = side
	else:
		table.side = 1 - side
	table.turn += 1
	table.rng = str(song.rng.state)
	return table
