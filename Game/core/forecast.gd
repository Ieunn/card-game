extends RefCounted

const Dealer = preload("res://core/dealer.gd")

# Complete the public position with a hypothetical hand. All contenders are
# checked against the same possible hands and rolls, independent of the match.
static func _fill(db, board: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var state := board.duplicate(true)
	var side: int = 1-board.side
	var hand: Array = state.known[side].duplicate()
	state.hands[side] = hand
	var unseen := Dealer.pick(db.pools.house,db.rules.hand-hand.size(),rng,Dealer.active(state),db.supports.keys())
	hand.append_array(unseen)
	for id in unseen:
		if db.savers.has(id):
			state.bank[id] = rng.randi_range(0,state.played[side])*db.savers[id]
	return state


static func _reply(policy, state: Dictionary, rolls: int, seed_value: int) -> float:
	var best := -INF
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	for idx in state.hands[state.side].size():
		for slot in state.stage.size():
			var total := 0.0
			for j in rolls:
				var answer = policy.roll(state,idx,slot,dice.randi())
				total += answer.hearts[answer.side]-answer.hearts[1-answer.side]-answer.margin
			best = maxf(best,total/rolls)
	return best


static func pick(policy, board: Dictionary, ranked: Array) -> Array:
	var style: Dictionary = policy.style
	ranked.sort_custom(func(a,b): return a[0]>b[0])
	var depth := mini(style.candidates,ranked.size())
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([board.stage,board.hearts,board.turn,board.hands[board.side]])
	var danger := []
	danger.resize(depth)
	danger.fill(0.0)
	for j in style.forecasts:
		var hypothetical := _fill(policy.db,board,dice)
		var cast := dice.randi()
		var prediction := dice.randi()
		for i in depth:
			var choice: Array = ranked[i][1]
			var song = policy.roll(hypothetical,choice[0],choice[1],cast)
			var reply := Dealer.after(song)
			var risk := _reply(policy,reply,style.responses,prediction)
			danger[i] += risk
	var selected: Array = ranked[0][1]
	var best := -INF
	for i in depth:
		var value: float = ranked[i][0] - style.read*danger[i]/style.forecasts
		if value>best:
			best = value
			selected = ranked[i][1]
	return selected
