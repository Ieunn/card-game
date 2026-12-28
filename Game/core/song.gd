extends RefCounted

const Dealer = preload("res://core/dealer.gd")
const Targets = preload("res://core/targets.gd")

# A song can stop for a human choice. Only the final beat commits the swap.
# Practice rolls use a separate RNG and need no animation events.
var db
var before: Dictionary
var index: int
var seat: int
var side: int
var lead: String
var hand: Array
var hearts: Array
var margin: int
var rng := RandomNumberGenerator.new()
var practice: bool
var events := []
var prompt := {}
var queue := []
var current := {}
var effects := []
var called := []
var guests := []
var backup := []
var departing := []
var replace_helper := false
var choices := []
var done := false
var voices := 0
var after := {}
var payouts := []
var supports := {}
var triggered := []
var coin_count := 0
var rescued := 0
var paid := false
var prize := ""


func _init(catalog, table: Dictionary, card: int, slot: int, sample := -1) -> void:
	db = catalog
	before = table
	side = table.side
	index = card
	seat = slot
	hand = table.hands[side].duplicate()
	hearts = table.hearts.duplicate()
	margin = hearts[side] - hearts[1-side]
	lead = hand.pop_at(index)
	prize = table.stage[seat]
	for id in hand:
		if db.supports.has(id):
			var kind: String = db.supports[id].kind
			if not supports.has(kind):
				supports[kind] = []
			supports[kind].append(id)
	practice = sample >= 0
	if practice:
		rng.seed = sample
	else:
		rng.state = int(table.rng)
		events.append({"type":"duet","id":lead,"index":index,"slot":seat,"partner":prize})
	_enqueue(lead, "lead", slot, "")
	_invite_slot(slot, lead)
	_continue_song()


func full() -> bool:
	return called.size() == before.stage.size()


func _enqueue(id: String, zone: String, slot: int, source: String) -> void:
	queue.append({"id":id, "zone":zone, "slot":slot, "via":source})
	if not practice and not current.is_empty() and zone in ["stage","hand"]:
		events.append({"type":"invite","id":id, "zone":zone})


func _invite_slot(slot: int, source: String) -> void:
	if slot not in called:
		called.append(slot)
		_enqueue(before.stage[slot], "stage", slot, source)


func _perform() -> void:
	current = queue.pop_front()
	voices += 1
	if not practice:
		events.append({"type":"voice","actor":current,"number":voices})
	_award(db.rules.applause, false)
	effects = db.cards[current.id].effects.duplicate()


func _award(n: int, steal: bool) -> void:
	if steal:
		n = mini(hearts[1-side], n)
		hearts[1-side] -= n
	if n > 0:
		hearts[side] += n
		if not practice:
			events.append({"type":"points","id":current.id,"hearts":hearts.duplicate(),"n":n,"steal":steal})


func _offer(kind: String, options: Array) -> void:
	if options.is_empty():
		return
	if options.size() == 1:
		_apply_choice(kind, options[0])
		return
	prompt = {"kind":kind, "options":options, "source":current.id, "slot":current.slot}


func choose(id: String) -> bool:
	if done or prompt.is_empty() or id not in prompt.options:
		return false
	var kind: String = prompt.kind
	choices.append(id)
	if not practice:
		events.append({"type":"choice", "offer":prompt, "id":id})
	prompt = {}
	_apply_choice(kind, id)
	_continue_song()
	return true


func _apply_choice(kind: String, id: String) -> void:
	match kind:
		"join":
			_invite_slot(before.stage.find(id), current.id)
		"hand":
			hand.erase(id)
			backup.append(id)
			if replace_helper:
				departing.append(id)
			_enqueue(id, "hand", current.slot, current.id)
		"guest":
			guests.append(id)
			_enqueue(id, "guest", current.slot, current.id)


func _guest_options(effect: Dictionary) -> Array:
	var available := []
	for id in db.pools[effect.pool]:
		if id in guests:
			continue
		for act in db.cards[id].effects:
			if not Targets.applies(act.get("when","always"),current.slot,before.stage.size(),margin):
				continue
			if act.get("when")=="alone" and not guests.is_empty():
				continue
			if act.op=="echo" and db.cards[lead].effects[0].op in ["echo","support"]:
				continue
			if act.op == "hand" and hand.is_empty():
				continue
			if act.op == "join" and Targets.open(act.who,current.slot,before.stage.size(),called).is_empty():
				continue
			available.append(id)
			break
	if available.is_empty():
		return Dealer.pick(db.pools[effect.pool],1,rng,guests)
	return Dealer.pick(available,effect.offer,rng)


