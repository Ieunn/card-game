extends "res://app/performance.gd"

var scene: Dictionary


func _init(root, score: Dictionary) -> void:
	scene = score
	var base = root.db.starter(score.band)
	var h := Show.pairing(
		root.db, score.seed, root.db.dress(base, root.profile.wardrobe.clothing()), "chill", score.rival, 0
	)
	super(root, "lesson", h, false, false)
	personal = true
	var t: Dictionary = show.table
	t.opening = false
	t.used = true
	t.rounds = score.rounds.duplicate()
	t.stage = []
	t.hands = [[], []]
	for side in 2:
		t.hearts[side] = maxi(0, db.rules.goal - score.needed[side])
		t.decks[side] = t.lists[side].duplicate()
		for id in score.hands[side]:
			t.hands[side].append(Show.Dealer.make(t, id))
			t.decks[side].erase(id)
	for id in score.next:
		t.decks[0].erase(id)
	var next: Array = score.next.duplicate()
	next.reverse()
	t.decks[0].append_array(next)
	t.beats = score.beats
	t.base = t.hearts.duplicate()


func _ready_action(initial := false) -> void:
	super(initial)
	if state == "think" and show.table.turn == 1:
		var line: int = show.table.played
		if line < scene.pauses.size():
			waiting = maxf(waiting, scene.pauses[line] * get_speed())


func _plan() -> Array:
	var t: Dictionary = show.table
	if t.turn != 1 or t.played >= scene.rival_script.size():
		return show.plan()
	var planned: Array = scene.rival_script[t.played]
	if planned[0] == "pass":
		return ["pass"]
	var row: Array = t.stage if planned[0] == "stage" else t.hands[1]
	for c in row:
		if c.id == planned[1]:
			var m := ["play", c.uid, 0]
			if Show.Dealer.legal(db, t, m):
				return m
	return ["pass"]


func caption(t: Dictionary) -> String:
	if t.winner >= 0:
		return ""
	if t.turn == 0:
		return db.say("intro.start", {"goal": db.rules.goal}) if t.played == 0 else db.say("intro.pass")
	if t.turn == 1:
		return db.say("intro.theirs" if t.played == 0 else "intro.farewell")
	if t.turn == 2 and t.played == 0:
		return db.say("intro.place")
	if t.turn == 2 and t.beats == 0 and t.hearts[0] < db.rules.goal:
		return db.say("intro.continue")
	return ""


func _archive() -> void:
	pass
