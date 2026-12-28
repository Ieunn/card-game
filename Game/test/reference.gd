extends "res://core/strategy.gd"

# Reference opponents use the same public information and discovery policy as the game.
var mode: String


func _init(catalog, rule: String) -> void:
	super(catalog, "ace" if rule == "planner" else catalog.rules.autoplay)
	mode = rule


# Same three-action search, shortlist, noise and samples as the expert.
# Ignore all valuation of future hands, skill, discounts and the public stage.
func estimate(t: Dictionary, _ending := false) -> float:
	if t.winner == side:
		return db.rules.goal + 105.0
	return t.hearts[side] - t.hearts[1 - side]


func choose(t: Dictionary) -> Array:
	if mode == "planner":
		return super(t)
	side = t.side
	var moves := Dealer.choices(db, t)
	if moves.size() == 1:
		return moves.front()
	if not t.offers.is_empty():
		return discover(t)
	var base := perspective(t, side)
	noise.seed = hash([base.turn, base.stage, base.hearts, base.beats, base.hands[side], base.played, base.used]) + 109
	if mode == "random":
		return moves[noise.randi_range(0, moves.size() - 1)]
	var best := ["pass"]
	var highest := 0.0
	for m in moves:
		if m[0] == "pass":
			continue
		var value := 0.0
		for j in 4:
			var state := base.duplicate(true)
			Dealer.shuffle(state.decks[side], noise)
			_play(state, m)
			var gap: float = state.hearts[side] - t.hearts[side] + t.hearts[1 - side] - state.hearts[1 - side]
			if state.winner == side:
				value += 500
				continue
			if state.beats > t.beats and Dealer.choices(db, state).size() > 1:
				gap += .15
			if mode == "efficient":
				gap /= maxf(.75, t.beats - state.beats)
			value += gap
		if value > highest:
			best = m
			highest = value
	return best
