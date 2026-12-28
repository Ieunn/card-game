extends RefCounted

const Song = preload("res://core/song.gd")
const Targets = preload("res://core/targets.gd")

var db
var style: Dictionary
var cfg: Dictionary
var dice := RandomNumberGenerator.new()


func _init(catalog, name: String) -> void:
	db = catalog
	style = db.rules.rivals[name]
	cfg = db.rules.ai


func _weight(id: String, slot: int, size: int, margin: int, used: Array) -> float:
	var total := 0.0
	for act in db.cards[id].effects:
		if not Targets.applies(act.get("when", "always"), slot, size, margin):
			continue
		var value: float = cfg.value[act.op]
		match act.op:
			"join":
				var count := Targets.open(act.who, slot, size, used).size()
				if act.who in ["random","pick"]:
					count = mini(act.get("n", 1), count)
				value *= count
			"bonus", "steal":
				value *= float(act.n)
		total += value * float(act.get("chance", 1.0))
	return total


# Only public state enters the policy. Each alternative gets hypothetical
# independent rolls, never the live generator's state or the other hand.
func plan(table: Dictionary, trials := 0) -> Array:
	var public := {
		"stage": table.stage, "hearts": table.hearts, "side":table.side, "hands":[[],[]]
	}
	var hand: Array = table.hands[table.side]
	public.hands[table.side] = hand
	dice.seed = hash([table.stage, table.hearts, hand, table.turn, style.portrait])
	var n: int = style.trials if trials <= 0 else trials
	var best := -INF
	var move := [0, 0]
	for idx in hand.size():
		var card: Dictionary = db.cards[hand[idx]]
		var liking := 0.0
		for effect in card.effects:
			if effect.op == style.taste:
				liking = style.favor
		for slot in table.stage.size():
			var value := 0.0
			for sample in n:
				var song = Song.new(db, public, idx, slot, dice.randi())
				while not song.done:
					song.choose(_select(song))
				var margin: int = song.hearts[song.side] - song.hearts[1 - song.side]
				var points: float = float(margin - song.margin)
				if song.hearts[song.side] >= db.rules.goal:
					points += cfg.win
				else:
					points -= style.leave * _weight(song.lead, slot, table.stage.size(), -margin, [slot])
					if not song.prize.is_empty():
						points += cfg.sweep
					for j in table.stage.size():
						if not song.called.has(j):
							points -= float(style.leave) * float(cfg.future) * _weight(table.stage[j], j, table.stage.size(), -margin, [j])
				value += points
			value = value / n + dice.randf_range(-style.noise, style.noise) + liking
			if value > best:
				best = value
				move = [idx, slot]
	return move


func choose(song) -> String:
	dice.seed = hash([song.lead, song.seat, song.before.turn, song.prompt, song.choices])
	return _select(song)


func _select(song) -> String:
	var p: Dictionary = song.prompt
	var stage: Array = song.before.stage
	var best := -INF
	var chosen := ""
	for option in p.options:
		var slot: int = stage.find(option) if p.kind == "join" else p.slot
		var used: Array = [] if p.kind == "encore" else song.called
		var value := _weight(option, slot, stage.size(), song.margin, used)
		value += dice.randf_range(-cfg.wobble, cfg.wobble)
		if value > best:
			best = value
			chosen = option
	return chosen
