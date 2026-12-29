extends "res://ui/shared/ink.gd"

const ScoreStrip = preload("res://ui/stage/score_strip.gd")
var strip: ScoreStrip
var desk
var scores := [0, 0]
var colors := [PINK, MINT]
var shake := [0.0, 0.0]
var actor := 0
var clock := 0.0
var reaction := ["", ""]
var lifetime := 0.0
var baseline := 0
var count := 0
var finale := false
var turn := -1
var handoff := 0.0
var chord := 0.0


func _ready() -> void:
	strip = ScoreStrip.new(self)
	add_child(strip)


func refresh() -> void:
	strip.queue_redraw()
	queue_redraw()


func reset(t: Dictionary) -> void:
	scores = t.hearts
	baseline = t.base[t.side]
	actor = t.side
	count = scores[actor] - baseline
	if turn != t.turn:
		handoff = .63
	turn = t.turn
	shake = [0.0, 0.0]
	finale = count >= db.tempo.climax
	lifetime = 0.0
	chord = 0.0
	refresh()


func land(points: Array) -> void:
	for i in 2:
		if points[i] != scores[i]:
			shake[i] = 1.0
	count = points[actor] - baseline
	if count >= db.tempo.climax and not finale:
		finale = true
		react(actor, 2.3)
		desk.celebrate()
	elif points[actor] - scores[actor] >= 5 or scores[1 - actor] > points[1 - actor]:
		react(actor, 1.24)
	if points[actor] >= db.rules.goal and scores[actor] < db.rules.goal:
		chord = 1
		desk.effects.burst(target(actor), GOLD, true)
		desk.app.sound.fx("drum", -3, 1.06)
		react(actor, 1.25)
	scores = points
	refresh()


func react(who: int, length: float) -> void:
	reaction[who] = "_cheer"
	reaction[1 - who] = "_whoa"
	lifetime = length


func tick(dt: float) -> void:
	if desk.app.prefs.reduced and lifetime == 0 and chord == 0 and handoff == 0:
		return
	if not desk.app.prefs.reduced:
		clock += dt
		if shake[0] > 0 or shake[1] > 0:
			strip.queue_redraw()
	for i in 2:
		shake[i] = maxf(0, shake[i] - dt * 3.7)
	lifetime = maxf(0, lifetime - dt)
	handoff = maxf(0, handoff - dt)
	chord = maxf(0, chord - dt * 1.37)
	queue_redraw()


func target(i: int) -> Vector2:
	return Vector2(534 if i == 0 else 912, 61)


func face(i: int) -> Vector2:
	return Vector2(351 if i == 0 else 1249, 74)


func _draw() -> void:
	if not desk or desk.state.is_empty() or desk.opening():
		return
	for i in 2:
		_lead(i)
	_center_disc()


func _lead(i: int) -> void:
	var t: Dictionary = desk.state
	var active := actor == i
	var left := i == 0
	var tone: Color = colors[i]
	var hit: float = 0.0 if desk.app.prefs.reduced else shake[i]
	var punch := sin(hit * PI)
	var hero: String = t.leads[i]
	var pic: String = db.portrait_of(hero, t.looks[i])
	if lifetime > 0 and db.cache.images.has(pic + reaction[i]):
		pic += reaction[i]
	var pos := face(i)
	if active:
		var tap: float = desk.pulse
		var enter: float = 0 if desk.app.prefs.reduced else handoff / .63
		impact(pos, Vector2(86, 76) * (1.0 + .13 * tap + .22 * enter), tone, 12, .06)
		if enter > 0:
			draw_arc(pos, 62 + (1 - enter) * 42, 0, TAU, 49, Color(GOLD, enter), 3.6, true)
		if chord > 0 and not desk.app.prefs.reduced:
			impact(pos, Vector2(140, 125) * sin(PI * chord), GOLD, 9)
	portrait(pic, pos, 51 + punch * 5 if active else 45, tone if active else FAINT)
	if active:
		var side := -1 if left else 1
		var arrow := pos + Vector2(side * (85 + 4 * desk.pulse), 0)
		var x := arrow.x
		polygon([x + side * 14, 58, x - side * 10, 74, x + side * 10, 91], GOLD, 3, BLACK)


func _center_disc() -> void:
	var c := Vector2(800, 72)
	var hit: float = 0 if desk.app.prefs.reduced else shake[actor]
	var tone: Color = GOLD if finale else colors[actor]
	var power := clampf(float(count) / db.tempo.climax, 0, 1)
	if finale:
		var surge: float = 1.0 + .06 * desk.pulse + .26 * hit
		impact(c, Vector2(109, 76) * surge, PINK, 12, clock * .42)
		impact(c, Vector2(93, 72) * surge, GOLD, 10, -clock * .58)
	vinyl_shadow(c, 55, tone)
	disc(c, 53, clock * 1.5, tone)
	if count > 0:
		draw_circle(c, 38, BLACK, true, -1, true)
		draw_arc(c, 45, -PI * .5, TAU * power - PI * .5, 48, tone, 4.3, true)
		line_text(
			"+" + str(count),
			Rect2(761, 34 - 5 * hit, 79, 73),
			47 + int(hit * 13),
			GOLD if finale else Color.WHITE,
			NUM,
			HORIZONTAL_ALIGNMENT_CENTER,
			3,
			BLACK
		)
	else:
		pict("mic", c, 18, BLACK)
