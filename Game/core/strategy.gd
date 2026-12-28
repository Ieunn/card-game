extends RefCounted

const Song = preload("res://core/song.gd")
const Targets = preload("res://core/targets.gd")
const Forecast = preload("res://core/forecast.gd")
const Arrangement = preload("res://core/arrangement.gd")

var db
var style: Dictionary
var cfg: Dictionary
var dice := RandomNumberGenerator.new()
var scout


func _init(catalog, name: String) -> void:
	db = catalog
	style = db.rules.rivals[name]
	cfg = db.rules.ai
	scout = Arrangement.new(db,style)


# A strategy sees the open stage, its own band and trades that have been
# played in public. It makes independent sample rolls, never live rolls.
static func public_view(t: Dictionary) -> Dictionary:
	var v := {
		"side":t.side,"turn":t.turn,"played":t.played,"hearts":t.hearts,
		"stage":t.stage,"known":t.known,"hands":[[],[]],"bank":{},
		"resting":t.resting,"headliner":t.headliner,"reserve":t.reserve,
		"peak":t.peak,"sweeps":t.sweeps,"spot":t.spot,"winner":-1
	}
	v.hands[t.side] = t.hands[t.side]
	for id in t.bank:
		if id in v.hands[t.side] or id in t.known[1-t.side]:
			v.bank[id] = t.bank[id]
	return v


func plan(table: Dictionary, trials := 0) -> Array:
	var v := public_view(table)
	var hand: Array = v.hands[v.side]
	dice.seed = hash([v.stage,v.hearts,hand,v.turn,style.portrait])
	var n: int = style.trials if trials<=0 else trials
	var best := -INF
	var move := [0,0]
	var inspect: bool = style.get("forecasts",0)>0 and v.turn+1<2*db.rules.rounds
	var ranked := []
	for idx in hand.size():
		for slot in v.stage.size():
			var value := 0.0
			for sample in n:
				var song = roll(v,idx,slot,dice.randi())
				var margin: int = song.hearts[v.side]-song.hearts[1-v.side]
				var delta := float(margin-song.margin)
				if v.turn+1 == 2*db.rules.rounds:
					delta += signi(margin)*cfg.win
				elif style.get("flair",0)>0:
					var feature := 0
					match style.style:
						"guest": feature = song.guests.size()
						"coin": feature = song.coin_count
						"duet": feature = int(song.voices==2)
						"crowd": feature = int(song.full())
					delta += style.flair*mini(2,feature)
				for id in song.departing:
					if db.supports.has(id):
						delta -= style.build * minf(4,db.rules.rounds-v.played[v.side]-1)
				value += delta
			value = value/n + scout.trade(v,idx,slot) + dice.randf_range(-style.noise,style.noise)
			if inspect: ranked.append([value,[idx,slot]])
			if value>best:
				best = value
				move = [idx,slot]
	return Forecast.pick(self,v,ranked) if inspect else move


func roll(v: Dictionary, idx: int, slot: int, code: int):
	var song = Song.new(db,v,idx,slot,code)
	while not song.done:
		song.choose(_select(song))
	return song


func choose(song) -> String:
	dice.seed = hash([song.lead,song.seat,song.before.turn,song.prompt,song.choices])
	return _select(song)


func _select(song) -> String:
	var p: Dictionary = song.prompt
	var stage: Array = song.before.stage
	var best := -INF
	var chosen := ""
	for option in p.options:
		var slot: int = stage.find(option) if p.kind=="join" else p.slot
		var value: float = _weight(song,option,slot)
		if p.kind=="hand" and song.replace_helper and db.supports.has(option):
			value -= style.build*minf(5,db.rules.rounds-song.before.played[song.side]-1)
		value += dice.randf_range(-cfg.wobble,cfg.wobble)
		if value > best:
			best = value
			chosen = option
	return chosen


func _weight(song, id: String, slot: int) -> float:
	var total := 0.0
	var size: int = song.before.stage.size()
	for act in db.cards[id].effects:
		if not Targets.applies(act.get("when","always"),slot,size,song.margin) or act.get("when")=="duet":
			continue
		var value: float = cfg.value[act.op]
		match act.op:
			"join":
				var available := Targets.open(act.who,slot,size,song.called)
				var count := available.size()
				if act.who in ["random","pick"]:
					count = mini(act.get("n",1),count)
				value *= count
				if count>0 and song.supports.has("crowd") and count+song.called.size()>=size:
					value += cfg.value.guest
			"bonus":
				value *= float(act.n)
				if act.get("when")=="alone" and song.guests.size()>0:
					value = 0.0
				if act.get("when")=="full":
					value *= 1 if song.full() else .2
			"echo":
				if db.cards[song.lead].effects[0].op in ["echo","support"]:
					value = 0.0
				elif "guest" in db.families[song.lead] and song.supports.has("guest"):
					value += cfg.value.guest
			"steal": value *= mini(act.n,song.hearts[1-song.side])
			"bank": value *= song.before.bank.get(id,0)
			"hand":
				var available: int = song.hand.size()
				value *= available if act.who=="all" else mini(available,act.get("n",1))
			"guest":
				value *= act.get("n",1)
				if song.supports.has("guest"): value *= 2.0
		var odds: float = act.get("chance",1.0)
		if act.has("chance") and not song.lifeline().is_empty(): odds = 1.0
		total += value * odds
	return total
