extends RefCounted

const Dealer = preload("res://core/dealer.gd")
const Stage = Dealer.Stage
var db
var t: Dictionary
var a: int
var dice := RandomNumberGenerator.new()
var timeline := []
var capture := false
var steps := 0
var singing := []
var revisiting := false
var spun := []
var fired := {}
var was_behind := false


func _init(catalog) -> void:
	db = catalog


func apply(table: Dictionary, move: Array, record := false) -> void:
	t = table
	a = t.side
	dice.state = t.rng
	capture = record
	timeline = []
	steps = 0
	fired.clear()
	singing.clear()
	spun.clear()
	was_behind = t.hearts[a] < t.hearts[1 - a]
	match move[0]:
		"open":
			_open(move)
		"play":
			_play(move[1], move[2], move[3] if move.size() == 4 else -1)
		"pick":
			var offer: Dictionary = t.offers.pop_front()
			if offer.get("kind") == "talent":
				t.skills[a] = move[1]
				_event("talent", {"id": move[1], "uid": 0})
			else:
				_give(move[1], offer.less)
			if not t.offers.is_empty():
				t.offer_less = t.offers[0].less
		"pass":
			_pass()
	if t.hearts[a] >= db.rules.goal:
		t.winner = a
		t.offers.clear()
	t.rng = dice.state


func _event(kind: String, c: Dictionary = {}, info: Dictionary = {}) -> void:
	if not capture:
		return
	var e := {"kind": kind, "side": a, "card": c.duplicate(), "view": view(t)}
	e.merge(info)
	timeline.append(e)


static func view(table: Dictionary) -> Dictionary:
	var copy := {}
	for k in [
		"stage",
		"hands",
		"hearts",
		"leads",
		"looks",
		"skills",
		"past",
		"turn",
		"side",
		"beats",
		"opening",
		"rounds",
		"played",
		"used",
		"rebate",
		"reserved",
		"last",
		"base",
		"winner"
	]:
		var v: Variant = table[k]
		copy[k] = v.duplicate(true) if v is Array or v is Dictionary else v
	copy.remaining = [table.decks[0].size(), table.decks[1].size()]
	return copy


func _open(move: Array) -> void:
	for seat in 2:
		var i: int = seat ^ t.deal_first
		var removed := []
		for j in move[1 + i]:
			removed.append(t.hands[i][j].id)
			t.hands[i][j] = Dealer.make(t, t.decks[i].pop_back())
		if removed.size() > 0:
			t.decks[i].append_array(removed)
			Dealer.shuffle(t.decks[i], dice)
	t.opening = false
	_start()
	_event("open")


func _start() -> void:
	t.rounds[a] += 1
	t.played = 0
	t.used = false
	t.lucky.clear()
	t.beats = Dealer.allowance(db, t, a)
	t.base = t.hearts.duplicate()
	if t.turn > 0:
		_event("change")
	if t.rounds[a] > 1:
		_draw(db.rules.draw, true)
	else:
		for id in db.rules.gifts[t.turn % 2]:
			_give(id)
		_draw(db.rules.bonus_draw[t.turn % 2], true)
	if t.rounds[a] == db.rules.solo_round:
		t.offers.append(
			{"kind": "talent", "ids": db.rules.leads[t.leads[a]].talents.duplicate(), "less": 0, "source": t.leads[a]}
		)
		t.offer_less = 0
	if Dealer.locked(db, t):
		Dealer.open_stage(db, t, dice, 2)
		_event("reopen")


func _pass() -> void:
	for c in t.hands[a]:
		_fire(c, "held")
	t.previous = t.hearts[a] - t.base[a]
	t.peak[a] = maxi(t.peak[a], t.previous)
	t.turn += 1
	var carry: Dictionary = t.rebate
	t.rebate = t.reserved
	t.reserved = carry
	a = 1 - a
	t.side = a
	_start()


func _give(id: String, less := 0, bonus := 0) -> void:
	if t.hands[a].size() + t.offers.size() >= db.rules.hand_limit:
		_event("full")
		return
	var c := Dealer.make(t, id, less, bonus)
	t.hands[a].append(c)
	_event("draw", c)


func _draw(n: int, refill := false) -> void:
	for j in n:
		if t.hands[a].size() + t.offers.size() >= db.rules.hand_limit:
			return
		if t.decks[a].is_empty():
			if not refill:
				return
			t.decks[a] = t.lists[a].duplicate()
			Dealer.shuffle(t.decks[a], dice)
			t.reshuffles[a] += 1
		_give(t.decks[a].pop_back())


