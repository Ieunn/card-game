extends RefCounted

const Dealer = preload("res://core/dealer.gd")
const Resolve = preload("res://core/resolve.gd")
var db
var spec: Dictionary
var search
var noise := RandomNumberGenerator.new()
var calls := 0
var side := 0


func _init(catalog, level: String) -> void:
	db = catalog
	spec = db.rules.rivals.get(level, db.rules.rivals[db.rules.autoplay])
	search = Resolve.new(db)


func mulligan(t: Dictionary, a: int) -> Array:
	var keep := {}
	var redraw := []
	for i in t.hands[a].size():
		var id: String = t.hands[a][i].id
		var d: Dictionary = db.cards[id]
		var high: bool = d.cost > db.rules.start_beats[0] + 1 and not db.tags[id].has("cut")
		if high or (keep.has(id) and d.cost > 1) or d.get("target", "") in ["history", "opposing", "played"]:
			redraw.append(i)
		keep[id] = true
	return redraw


# Only the public table and the player's own unordered draw pile go into a trial.
func perspective(t: Dictionary, player: int) -> Dictionary:
	var view := t.duplicate(true)
	view.hands[1 - player] = []
	view.decks[1 - player] = []
	view.lists[1 - player] = []
	view.decks[player].sort()
	view.rng = 0
	return view


func margin(t: Dictionary) -> float:
	if t.winner == side:
		return db.rules.goal + 105.0
	var theirs: int = t.hearts[1 - side]
	return t.hearts[side] - .85 * theirs - .23 * maxi(0, theirs + 13 - db.rules.goal)


func estimate(t: Dictionary, ending := false) -> float:
	var v := margin(t)
	if t.winner >= 0:
		return v
	var beats: int = 0 if ending else t.beats
	v += beats * 1.73
	var gifted := 0.0
	var best := 0.0
	# A generous shared stage is a liability when handing over the mic.
	for c in t.stage:
		var d: Dictionary = db.cards[c.id]
		var extra: float = d.value + c.bonus - d.cost * 1.62
		var fx: Dictionary = db.triggers[c.id]
		if fx.has("exit"):
			extra += 2.2
		if fx.has("record") or fx.has("arrival") or fx.has("farewell"):
			extra += 1.2
		if db.tags[c.id].has("echo") and t.stage.size() > 1:
			extra += 3.0
		gifted += maxf(0, extra)
		best = maxf(best, extra)
	v -= (.16 * gifted + .28 * best) * (.38 if beats > 1 else .78 if beats == 1 else 1.0)
	var cards: Array = t.hands[side]
	if t.stage.is_empty() and cards.size() == db.rules.hand_limit:
		for card in cards:
			if db.cards[card.id].has("value"):
				v -= 6.0
				break
	v += .34 * mini(5, cards.size())
	for c in cards:
		v += c.less * .7 + c.bonus * .44
		if db.tags[c.id].has("beats") and db.cards[c.id].cost == 0:
			v += 1.48
		if db.tags[c.id].has("grow"):
			v += .55
	v += 1.09 * (t.rebate.singer + t.rebate.record)
	return v


func choose(t: Dictionary) -> Array:
	side = t.side
	var moves := Dealer.choices(db, t)
	if moves.size() <= 1:
		return moves[0] if not moves.is_empty() else []
	if not t.offers.is_empty():
		return discover(t)
	var base := perspective(t, side)
	noise.seed = hash([base.turn, base.stage, base.hearts, base.beats, base.hands[side], base.played, base.used]) + 109
	var best := ["pass"]
	var score := estimate(base, true)
	for m in moves:
		if m[0] == "pass":
			continue
		var value := _search(base, m)
		value += noise.randf_range(-spec.noise, spec.noise)
		if value > score:
			score = value
			best = m
	return best


func _play(t: Dictionary, action: Array) -> void:
	t.rng = noise.state
	noise.randi()
	search.apply(t, action)
	calls += 1
	while not t.offers.is_empty():
		search.apply(t, discover(t))