func lifeline() -> String:
	for id in supports.get("coin",[]):
		if rescued < db.supports[id].n:
			return id
	return ""


func _flip(chance: float) -> bool:
	coin_count += 1
	var heads := rng.randf() < chance
	var saver := "" if heads else lifeline()
	if saver != "":
		rescued += 1
		if not practice:
			events.append({"type":"coin","id":current.id,"hit":false,"hold":true})
		_trigger(saver,"coin",current.id)
		heads = true
	if not practice:
		events.append({"type":"coin","id":current.id,"hit":heads,"lucky":saver!=""})
	return heads


func _resolve(effect: Dictionary) -> void:
	var pos: int = current.slot
	var size: int = before.stage.size()
	var condition: String = effect.get("when","always")
	if not Targets.applies(condition,pos,size,margin):
		return
	if effect.has("chance") and not _flip(effect.chance):
		return
	match effect.op:
		"bonus":
			if condition in ["duet","alone","full"]:
				payouts.append([current.id,effect.n,condition])
			else:
				_award(effect.n,false)
		"steal": _award(effect.n,true)
		"bank": _award(before.bank.get(effect.get("copy",current.id),0),false)
		"join":
			var slots := Targets.open(effect.who,pos,size,called)
			if effect.who=="pick":
				var ids := []
				for i in slots:
					ids.append(before.stage[i])
				_offer("join",ids)
			else:
				if effect.who=="random":
					slots = Dealer.pick(slots, effect.get("n",1), rng)
				for i in slots:
					_invite_slot(i,current.id)
		"hand":
			replace_helper = effect.get("exchange",false)
			var options := hand.duplicate()
			if effect.who == "pick":
				_offer("hand",options)
			else:
				if effect.who == "random":
					options = Dealer.pick(options,effect.get("n",1),rng)
				for key in options:
					_apply_choice("hand",key)
		"guest":
			if effect.get("n",1)>1:
				var next := effect.duplicate()
				next.n -= 1
				next.erase("chance")
				effects.push_front(next)
			_offer("guest", _guest_options(effect))
		"echo":
			var other: String = prize if current.zone == "lead" else lead
			if not practice:
				events.append({"type":"echo","id":current.id,"other":other})
			var copy: Array = db.cards[other].effects
			for j in range(copy.size()-1,-1,-1):
				if copy[j].op not in ["echo","support"]:
					var fx:Dictionary = copy[j].duplicate()
					fx.copy = other
					effects.push_front(fx)


func _trigger(id: String, cause: String, target: String = "") -> void:
	if id not in triggered:
		triggered.append(id)
	if not practice:
		events.append({"type":"backing","id":id,"cause":cause,"target":target})


func _crowd() -> void:
	paid = true
	if not full() or not supports.has("crowd"):
		return
	for id in supports.crowd:
		var fx: Dictionary = db.supports[id]
		var list := []
		for i in fx.n:
			var options := _guest_options({"pool":fx.pool,"offer":1})
			if not options.is_empty():
				guests.append(options[0])
				list.append(options[0])
		if not list.is_empty():
			_trigger(id,"crowd")
			for key in list:
				_enqueue(key,"guest",seat,id)


func _settle() -> void:
	for extra in payouts:
		var condition: String = extra[2]
		if (condition=="duet" and voices==2) or (condition=="alone" and guests.size()==1) or (condition=="full" and full()):
			_trigger(extra[0],"pair" if condition=="duet" else condition)
			_award(extra[1],false)
	if voices==2:
		var earned: int = hearts[side]-before.hearts[side]
		for id in supports.get("duet",[]):
			_trigger(id,"duet")
			_award(earned * (db.supports[id].n-1),false)
	if not guests.is_empty():
		for id in supports.get("guest",[]):
			_trigger(id,"guest")
			_award(db.supports[id].n * guests.size(),false)
	done = true
	if not practice:
		after = Dealer.after(self)
		events.append({"type":"finish","full":full(),"prize":prize,"voices":voices})


func _continue_song() -> void:
	while prompt.is_empty() and not done:
		if not effects.is_empty():
			_resolve(effects.pop_front())
		elif not queue.is_empty():
			_perform()
		elif not paid:
			_crowd()
		else:
			_settle()


func record() -> Dictionary:
	return {"index":index,"seat":seat,"choices":choices.duplicate()}