func _play(uid: int, target: int, slot: int) -> void:
	if uid == 0:
		var role: Dictionary = db.skills[t.skills[a]]
		t.used = true
		t.beats -= role.cost
		var hero := {"id": t.skills[a], "uid": 0}
		_event("skill", hero, {"target": target})
		_fire(hero, "sing", target)
		return
	var c := Dealer.card(t, uid)
	var d: Dictionary = db.cards[c.id]
	var on_stage: bool = t.stage.has(c)
	var category := "singer" if d.has("value") else "record"
	var paid := Dealer.cost(db, t, c)
	t.beats -= paid
	t.rebate[category] = 0
	t.played += 1
	if on_stage:
		_sing(c, true)
		_leave(c)
		return
	t.hands[a].erase(c)
	_event("play", c, {"target": target, "paid": paid})
	if category == "singer":
		_join(c, slot)
	else:
		_record(c, target)


func _record(c: Dictionary, target: int) -> void:
	if steps >= db.rules.effects_limit:
		return
	var again: bool = db.tags[c.id].has("repeat")
	if not again:
		t.last = c.id
	_chime("record", c)
	_fire(c, "sing", target)


func _join(c: Dictionary, slot := -1) -> void:
	if steps >= db.rules.effects_limit:
		return
	# A farewell can put someone else back on stage. Resolve that entrance
	# before seating the musician whose cost was already paid.
	while t.stage.size() >= db.rules.stage_size:
		_leave(Stage.oldest(t.stage))
	Stage.place(t, c, slot)
	_event("enter", c)
	_chime("arrival", c)
	if t.stage.has(c):
		_fire(c, "debut")
	_sing(c, false)


func _leave(c: Dictionary) -> void:
	if not t.stage.has(c):
		return
	t.stage.erase(c)
	t.past.append(c.id)
	for item in t.hands[a]:
		_fire(item, "wait_exit")
	_event("exit", c)
	_fire(c, "exit")
	_chime("farewell", c)


func _sing(c: Dictionary, again: bool) -> void:
	if singing.has(c.uid) or not t.stage.has(c) or steps >= db.rules.effects_limit:
		return
	singing.append(c.uid)
	if again:
		_event("encore", c)
	_score(Dealer.value(db, c), c, false, true)
	_fire(c, "sing")
	if again:
		_fire(c, "encore")
	singing.pop_back()


func _score(n: int, c: Dictionary, steal := false, base := false) -> void:
	if steal:
		n = mini(t.hearts[1 - a], n)
		t.hearts[1 - a] -= n
	if n <= 0:
		return
	t.hearts[a] += n
	t.peak[a] = maxi(t.peak[a], t.hearts[a] - t.base[a])
	if capture:
		_event("score", c, {"n": n, "steal": steal, "base_score": base})


func _chime(trigger: String, source: Dictionary) -> void:
	for c in t.stage.duplicate():
		if c.uid != source.uid and db.triggers[c.id].has(trigger) and t.stage.has(c):
			_fire(c, trigger)


func _fits(when: String) -> bool:
	match when:
		"solo":
			return t.stage.size() == 1
		"pair":
			return t.stage.size() == 2
		"full":
			return t.stage.size() == db.rules.stage_size
		"first":
			return t.played == 1
		"third":
			return t.played == 3
		"behind":
			return was_behind
		"empty":
			return t.beats == 0
	return true


func _fire(c: Dictionary, trigger: String, target: int = 0) -> void:
	if not db.triggers[c.id].has(trigger):
		return
	for fx in db.triggers[c.id][trigger]:
		if steps >= db.rules.effects_limit:
			return
		if not _fits(fx.get("when", "")):
			continue
		steps += 1
		if fx.has("flip"):
			for j in fx.flip:
				if _coin(c):
					_effect(c, fx, target)
		else:
			_effect(c, fx, target)


func _coin(c: Dictionary) -> bool:
	fired.random = true
	var heads := (dice.randi() & 1) == 1
	var saved: Dictionary = {}
	if not heads:
		for b in t.stage:
			if db.triggers[b.id].has("tails") and t.lucky.count(b.uid) < db.triggers[b.id].tails[0].n:
				saved = b
				t.lucky.append(b.uid)
				break
	_event("coin", c, {"hit": heads, "hold": not saved.is_empty()})
	if not saved.is_empty():
		heads = true
		_event("coin", saved, {"hit": true, "lucky": true})
	_chime("coin", c)
	return heads


