extends RefCounted

var db
var cfg: Dictionary
var style: Dictionary


func _init(catalog, rival: Dictionary) -> void:
	db = catalog
	cfg = db.rules.ai
	style = rival


func trade(v: Dictionary, idx: int, slot: int) -> float:
	var side: int = v.side
	var other := 1-side
	var hand: Array = v.hands[side]
	var lead: String = hand[idx]
	var partner: String = v.stage[slot]
	var next: int = db.rules.rounds - v.played[side] - 1
	var response: int = db.rules.rounds - v.played[other]
	var score := 0.0
	if next>0:
		var keepers := hand.duplicate()
		keepers.remove_at(idx)
		var acquired := _potential(partner,keepers,next,0)
		var spent := _potential(lead,keepers,next,v.bank.get(lead,0))
		score += style.build * (acquired - spent)
		if style.style in db.families[partner]:
			score += style.favor
		if style.style in db.families[lead] and db.supports.has(lead):
			score -= style.favor
	if response>0:
		score -= style.leave * _gift(lead,v.known[other],slot,v.stage.size())
		for id in v.known[other]:
			if db.supports.has(id) and db.supports[id].kind in db.families[partner]:
				score += style.leave*2.0
	if style.style in db.families[lead]:
		score += style.favor*.32
	return score


func _potential(id: String, rest: Array, turns: int, bank: int) -> float:
	var span := minf(2.8,1.0+.48*(turns-1))
	var total := 0.0
	if db.supports.has(id):
		var kind: String = db.supports[id].kind
		var count := 0
		for key in rest:
			if kind in db.families[key]:
				count += 1
		total += cfg.opening*span + minf(count,2.0)*cfg.hold
		total += span * cfg.get("appeal",{}).get(kind,0.0)
		if style.style==kind:
			total += style.favor*.5
	elif db.savers.has(id):
		total += minf(turns-1,4)*cfg.store
		if bank>0:
			total += minf(bank*.75,7.0)
		for player in rest:
			if db.supports.get(player,{}).get("kind")=="duet":
				total += cfg.store*2
	else:
		for key in rest:
			if db.supports.has(key) and db.supports[key].kind in db.families[id]:
				total += cfg.hold
		for act in db.cards[id].effects:
			if act.op in ["echo","guest","hand"]:
				total += cfg.hold
			if act.get("when")=="duet":
				total += cfg.hold
	return minf(turns*cfg.closing+2.0,total)


func _gift(id: String, known: Array, slot: int, seats: int) -> float:
	var risk := 0.0
	for fx in db.cards[id].effects:
		match fx.op:
			"bonus":
				if fx.get("when")!="edge" or slot in [0,seats-1]:
					risk += float(fx.n)*fx.get("chance",1.0)
			"steal": risk += cfg.value.steal*fx.n*fx.get("chance",1.0)
			"bank": risk += cfg.store
			"support": risk += cfg.opening
			_: risk += cfg.value[fx.op]
	for key in known:
		if db.supports.has(key) and db.supports[key].kind in db.families[id]:
			risk += cfg.hold*2.0
		elif style.style=="duet" and "duet" in db.families[id] and db.cards[key].effects[0].op=="echo":
			risk += cfg.hold
	return risk
