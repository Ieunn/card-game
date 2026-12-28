extends RefCounted

const Stage = preload("res://core/stage.gd")


# Instances have an id for the card text and a uid for this exact copy.
static func make(t: Dictionary, id: String, less: int = 0, bonus: int = 0) -> Dictionary:
	t.serial += 1
	return {"uid": t.serial, "id": id, "bonus": bonus, "less": less}


static func shuffle(cards: Array, random: RandomNumberGenerator) -> void:
	for i in range(cards.size() - 1, 0, -1):
		var j := random.randi_range(0, i)
		var swap = cards[i]
		cards[i] = cards[j]
		cards[j] = swap


static func fresh(db, seed_value: int, bands: Array, first: int, deal_first := 0) -> Dictionary:
	var r: Dictionary = db.rules
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var t := {
		"serial": 0,
		"arrivals": 0,
		"deal_first": deal_first,
		"skills": [bands[0].lead, bands[1].lead],
		"stage": [],
		"hands": [[], []],
		"decks": [[], []],
		"lists": [[], []],
		"looks": [bands[0].get("style", {}), bands[1].get("style", {})],
		"leads": [bands[0].lead, bands[1].lead],
		"hearts": [0, 0],
		"turn": 0,
		"side": first,
		"beats": 0,
		"rounds": [0, 0],
		"used": false,
		"played": 0,
		"winner": -1,
		"opening": true,
		"rebate": {"singer": 0, "record": 0},
		"reserved": {"singer": 0, "record": 0},
		"offers": [],
		"past": [],
		"last": "",
		"lucky": [],
		"rng": 0,
		"base": [0, 0],
		"peak": [0, 0],
		"previous": 0,
		"reshuffles": [0, 0]
	}
	open_stage(db, t, dice, r.start_stage)
	for i in 2:
		var a: int = i ^ deal_first
		t.lists[a] = bands[a].cards.duplicate()
		t.decks[a] = t.lists[a].duplicate()
		shuffle(t.decks[a], dice)
		for j in r.opening:
			t.hands[a].append(make(t, t.decks[a].pop_back()))
	t.rng = dice.state
	return t


static func open_stage(db, t: Dictionary, dice: RandomNumberGenerator, count: int) -> void:
	var stage: Array = db.opening_singers.duplicate()
	shuffle(stage, dice)
	for i in count:
		Stage.place(t, make(t, stage[i]))


# A full hand of records cannot draw a musician, even with spare beats.
static func locked(db, t: Dictionary) -> bool:
	if not t.stage.is_empty():
		return false
	for hand in t.hands:
		if hand.size() < db.rules.hand_limit:
			return false
		for c in hand:
			if db.cards[c.id].has("value"):
				return false
	return true


static func find(group: Array, uid: int) -> Dictionary:
	for c in group:
		if c.uid == uid:
			return c
	return {}


static func card(t: Dictionary, uid: int) -> Dictionary:
	var item := find(t.hands[t.side], uid)
	return find(t.stage, uid) if item.is_empty() else item


static func cost(db, t: Dictionary, c: Dictionary, owner := -1) -> int:
	var card_info: Dictionary = db.cards[c.id]
	var pool := "singer" if card_info.has("value") else "record"
	var discount: Dictionary = t.rebate if owner < 0 or owner == t.side else t.reserved
	return maxi(0, card_info.cost - c.less - discount[pool])


static func value(db, c: Dictionary) -> int:
	return db.cards[c.id].get("value", 0) + c.get("bonus", 0)


static func need(db, t: Dictionary, uid: int) -> String:
	if uid == 0:
		var lead: String = t.skills[t.side]
		if (
			t.hands[t.side].size() >= db.rules.hand_limit
			and (db.tags[lead].has("bounce") or db.tags[lead].has("choose"))
		):
			return "fullhand"
		return db.skills[lead].get("target", "")
	var c := card(t, uid)
	if c.is_empty():
		return "invalid"
	if db.tags[c.id].has("repeat") and t.last != "":
		return db.cards[t.last].get("target", "")
	return db.cards[c.id].get("target", "")


static func options(t: Dictionary, key: String) -> Array:
	var slots: Array = []
	match key:
		"stage", "pair":
			for i in t.stage.size() - int(key == "pair"):
				slots.append(t.stage[i].uid)
		"stage_any":
			if not t.stage.is_empty():
				slots.append(0)
		"opposing":
			if t.hearts[1 - t.side] > 0:
				slots.append(0)
		"played":
			if t.played > 0:
				slots.append(0)
		"past":
			if not t.past.is_empty():
				slots.append(0)
		"ends":
			if t.stage.size() > 1:
				slots.append(0)
		"history":
			if t.last != "":
				slots.append(0)
		"":
			slots.append(0)
	return slots


static func valid_open(t: Dictionary, list: Variant, a: int) -> bool:
	if not list is Array or list.size() > t.hands[a].size():
		return false
	var seen := []
	for j in list:
		if not j is int or j < 0 or j >= t.hands[a].size() or seen.has(j):
			return false
		seen.append(j)
	return true


static func legal(db, t: Dictionary, m: Variant) -> bool:
	if t.winner != -1 or not m is Array or m.is_empty():
		return false
	if t.opening:
		return m.size() == 3 and m[0] == "open" and valid_open(t, m[1], 0) and valid_open(t, m[2], 1)
	if not t.offers.is_empty():
		return m.size() == 2 and m[0] == "pick" and m[1] in t.offers[0].ids
	if m[0] == "pass":
		return m.size() == 1
	if m.size() not in [3, 4] or m[0] != "play" or not m[1] is int or not m[2] is int:
		return false
	if m.size() == 4:
		if not m[3] is int or m[3] < 0 or m[3] > mini(db.rules.stage_size - 1, t.stage.size()):
			return false
		var unit := find(t.hands[t.side], m[1])
		if unit.is_empty() or not db.cards[unit.id].has("value"):
			return false
	var c: Dictionary
	if m[1] == 0:
		if t.used or db.skills[t.skills[t.side]].cost > t.beats:
			return false
	else:
		c = card(t, m[1])
		if c.is_empty() or cost(db, t, c) > t.beats:
			return false
	return options(t, need(db, t, m[1])).has(m[2])


static func choices(db, t: Dictionary) -> Array:
	var moves := []
	if t.winner != -1 or t.opening:
		return moves
	if not t.offers.is_empty():
		for id in t.offers.front().ids:
			moves.append(["pick", id])
		return moves
	var skill: Dictionary = db.skills[t.skills[t.side]]
	var seen := {}
	var alignment := false
	for item in t.stage:
		if db.position_cards.has(item.id):
			alignment = true
	for c in t.hands[t.side] + t.stage:
		if cost(db, t, c) > t.beats:
			continue
		if not t.stage.has(c):
			var h := hash([c.id, c.bonus, c.less])
			if seen.has(h):
				continue
			seen[h] = true
		for uid in options(t, need(db, t, c.uid)):
			moves.append(["play", c.uid, uid])
			if not t.stage.has(c) and db.cards[c.id].has("value") and (alignment or db.position_cards.has(c.id)):
				for slot in mini(t.stage.size(), db.rules.stage_size - 1):
					moves.append(["play", c.uid, uid, slot])
	if not t.used and t.beats >= skill.cost:
		for uid in options(t, need(db, t, 0)):
			moves.append(["play", 0, uid])
	moves.append(["pass"])
	return moves


static func allowance(db, t: Dictionary, a: int) -> int:
	return mini(db.rules.maximum, db.rules.start_beats[t.turn % 2] + maxi(0, t.rounds[a] - 1))