func _effect(c: Dictionary, fx: Dictionary, target: int) -> void:
	var n: int = fx.get("n", 1)
	match fx.get("per", ""):
		"stage":
			n *= t.stage.size()
		"played":
			n *= maxi(0, t.played - 1)
		"others":
			n *= maxi(0, t.stage.size() - 1)
		"hand":
			n *= t.hands[a].size()
		"musicians", "big":
			var size := 0
			for item in t.hands[a]:
				var card: Dictionary = db.cards[item.id]
				if (fx.per == "musicians" and card.has("value")) or (fx.per == "big" and card.cost >= fx.min_cost):
					size += 1
			n *= size
	match fx.op:
		"gain", "steal":
			_score(n, c, fx.op == "steal")
		"beats":
			t.beats += n
			_event("beat", c, {"n": n})
		"discount":
			t.rebate[fx.pool] += n
			_event("discount", c, {"pool": fx.pool, "n": n})
		"draw":
			_draw(n)
		"return":
			_give(c.id)
		"grow":
			c.bonus += n
		"boost":
			var ids := []
			for item in t.hands[a]:
				if db.cards[item.id].has("value") and db.cards[item.id].cost >= fx.get("min_cost", 0):
					item.bonus += n
					ids.append(item.uid)
			if not ids.is_empty():
				_event("boost", c, {"targets": ids, "n": n})
		"cut":
			c.less = mini(c.less + n, db.cards[c.id].cost)
		"choose":
			if t.hands[a].size() + t.offers.size() >= db.rules.hand_limit:
				return
			var options: Array = db.candidates(t.leads[a], fx.pool, fx.get("price", -1)).duplicate()
			fired.random = true
			Dealer.shuffle(options, dice)
			if not options.is_empty():
				t.offers.append({"source": c.id, "ids": options.slice(0, n), "less": fx.get("less", 0)})
				t.offer_less = t.offers[0].less
		"spin":
			for i in n:
				_spin("")
		"repeat":
			_spin(t.last, target)
		"remaster":
			var last: String = t.last
			if last != "":
				for i in n:
					_spin(last)
		"gift":
			var list: Array = db.candidates(t.leads[a], fx.pool)
			fired.random = true
			for i in n:
				if not list.is_empty():
					_give(list[dice.randi_range(0, list.size() - 1)])
		"scout":
			for i in range(t.decks[a].size() - 1, -1, -1):
				if n <= 0 or t.hands[a].size() + t.offers.size() >= db.rules.hand_limit:
					break
				var draft: Dictionary = db.cards[t.decks[a][i]]
				if (
					not draft.has("value")
					or draft.cost < fx.get("min_cost", 0)
					or draft.cost != fx.get("price", draft.cost)
				):
					continue
				_give(t.decks[a].pop_at(i), fx.get("less", 0))
				n -= 1
		"swap":
			if t.stage.size() >= 2:
				var l: Dictionary = t.stage.front()
				t.stage[0] = t.stage.back()
				t.stage[-1] = l
				_event("swap", c)
		"summon":
			_summon(fx)
		"revive":
			if not revisiting and not t.past.is_empty():
				revisiting = true
				var name: String = t.past.pop_back()
				_join(Dealer.make(t, name))
				revisiting = false
		"exit", "echo", "cash", "copy", "bounce", "chorus", "finals", "raise", "tune":
			if fx.get("to") == "random_other":
				fired.random = true
			for member in Stage.targets(t.stage, c, fx.get("to", ""), target, dice):
				if not t.stage.has(member):
					continue
				match fx.op:
					"echo":
						for j in n:
							_sing(member, true)
					"finals":
						for j in n:
							_fire(member, "exit")
					"raise":
						member.bonus += n
						_event("boost", c, {"targets": [member.uid], "n": n})
					"tune":
						member.less += n
						_event("discount", member, {"pool": "singer", "n": n})
					"exit":
						_leave(member)
					"chorus":
						_score(Dealer.value(db, member), member)
					"cash":
						_score(Dealer.value(db, member), member)
						_leave(member)
					"copy":
						_give(member.id, 0, member.bonus)
					"bounce":
						t.stage.erase(member)
						_event("bounce", member)
						_give(member.id, n, member.bonus)


func _summon(fx: Dictionary) -> void:
	fired.random = true
	var options: Array = db.candidates(t.leads[a], fx.get("pool", "singer"), fx.get("price", -1))
	for j in fx.n:
		if options.is_empty():
			return
		var name: String
		if fx.get("from") == "deck":
			for i in range(t.decks[a].size() - 1, -1, -1):
				if t.decks[a][i] in options:
					name = t.decks[a].pop_at(i)
					break
			if name == "":
				return
		else:
			name = options[dice.randi_range(0, options.size() - 1)]
		_join(Dealer.make(t, name))


func _spin(requested: String, chosen_target := 0) -> void:
	if steps >= db.rules.effects_limit or spun.size() > 4:
		return
	var candidates: Array = [requested] if requested != "" else db.candidates(t.leads[a], "spins").duplicate()
	if requested == "":
		fired.random = true
		Dealer.shuffle(candidates, dice)
	for id in candidates:
		if spun.has(id) or db.tags[id].has("repeat"):
			continue
		var targets := Dealer.options(t, db.cards[id].get("target", ""))
		if targets.is_empty():
			continue
		var uid: int = chosen_target if chosen_target in targets else targets[dice.randi_range(0, targets.size() - 1)]
		var c := Dealer.make(t, id)
		_event("spin", c, {"target": uid})
		spun.append(id)
		_record(c, uid)
		spun.pop_back()
		return
