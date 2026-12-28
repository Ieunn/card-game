extends RefCounted

# The previous snapshots are also used for replays and undo. Build new arrays
# for exactly the parts of the table that change between songs.
static func pick(pool: Array, count: int, rng: RandomNumberGenerator, exclude: Array = [], resting: Array = []) -> Array:
	var open := []
	var fallback := []
	for id in pool:
		if id in exclude:
			continue
		if id in resting:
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


static func start(db, seed_value: int, rival: String, opening := false, deal: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rules: Dictionary = db.rules
	var table := {
		"seed": seed_value, "rival": rival, "opening": opening, "turn": 0,
		"hands": [[], []], "stage": [], "hearts": [0, 0], "side":deal.get("first",rules.starting_player),
		"reserve":deal.get("reserve",rules.second_supports),
		"winner": -1, "peak": [0, 0], "sweeps": [0, 0], "spot": ["", ""],
		"headliner":-1,"played":[0,0], "known":[[],[]], "bank":{}, "resting":[]
	}
	if opening:
		table.stage = rules.first_show.stage.slice(0,rules.seats)
		for side in 2:
			table.hands[side] = rules.first_show.hands[side].slice(0, rules.hand)
	else:
		var start_supports := mini(rules.seats,rules.opening_supports)
		table.stage = pick(db.supports.keys(), start_supports, rng)
	for side in 2:
		table.hands[side].append_array(pick(db.pools.house, rules.hand - table.hands[side].size(), rng, active(table), db.supports.keys()))
	table.stage.append_array(pick(db.pools.house, rules.seats - table.stage.size(), rng, active(table), db.supports.keys()))
	if not opening:
		table.stage = pick(table.stage, rules.seats, rng)
	table.rng = str(rng.state)
	return table


static func active(table: Dictionary) -> Array:
	return table.stage + table.hands[0] + table.hands[1]


static func after(song) -> Dictionary:
	var table: Dictionary = song.before.duplicate(true)
	var side: int = table.side
	var gain: int = song.hearts[side] - table.hearts[side]
	var stage: Array = table.stage
	var hand: Array = table.hands[side]
	var known: Array = table.known[side]
	var old := active(table)
	var db = song.db
	table.hearts = song.hearts.duplicate()
	hand[song.index] = stage[song.seat]
	known.erase(song.lead)
	for key in [hand[song.index]] + song.backup:
		if key not in known:
			known.append(key)
	for key in song.before.hands[side]:
		if db.savers.has(key):
			if key == song.lead or key in song.backup:
				table.bank.erase(key)
			else:
				table.bank[key] = table.bank.get(key,0) + db.savers[key]
	# A lead is available for exactly one answering song. Otherwise the same
	# pair can trade places indefinitely while everyone else stands still.
	if table.headliner>=0:
		stage[table.headliner] = ""
	table.headliner = song.seat
	for slot in song.called:
		stage[slot] = ""
	stage[song.seat] = song.lead
	var past: Array = old + table.resting
	table.resting = []
	for key in song.departing:
		known.erase(key)
		var pos := hand.find(key)
		hand[pos] = ""
		hand[pos] = pick(db.pools.house,1,song.rng,active(table),past+db.supports.keys())[0]
	var refill := 0
	# A recording carries its own opening deal, including any reserved slots.
	if table.turn==0 and table.reserve>0:
		refill = table.reserve
		for id in stage:
			if db.supports.has(id): refill-=1
	for slot in stage.size():
		if stage[slot].is_empty():
			table.resting.append(song.before.stage[slot])
			if refill>0:
				var core := pick(db.supports.keys(),1,song.rng,active(table),past)
				if not core.is_empty():
					stage[slot]=core[0]
					refill-=1
					continue
			stage[slot] = pick(db.pools.house, 1, song.rng, active(table), past)[0]
	if gain > table.peak[side]:
		table.peak[side] = gain
		table.spot[side] = song.lead
	if song.full():
		table.sweeps[side] += 1
	table.turn += 1
	table.played[side] += 1
	if table.turn == db.rules.rounds * 2:
		table.winner = 2 if table.hearts[0] == table.hearts[1] else int(table.hearts[0] < table.hearts[1])
	else:
		table.side = 1-side
	table.rng = str(song.rng.state)
	return table
