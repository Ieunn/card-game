extends RefCounted

const Dealer = preload("res://core/dealer.gd")
const Targets = preload("res://core/targets.gd")

# Run one duet from an immutable table. Resolution suspends at decisions.
# Consumers play the event list at their own pace, or skip it for simulations.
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
var events: Array = []
var prompt := {}
var queue := []
var current := {}
var effects := []
var called := []

var guests := []
var choices := []
var prize := ""
var done := false
var paid := false
var voices := 0
var after := {}


func _init(catalog, table: Dictionary, card: int, slot: int, sample := -1) -> void:
	db = catalog
	before = table
	side = table.side
	index = card
	seat = slot
	hand = table.hands[side].duplicate()
	hearts = table.hearts.duplicate()
	margin = hearts[side] - hearts[1 - side]
	lead = hand.pop_at(index)
	practice = sample >= 0
	if practice:
		rng.seed = sample
	else:
		rng.state = int(table.rng)
		events.append({"type": "duet", "id": lead, "index": index, "slot": slot, "partner": table.stage[slot]})
	_enqueue(lead, "lead", slot, "")
	_invite_slot(slot, lead)
	_continue_song()


func full() -> bool:
	return called.size() == before.stage.size()


func _enqueue(id: String, zone: String, slot: int, source: String) -> void:
	queue.append({"id": id, "zone": zone, "slot": slot, "via": source})
	if not practice and not current.is_empty() and zone in ["stage","hand"]:
		events.append({"type":"invite","id":id, "zone": zone})


func _invite_slot(slot: int, source: String) -> void:
	if not called.has(slot):
		called.append(slot)
		_enqueue(before.stage[slot], "stage", slot, source)


func _perform() -> void:
	current = queue.pop_front()
	voices += 1
	if not practice:
		events.append({"type":"voice", "actor": current, "number": voices})
	_award(db.rules.applause, false)
	effects = db.cards[current.id].effects.duplicate()


func _award(n: int, steal: bool) -> void:
	if steal:
		n = mini(hearts[1 - side], n)
		hearts[1 - side] -= n
	if n > 0:
		hearts[side] += n
		if not practice:
			events.append({"type":"points", "id":current.id, "hearts":hearts.duplicate(), "n":n, "steal":steal})


func _offer(kind: String, options: Array) -> void:
	if options.is_empty():
		return
	if options.size() == 1:
		_apply_choice(kind, options[0])
		return
	prompt = {"kind":kind, "options":options, "source": current.id, "slot": current.slot}


func choose(id: String) -> bool:
	if done or prompt.is_empty() or not prompt.options.has(id):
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
			_enqueue(id, "hand", current.slot, current.id)
		"guest":
			guests.append(id)
			_enqueue(id, "guest", current.slot, current.id)
		"encore":
			prize = id


func _guest_options(effect:Dictionary) -> Array:
	var ignore: Array = guests + [lead] + before.stage + before.hands[side]
	var available: Array = []
	for id in db.pools[effect.pool]:
		if ignore.has(id):
			continue
		for act in db.cards[id].effects:
			if act.op == "hand" and hand.is_empty():
				continue
			if act.op == "join" and Targets.open(act.who,current.slot,before.stage.size(),called).is_empty():
				continue
			if act.op == "keep" and not prize.is_empty():
				continue
			available.append(id)
			break
	if available.is_empty():
		return Dealer.pick(db.pools[effect.pool],1,rng,ignore)
	return Dealer.pick(available,effect.offer,rng)


func _resolve(effect: Dictionary) -> void:
	var pos: int = current.slot
	var size: int = before.stage.size()
	if not Targets.applies(effect.get("when", "always"), pos, size, margin):
		return
	if effect.has("chance"):
		var hit := rng.randf() < float(effect.chance)
		if not practice:
			events.append({"type":"coin", "id":current.id, "hit":hit})
		if not hit:
			return
	match effect.op:
		"bonus": _award(effect.n, false)
		"steal": _award(effect.n, true)
		"join":
			var slots := Targets.open(effect.who, pos, size, called)
			if effect.who == "pick":
				var ids := []
				for i in slots:
					ids.append(before.stage[i])
				_offer("join", ids)
			else:
				if effect.who == "random":
					slots = Dealer.pick(slots, effect.get("n", 1), rng)
				for i in slots:
					_invite_slot(i, current.id)
		"hand":
			var options := hand.duplicate()
			if effect.who == "random":
				options = Dealer.pick(options, 1, rng)
			_offer("hand", options)
		"guest":
			# Cameos use their own pool. Never ask for the same cameo twice.
			_offer("guest", _guest_options(effect))
		"keep":
			prize = before.stage[seat]
			if not practice:
				events.append({"type":"keep","id":prize})
		"echo":
			var other: String = before.stage[seat] if current.zone == "lead" else lead
			if not practice:
				events.append({"type":"echo", "id":current.id, "other":other})
			var copy: Array = db.cards[other].effects
			for j in range(copy.size() - 1, -1, -1):
				if copy[j].op != "echo":
					effects.push_front(copy[j])


func _continue_song() -> void:
	while prompt.is_empty() and not done:
		if hearts[side] >= db.rules.goal:
			_finish()
		elif not effects.is_empty():
			_resolve(effects.pop_front())
		elif not queue.is_empty():
			_perform()
		elif not paid and prize.is_empty() and full() and db.rules.encore.enabled:
			paid = true
			var reward: Dictionary = db.rules.encore
			var omit: Array = hand + [lead] + before.hands[1 - side]
			_offer("encore", Dealer.pick(db.pools[reward.pool], reward.offer, rng, omit))
		else:
			_finish()


func _finish() -> void:
	done = true
	if not practice:
		after = Dealer.after(self)
		events.append({"type":"finish", "full":full(), "prize":prize, "voices":voices})


func record() -> Dictionary:
	return {"index":index, "seat":seat, "choices":choices.duplicate()}