func _search(base: Dictionary, action: Array) -> float:
	var total := 0.0
	var count: int = spec.trials
	for j in count:
		var state := base.duplicate(true)
		Dealer.shuffle(state.decks[side], noise)
		_play(state, action)
		var value := estimate(state)
		if state.winner < 0:
			var more := Dealer.choices(db, state)
			if more.size() == 1:
				value = estimate(state, true)
				if state.beats > base.beats and state.hearts == base.hearts:
					return -INF
			elif spec.depth >= 2:
				var next := _reply(state, more, spec.depth - 1)
				value = lerpf(value, next, .69 if spec.depth == 2 else .86)
		total += value
	return total / count


func _reply(t: Dictionary, moves: Array, depth: int) -> float:
	var best := estimate(t, true)
	var shortlist := []
	for m in moves:
		if m[0] == "pass":
			continue
		var state := t.duplicate(true)
		_play(state, m)
		var v := estimate(state)
		if state.winner >= 0:
			return v
		if depth == 1:
			if state.beats > t.beats and Dealer.choices(db, state).size() == 1:
				v = estimate(state, true)
			best = maxf(best, v)
		else:
			shortlist.append([v, state])
	if shortlist.is_empty():
		return best
	shortlist.sort_custom(func(x, y): return x[0] > y[0])
	for i in mini(2, shortlist.size()):
		var state: Dictionary = shortlist[i][1]
		var next := Dealer.choices(db, state)
		var future := _reply(state, next, depth - 1) if next.size() > 1 else estimate(state, true)
		best = maxf(best, lerpf(shortlist[i][0], future, .8))
	return best


func discover(t: Dictionary) -> Array:
	if t.offers[0].get("kind") == "talent":
		return ["pick", _talent(t)]
	var chosen := ""
	var best := -INF
	for id in t.offers[0].ids:
		var card: Dictionary = db.cards[id]
		var cost: int = maxi(0, card.cost - t.offer_less)
		var val: float = card.get("value", 1) - cost * 1.32
		if cost <= t.beats:
			val += 1.02
		if db.tags[id].has("echo") and not t.stage.is_empty():
			val += 2
		if db.tags[id].has("beats"):
			val += 1.5
		if db.tags[id].has("gain") or db.tags[id].has("steal"):
			val += 1.35
		if db.tags[id].has("grow") or db.tags[id].has("cut"):
			val += 2.0
		if db.tags[id].has("cash") and not t.stage.is_empty():
			val += 2.4
		if val > best:
			best = val
			chosen = id
	return ["pick", chosen]


func _talent(t: Dictionary) -> String:
	var seat: int = t.side
	var best: float = -INF
	var chosen := ""
	for id in t.offers[0].ids:
		var score := float(db.skills[id].get("priority", 2))
		var tags: Array = db.tags[id]
		var hand: Array = t.hands[seat]
		if "boost" in tags:
			var fast := 0
			var slow := 0
			for c in hand:
				if not db.cards[c.id].has("value"):
					continue
				if Dealer.cost(db, t, c) <= 2:
					fast += 1
				else:
					slow += 1
			score += minf(3.0, fast * .95 + slow * .36) - 2.4
		if "choose" in tags:
			if hand.size() >= db.rules.hand_limit:
				score -= .7
			if hand.size() < 4:
				score += 1
		if "gain" in tags and hand.size() < 3:
			score += 1.5
		if "spin" in tags and t.hearts[seat] < t.hearts[1 - seat]:
			score += .8
		if "cash" in tags or "echo" in tags or "bounce" in tags:
			var payoff := 0.0
			for c in t.stage:
				payoff = maxf(payoff, Dealer.value(db, c) + c.bonus * .4)
			if "cash" in tags:
				score += .6 * (payoff - 6)
			if "echo" in tags:
				score += .3 * (payoff - 4)
			if "bounce" in tags and hand.size() >= db.rules.hand_limit:
				score -= 4
		var variance := float(hash([t.turn, t.hearts, id, t.stage]) % 100) / 60.0
		score += variance
		if score > best:
			best = score
			chosen = id
	return chosen
